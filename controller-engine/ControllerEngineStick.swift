// Controller Engine Dev 13. A connection-bound, session-only stick correction.
import Foundation

struct AmigaStickSource: Equatable {
    let model: String, connection: String
    let gameController: Bool
    init(_ s: AmigaControllerSample) {
        model = s.model; connection = s.connection; gameController = s.gameController
    }
}

struct AmigaStickCorrection: Equatable {
    let source: AmigaStickSource
    let horizontal: AmigaSteeringAxis
    let vertical: AmigaSteeringAxis

    func adjusted(_ pair: AmigaAxisPair) -> AmigaAxisPair? {
        guard let x = horizontal.value(pair.x), let y = vertical.value(pair.y) else { return nil }
        return AmigaAxisPair(x,y)
    }
    func atRest(_ pair: AmigaAxisPair) -> Bool {
        guard let p = adjusted(pair) else { return false }
        return p.x == 0 && p.y == 0
    }

    // Only the stick is corrected. Keep physical hats, D-pads and buttons.
    // The guest still receives ordinary digital direction bits.
    func mapped(_ sample: AmigaControllerSample, axes: AmigaAxisPair, discrete: UInt32) -> AmigaControllerSample? {
        guard source == AmigaStickSource(sample), let p = adjusted(axes) else { return nil }
        var directions = discrete & 15
        if p.x < -0.4 { directions |= 1 }
        if p.x > 0.4 { directions |= 2 }
        if p.y > 0.4 { directions |= 4 }
        if p.y < -0.4 { directions |= 8 }
        return .init(model:sample.model,connection:sample.connection,name:sample.name,
                     buttons:sample.buttons,directions:directions,gameController:sample.gameController)
    }
}

struct AmigaStickTrial {
    enum Phase { case idle, center, sweep, release, ready, interrupted, unstable }
    private(set) var phase: Phase = .idle
    private(set) var source: AmigaStickSource?
    private(set) var capture = AmigaAnalogCalibration()
    private(set) var deadZone = 0.10
    private var releasedAt: Double?
    private var releaseCount = 0
    private var last: Double?
    var active: Bool { source != nil }

    mutating func begin(_ s: AmigaControllerSample) {
        self = Self()
        guard AmigaInputEndpoint(sample:s,physicalToken:nil).valid else { phase = .interrupted; return }
        source = AmigaStickSource(s)
        capture.begin(connection:s.connection,pair:0)
        phase = .center
    }
    mutating func interrupt() {
        guard active else { return }
        self = Self()
        phase = .interrupted
    }
    mutating func setDeadZone(_ amount: Double) {
        guard amount.isFinite, (0.03...0.35).contains(amount) else { return }
        deadZone = amount
    }

    private var candidate: AmigaStickCorrection? {
        guard let source = source, let center = capture.center, let lo = capture.minimum,
              let hi = capture.maximum, capture.coveredSectors == 8 else { return nil }
        let x = AmigaSteeringAxis(index:0,minimum:lo.x,center:center.x,maximum:hi.x,
                                  deadZone:deadZone,exponent:1,inverted:false)
        let y = AmigaSteeringAxis(index:1,minimum:lo.y,center:center.y,maximum:hi.y,
                                  deadZone:deadZone,exponent:1,inverted:false)
        guard x.valid, y.valid else { return nil }
        return .init(source:source,horizontal:x,vertical:y)
    }
    var result: AmigaStickCorrection? { phase == .ready ? candidate : nil }

    mutating func observe(_ sample: AmigaControllerSample?, axes: AmigaAxisPair?, at now: Double) {
        guard active else { return }
        guard let s = sample, let p = axes, source == AmigaStickSource(s), now.isFinite, now >= 0 else {
            interrupt(); return
        }
        if let t = last {
            if now < t || now-t > 0.25 { interrupt(); return }
            if now == t { return }
        }
        last = now
        // Freeze the captured endpoints during release and review.
        if phase == .ready { return }
        if phase == .center || phase == .sweep {
            capture.observe(.init(connection:s.connection,axes:[p.x,p.y]),at:now)
            if capture.failure != nil { self = Self(); phase = .unstable; return }
            guard capture.phase == .sweep else { return }
            phase = .sweep
            guard candidate != nil else { return }
            phase = .release
        }
        guard phase == .release, let c = capture.center,
              hypot(p.x-c.x,p.y-c.y) <= 0.10 else {
            releasedAt = nil; releaseCount = 0; return
        }
        if releasedAt == nil { releasedAt = now }
        releaseCount += 1
        if let start = releasedAt, now-start >= 0.35 && releaseCount >= 6 { phase = .ready }
    }
}

// The host checks the current pause generation and GPA identity before apply.
// A changed endpoint or lost analog input removes only the affected correction.
struct AmigaStickSession {
    private(set) var profiles: [AmigaStickCorrection?] = [nil,nil]
    mutating func clear() { self = Self() }
    mutating func remove(_ player: Int) {
        guard profiles.indices.contains(player) else { return }
        profiles[player] = nil
    }
    @discardableResult
    mutating func apply(_ value: AmigaStickCorrection, player: Int, sample: AmigaControllerSample,
                        axes: AmigaAxisPair, verifiedSlot: AmigaMixedGameSession.Slot?) -> Bool {
        guard profiles.indices.contains(player), value.source == AmigaStickSource(sample),
              sample.buttons == 0, sample.directions == 0, value.atRest(axes),
              profiles[1-player]?.source != value.source else { return false }
        if sample.blissBoxPort != nil {
            guard let slot = verifiedSlot, slot.matches(sample),
                  slot.scope.diagnostic.device.controllerType != nil else { return false }
        }
        profiles[player] = value
        return true
    }
    mutating func filter(_ player: Int, _ sample: AmigaControllerSample?, axes: AmigaAxisPair?,
                         discrete: UInt32) -> AmigaControllerSample? {
        guard profiles.indices.contains(player), let value = profiles[player] else { return sample }
        guard let s = sample, let pair = axes, let output = value.mapped(s,axes:pair,discrete:discrete) else {
            profiles[player] = nil
            return sample
        }
        return output
    }
}
