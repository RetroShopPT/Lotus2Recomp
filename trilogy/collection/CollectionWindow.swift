import AppKit
import SwiftUI

final class CollectionWindow: NSWindowController {
    private let workerQueue = DispatchQueue(label: "com.retroshoppt.trilogy.reference-worker")
    private let runtime: CollectionSupervisor
    private let manual: ManualWindowController
    private let selection = NSPopUpButton()
    private let visualDefaults:UserDefaults
    private let visualStore:InterfaceGameVisualStore
    private let languageSelector=NSPopUpButton()
    private let browse=NSButton(title:"Browse Games",target:nil,action:nil)
    private let visualLibrary=NSButton(title:"Visual Library…",target:nil,action:nil)
    private var catalogSheet:NSWindow?
    private var collectionLanguage:InterfaceLanguage {
        InterfaceLanguage.resolve([visualDefaults.string(forKey:"InterfaceEngine.Language.v1") ?? "en"])
    }
    private let information = NSTextField(wrappingLabelWithString: "")
    private let status = NSTextField(wrappingLabelWithString: "")
    private let sourceLabel = NSTextField(labelWithString: "No local reference selected")
    private let screen = NSImageView()
    private let choose = NSButton(title: "Select Reference ADF…", target: nil, action: nil)
    private let start = NSButton(title: "Start Reference Session", target: nil, action: nil)
    private let advance = NSButton(title: "Advance 8 Fields", target: nil, action: nil)
    private let probe = NSButton(title: "Run Boot Probe", target: nil, action: nil)
    private let stopButton = NSButton(title: "Stop Session", target: nil, action: nil)
    private let help = NSButton(title: "User Manual", target: nil, action: nil)
    private var reference: URL?
    private var busy = false
    private var active = false
    private var blocked = false
    private var activeGeneration: UInt64?
    private var currentField: UInt64 = 0
    private let cancellation = NSLock()
    private var quitting = false

    private func isQuitting() -> Bool {
        cancellation.lock(); defer { cancellation.unlock() }; return quitting
    }

    init(library: ManualLibrary, worker: URL, defaults:UserDefaults = .standard) {
        self.visualDefaults=defaults;self.visualStore=InterfaceGameVisualStore(defaults:defaults)
        runtime = CollectionSupervisor { try PipeGuestWorker(executable: worker, resource: $0) }
        manual = ManualWindowController(library: library,defaults:defaults)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 760),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "Ultimate Lotus Trilogy — Development"
        window.minSize = NSSize(width: 720, height: 600)
        window.center()
        let root = NSView()
        window.contentView = root
        let headline = NSTextField(labelWithString: "ULTIMATE LOTUS TRILOGY")
        headline.font = .systemFont(ofSize: 29, weight: .heavy)
        headline.textColor = .systemTeal
        let tagline = NSTextField(labelWithString: "AMIGA RECOMP KIT   /   COLLECTION LAB   /   IE13")
        tagline.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        tagline.textColor = .secondaryLabelColor
        for g in CatalogGame.entries { selection.addItem(withTitle: "\(g.year) — \(g.title)") }
        selection.target = self
        selection.action = #selector(selectTitle)
        selection.selectItem(at: 1)
        selection.setAccessibilityLabel("Select game")
        languageSelector.addItems(withTitles:InterfaceLanguage.allCases.map(\.nativeName))
        languageSelector.selectItem(at:InterfaceLanguage.allCases.firstIndex(of:collectionLanguage) ?? 0)
        languageSelector.target=self;languageSelector.action=#selector(changeLanguage)
        languageSelector.setAccessibilityLabel("Shared interface language")
        browse.target=self;browse.action=#selector(openCatalog)
        visualLibrary.target=self;visualLibrary.action=#selector(openVisualLibrary)
        let tools=NSStackView(views:[languageSelector,browse,visualLibrary])
        tools.orientation = .horizontal;tools.spacing=8

        information.font = .systemFont(ofSize: 14, weight: .medium)
        sourceLabel.lineBreakMode = .byTruncatingMiddle
        sourceLabel.textColor = .secondaryLabelColor
        status.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        status.textColor = .secondaryLabelColor
        for (button, action) in [(choose, #selector(chooseReference)), (start, #selector(startReference)),
                                 (advance, #selector(advanceFields)), (probe, #selector(runProbe)),
                                 (stopButton, #selector(stopSession)), (help, #selector(openManual))] {
            button.target = self
            button.action = action
            button.bezelStyle = .rounded
        }
        let first = NSStackView(views: [choose, start, stopButton])
        first.orientation = .horizontal
        first.spacing = 8
        let second = NSStackView(views: [advance, probe, help])
        second.orientation = .horizontal
        second.spacing = 8
        screen.imageScaling = .scaleProportionallyUpOrDown
        screen.wantsLayer = true
        screen.layer?.backgroundColor = NSColor.black.cgColor
        screen.layer?.cornerRadius = 9
        screen.setAccessibilityLabel("Last valid diagnostic raster")
        let warning = NSTextField(wrappingLabelWithString: "REFERENCE DIAGNOSTIC ONLY — No playable collection, live audio or physical controllers yet.")
        warning.font = .systemFont(ofSize: 12, weight: .medium)
        warning.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [headline, tagline, selection, tools, information, sourceLabel,
                                        first, screen, second, status, warning])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 26),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -26),
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -20),
            selection.widthAnchor.constraint(equalTo: stack.widthAnchor),
            information.widthAnchor.constraint(equalTo: stack.widthAnchor),
            sourceLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            screen.widthAnchor.constraint(equalTo: stack.widthAnchor),
            screen.heightAnchor.constraint(greaterThanOrEqualToConstant: 200),
            status.widthAnchor.constraint(equalTo: stack.widthAnchor),
            warning.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        status.stringValue = "Ready. Choose a lawful Lotus II reference ADF."
        selectTitle()
    }

    required init?(coder: NSCoder) { fatalError("Use init(library:worker:)") }

    private var selectedGame: CatalogGame {
        CatalogGame.entries[max(0, selection.indexOfSelectedItem)]
    }

    private func refresh() {
        if isQuitting() {
            [choose, start, advance, probe, stopButton,browse,visualLibrary].forEach { $0.isEnabled = false }
            selection.isEnabled = false;languageSelector.isEnabled=false
            return
        }
        let eligible = selectedGame.spec != nil
        let toolsAllowed = !busy && !active && !blocked && catalogSheet==nil
        browse.isEnabled=toolsAllowed;visualLibrary.isEnabled=toolsAllowed
        languageSelector.isEnabled=toolsAllowed
        browse.title=InterfaceText.gameLibrary.text(collectionLanguage)
        visualLibrary.title=InterfaceText.profiles.text(collectionLanguage)+"…"

        selection.isEnabled = !busy
        choose.isEnabled = eligible && !busy
        start.isEnabled = eligible && reference != nil && !busy && !blocked
        stopButton.isEnabled = !busy && (active || blocked)
        advance.isEnabled = active && !busy && !blocked
        probe.isEnabled = active && !busy && !blocked && currentField == 0
    }

    @objc private func selectTitle() {
        information.stringValue = selectedGame.note
        sourceLabel.stringValue = reference.map { "Selected Lotus II resource: " + $0.lastPathComponent }
            ?? "No local reference selected"
        refresh()
    }

    @objc private func changeLanguage(){
        guard !busy,!active,!blocked,catalogSheet==nil,
              InterfaceLanguage.allCases.indices.contains(languageSelector.indexOfSelectedItem) else{return}
        visualDefaults.set(InterfaceLanguage.allCases[languageSelector.indexOfSelectedItem].rawValue,forKey:"InterfaceEngine.Language.v1")
        refresh()
    }

    @MainActor @objc private func openCatalog(){
        guard #available(macOS 12.0,*),!busy,!active,!blocked,!isQuitting(),let parent=window,parent.attachedSheet==nil,
              catalogSheet==nil,let model=CollectionMenuModel(selected:selectedGame.id,language:collectionLanguage,read:{[weak self] in
                guard let self=self,!self.busy,!self.active,!self.blocked,!self.isQuitting() else{return nil}
                return self.selectedGame.id
              }) else{return}
        let sheet=CollectionMenuWindow(contentRect:NSRect(x:0,y:0,width:780,height:500),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
        sheet.title=InterfaceText.gameLibrary.text(collectionLanguage)
        sheet.isReleasedWhenClosed=false;sheet.contentMinSize=NSSize(width:600,height:400)
        let complete:()->Void={[weak parent,weak sheet] in
            guard let parent=parent,let sheet=sheet,parent.attachedSheet===sheet else{return}
            parent.endSheet(sheet,returnCode:.OK)
        }
        sheet.route={model.command($0,complete:complete)}
        sheet.contentViewController=NSHostingController(rootView:CollectionMenuSheet(model:model,complete:complete))
        catalogSheet=sheet;refresh()
        parent.beginSheet(sheet){[weak self,weak sheet] _ in
            let id=model.finish()
            sheet?.route=nil;sheet?.orderOut(nil)
            guard let self=self else{return}
            self.catalogSheet=nil
            if !self.busy,!self.active,!self.blocked,!self.isQuitting(),let id=id,
               let index=CatalogGame.entries.firstIndex(where:{$0.id==id}) {
                self.selection.selectItem(at:index);self.selectTitle()
            }else{self.refresh()}
        }
    }

    @objc private func openVisualLibrary(){
        guard !busy,!active,!blocked,!isQuitting(),window?.attachedSheet==nil,
              let id=CollectionVisualTools.gameID(selectedGame) else{return}
        do {
            let snapshot=try visualStore.load(gameID:id)
            let dialog=NSAlert();dialog.messageText=selectedGame.title+" — "+InterfaceText.profiles.text(collectionLanguage)
            dialog.informativeText=CollectionVisualTools.describe(snapshot.archive)
            dialog.addButton(withTitle:"Close")
            dialog.addButton(withTitle:"Export…")
            dialog.addButton(withTitle:"Import…")
            let choice=dialog.runModal()
            guard !busy,!active,!blocked,!isQuitting(),CollectionVisualTools.gameID(selectedGame)==id else{return}
            if choice == .alertSecondButtonReturn {
                let panel=NSSavePanel();panel.title="Export visual library";panel.nameFieldStringValue=id+".arkvisual"
                guard panel.runModal() == .OK,let url=panel.url else{return}
                try CollectionVisualTools.export(snapshot.archive,to:url)
                status.stringValue="Visual library exported for "+selectedGame.title+"."
            }else if choice == .alertThirdButtonReturn {
                let panel=NSOpenPanel();panel.title="Import .arkvisual or Lotus II v2 .lotusbackup";panel.canChooseDirectories=false;panel.allowsMultipleSelection=false
                guard panel.runModal() == .OK,let url=panel.url else{return}
                let archive=try CollectionVisualTools.readArchive(url,gameID:id)
                let confirm=NSAlert();confirm.messageText="Replace this title’s visual library?"
                confirm.informativeText=CollectionVisualTools.describe(archive)+"\n\nThis replaces stored favorites and profiles for this title only. Export the old library first if you need a copy. A Lotus II settings backup imports only its visual library."
                confirm.addButton(withTitle:"Cancel");confirm.addButton(withTitle:"Import")
                guard confirm.runModal() == .alertSecondButtonReturn,!busy,!active,!blocked,!isQuitting(),
                      CollectionVisualTools.gameID(selectedGame)==id else{return}
                _=try visualStore.replace(archive,expected:snapshot)
                status.stringValue="Visual library imported for "+selectedGame.title+". Not applied to the reference renderer."
            }
        }catch{
            let alert=NSAlert();alert.messageText="Visual library operation rejected"
            alert.informativeText="Verify the file belongs to this title and that the stored library is valid. Existing preferences have not been intentionally replaced. "+String(describing:error)
            alert.runModal()
        }
    }

    @objc private func chooseReference() {
        let panel = NSOpenPanel()
        panel.title = "Choose your lawful Lotus II reference ADF"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        reference = url
        selectTitle()
        status.stringValue = "Selected; exact size and SHA-256 will be checked before launch."
    }

    private func begin(_ message: String) {
        busy = true
        status.stringValue = message
        refresh()
    }

    private func finish(_ message: String, phase: CollectionSupervisor.Phase, generation: UInt64?) {
        busy = false
        active = phase == .active
        blocked = phase == .blocked
        activeGeneration = active ? generation : nil
        if !active { currentField = 0; screen.image = nil }
        status.stringValue = message
        refresh()
    }

    @objc private func startReference() {
        guard !busy, let source = reference else { return }
        let game = selectedGame
        begin("Checking reference and starting isolated guest…")
        workerQueue.async {
            do {
                let generation = try self.runtime.launch(game: game, source: source)
                DispatchQueue.main.async {
                    self.currentField = 0
                    self.screen.image = nil
                    self.finish("Reference session ready — advance or run the boot probe.",
                                phase: .active, generation: generation)
                }
            } catch {
                let phase = self.runtime.phase
                let gen = self.runtime.generation
                DispatchQueue.main.async { self.finish(error.localizedDescription, phase: phase, generation: gen) }
            }
        }
    }

    @objc private func advanceFields() { execute(batches: 1, scripted: false) }
    @objc private func runProbe() { execute(batches: 160, scripted: true) }

    private func execute(batches: Int, scripted: Bool) {
        guard !busy, let generation = activeGeneration else { return }
        begin(scripted ? "Running bounded reference boot probe…" : "Advancing reference fields…")
        workerQueue.async {
            do {
                guard self.runtime.accepts(generation) else { throw CollectionError.noSession }
                var last: GuestFrame?
                var latest = Data()
                var audioFrames = 0
                let deadline = ProcessInfo.processInfo.systemUptime + 30
                for i in 0..<batches {
                    guard !self.isQuitting() else { break }
                    guard ProcessInfo.processInfo.systemUptime < deadline else { break }
                    let frame = try self.runtime.step(port1: scripted && (50..<53).contains(i) ? 16 : 0, fields: 8)
                    last = frame
                    if !frame.rgba.isEmpty { latest = frame.rgba }
                    audioFrames += frame.pcm.count / 4
                }
                guard let last = last, self.runtime.accepts(generation) else { throw CollectionError.noSession }
                let imageData = latest
                let audio = audioFrames
                DispatchQueue.main.async {
                    guard self.activeGeneration == generation else { return }
                    self.currentField = last.field
                    if !imageData.isEmpty { self.screen.image = Self.image(imageData) }
                    self.finish("Field \(last.field) | CPU steps \(last.steps) | PCM frames drained \(audio) (not played)",
                                phase: .active, generation: generation)
                }
            } catch {
                let phase = self.runtime.phase
                let gen = self.runtime.generation
                DispatchQueue.main.async { self.finish(error.localizedDescription, phase: phase, generation: gen) }
            }
        }
    }

    static func image(_ rgba: Data) -> NSImage? {
        guard rgba.count == 256000,
              let provider = CGDataProvider(data: rgba as CFData),
              let cg = CGImage(width: 320, height: 200, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: 1280, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: false,
                               intent: .defaultIntent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: 320, height: 200))
    }

    @objc private func stopSession() {
        guard !busy else { return }
        begin("Stopping reference session…")
        workerQueue.async {
            do {
                try self.runtime.stop()
                DispatchQueue.main.async { self.finish("Session stopped. Return to the collection.", phase: .idle, generation: nil) }
            } catch {
                let phase = self.runtime.phase
                DispatchQueue.main.async { self.finish(error.localizedDescription, phase: phase, generation: nil) }
            }
        }
    }

    @objc func openManual() { manual.showManual() }

    // Do not quit while a diagnostic owns the worker queue. Termination waits
    // for the active operation and a bounded child shutdown, not a new game.
    func prepareToQuit(completion: @escaping (Bool) -> Void) {
        cancellation.lock(); quitting = true; cancellation.unlock()
        begin("Stopping before quit…")
        workerQueue.async {
            let stopped: Bool
            do { try self.runtime.stop(); stopped = true } catch { stopped = false }
            DispatchQueue.main.async {
                if !stopped {
                    self.cancellation.lock(); self.quitting = false; self.cancellation.unlock()
                    self.finish("Worker shutdown incomplete. Retry Stop Session.", phase: .blocked, generation: nil)
                }
                completion(stopped)
            }
        }
    }

    @objc func showCollection() { showWindow(nil); window?.makeKeyAndOrderFront(nil) }

    func testInitialState() -> Bool {
        selection.numberOfItems == 3 && selectedGame.id == "lotus2" &&
            choose.isEnabled && !start.isEnabled && !advance.isEnabled && !stopButton.isEnabled && browse.isEnabled && visualLibrary.isEnabled
    }
}

final class CollectionApp: NSObject, NSApplicationDelegate {
    private let window: CollectionWindow
    init(library: ManualLibrary, worker: URL) { window = CollectionWindow(library: library, worker: worker) }
    func applicationDidFinishLaunching(_ notification: Notification) {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Ultimate Lotus Trilogy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        let menu = NSMenu(title: "Help")
        let item = NSMenuItem(title: "User Manual", action: #selector(CollectionWindow.openManual), keyEquivalent: "?")
        item.target = window
        menu.addItem(item)
        let help = NSMenuItem(title: "Help", action: nil, keyEquivalent: "")
        help.submenu = menu
        main.addItem(help)
        let collectionMenu = NSMenu(title: "Collection")
        let collection = NSMenuItem(title: "Show Collection", action: #selector(CollectionWindow.showCollection), keyEquivalent: "1")
        collection.target = window
        collectionMenu.addItem(collection)
        let collectionItem = NSMenuItem(title: "Collection", action: nil, keyEquivalent: "")
        collectionItem.submenu = collectionMenu
        main.insertItem(collectionItem, at: 1)
        NSApp.mainMenu = main
        NSApp.helpMenu = menu
        window.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        window.prepareToQuit { sender.reply(toApplicationShouldTerminate: $0) }
        return .terminateLater
    }
}
