import AppKit

@main
struct DetailsTest {
    static func main() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let suite = "window-details-test-\(UUID().uuidString)"
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        prefs.set(true, forKey: "showDiagnostics")
        let status = NSTextField(labelWithString: "A carregar…")
        func makeBar() -> LotusWindowDetails {
            let controls = ["Preferências…", "Full Screen", "Pause / Resume"].map {
                NSButton(title: $0, target: nil, action: nil)
            }
            return LotusWindowDetails(defaults: prefs, controls: controls,
                version: "0.40.1 Optimized DS01 — Monica HD Engine",
                engine: "NEO68K 68000 Timing T3 (Experimental)", filter: "NeoGeo CRT / Triad Cluster",
                status: status, language: "pt-PT")
        }
        let details = makeBar()
        let bar = details.bar
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 840, height: 440),
                              styleMask: [.titled], backing: .buffered, defer: false)
        AmigaDemosceneTheme.apply(window)
        let root = window.contentView!
        root.addSubview(bar)
        bar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            bar.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            bar.topAnchor.constraint(equalTo: root.topAnchor, constant: 8)
        ])
        func height() -> CGFloat {
            root.layoutSubtreeIfNeeded()
            precondition(!bar.hasAmbiguousLayout && !window.isVisible)
            return bar.frame.height
        }
        func snapshot(_ name: String) throws {
            guard let dir = ProcessInfo.processInfo.environment["LOTUS_BAR_TEST_OUTPUT"] else { return }
            let image = bar.bitmapImageRepForCachingDisplay(in: bar.bounds)!
            bar.cacheDisplay(in: bar.bounds, to: image)
            try image.representation(using: .png, properties: [:])!.write(to:
                URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
        precondition(!details.expanded && details.menuItem.state == .off)
        precondition(details.menuItem.title == "Detalhes técnicos")
        var formatted = 0
        func reading() -> String { formatted += 1; return "CPU stats" }
        details.display(reading())
        precondition(formatted == 0 && !status.stringValue.contains("CPU"))
        let small = height()
        precondition(small > 15 && small < 60)
        try snapshot("compact")
        precondition(NSApp.sendAction(details.menuItem.action!, to: details, from: details.menuItem))
        let large = height()
        precondition(large > small + 20 && details.menuItem.state == .on && makeBar().expanded)
        try snapshot("expanded")
        details.display(reading())
        precondition(formatted == 1 && status.stringValue == "CPU stats")
        let strip = bar.arrangedSubviews.first as! NSStackView
        let info = strip.arrangedSubviews.last as! NSButton
        precondition(info.state == .on)
        info.performClick(nil)
        precondition(height() == small && !makeBar().expanded && !status.stringValue.contains("CPU"))
        bar.isHidden = true
        details.toggle()
        precondition(bar.isHidden)
        bar.isHidden = false
        precondition(height() == large)
        status.stringValue = "Metal error"
        details.toggle()
        precondition(status.stringValue == "Metal error")
        details.display(reading(), capture: " • CAPTURE 1/100")
        precondition(formatted == 1 && status.stringValue.contains("CAPTURE"))
        print("PASS compact \(small) pt, expanded \(large) pt, menu, button, persistence, alerts, hidden parent and capture")
    }
}
