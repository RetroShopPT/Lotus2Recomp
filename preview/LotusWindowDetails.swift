import AppKit

/// The older Diagnostics preference controls verbosity. Do not treat its
/// historical default of true as a request to show hardware information.
final class LotusWindowDetails: NSObject {
    private static let key = "lotus.window.showTechnicalDetails"
    private let defaults: UserDefaults
    private let rows: NSStackView
    private let button = NSButton()
    private let status: NSTextField
    private var lastReading: String?
    private let shortcutHint = "Setas / WASD   •   Espaço / Enter   •   Esc — Pausa   •   F1 — Quick Settings   •   ⌘, — Studio"

    let bar = NSStackView()
    let menuItem = NSMenuItem()
    let picture: NSTextField
    private(set) var expanded: Bool

    init(defaults: UserDefaults, controls: [NSButton], version: String, engine: String,
         filter: String, status: NSTextField, language: String) {
        self.defaults = defaults
        self.status = status
        expanded = defaults.bool(forKey: Self.key)
        picture = NSTextField(labelWithString: filter)
        let cpu = NSTextField(labelWithString: engine)
        let build = NSTextField(labelWithString: "\(version)    /    ARM64 • METAL")
        let detail = NSStackView(views: [cpu, picture])
        detail.orientation = .horizontal
        detail.spacing = 14
        picture.textColor = .secondaryLabelColor
        AmigaDemosceneTheme.eyebrow(build)
        rows = NSStackView(views: [build, detail])
        super.init()
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 3
        for label in [cpu, picture, build] {
            label.lineBreakMode = .byTruncatingTail
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        let strip = NSStackView(views: controls + [button])
        strip.orientation = .horizontal
        strip.alignment = .centerY
        strip.spacing = 8
        let rule = AmigaDemosceneTheme.rule()
        bar.orientation = .vertical
        bar.alignment = .leading
        bar.spacing = 7
        bar.detachesHiddenViews = true
        for item in [strip, rows, rule] { bar.addArrangedSubview(item) }
        rule.widthAnchor.constraint(equalTo: bar.widthAnchor).isActive = true

        let label = language.lowercased().hasPrefix("pt") ? "Detalhes técnicos" : "Technical Details"
        button.title = ""
        button.image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: label)
        button.bezelStyle = .rounded
        button.imagePosition = .imageOnly
        button.setButtonType(.toggle)
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.target = self
        button.action = #selector(toggle)
        menuItem.title = label
        menuItem.target = self
        menuItem.action = #selector(toggle)
        refresh()
    }

    private func refresh() {
        rows.isHidden = !expanded
        button.state = expanded ? .on : .off
        menuItem.state = button.state
        // Keep alerts, recovery progress and pause messages visible.
        if !expanded, let lastReading, status.stringValue == lastReading {
            status.stringValue = shortcutHint
        }
    }

    @objc func toggle() {
        expanded.toggle()
        defaults.set(expanded, forKey: Self.key)
        refresh()
    }

    func display(_ reading: @autoclosure () -> String, capture: String = "") {
        let next = (expanded ? reading() : shortcutHint) + capture
        if status.stringValue != next { status.stringValue = next }
        lastReading = next
    }
}
