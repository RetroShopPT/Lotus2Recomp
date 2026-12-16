import Foundation

// Opt-in macOS device test. Generates only muted, synthetic zero PCM; no
// emulated game, ROM, filesystem state or system-volume modifications.
@main struct AudioStartupTest {
    enum Failure: Error {
        case engineNotRunning
        case prefillMismatch
        case earlyPlayback
        case didNotStart
        case failedSuspend
        case failedResume
        case failedShutdown
    }

    static func main() throws {
        dispatchPrecondition(condition: .onQueue(.main))
        let input = [Int16](repeating: 0, count: 960 * 2)
        var measured = [Double]()
        for ntsc in [false, true] {
            let requiredPackets = ntsc ? 3 : 2
            let expectedPrefill = requiredPackets * 960
            for cycle in 0..<4 {
                let begin = ProcessInfo.processInfo.systemUptime
                // Do not change global device, volume, preferences or host app.
                let output = try HostPCMOutput(muted: true, ntsc: ntsc)
                let initialization = (ProcessInfo.processInfo.systemUptime - begin) * 1000
                measured.append(initialization)
                guard output.running else { throw Failure.engineNotRunning }
                guard output.prefillFrames == expectedPrefill,
                      output.budget.pending == 0 else { throw Failure.prefillMismatch }
                guard !output.started else { throw Failure.earlyPlayback }

                // Silence is intentionally scheduled, not rendered to a file.
                for packet in 0..<requiredPackets {
                    try output.enqueue(input)
                    guard output.started == (packet + 1 == requiredPackets) else {
                        throw Failure.earlyPlayback
                    }
                }
                guard output.budget.pending == expectedPrefill else { throw Failure.didNotStart }
                output.suspend()
                guard output.paused && !output.started && output.budget.pending == 0 else {
                    throw Failure.failedSuspend
                }
                output.resume()
                guard !output.paused && !output.started else { throw Failure.failedResume }
                for _ in 0..<requiredPackets { try output.enqueue(input) }
                guard output.started && output.budget.pending == expectedPrefill else {
                    throw Failure.didNotStart
                }
                output.shutdown()
                guard output.graphStopped && !output.running else { throw Failure.failedShutdown }
                print("PASS D29 realtime-start \(ntsc ? "NTSC" : "PAL") cycle=\(cycle + 1) prefill=\(expectedPrefill) init_ms=\(String(format: "%.3f", initialization))")
                fflush(stdout)
            }
        }
        let sorted = measured.sorted()
        let p50 = (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
        let p90 = sorted[Int(ceil(Double(sorted.count) * 0.9)) - 1]
        print("PASS D29 real-time muted AVAudioEngine lifecycle: \(measured.count) graph starts, pause/resume, prefill and shutdown; creation p50_ms=\(String(format: "%.3f", p50)), p90_ms=\(String(format: "%.3f", p90)) (diagnostic, not gameplay latency)")
    }
}
