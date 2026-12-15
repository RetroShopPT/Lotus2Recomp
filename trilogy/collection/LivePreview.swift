import Foundation

// Main-thread input snapshot. Hardware key codes are position based. No
// system-wide event capture, preferences, or generated key events.
struct LiveKeyboard {
    private var held = Set<UInt16>()
    static let map: [UInt16: (port: Int, bit: Int)] = [
        123: (1, 1), 124: (1, 2), 126: (1, 4), 125: (1, 8), 49: (1, 16),
        0: (2, 1), 2: (2, 2), 13: (2, 4), 1: (2, 8), 3: (2, 16)
    ]
    mutating func update(key: UInt16, down: Bool, repeated: Bool = false) -> Bool {
        guard Self.map[key] != nil else { return false }
        if down { if !repeated { held.insert(key) } }
        else { held.remove(key) }
        return true
    }
    mutating func neutralize() { held.removeAll(keepingCapacity: true) }
    var ports: (Int, Int) {
        var p1 = 0, p2 = 0
        for key in held {
            guard let m = Self.map[key] else { continue }
            if m.port == 1 { p1 |= m.bit } else { p2 |= m.bit }
        }
        // Opposed directions cancel rather than reaching the guest together.
        if p1 & 3 == 3 { p1 &= ~3 }; if p1 & 12 == 12 { p1 &= ~12 }
        if p2 & 3 == 3 { p2 &= ~3 }; if p2 & 12 == 12 { p2 &= ~12 }
        return (p1, p2)
    }
}

// One outstanding request, no accumulated work after stalls. PAL reference
// pacing is a nominal host request rate, not cycle-accurate or display timing.
struct LivePreviewGate {
    private(set) var running = false
    private(set) var inFlight = false
    private var next = 0.0
    let interval = 0.02

    mutating func start(now: Double) -> Bool {
        guard !running && !inFlight && now.isFinite else { return false }
        running = true
        next = now
        return true
    }
    // A completed field schedules the next PAL deadline. An outstanding
    // request only needs a watchdog for the optional output route.
    func wakeDelay(now: Double, watchAudio: Bool) -> TimeInterval? {
        guard running, now.isFinite else { return nil }
        if inFlight { return watchAudio ? 0.25 : nil }
        // When the worker finishes late, rearm asynchronously without
        // inserting a further quarter-millisecond delay into the next field.
        return now >= next ? 0 : max(0.00025, next - now)
    }

    mutating func take(now: Double) -> Bool {
        guard running && !inFlight && now.isFinite && now >= next else { return false }
        next += (floor((now - next) / interval) + 1) * interval
        inFlight = true
        return true
    }
    mutating func adjustNext(by seconds: Double) {
        guard running, !inFlight, seconds.isFinite, abs(seconds) <= 0.00025 else { return }
        next += seconds
    }
    mutating func complete() { inFlight = false }
    mutating func pause() { running = false }
}

// One monotonic timer per run. Both the timer and its owner are driven
// from the main queue. A late callback still has to match its owner.
final class LivePreviewTimer {
    private var invalidated = false
    private let deadline = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
    #if TRILOGY_QUALIFICATION
    private var polling: Timer?
    #endif

    init(usePolling: Bool, tick: @escaping (LivePreviewTimer) -> Void) {
        deadline.schedule(deadline: .distantFuture)
        deadline.setEventHandler { [weak self] in
            if let owner = self, !owner.invalidated { tick(owner) }
        }
        deadline.activate()
        #if TRILOGY_QUALIFICATION
        if usePolling {
            let comparison = Timer(timeInterval: 0.005, repeats: true) { [weak self] _ in
                if let owner = self, !owner.invalidated { tick(owner) }
            }
            polling = comparison
            RunLoop.main.add(comparison, forMode: .common)
        }
        #endif
    }

    func arm(after delay: TimeInterval?) {
        guard !invalidated else { return }
        #if TRILOGY_QUALIFICATION
        if polling != nil { return }
        #endif
        guard let delay = delay else {
            deadline.schedule(deadline: .distantFuture)
            return
        }
        deadline.schedule(deadline: .now() + delay, leeway: .microseconds(80))
    }

    func invalidate() {
        guard !invalidated else { return }
        invalidated = true
        deadline.cancel()
        #if TRILOGY_QUALIFICATION
        polling?.invalidate()
        polling = nil
        #endif
    }
}

// Only throttle routine progress labels. Audio processing, input, video,
// session boundaries and error handling stay on their original schedules.
struct LiveStatusGate {
    // At nominal PAL speed each sample spans one second. A new gate
    // starts on resume, so the pause can never become a delivery gap.
    private var start: Double?
    private var previous: Double?
    private var intervals = 0
    private var longIntervals = 0
    private var rasters = 0
    private(set) var images = 0
    private(set) var rate: Double?
    private(set) var gaps = 0

    var meter: String {
        guard let rate = rate else { return "Host measuring" }
        return String(format: "Host %.1f fields/s | >30 ms %d | Images %d/50", rate, gaps, images)
    }

    private mutating func record(_ now: Double, hasImage: Bool) {
        defer { previous = now }
        guard let first = start, let last = previous, now > last else {
            start = now
            intervals = 0
            longIntervals = 0
            rasters = 0
            images = 0
            rate = nil
            gaps = 0
            return
        }
        intervals += 1
        if hasImage { rasters += 1 }
        if now - last > 0.03 { longIntervals += 1 }
        if intervals == 50 {
            rate = Double(intervals) / (now - first)
            gaps = longIntervals
            images = rasters
            rasters = 0
            intervals = 0
            longIntervals = 0
            start = now
        }
    }

    private var next = 0.0
    private var armed: Bool?
    private var problem: String?
    private(set) var updates = 0

    mutating func take(now: Double, armed: Bool, problem: String?, hasImage: Bool = true) -> Bool {
        guard now.isFinite else { return false }
        record(now, hasImage: hasImage)
        guard now >= next || armed != self.armed || problem != self.problem else { return false }
        self.armed = armed
        self.problem = problem
        next = now + 0.2
        updates += 1
        return true
    }
}

func liveControlSelfTest() {
    // Deliver via the main queue, cancel from the owner, and keep the old
    // object alive while pumping events so a late callback would be visible.
    var ticks = 0
    let ticker = LivePreviewTimer(usePolling: false) { _ in ticks += 1 }
    ticker.arm(after: 0.001)
    let deadline = Date(timeIntervalSinceNow: 3)
    while ticks == 0 && Date() < deadline {
        _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
    }
    precondition(ticks == 1)
    ticker.arm(after: 0.001)
    ticker.invalidate()
    ticker.arm(after: 0.001)
    let retiredCount = ticks
    let until = Date(timeIntervalSinceNow: 0.04)
    while Date() < until {
        _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
    }
    withExtendedLifetime(ticker) { precondition(ticks == retiredCount) }
    print("PASS live ticker delivery and cancellation without late callbacks")
    var status = LiveStatusGate()
    for i in 0..<100 {
        _ = status.take(now: Double(i) / 50, armed: true, problem: nil)
    }
    precondition((9...10).contains(status.updates))
    precondition(status.rate == 50 && status.gaps == 0)
    var meter = LiveStatusGate()
    for i in 0...50 {
        _ = meter.take(now: Double(i) / 50 + (i >= 7 ? 0.05 : 0), armed: false, problem: nil, hasImage: i % 2 == 0)
    }
    precondition(abs((meter.rate ?? 0) - 50 / 1.05) < 0.00001 && meter.gaps == 1 && meter.images == 25)
    for i in 51...100 { _ = meter.take(now: Double(i) / 50 + 0.05, armed: false, problem: nil) }
    precondition(abs((meter.rate ?? 0) - 50) < 0.00001 && meter.gaps == 0 && meter.images == 50)
    precondition(!meter.take(now: .nan, armed: false, problem: nil))
    meter = LiveStatusGate()
    precondition(meter.rate == nil && meter.gaps == 0 && meter.images == 0)
    print("PASS live meter, 50 intervals, partial image coverage, isolated stall, clean next window and restart")
    precondition(status.take(now: 1.981, armed: false, problem: "Output changed"))
    precondition(!status.take(now: 1.982, armed: false, problem: "Output changed"))
    precondition(status.take(now: 1.983, armed: false, problem: "Unavailable"))
    precondition(status.take(now: 1.984, armed: true, problem: nil))
    precondition(status.take(now: 20, armed: true, problem: nil))
    precondition(!status.take(now: 20, armed: true, problem: nil))
    print("PASS live status cadence, immediate route failures, recovery and no catch-up")
    var keys = LiveKeyboard()
    precondition(keys.update(key: 123, down: true))
    precondition(keys.update(key: 49, down: true))
    precondition(keys.update(key: 13, down: true))
    precondition(keys.update(key: 3, down: true))
    precondition(keys.ports.0 == 17 && keys.ports.1 == 20)
    _ = keys.update(key: 124, down: true)
    precondition(keys.ports.0 == 16)
    _ = keys.update(key: 124, down: false)
    precondition(keys.ports.0 == 17)
    keys.neutralize()
    _ = keys.update(key: 123, down: true, repeated: true)
    precondition(keys.ports.0 == 0 && keys.ports.1 == 0)
    precondition(!keys.update(key: 99, down: true))
    var timed = LivePreviewGate()
    precondition(timed.wakeDelay(now: 0, watchAudio: true) == nil)
    precondition(timed.start(now: 0) && timed.take(now: 0))
    precondition(timed.wakeDelay(now: 0.002, watchAudio: false) == nil)
    precondition(timed.wakeDelay(now: 0.002, watchAudio: true) == 0.25)
    timed.complete()
    timed.adjustNext(by: -0.0002)
    precondition(abs(timed.wakeDelay(now: 0.010, watchAudio: false)! - 0.0098) < 1e-9)
    precondition(!timed.take(now: 0.019) && timed.take(now: 0.020))
    timed.complete()
    precondition(timed.wakeDelay(now: 2, watchAudio: false) == 0)
    precondition(timed.take(now: 2))
    timed.complete()
    precondition(!timed.take(now: 2))
    timed.pause()
    precondition(timed.wakeDelay(now: 2, watchAudio: true) == nil)
    precondition(timed.start(now: 3) && timed.take(now: 3))
    timed.pause()
    timed.complete()
    precondition(timed.wakeDelay(now: 3, watchAudio: true) == nil)
    print("PASS deadline timer, audio correction, stalled worker, pause and restart")
    var gate = LivePreviewGate()
    precondition(gate.start(now: 0))
    precondition(gate.take(now: 0))
    precondition(!gate.take(now: 1))
    gate.complete()
    precondition(gate.take(now: 1))
    gate.complete()
    precondition(!gate.take(now: 1))
    gate.pause()
    precondition(!gate.take(now: 10))
    precondition(gate.start(now: 10))
    precondition(gate.take(now: 10))
    gate.pause()
    precondition(!gate.start(now: 11))
    gate.complete()
    precondition(gate.start(now: 11))
    print("PASS live preview input: two independent ports, opposite direction, neutral/rearm, single request and no catch-up")
}
