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

func liveControlSelfTest() {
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
