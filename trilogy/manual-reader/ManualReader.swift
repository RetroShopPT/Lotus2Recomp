import AppKit

// Reusable offline help component. Localized content is supplied by the bundle,
// not committed to the English-only source repository.
struct ManualEdition {
    static let version = "0.1.10"
    static let locales = ["en", "pt-PT", "es", "fr", "de", "it", "ja"]
    let locale: String
    let body: String
}

struct ManualLibrary {
    let root: URL
    func exact(_ locale: String) -> ManualEdition? {
        guard ManualEdition.locales.contains(locale) else { return nil }
        let url = root.appendingPathComponent(locale + ".md")
        guard let data = try? Data(contentsOf: url), data.count <= 131072,
              let text = String(data: data, encoding: .utf8) else { return nil }
        let lines = text.components(separatedBy: .newlines)
        guard lines.count >= 40, lines[0] == "<!-- manual-version: \(ManualEdition.version) -->",
              lines[1] == "<!-- locale: \(locale) -->",
              lines[2] == "# Ultimate Lotus Trilogy",
              (1...8).allSatisfy({ n in lines.filter { $0.hasPrefix("## \(n). ") }.count == 1 })
        else { return nil }
        return ManualEdition(locale: locale, body: lines.dropFirst(2).joined(separator: "\n"))
    }

    func resolve(_ requested: String) -> ManualEdition? {
        exact(requested) ?? exact("en")
    }

    static func preferredLocale(_ preferred: [String] = Locale.preferredLanguages) -> String {
        for language in preferred {
            let code = language.replacingOccurrences(of: "_", with: "-")
                .split(separator: "-").first.map(String.init) ?? ""
            let candidate = code == "pt" ? "pt-PT" : code
            if ManualEdition.locales.contains(candidate) { return candidate }
        }
        return "en"
    }
}

struct ManualDocument {
    let content: NSAttributedString
    let chapters: [(title: String, range: NSRange)]

    init(_ edition: ManualEdition) {
        let result = NSMutableAttributedString()
        var chapterList: [(String, NSRange)] = []
        var inCode = false
        for line in edition.body.components(separatedBy: .newlines) {
            if line.hasPrefix("```") { inCode.toggle(); continue }
            let title = !inCode && line.hasPrefix("# ")
            let heading = !inCode && line.hasPrefix("## ")
            let text = title ? String(line.dropFirst(2)) : heading ? String(line.dropFirst(3)) : line
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 3
            paragraph.paragraphSpacing = heading ? 10 : 4
            paragraph.paragraphSpacingBefore = heading ? 18 : 0
            let font: NSFont = inCode ? .monospacedSystemFont(ofSize: 12, weight: .regular)
                : .systemFont(ofSize: title ? 30 : heading ? 19 : 14,
                              weight: title || heading ? .semibold : .regular)
            let color: NSColor = heading ? .systemTeal : .labelColor
            let start = result.length
            result.append(NSAttributedString(string: text + "\n", attributes: [
                .font: font, .foregroundColor: color, .paragraphStyle: paragraph
            ]))
            if heading { chapterList.append((text, NSRange(location: start, length: (text as NSString).length))) }
        }
        content = result
        chapters = chapterList
    }
}

final class ManualWindowController: NSWindowController {
    private let library: ManualLibrary
    private let defaults: UserDefaults
    private let language = NSPopUpButton()
    private let chapters = NSPopUpButton()
    private let search = NSSearchField()
    private let status = NSTextField(labelWithString: "")
    private let scroll = NSTextView.scrollableTextView()
    private var manualDocument: ManualDocument?
    private(set) var currentLocale = ""
    var textView: NSTextView { scroll.documentView as! NSTextView }

    init(library: ManualLibrary, defaults: UserDefaults = .standard) {
        self.library = library
        self.defaults = defaults
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 760),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "Ultimate Lotus Trilogy — User Manual"
        window.minSize = NSSize(width: 720, height: 450)
        window.center()
        let root = NSView()
        window.contentView = root
        let title = NSTextField(labelWithString: "ULTIMATE LOTUS TRILOGY")
        title.font = .systemFont(ofSize: 21, weight: .heavy)
        title.textColor = .systemTeal
        let subtitle = NSTextField(labelWithString: "DEVELOPMENT  /  OFFLINE HELP  /  MG-03D  /  IE16")
        subtitle.font = .monospacedSystemFont(ofSize: 11, weight: .medium)
        subtitle.textColor = .secondaryLabelColor

        for locale in ManualEdition.locales {
            let label = Locale(identifier: locale).localizedString(forIdentifier: locale) ?? locale
            language.addItem(withTitle: label + " (" + locale + ")")
        }
        language.setAccessibilityLabel("Manual language")
        language.target = self
        language.action = #selector(languageChanged)
        chapters.setAccessibilityLabel("Manual chapter")
        chapters.target = self
        chapters.action = #selector(chapterChanged)
        chapters.setContentHuggingPriority(.defaultLow, for: .horizontal)
        search.placeholderString = "Search manual"
        search.target = self
        search.action = #selector(findNext)
        search.setAccessibilityLabel("Search manual")
        search.widthAnchor.constraint(equalToConstant: 170).isActive = true
        let findButton = NSButton(title: "Find Next", target: self, action: #selector(findNext))
        let controls = NSStackView(views: [language, chapters, search, findButton])
        controls.orientation = .horizontal
        controls.alignment = .centerY
        controls.spacing = 10

        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.usesFindBar = true
        textView.textContainerInset = NSSize(width: 30, height: 22)
        textView.drawsBackground = true
        textView.backgroundColor = .textBackgroundColor
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        status.font = .systemFont(ofSize: 11, weight: .medium)
        status.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [title, subtitle, controls, scroll, status])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),
            controls.widthAnchor.constraint(equalTo: stack.widthAnchor),
            scroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
            scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 250),
        ])
        select(defaults.string(forKey: "ManualLanguage") ?? ManualLibrary.preferredLocale())
    }

    required init?(coder: NSCoder) { fatalError("Use init(library:)") }

    @discardableResult
    func select(_ locale: String) -> Bool {
        guard let edition = library.resolve(locale) else {
            textView.string = "The English manual is missing or invalid. Reinstall this build."
            chapters.removeAllItems()
            manualDocument = nil
            currentLocale = ""
            status.stringValue = "Manual unavailable"
            return false
        }
        let doc = ManualDocument(edition)
        manualDocument = doc
        currentLocale = edition.locale
        defaults.set(edition.locale, forKey: "ManualLanguage")
        language.selectItem(at: ManualEdition.locales.firstIndex(of: edition.locale) ?? 0)
        chapters.removeAllItems()
        chapters.addItems(withTitles: doc.chapters.map { $0.title })
        chapters.selectItem(at: 0)
        textView.textStorage?.setAttributedString(doc.content)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.scrollRangeToVisible(NSRange(location: 0, length: 0))
        status.stringValue = edition.locale == locale
            ? "Edition \(ManualEdition.version)  |  \(edition.locale)  |  Offline  |  \(doc.chapters.count) chapters"
            : "Requested manual unavailable — English fallback"
        return true
    }

    @objc private func languageChanged() {
        let index = language.indexOfSelectedItem
        guard ManualEdition.locales.indices.contains(index) else { return }
        let previous = selectedControl
        if select(ManualEdition.locales[index]), let previous = previous { locateControl(previous) }
    }

    private var selectedControl: String? {
        let selection = textView.selectedRange()
        let body = textView.string as NSString
        guard chapters.indexOfSelectedItem == 2, selection.location != NSNotFound,
              NSMaxRange(selection) <= body.length else { return nil }
        let word = body.substring(with: selection)
        return ["Live Stereo", "Gamepads + Keys"].contains(word) ? word : nil
    }

    @discardableResult func locateStereo() -> Bool { locateControl("Live Stereo") }

    @discardableResult func locateControl(_ name: String) -> Bool {
        guard let doc = manualDocument, doc.chapters.count == 8 else { return false }
        let start = NSMaxRange(doc.chapters[2].range)
        let end = doc.chapters[3].range.location
        guard start < end else { return false }
        let range = (textView.string as NSString).range(of: name, options: [],
            range: NSRange(location: start, length: end - start))
        guard range.location != NSNotFound else { return false }
        chapters.selectItem(at: 2)
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
        return selectedControl == name
    }

    @objc private func chapterChanged() {
        guard let doc = manualDocument, doc.chapters.indices.contains(chapters.indexOfSelectedItem) else { return }
        let range = doc.chapters[chapters.indexOfSelectedItem].range
        textView.setSelectedRange(NSRange(location: range.location, length: 0))
        textView.scrollRangeToVisible(range)
    }

    @discardableResult
    func find(_ query: String) -> Bool {
        guard !query.isEmpty else { return false }
        let body = textView.string as NSString
        let start = min(NSMaxRange(textView.selectedRange()), body.length)
        let options: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        var range = body.range(of: query, options: options, range: NSRange(location: start, length: body.length - start))
        if range.location == NSNotFound { range = body.range(of: query, options: options) }
        guard range.location != NSNotFound else { return false }
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
        window?.makeFirstResponder(textView)
        return true
    }

    @objc private func findNext() {
        if !find(search.stringValue) { NSSound.beep() }
    }

    func showManual() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}

final class ManualApp: NSObject, NSApplicationDelegate {
    private let controller: ManualWindowController
    init(library: ManualLibrary) {
        controller = ManualWindowController(library: library)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Ultimate Lotus Trilogy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        let help = NSMenu(title: "Help")
        let manual = NSMenuItem(title: "User Manual", action: #selector(openManual), keyEquivalent: "?")
        manual.target = self
        help.addItem(manual)
        let helpItem = NSMenuItem(title: "Help", action: nil, keyEquivalent: "")
        helpItem.submenu = help
        main.addItem(helpItem)
        NSApp.mainMenu = main
        NSApp.helpMenu = help
        controller.showManual()
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func openManual() { controller.showManual() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

func selfTest(_ library: ManualLibrary) throws {
    func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw NSError(domain: "ManualTest", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
    }
    try require(ManualLibrary.preferredLocale(["pt-BR"]) == "pt-PT", "Portuguese selection")
    try require(ManualLibrary.preferredLocale(["xx", "ja-JP"]) == "ja", "Preferred locale")
    try require(ManualLibrary.preferredLocale(["xx"]) == "en", "English default")
    let suite = "TrilogyManualTest-" + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let controller = ManualWindowController(library: library, defaults: defaults)
    for locale in ManualEdition.locales {
        guard let edition = library.exact(locale) else { throw NSError(domain: "Missing manual", code: 2, userInfo: [NSLocalizedDescriptionKey: locale]) }
        try require(ManualDocument(edition).chapters.count == 8, "Chapter count: " + locale)
        try require(controller.select(locale), "Select: " + locale)
        try require(controller.currentLocale == locale, "Selected language: " + locale)
        try require(defaults.string(forKey: "ManualLanguage") == locale, "Stored language: " + locale)
        try require(controller.locateControl("Gamepads + Keys"), "Gamepads help in chapter 3 for " + locale)
        try require(controller.locateStereo(), "Live Stereo help in chapter 3 for " + locale)
        try require(controller.find("Musashi"), "Search: " + locale)
        try require(!controller.find("NOT_A_MANUAL_MATCH_23987"), "No-match search")
        print("PASS \(locale): 8 chapters, gamepad and Live Stereo help, render, search, preference")
    }
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: temp) }
    let partial = ManualLibrary(root: temp)
    try FileManager.default.copyItem(at: library.root.appendingPathComponent("en.md"), to: temp.appendingPathComponent("en.md"))
    try require(partial.resolve("fr")?.locale == "en", "Missing translation fallback")
    try "<!-- manual-version: 0.0 -->\n<!-- locale: fr -->\n".write(to: temp.appendingPathComponent("fr.md"), atomically: true, encoding: .utf8)
    try require(partial.resolve("fr")?.locale == "en", "Invalid translation fallback")
    try require(partial.resolve("../escape")?.locale == "en", "Unknown locale fallback")
    print("PASS fallback and locale guards")
}
