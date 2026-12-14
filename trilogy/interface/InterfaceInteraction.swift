import Foundation

/// Host-only input commands. A single direction can repeat; confirm/back never repeat.
public enum InterfaceCommand: UInt8, CaseIterable {
    case left = 1, right = 2, up = 4, down = 8, confirm = 16, back = 32
    public var repeats: Bool { self == .left || self == .right || self == .up || self == .down }
    /// A/B or raw buttons 1/2. Unmapped buttons inhibit rather than silently confirming.
    public static func normalizedMask(directions:UInt32, buttons:UInt64)->UInt8 {
        var mask=UInt8(directions&15)
        if buttons&1 != 0 {mask|=16};if buttons&2 != 0 {mask|=32}
        if buttons & ~UInt64(3) != 0 || directions & ~UInt32(15) != 0 {mask|=64}
        return mask
    }
}

/// The host supplies a single device identity, raw normalized buttons and a monotonic clock.
/// Focus loss, reconnect, clock reversal and ambiguous chords require a fresh neutral sample.
public struct InterfaceInputRouter {
    private var device: String?, armed = false, previous: UInt8 = 0
    private var lastTime: Double?, lastEmission: Double = 0
    private var repeating = false
    public init() {}
    public mutating func reset() { self = Self() }
    public mutating func poll(device id: String?, mask: UInt8, now: Double, active: Bool) -> InterfaceCommand? {
        guard active, let id = id, !id.isEmpty, now.isFinite, now >= 0 else { reset(); return nil }
        if device != id || lastTime.map({now < $0}) == true {
            reset(); device = id
        }
        lastTime = now
        if mask == 0 { armed = true; previous = 0; repeating = false; return nil }
        guard armed, let command = InterfaceCommand(rawValue: mask) else {
            armed = false; previous = mask; repeating = false; return nil
        }
        // Require release between different commands (including diagonals).
        guard previous == 0 || previous == mask else { armed = false; previous = mask; return nil }
        if previous == 0 {
            previous = mask; lastEmission = now; repeating = false; return command
        }
        let delay = repeating ? 0.12 : 0.38
        guard command.repeats, now-lastEmission >= delay else { return nil }
        lastEmission = now; repeating = true; return command
    }
}

/// Used after the studio closes: no UI-held input reaches guest gameplay.
public struct InterfaceReturnGate {
    public private(set) var waiting = false
    public init() {}
    public mutating func begin() { waiting = true }
    public mutating func allowsGameplay(allNeutral: Bool) -> Bool {
        if waiting && allNeutral { waiting = false }
        return !waiting
    }
}

/// Reusable idle/showcase playlist, with no guest clock, IO or animation dependency.
public struct InterfaceAttractPlaylist {
    public struct Segment: Equatable {
        public let id: String, seconds: Double
        public init(_ id: String, seconds: Double) { self.id = id; self.seconds = seconds }
    }
    public struct Position: Equatable {
        public let id: String, elapsed: Double
    }
    public let segments: [Segment], duration: Double
    public init?(_ segments: [Segment]) {
        guard (1...32).contains(segments.count), Set(segments.map(\.id)).count == segments.count,
            segments.allSatisfy({ !$0.id.isEmpty && $0.seconds.isFinite && (0.125...300).contains($0.seconds) }) else { return nil }
        self.segments = segments; duration = segments.reduce(0) { $0 + $1.seconds }
    }
    private func phase(_ time: Double) -> Double {
        guard time.isFinite, time >= 0 else { return 0 }
        return time.truncatingRemainder(dividingBy: duration)
    }
    public func position(_ time: Double) -> Position {
        var remaining = phase(time)
        for (i,s) in segments.enumerated() {
            if remaining < s.seconds || i == segments.count-1 { return Position(id:s.id,elapsed:min(s.seconds.nextDown,max(0,remaining))) }
            remaining -= s.seconds
        }
        return Position(id:segments[0].id,elapsed:0)
    }
    /// A bounded loop-local position at the next segment, even after long inactivity.
    public func next(_ time: Double) -> Double {
        let p = phase(time); var end = 0.0
        for s in segments { end += s.seconds; if p < end { return end >= duration ? 0 : end } }
        return 0
    }
}
