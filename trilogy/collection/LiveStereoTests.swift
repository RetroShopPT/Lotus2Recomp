import AVFoundation
import Foundation

// The comparison buffer exists only in offline tests. No captured PCM leaves RAM.
final class StereoAudit {
    private weak var current: ARKRealtimeStereo?
    private var expected = Data()
    private(set) var compared = 0
    private(set) var error: String?

    func verify(_ output: ARKRealtimeStereo, _ bytes: Data) throws {
        if current !== output {
            current = output
            expected.removeAll(keepingCapacity: true)
        }
        expected.append(bytes)
        guard output.started else { return }
        let count = expected.count / 4
        try expected.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            var offset = 0
            while offset < count {
                let n = min(count - offset, 512)
                let buffer = try output.renderOffline(frames: n)
                guard let channels = buffer.floatChannelData else { throw ARKStereoOutputError.render }
                for i in 0..<n {
                    for channel in 0..<2 {
                        let j = (offset + i) * 4 + channel * 2
                        let bits = UInt16(p[j]) | (UInt16(p[j + 1]) << 8)
                        if channels[channel][i] != Float(Int16(bitPattern: bits)) / 32768 {
                            error = "PCM mismatch at frame \(compared + offset + i), channel \(channel)"
                            throw ARKStereoOutputError.render
                        }
                    }
                }
                offset += n
            }
        }
        compared += count
        expected.removeAll(keepingCapacity: true)
    }
}

func liveStereoSelfTest() throws {
    let a = LiveStereo.Route(id: 1, rate: 48000)
    var route: LiveStereo.Route?
    let audit = StereoAudit()
    let audio = LiveStereo(readRoute: { route }, audit: audit.verify)
    var bytes = Data()
    for i in 0..<960 {
        let v = UInt16(truncatingIfNeeded: i * 8191)
        let l = UInt8(truncatingIfNeeded: v), h = UInt8(truncatingIfNeeded: v >> 8)
        bytes.append(contentsOf: [l, h, ~h, ~l])
    }
    audio.begin(generation: 1)
    audio.arm()
    precondition(!audio.armed && audio.retired && audio.problem != nil)
    route = a
    audio.arm()
    audio.begin(generation: 1)
    let old = audio.ticket!
    audio.receive(bytes, ticket: old)
    precondition(audio.pending == 960 && audit.compared == 0)
    precondition(audio.close() && audio.totals.discarded == 960)
    audio.begin(generation: 1)
    let fresh = audio.ticket!
    precondition(fresh != old)
    audio.receive(bytes, ticket: old)
    precondition(audio.pending == 0)
    for _ in 0..<16 { audio.receive(bytes, ticket: fresh) }
    precondition(audio.pending == 0 && audit.compared == 15360 && audit.error == nil)
    route = LiveStereo.Route(id: 1, rate: 44100)
    audio.checkRoute(now: 1)
    precondition(!audio.armed && audio.retired && audio.problem != nil)
    audio.arm()
    audio.begin(generation: 2)
    audio.receive(bytes, ticket: fresh)
    precondition(audio.pending == 0)
    audio.receive(bytes, ticket: audio.ticket)
    route = a
    audio.receive(bytes, ticket: audio.ticket)
    precondition(!audio.armed && audio.retired && audio.totals.discarded == 2880)
    precondition(audio.totals.accepted == audio.totals.pulled + audio.totals.discarded)
    audio.reset()
    precondition(audio.problem == nil && audio.totals.accepted == 0)
    let stalled = LiveStereo(readRoute: { a }, audit: { _, _ in })
    stalled.arm()
    stalled.begin(generation: 3)
    for _ in 0..<6 { stalled.receive(bytes, ticket: stalled.ticket) }
    precondition(stalled.pending == 5760)
    stalled.receive(bytes, ticket: stalled.ticket)
    precondition(stalled.retired && !stalled.armed && stalled.totals.discarded == 5760)
    stalled.arm()
    stalled.begin(generation: 4)
    stalled.receive(Data([1, 2, 3]), ticket: stalled.ticket)
    precondition(stalled.retired && !stalled.armed)
    let fault = LiveStereo(readRoute: { a }, audit: { _, _ in throw ARKStereoOutputError.render })
    fault.arm()
    fault.begin(generation: 5)
    fault.receive(bytes, ticket: fault.ticket)
    precondition(fault.retired && !fault.armed && fault.problem != nil)
    precondition(LiveStereo.trim(pending: 0, target: 2880) == -0.00025)
    precondition(LiveStereo.trim(pending: 2880, target: 2880) == 0)
    precondition(LiveStereo.trim(pending: 5760, target: 2880) == 0.00025)
    print("PASS offline stereo: \(audit.compared) exact frames, prefill, stale graph/worker, route, overflow, mute and recovery")
}
