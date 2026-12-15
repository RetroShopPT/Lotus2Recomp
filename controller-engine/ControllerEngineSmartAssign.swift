// Controller Engine Dev 11. All captures live in a private, disposable draft.
import Foundation

struct AmigaSmartAssign {
    typealias Slot = AmigaMixedGameSession.Slot
    typealias Identity = (AmigaControllerSample) -> AmigaBlissBoxIdentity?
    typealias Suggest = (AmigaControllerSample, AmigaBlissBoxIdentity?) -> AmigaControllerProfile?
    enum Feedback { case idle, release, press, hold, conflict, unavailable, duplicate, captured, changed, busy }
    private(set) var slots: [Slot?]
    private(set) var listening: Int?
    private(set) var feedback = Feedback.idle
    private var neutral = 0
    private var candidate: AmigaControllerSample?
    private var bindFire = false

    init(current: AmigaMixedGameSession? = nil) {
        slots = current?.slots ?? [nil, nil]
    }
    mutating func listen(_ player: Int, bindFire: Bool) {
        guard slots.indices.contains(player) else { return }
        listening = player
        self.bindFire = bindFire
        rearm(.release)
    }
    private mutating func rearm(_ next: Feedback) {
        candidate = nil
        neutral = 0
        feedback = next
    }
    mutating func stop() { listening = nil; rearm(.idle) }
    mutating func clear(_ player: Int) {
        guard slots.indices.contains(player) else { return }
        stop()
        slots[player] = nil
    }
    func unique(_ slot: Slot, in samples: [AmigaControllerSample]) -> AmigaControllerSample? {
        var found: AmigaControllerSample?
        for s in samples where s.connection == slot.connection {
            guard found == nil, slot.matches(s) else { return nil }
            found = s
        }
        return found
    }
    // Observe at UI cadence. A held button, a noisy axis or an ambiguous event
    // must not select a controller when a sheet opens or regains focus.
    mutating func observe(_ samples: [AmigaControllerSample], identity: Identity, suggest: Suggest) {
        for i in slots.indices {
            if let slot = slots[i], unique(slot, in: samples) == nil {
                slots[i] = nil
                listening = nil
                rearm(.changed)
            }
        }
        guard let i = listening else { return }
        guard !samples.isEmpty else { rearm(.unavailable); return }
        var active: AmigaControllerSample?
        for s in samples where s.buttons != 0 || s.directions != 0 {
            guard active == nil, s.buttons.nonzeroBitCount == 1, s.directions == 0 else {
                rearm(.conflict); return
            }
            active = s
        }
        guard let s = active else {
            candidate = nil
            neutral = min(2, neutral + 1)
            feedback = neutral == 2 ? .press : .release
            return
        }
        guard neutral == 2 else { feedback = .release; return }
        guard samples.lazy.filter({ $0.connection == s.connection }).count == 1,
              AmigaInputEndpoint(sample: s, physicalToken: nil).valid else { rearm(.conflict); return }
        guard slots[1-i]?.connection != s.connection else { rearm(.duplicate); return }
        guard let first = candidate else { candidate = s; feedback = .hold; return }
        guard first == s else { rearm(.conflict); return }

        // Feature reports are requested only for a deliberate, stable capture
        // and for paused validation, never during idle polling or gameplay.
        let id = s.blissBoxPort == nil ? nil : identity(s)
        guard valid(s, id), var profile = suggest(s, id) else { rearm(.unavailable); return }
        if bindFire {
            profile.normalize()
            profile.bindings[4] = AmigaInputBinding()
            profile.bindings[4].sources = [s.buttons.trailingZeroBitCount + 1]
            profile.bindings[9] = AmigaInputBinding()
        }
        guard let slot = Slot.make(s, identity: id, profile: profile) else { rearm(.unavailable); return }
        slots[i] = slot
        listening = nil
        rearm(.captured)
    }
    private func valid(_ s: AmigaControllerSample, _ id: AmigaBlissBoxIdentity?) -> Bool {
        guard let port = s.blissBoxPort else { return id == nil }
        guard let id = id else { return false }
        return id.usable && (2...4).contains(id.major) && Int(id.port) == port
    }
    // Two snapshots bracket the synchronous reads. A disconnect, input change
    // or identity failure aborts the whole operation, including the other slot.
    mutating func review(confirmed: Bool, sample: () -> [AmigaControllerSample],
                         identity: Identity) -> AmigaMixedGameSession? {
        guard confirmed, listening == nil,
              var result = AmigaMixedGameSession(slots, confirmedDistinct: true) else { return nil }
        let before = sample()
        for slot in slots.compactMap({ $0 }) {
            guard let s = unique(slot, in: before) else { feedback = .changed; return nil }
            guard s.buttons == 0, s.directions == 0 else { feedback = .busy; return nil }
            if s.blissBoxPort != nil {
                let fresh = identity(s)
                guard valid(s, fresh) else { feedback = .unavailable; return nil }
                result.verifyIdentity(connection: s.connection, identity: fresh)
            }
        }
        guard result.slots == slots else { feedback = .changed; return nil }
        let after = sample()
        for slot in slots.compactMap({ $0 }) {
            guard let s = unique(slot, in: after) else { feedback = .changed; return nil }
            guard s.buttons == 0, s.directions == 0 else { feedback = .busy; return nil }
        }
        return result
    }
}

// One host backend at a time. A non-nil session with both slots lost stays
// manual until the user explicitly selects Automatic or changes backend.
struct AmigaSmartRouting {
    private(set) var session: AmigaMixedGameSession?
    mutating func set(_ value: AmigaMixedGameSession?) { session = value }
    mutating func validatePaused(_ samples: [AmigaControllerSample], identity: AmigaSmartAssign.Identity) {
        guard session != nil else { return }
        let current = session!.resolve(samples)
        for input in current.compactMap({ $0 }) where input.sample.blissBoxPort != nil {
            session?.verifyIdentity(connection: input.sample.connection, identity: identity(input.sample))
        }
    }
    mutating func frame(_ samples: [AmigaControllerSample], fallback: (AmigaControllerSample) -> AmigaControllerProfile)
        -> [AmigaMixedGameSession.FrameInput?] {
        if let result = session?.resolve(samples) { return result }
        return (0..<2).map { i in
            guard samples.indices.contains(i) else { return nil }
            let s = samples[i]
            return .init(sample: s, profile: fallback(s))
        }
    }
}
