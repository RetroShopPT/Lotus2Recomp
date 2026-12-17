import Foundation

@main struct AudioRouteDiagnosticsTest {
    static func main() {
        var diag = AudioRouteDiagnostics(capacity: 3)
        assert(diag.compactReport().isEmpty)
        diag.record(.graphStarted, pending: 0, running: true, paused: false)
        diag.record(.configurationChanged, pending: 1920, running: false, paused: false)
        diag.record(.graphShutdown, pending: 0, running: true, paused: true)
        assert(diag.generation == 1 && diag.sequence == 3 && diag.events.count == 3)
        diag.record(.graphStarted, pending: 0, running: true, paused: false)
        assert(diag.generation == 2 && diag.sequence == 4 && diag.events.count == 3)
        assert(diag.events.first?.event == .configurationChanged)
        assert(diag.events.last?.generation == 2)
        let text = diag.compactReport()
        assert(text.contains("event=configurationChanged"))
        assert(text.contains("sequence=4"))
        assert(!text.contains("device") && !text.contains("name") && !text.contains("time"))
        print("PASS D32: bounded anonymised route event sequence and graph generation")
    }
}
