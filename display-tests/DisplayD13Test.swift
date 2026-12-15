import CoreGraphics
import Foundation

@main struct DisplayD13Test {
    static func main() {
        let args = ["--display-evidence", "--realtime-display-test", "--ntsc-enhanced",
                    "--no-smooth-motion", "--display-reuse", "--display-telemetry",
                    "--display-filter=nearest", "--cpu-rc1", "--fps=120", "local-input"]
        precondition(DisplayQualification.accepts(args))
        precondition(DisplayQualification.accepts(Array(args.prefix(7)) + ["--cpu-musashi", "--fps=60", "local-input"]))
        for index in args.indices {
            var partial = args
            partial.remove(at:index)
            precondition(!DisplayQualification.accepts(partial))
        }
        for extra in ["--cpu-hybrid", "--fps=120", "--fullscreen", "--sparkle-install-test",
                      "--race-smoke-test", "--studio-audio-smoke-test", "second-input"] {
            precondition(!DisplayQualification.accepts(args + [extra]))
        }
        let base = ["--paula-race-evidence", "--cpu-rc1", "--windowed", "--buffer=lowLatency",
                    "--realtime-race-test", "local-input"]
        for mode in ["--studio-audio-smoke-test", "--spatial-audio-smoke-test"] {
            for timing in ["--ntsc-force", "--pal"] {
                let race = base + [mode, timing]
                precondition(DisplayQualification.acceptsPaula(race) ==
                             (timing == "--ntsc-force" || mode == "--spatial-audio-smoke-test"))
                precondition(!DisplayQualification.accepts(race))
                for i in race.indices {
                    var partial = race
                    partial.remove(at: i)
                    precondition(!DisplayQualification.acceptsPaula(partial))
                }
                for extra in ["--display-evidence", "--paula-studio-private", "--pal", "extra"] {
                    precondition(!DisplayQualification.acceptsPaula(race + [extra]))
                }
            }
        }
        precondition(!DisplayQualification.acceptsPaula(args))
        var probe = RaceProbe()
        probe.reset(field: 1400, stale: false)
        probe.reset(field: 1500, stale: true)
        probe.begin(field: 3000, now: 10, generation: 4)
        let size = CGSize(width: 1920, height: 990)
        for _ in 0..<600 { probe.observe(visible: true, size: size, generation: 4) }
        let segmentReport = probe.report(field: 3600, now: 20)
        precondition(segmentReport.contains("invalid=1 stale=1 lastReset=1500"))
        precondition(segmentReport.contains("hz=60.0") && segmentReport.contains("stable=true"))
        precondition(probe.report(field: 3599, now: 20).contains("stable=false"))
        precondition(probe.report(field: 3600, now: 10).contains("stable=false"))
        for issue in 0..<5 {
            var bad = probe
            if issue == 0 { bad.screenChanged = true }
            if issue == 1 { bad.reset(field: 3001, stale: false) }
            bad.observe(visible: issue != 2, size: issue == 3 ? .zero : size,
                        generation: issue == 4 ? 5 : 4)
            precondition(bad.report(field: 3600, now: 20).contains("stable=false"))
        }
        var q = DisplayQualification()
        var p = DisplayD7Pacing()
        var width = 1920
        func sample(_ visible: Bool = true, focused: Bool = false) {
            q.observe(visible: visible, focused: focused, width: width, height: 990, pacing: p)
        }
        func submit(_ visible: Bool = true, focused: Bool = false) {
            let token = p.generation
            p.noteSubmission(token: token)
            sample(visible, focused: focused)
            p.record(time: 1 + Double(p.submissions) / 120, token: token)
        }
        func report() -> String { q.report(pacing: p, field: 1120) }
        func start() {
            p.reset(fps: 120)
            q.begin(field: 800, pacing: p)
            sample()
        }
        sample(false)
        precondition(!q.started && q.hiddenSamples == 0)
        start()
        precondition(report().contains("stable=false"))
        for _ in 0..<149 { submit() }
        precondition(report().contains("stable=true") && !p.sufficientCoverage)
        submit(true, focused: true)
        precondition(p.sufficientCoverage && q.visibleDraws == 150 && q.focusedDraws == 1)
        precondition(report().contains("p95ms=8.333"))
        // An occluded interval with no draw must still invalidate the window.
        sample(false)
        sample()
        precondition(q.changes == 2 && q.hiddenDraws == 0 && report().contains("stable=false"))
        submit(false)
        sample()
        precondition(q.hiddenDraws == 1 && q.changes == 4 && q.visibleDraws == 150)
        start()
        submit()
        sample()
        precondition(q.visibleDraws == 1 && q.changes == 0)
        q.screenChanged()
        precondition(q.screenChanges == 1 && report().contains("stable=false"))
        start()
        submit()
        width = 960
        sample()
        precondition(q.sizeChanged && report().contains("stable=false"))
        start()
        submit()
        let old = p.generation
        p.reset(fps: 60)
        p.record(time: 1, token: old)
        submit()
        precondition(p.callbacks == 1 && q.resets == 1 && report().contains("stable=false"))
        q.begin(field: 800, pacing: p)
        submit()
        precondition(q.resets == 1 && report().contains("stable=false"))
        start()
        for _ in 0..<200 {
            p.noteSubmission(token: p.generation)
            sample()
            p.record(time: 0, token: p.generation)
        }
        precondition(report().contains("stable=true") && report().contains("coverageOK=false"))
        precondition(report().contains("zero=200") && report().contains("p95ms=na"))
        print("PASS D13 visibility, occlusion between draws, focus, resize, screen, generations and timestamp coverage")
    }
}
