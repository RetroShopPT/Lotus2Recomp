import Foundation

@main enum StrictTicks {
    static func main() {
        for enabled in [false, true] {
            var foreground = false, calls = 0
            let timer = LotusTickSource(enabled: enabled, foreground: { foreground }) {
                precondition(Thread.isMainThread)
                calls += 1
            }
            for active in [false, true, false, true] {
                foreground = active
                let target = calls + 6
                let end = Date().addingTimeInterval(3)
                while calls < target && Date() < end {
                    RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                }
                precondition(calls >= target && timer.usingStrict == (active && enabled))
            }
            timer.invalidate()
            let final = calls
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            precondition(calls == final && !timer.usingStrict)
        }
        print("PASS main queue, opt-in, focus changes, cancellation")
    }
}
