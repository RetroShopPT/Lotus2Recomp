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

// Only throttle routine progress labels. Audio processing, input, video,
// session boundaries and error handling stay on their original schedules.
struct LiveStatusGate {
    private var next = 0.0
    private var armed: Bool?
    private var problem: String?
    private(set) var updates = 0

    mutating func take(now: Double, armed: Bool, problem: String?) -> Bool {
        guard now.isFinite, now >= next || armed != self.armed || problem != self.problem else { return false }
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
    let ticker = LivePreviewTicker { ticks += 1 }
    let deadline = Date(timeIntervalSinceNow: 3)
    while ticks == 0 && Date() < deadline {
        _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
    }
    precondition(ticks > 0)
    ticker.invalidate()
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

// Main-queue only. Coalesce missed wakeups and leave guest pacing to
// LivePreviewGate. Cancelling also clears the closure of a queued callback.
final class LivePreviewTicker {
    private let source: DispatchSourceTimer
    private var callback: (() -> Void)?

    init(_ tick: @escaping () -> Void) {
        callback = tick
        source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        source.schedule(deadline: .now() + .milliseconds(5), repeating: .milliseconds(5),
                        leeway: .microseconds(100))
        source.setEventHandler { [weak self] in self?.callback?() }
        source.activate()
    }

    func invalidate() {
        callback = nil
        source.cancel()
    }

    deinit { source.cancel() }
}
