#if canImport(AppKit)
import AppKit

public extension InterfaceCPUOptions {
    /// Unavailable engines are visible but disabled. Read a stable identifier
    /// on selection, never an index or a translated label.
    @MainActor func picker(language: InterfaceLanguage, target: AnyObject?, action: Selector) -> NSPopUpButton {
        let picker = NSPopUpButton(frame: .zero, pullsDown: false)
        picker.autoenablesItems = false
        for cpu in InterfaceCPUChoice.allCases {
            let title = cpu.title
                .replacingOccurrences(of: "(Experimental)", with: "(" + InterfaceStudioText.experimental.text(language) + ")")
                .replacingOccurrences(of: "(Compatibility)", with: "(" + InterfaceStudioText.compatibility.text(language) + ")")
            picker.addItem(withTitle: title)
            guard let item = picker.lastItem else { continue }
            item.representedObject = cpu.rawValue
            item.isEnabled = supported.contains(cpu)
            if cpu == nextLaunch { picker.select(item) }
        }
        picker.setAccessibilityLabel(InterfaceStudioText.cpu.text(language))
        picker.target = target
        picker.action = action
        return picker
    }

    @MainActor func selection(from picker: NSPopUpButton) -> Self? {
        guard let item = picker.selectedItem, item.isEnabled,
              let id = item.representedObject as? String else { return nil }
        return selecting(id)
    }
}

public extension InterfaceSetupPreset {
    func title(_ language: InterfaceLanguage) -> String {
        let key: InterfaceStudioText
        switch self {
        case .performance: key = .performance
        case .balanced: key = .balanced
        case .authenticCRT: key = .classic
        case .enhancedCRT: key = .enhanced
        case .maxPerformance: key = .maximum
        }
        return key.text(language)
    }
}

/// A preview sheet. Only the host can commit the resulting plan, after
/// checking the source configuration, current display and live session.
@MainActor public final class InterfaceSetupWizardView: NSView {
    private let picker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let label = NSTextField(labelWithString: "")
    private let summary = NSTextField(wrappingLabelWithString: "")
    private let hardware = NSTextField(labelWithString: "")
    private let advice = NSTextField(wrappingLabelWithString: "")
    private let motion = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private var host = InterfaceSetupHost.fallback
    private var language = InterfaceLanguage.english
    public var selection: InterfaceSetupPreset {
        InterfaceSetupPreset(rawValue: picker.indexOfSelectedItem) ?? .balanced
    }

    public override init(frame: NSRect) {
        super.init(frame: frame)
        picker.target = self
        picker.action = #selector(refresh)
        label.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
        hardware.textColor = .systemTeal
        hardware.font = .monospacedSystemFont(ofSize: 12, weight: .semibold)
        hardware.lineBreakMode = .byTruncatingMiddle
        advice.textColor = .secondaryLabelColor
        advice.font = .systemFont(ofSize: 12)
        for text in [summary, advice] { text.maximumNumberOfLines = 0 }
        let stack = NSStackView(views: [label, picker, hardware, summary, motion, advice])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor)
        ])
        for view: NSView in [picker, hardware, summary, advice] {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        configure(.fallback, selected: .balanced)
    }

    required init?(coder: NSCoder) { return nil }

    public func configure(_ host: InterfaceSetupHost, selected: InterfaceSetupPreset, language: InterfaceLanguage = .english) {
        self.host = host
        self.language = language
        label.stringValue = InterfaceStudioText.preset.text(language).uppercased()
        picker.setAccessibilityLabel(label.stringValue)
        picker.removeAllItems()
        picker.addItems(withTitles: InterfaceSetupPreset.allCases.map { $0.title(language) })
        picker.selectItem(at: selected.rawValue)
        motion.title = InterfaceStudioText.motion.text(language)
        motion.toolTip = InterfaceStudioText.motionTip.text(language)
        motion.state = .off
        advice.stringValue = InterfaceStudioText.advice.text(language)
        hardware.stringValue = "\(host.metalDevice)  ·  \(host.cap) Hz  ·  " +
            (host.neon ? "ARM64 NEON" : InterfaceStudioText.standard.text(language))
        refresh()
    }

    public func alert() -> NSAlert {
        let dialog = NSAlert()
        dialog.messageText = InterfaceStudioText.setup.text(language)
        dialog.informativeText = InterfaceStudioText.review.text(language)
        dialog.accessoryView = self
        dialog.addButton(withTitle: InterfaceStudioText.apply.text(language))
        dialog.addButton(withTitle: InterfaceStudioText.cancel.text(language))
        return dialog
    }

    public func proposal(current: InterfaceSetupHost) -> InterfaceDisplayPlan? {
        guard current == host else { return nil }
        return selection.plan(host: host, interpolate: motion.state == .on)
    }

    @objc private func refresh() {
        let isMax = selection == .maxPerformance
        hardware.isHidden = !isMax
        motion.isHidden = !isMax || host.cap <= 60
        if motion.isHidden { motion.state = .off }
        let plan = selection.plan(host: host)
        let rate = plan.automaticRefresh ? InterfaceStudioText.automatic.text(language) : "\(plan.requestedFPS) Hz"
        switch selection {
        case .performance: summary.stringValue = rate + "  ·  Pixel Perfect  ·  Nearest"
        case .maxPerformance: summary.stringValue = rate + "  ·  Pixel Perfect  ·  Nearest\n" + InterfaceStudioText.metal.text(language)
        case .balanced: summary.stringValue = rate + "  ·  Classic Monitor  ·  Bilinear  ·  PVM"
        case .authenticCRT: summary.stringValue = rate + "  ·  4:3  ·  Integer Scaling  ·  Fine Slot"
        case .enhancedCRT: summary.stringValue = rate + "  ·  Bicubic  ·  Fine Slot  ·  Bloom  ·  Smooth Motion"
        }
    }
}
#endif
