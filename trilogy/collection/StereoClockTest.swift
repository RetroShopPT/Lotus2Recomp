import Foundation

// Deterministic host timing model. No device, media, sleep or audio graph.
// Model one completion per request at 200 timer polls/s, and the measured
// 115015 stereo frames per 120 live PAL fields. Compare identical demand.
@main struct StereoClockTest {
    struct Run {
        var low = Int.max, high = 0, missing = 0, fields = 0
    }

    static func simulate(rate: Int, correction: Bool) -> Run {
        let policy = PaulaAdaptiveBuffer(profile: .classic, ntsc: false)
        var gate = LivePreviewGate()
        var result = Run()
        var pending = 0, pulls = 0
        var started = false
        precondition(gate.start(now: 0))
        for tick in 0..<(600 * 200) {
            if started {
                let need = (pulls + 1) * rate / 200 - pulls * rate / 200
                pulls += 1
                result.missing += max(0, need - pending)
                pending = max(0, pending - need)
                result.low = min(result.low, pending)
            }
            guard gate.take(now: Double(tick) / 200) else { continue }
            gate.complete()
            let n = result.fields
            pending += (n + 1) * 115015 / 120 - n * 115015 / 120
            result.fields += 1
            result.high = max(result.high, pending)
            if pending >= policy.prefillFrames { started = true }
            if started && correction {
                gate.adjustNext(by: LiveStereo.trim(pending: pending, target: policy.targetFrames))
            }
        }
        return result
    }

    static func main() {
        for rate in [47995, 48000, 48005] {
            let fixed = simulate(rate: rate, correction: false)
            let tuned = simulate(rate: rate, correction: true)
            precondition(fixed.missing > 0 && tuned.missing == 0)
            precondition(tuned.low > 0 && tuned.high <= PaulaAdaptiveBuffer.limit)
            precondition((29900...30100).contains(tuned.fields))
            print("PASS model \(rate)/s: fields=\(tuned.fields), queue=\(tuned.low)...\(tuned.high), missing=\(tuned.missing), fixed missing=\(fixed.missing)")
        }
    }
}
