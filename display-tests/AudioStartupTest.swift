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
        case failedPauseBoundary
        case failedRebuild
    }

    static func main() throws {
        dispatchPrecondition(condition: .onQueue(.main))
        let mode=Array(CommandLine.arguments.dropFirst())
        if mode == ["--boundaries"] {
            // Exercise the same pause/rebuild ordering as interactive audio
            // profile/output changes, without creating a game host or
            // requesting another output device. Everything stays muted.
            let silent = [Int16](repeating: 0, count: 960 * 2)
            for ntsc in [false, true] {
                let packets = ntsc ? 3 : 2
                for iteration in 0..<4 {
                    var active: HostPCMOutput? = try HostPCMOutput(muted: true, ntsc: ntsc)
                    guard active?.running == true else { throw Failure.engineNotRunning }
                    let initial = active!
                    // Pause ahead of the first packet, as in a paused game.
                    initial.suspend()
                    guard initial.paused, !initial.started, initial.budget.pending == 0,
                          initial.running else { throw Failure.failedPauseBoundary }
                    try initial.enqueue(silent) // ignored while paused
                    guard initial.budget.pending == 0 else { throw Failure.failedPauseBoundary }
                    initial.resume()
                    for _ in 0..<packets { try initial.enqueue(silent) }
                    guard initial.started, initial.budget.pending == packets * 960 else {
                        throw Failure.didNotStart
                    }
                    // Rebuild while packets are outstanding, as when applying
                    // a paused-session audio profile change.
                    initial.shutdown()
                    guard initial.graphStopped else { throw Failure.failedShutdown }
                    active = nil
                    active = try HostPCMOutput(muted: true, ntsc: ntsc)
                    guard let replacement = active, replacement.running,
                          replacement.budget.pending == 0, !replacement.started else {
                        throw Failure.failedRebuild
                    }
                    replacement.suspend()
                    guard replacement.paused, !replacement.started,
                          replacement.budget.pending == 0, replacement.running else {
                        throw Failure.failedPauseBoundary
                    }
                    replacement.resume()
                    for _ in 0..<packets { try replacement.enqueue(silent) }
                    guard replacement.started, replacement.budget.pending == packets * 960 else {
                        throw Failure.didNotStart
                    }
                    replacement.shutdown()
                    guard replacement.graphStopped else { throw Failure.failedShutdown }
                    active = nil
                    // Process all queued main-loop completion callbacks after
                    // both generations have retired; stale tickets must not
                    // corrupt the next graph's accounting.
                    RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                    print("PASS D31 audio boundary \(ntsc ? "NTSC" : "PAL") cycle=\(iteration + 1) paused/rebuilt/retired=1")
                }
            }
            print("PASS D31: 8 muted PAL/NTSC pause-before-prefill and live-queue shutdown/rebuild boundaries")
            return
        }
        if mode == ["--isolated"] {
            // Every AVAudioEngine graph is constructed in a new process.
            // A native Objective-C exception terminates only its child and
            // is never misreported as a successful test cycle.
            for ntsc in [false, true] {
                for cycle in 0..<4 {
                    let child=Process()
                    child.executableURL=Bundle.main.executableURL
                    child.arguments=[ntsc ? "--child-ntsc" : "--child-pal"]
                    try child.run()
                    child.waitUntilExit()
                    guard child.terminationReason == .exit && child.terminationStatus == 0 else {
                        fputs("FAIL D30 isolated realtime audio \(ntsc ? "NTSC" : "PAL") cycle=\(cycle+1) reason=\(child.terminationReason.rawValue) code=\(child.terminationStatus)\n",stderr)
                        exit(8)
                    }
                }
            }
            print("PASS D30: 8 isolated real-time AVAudioEngine process lifecycles (PAL/NTSC), silent PCM, no game data")
            return
        }
        guard mode.isEmpty || mode == ["--child-pal"] || mode == ["--child-ntsc"] else {
            fputs("D30 audio qualification: unsupported arguments\n",stderr)
            exit(2)
        }
        let childMode = !mode.isEmpty
        let input = [Int16](repeating: 0, count: 960 * 2)
        var measured = [Double]()
        for ntsc in [false, true] {
            if childMode && ((mode == ["--child-ntsc"]) != ntsc) { continue }
            let requiredPackets = ntsc ? 3 : 2
            let expectedPrefill = requiredPackets * 960
            for cycle in 0..<(childMode ? 1:4) {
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
        if childMode { return }
        let sorted = measured.sorted()
        let p50 = (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
        let p90 = sorted[Int(ceil(Double(sorted.count) * 0.9)) - 1]
        print("PASS D29 real-time muted AVAudioEngine lifecycle: \(measured.count) graph starts, pause/resume, prefill and shutdown; creation p50_ms=\(String(format: "%.3f", p50)), p90_ms=\(String(format: "%.3f", p90)) (diagnostic, not gameplay latency)")
    }
}
