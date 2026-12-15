import Foundation

// Separate opt-in check. This executable accepts no file and produces only
// zero-valued samples. It is never linked to the app or its self-test.
@main struct SilentOutputCheck {
    enum Failure: Error { case arguments, unavailable, stalled, changed, accounting }

    static func main() throws {
        guard Array(CommandLine.arguments.dropFirst()) == ["--silent-output"] else { throw Failure.arguments }
        guard let route = LiveStereo.Route.current() else { throw Failure.unavailable }
        let audio = LiveStereo()
        defer { audio.close(disarm: true) }
        audio.arm()
        let packets = [958, 959].map { Data(repeating: 0, count: 4 * $0) }
        var previous: LiveStereo.Ticket?
        var sent: UInt64 = 0
        for fields in [300, 100] {
            var gate = LivePreviewGate()
            audio.begin(generation: 1)
            guard let token = audio.ticket, token != previous else { throw Failure.unavailable }
            if let previous = previous {
                audio.receive(packets[0], ticket: previous)
                guard audio.pending == 0 else { throw Failure.accounting }
            }
            previous = token
            let start = ProcessInfo.processInfo.systemUptime
            guard gate.start(now: start) else { throw Failure.stalled }
            let before = audio.totals
            final class Meter {
                var count = 0, late = 0, starved = 0
                var maxGap = 0.0, maxRoute = 0.0, maxSubmit = 0.0, last = 0.0
                var missing: UInt64 = 0
                var sent: UInt64 = 0
                var gate = LivePreviewGate()
            }
            let m = Meter()
            m.gate = gate
            #if TRILOGY_QUALIFICATION
            let compare = ProcessInfo.processInfo.environment["TRILOGY_POLLING"] == "1"
            #else
            let compare = false
            #endif
            let timer = LivePreviewTimer(usePolling: compare) { owner in
                defer {
                    if m.count < fields && audio.ticket == token {
                        owner.arm(after: m.gate.wakeDelay(now: ProcessInfo.processInfo.systemUptime, watchAudio: true))
                    }
                }
                guard m.count < fields, audio.ticket == token else { return }
                let now = ProcessInfo.processInfo.systemUptime
                audio.checkRoute(now: now)
                m.maxRoute = max(m.maxRoute, ProcessInfo.processInfo.systemUptime - now)
                guard m.gate.take(now: now) else { return }
                let gap = m.last == 0 ? 0 : now - m.last
                m.last = now
                m.maxGap = max(gap, m.maxGap)
                if gap > 0.032 { m.late += 1 }
                let n = (m.count + 1) * 115015 / 120 - m.count * 115015 / 120
                let t = ProcessInfo.processInfo.systemUptime
                let trim = audio.receive(packets[n - 958], ticket: token)
                m.maxSubmit = max(m.maxSubmit, ProcessInfo.processInfo.systemUptime - t)
                if audio.livePadding > m.missing { m.starved += 1 }
                m.missing = audio.livePadding
                m.sent += UInt64(n)
                m.count += 1
                m.gate.complete()
                m.gate.adjustNext(by: trim)
            }
            timer.arm(after: m.gate.wakeDelay(now: start, watchAudio: true))
            defer { timer.invalidate() }
            while m.count < fields {
                guard ProcessInfo.processInfo.systemUptime - start < 3 + Double(fields) * 0.04 else {
                    throw Failure.stalled
                }
                guard audio.ticket == token else { throw Failure.unavailable }
                _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
            }
            timer.invalidate()
            gate = m.gate
            sent += m.sent
            print("Timer fields \(m.count) elapsed \(ProcessInfo.processInfo.systemUptime-start) maxGapMS \(m.maxGap*1000) gapsOver32 \(m.late) routeMS \(m.maxRoute*1000) submitMS \(m.maxSubmit*1000) paddingEvents \(m.starved)")
            gate.pause()
            guard audio.close(), audio.retired, audio.armed, route == LiveStereo.Route.current()
            else { throw Failure.changed }
            let t = audio.totals
            print("Device graph \(t.retired) rate \(route.rate) sent \(t.accepted - before.accepted) pulled \(t.pulled - before.pulled) discarded \(t.discarded - before.discarded) padding \(t.padding - before.padding)")
            guard t.accepted == sent, t.pulled > before.pulled, t.pulled + t.discarded == sent else {
                throw Failure.accounting
            }
            Thread.sleep(forTimeInterval: 0.10)
        }
        guard audio.totals.retired == 2, audio.close(disarm: true), !audio.armed else { throw Failure.accounting }
        print("PASS silent output accounting, two graph lifetimes and stale ticket rejection")
        if audio.totals.padding > 0 {
            print("FAIL continuous silent output, \(audio.totals.padding) frames filled with silence")
            exit(3)
        }
        print("PASS continuous silent output, no missing frames during this run")
    }
}
