import AppKit

final class CollectionWindow: NSWindowController {
    private let workerQueue = DispatchQueue(label: "com.retroshoppt.trilogy.reference-worker")
    private let runtime: CollectionSupervisor
    private let manual: ManualWindowController
    private let selection = NSPopUpButton()
    private let information = NSTextField(wrappingLabelWithString: "")
    private let status = NSTextField(wrappingLabelWithString: "")
    private let sourceLabel = NSTextField(labelWithString: "No local reference selected")
    private let screen = CollectionDisplayView()
    private var displayGeneration:UInt64?
    private var displayFault=false
    private let choose = NSButton(title: "Select Reference ADF…", target: nil, action: nil)
    private let start = NSButton(title: "Start Reference Session", target: nil, action: nil)
    private let advance = NSButton(title: "Advance 8 Fields", target: nil, action: nil)
    private let probe = NSButton(title: "Run Boot Probe", target: nil, action: nil)
    private let stopButton = NSButton(title: "Stop Session", target: nil, action: nil)
    private let liveButton = NSButton(title: "Run Live Preview", target: nil, action: nil)
    private var liveGate = LivePreviewGate()
    private var keyboard = LiveKeyboard()
    private var liveTimer: Timer?
    private var keyMonitor: Any?
    private var focusObservers: [NSObjectProtocol] = []
    private var liveAudioFrames = 0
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

    init(library: ManualLibrary, worker: URL) {
        runtime = CollectionSupervisor { try PipeGuestWorker(executable: worker, resource: $0) }
        manual = ManualWindowController(library: library)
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
        let tagline = NSTextField(labelWithString: "AMIGA RECOMP KIT   /   COLLECTION LAB   /   MG-03B")
        tagline.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        tagline.textColor = .secondaryLabelColor
        for g in CatalogGame.entries { selection.addItem(withTitle: "\(g.year) — \(g.title)") }
        selection.target = self
        selection.action = #selector(selectTitle)
        selection.selectItem(at: 1)
        selection.setAccessibilityLabel("Select game")
        information.font = .systemFont(ofSize: 14, weight: .medium)
        sourceLabel.lineBreakMode = .byTruncatingMiddle
        sourceLabel.textColor = .secondaryLabelColor
        status.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        status.textColor = .secondaryLabelColor
        for (button, action) in [(choose, #selector(chooseReference)), (start, #selector(startReference)),
                                 (advance, #selector(advanceFields)), (probe, #selector(runProbe)),
                                 (stopButton, #selector(stopSession)), (liveButton, #selector(toggleLive)), (help, #selector(openManual))] {
            button.target = self
            button.action = action
            button.bezelStyle = .rounded
        }
        let first = NSStackView(views: [choose, start, stopButton])
        first.orientation = .horizontal
        first.spacing = 8
        let second = NSStackView(views: [advance, probe, liveButton, help])
        second.orientation = .horizontal
        second.spacing = 8
        screen.wantsLayer = true
        screen.layer?.backgroundColor = NSColor.black.cgColor
        screen.layer?.cornerRadius = 9
        screen.setAccessibilityLabel("Last valid diagnostic raster")
        let warning = NSTextField(wrappingLabelWithString: "EXPERIMENTAL PAL PREVIEW — P1 arrows + Space | P2 WASD + F (physical key positions). No sound output or physical gamepads.")
        warning.font = .systemFont(ofSize: 12, weight: .medium)
        warning.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [headline, tagline, selection, information, sourceLabel,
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
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self = self, self.liveGate.running, event.window === self.window,
                  self.window?.isKeyWindow == true else { return event }
            if event.keyCode == 53 && event.type == .keyDown {
                self.pauseLive(message: "Preview paused."); return nil
            }
            if event.type == .keyDown && !event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
                return event
            }
            return self.keyboard.update(key: event.keyCode, down: event.type == .keyDown,
                                        repeated: event.isARepeat) ? nil : event
        }
        let center = NotificationCenter.default
        for (name, object) in [(NSWindow.didResignKeyNotification, window as AnyObject),
                               (NSWindow.willCloseNotification, window as AnyObject),
                               (NSApplication.didResignActiveNotification, NSApp as AnyObject)] {
            focusObservers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                self?.pauseLive(message: "Preview paused — focus lost.")
            })
        }
    }

    deinit {
        liveTimer?.invalidate()
        if let keyMonitor = keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        for token in focusObservers { NotificationCenter.default.removeObserver(token) }
    }

    required init?(coder: NSCoder) { fatalError("Use init(library:worker:)") }

    private var selectedGame: CatalogGame {
        CatalogGame.entries[max(0, selection.indexOfSelectedItem)]
    }

    private func refresh() {
        if isQuitting() {
            [choose, start, advance, probe, stopButton, liveButton].forEach { $0.isEnabled = false }
            selection.isEnabled = false
            return
        }
        let eligible = selectedGame.spec != nil
        let quiet = !busy && !liveGate.running && !liveGate.inFlight
        selection.isEnabled = quiet
        choose.isEnabled = eligible && quiet
        start.isEnabled = eligible && reference != nil && quiet && !blocked && !displayFault
        stopButton.isEnabled = quiet && (active || blocked)
        advance.isEnabled = active && quiet && !blocked
        probe.isEnabled = active && quiet && !blocked && currentField == 0
        liveButton.title = liveGate.running ? "Pause Live Preview" : "Run Live Preview"
        liveButton.isEnabled = active && !blocked && !busy && (liveGate.running || !liveGate.inFlight)
    }

    @objc private func selectTitle() {
        information.stringValue = selectedGame.note
        sourceLabel.stringValue = reference.map { "Selected Lotus II resource: " + $0.lastPathComponent }
            ?? "No local reference selected"
        refresh()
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
        if !active { currentField = 0; displayGeneration=nil;screen.clearFrame() }
        status.stringValue = message
        refresh()
    }

    @objc private func startReference() {
        guard !busy, !liveGate.running, !liveGate.inFlight, let source = reference else { return }
        let game = selectedGame
        begin("Checking reference and starting isolated guest…")
        // Stop new draws and wait for actual Metal completions before the
        // supervisor can replace the worker. On preflight failure the old
        // worker remains active and its last raster is restored.
        screen.drain { [weak self] drained in
            guard let self=self else{return}
            guard drained else{
                self.displayFault=true
                self.finish("GPU drain incomplete; new sessions blocked. Retry Stop Session.",phase:.blocked,generation:nil)
                return
            }
            self.launchDrained(game:game,source:source)
        }
    }

    private func launchDrained(game:CatalogGame,source:URL){
        workerQueue.async {
            do {
                let generation = try self.runtime.launch(game: game, source: source)
                DispatchQueue.main.async {
                    self.currentField = 0
                    self.liveAudioFrames = 0
                    self.keyboard.neutralize()
                    guard self.screen.beginSession() else{
                        self.displayFault=true
                        self.finish("Display could not reopen; stop the worker before retry.",phase:.blocked,generation:nil)
                        return
                    }
                    self.displayGeneration=self.screen.generation
                    self.finish("Reference session ready — run live preview, advance or run the boot probe.",
                                phase: .active, generation: generation)
                }
            } catch {
                let phase = self.runtime.phase
                let gen = self.runtime.generation
                DispatchQueue.main.async {
                    if phase == .active{
                        guard self.screen.beginSession(restoreLast:true) else{
                            self.displayFault=true
                            self.finish("Previous display session could not reopen.",phase:.blocked,generation:nil)
                            return
                        }
                        self.displayGeneration=self.screen.generation
                    }
                    self.finish(error.localizedDescription, phase: phase, generation: gen)
                }
            }
        }
    }

    @objc private func advanceFields() { execute(batches: 1, scripted: false) }
    @objc private func runProbe() { execute(batches: 160, scripted: true) }

    private func execute(batches: Int, scripted: Bool) {
        guard !busy, !liveGate.running, !liveGate.inFlight, let generation = activeGeneration else { return }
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
                    let frame = try self.runtime.step(port1: scripted && (50..<53).contains(i) ? 16 : 0, fields: 8, generation: generation)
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
                    if !imageData.isEmpty,let token=self.displayGeneration{
                        self.screen.offer(imageData,field:last.field,generation:token)
                    }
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
        guard !busy, !liveGate.inFlight else { return }
        pauseLive(message: nil)
        begin("Stopping reference session…")
        screen.drain { [weak self] drained in
            guard let self=self else{return}
            guard drained else{
                self.displayFault=true
                self.finish("GPU drain incomplete; retry Stop Session.",phase:.blocked,generation:nil)
                return
            }
            self.stopDrained()
        }
    }

    private func stopDrained(){
        workerQueue.async {
            do {
                try self.runtime.stop()
                DispatchQueue.main.async {
                    self.displayFault=false
                    self.finish("Session stopped. Return to the collection.", phase: .idle, generation: nil)
                }
            } catch {
                let phase = self.runtime.phase
                DispatchQueue.main.async { self.finish(error.localizedDescription, phase: phase, generation: nil) }
            }
        }
    }

    @objc private func toggleLive() {
        if liveGate.running { pauseLive(message: "Preview paused."); return }
        guard !busy, active, !blocked, !isQuitting(),
              liveGate.start(now: ProcessInfo.processInfo.systemUptime) else { return }
        keyboard.neutralize()
        status.stringValue = "Live PAL preview — nominal 50 fields/s; Escape pauses."
        let timer = Timer(timeInterval: 0.005, repeats: true) { [weak self] _ in self?.liveTick() }
        liveTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        refresh()
    }

    private func pauseLive(message: String?) {
        let wasRunning = liveGate.running
        liveGate.pause()
        liveTimer?.invalidate()
        liveTimer = nil
        keyboard.neutralize()
        if wasRunning, let message = message { status.stringValue = message }
        refresh()
    }

    private func liveTick() {
        guard !isQuitting(), let generation = activeGeneration,
              liveGate.take(now: ProcessInfo.processInfo.systemUptime) else { return }
        let ports = keyboard.ports
        workerQueue.async {
            do {
                let frame = try self.runtime.step(port1: ports.0, port2: ports.1, fields: 1, generation: generation)
                DispatchQueue.main.async {
                    self.liveGate.complete()
                    guard self.activeGeneration == generation, !self.isQuitting() else { return }
                    self.currentField = frame.field
                    self.liveAudioFrames += frame.pcm.count / 4
                    if self.liveGate.running {
                        if !frame.rgba.isEmpty,let token=self.displayGeneration{
                            self.screen.offer(frame.rgba,field:frame.field,generation:token)
                        }
                        self.status.stringValue = "LIVE PAL | Field \(frame.field) | PCM drained \(self.liveAudioFrames) (muted)"
                    }
                    self.refresh()
                }
            } catch {
                let phase = self.runtime.phase
                let gen = self.runtime.generation
                DispatchQueue.main.async {
                    self.liveGate.complete()
                    self.pauseLive(message: nil)
                    if !self.isQuitting() { self.finish(error.localizedDescription, phase: phase, generation: gen) }
                }
            }
        }
    }

    @objc func openManual() { pauseLive(message: "Preview paused for help."); manual.showManual() }

    // Do not quit while a diagnostic owns the worker queue. Termination waits
    // for the active operation and a bounded child shutdown, not a new game.
    func prepareToQuit(completion: @escaping (Bool) -> Void) {
        cancellation.lock(); quitting = true; cancellation.unlock()
        pauseLive(message: nil)
        begin("Stopping before quit…")
        screen.drain { [weak self] drained in
            guard let self=self else{completion(false);return}
            guard drained else{
                self.cancellation.lock();self.quitting=false;self.cancellation.unlock()
                self.displayFault=true
                self.finish("GPU shutdown incomplete. Retry Stop Session.",phase:.blocked,generation:nil)
                completion(false);return
            }
            self.quitDrained(completion:completion)
        }
    }

    private func quitDrained(completion:@escaping(Bool)->Void){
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

    // Qualification uses the real UI owner and timer, not system-wide input.
    func testLiveReference(_ source: URL) throws {
        func wait(_ message: String, seconds: Double, _ condition: () -> Bool) throws {
            let end = ProcessInfo.processInfo.systemUptime + seconds
            while !condition() && ProcessInfo.processInfo.systemUptime < end {
                _ = RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
            }
            guard condition() else { throw CollectionError.protocolError(message) }
        }
        showWindow(nil)
        window?.orderFrontRegardless()
        reference = source
        startReference()
        try wait("Reference did not start", seconds: 15) { !self.busy && self.active }
        runProbe()
        try wait("Boot probe did not finish", seconds: 40) { !self.busy }
        guard active && currentField > 0 && screen.hasFrame else {
            throw CollectionError.protocolError("Boot image unavailable")
        }
        let baseline = currentField
        toggleLive()
        _ = keyboard.update(key: 123, down: true)
        _ = keyboard.update(key: 3, down: true)
        try wait("Live preview did not advance 100 fields", seconds: 12) { self.currentField >= baseline + 100 }
        pauseLive(message: "Qualification pause")
        try wait("Live step did not drain", seconds: 10) { !self.liveGate.inFlight }
        let frozen = currentField
        let end = ProcessInfo.processInfo.systemUptime + 0.2
        while ProcessInfo.processInfo.systemUptime < end {
            _ = RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
        }
        guard currentField == frozen, keyboard.ports.0 == 0, keyboard.ports.1 == 0,
              liveAudioFrames > 0, screen.hasFrame else {
            throw CollectionError.protocolError("Pause/input/PCM/raster qualification failed")
        }
        toggleLive()
        try wait("Resume did not advance", seconds: 8) { self.currentField >= frozen + 20 }
        pauseLive(message: nil)
        try wait("Resume step did not drain", seconds: 10) { !self.liveGate.inFlight }
        try wait("Metal frame did not complete", seconds:5){self.screen.completed>0}
        guard screen.metalActive,screen.errors==0 else{throw CollectionError.protocolError("Metal renderer unavailable or failed")}
        let previousDisplay=screen.generation
        print("PASS actual AppKit timer preview: boot=\(baseline), pause=\(frozen), resume=\(currentField), drained PCM=\(liveAudioFrames), Metal completions=\(screen.completed)")
        stopSession()
        try wait("Worker stop did not finish", seconds: 15) { !self.busy && !self.active && !self.blocked }
        guard screen.drained,!screen.hasFrame else{throw CollectionError.protocolError("Display did not drain/clear")}
        startReference()
        try wait("Reference restart did not finish",seconds:15){!self.busy && self.active}
        guard screen.generation != previousDisplay,!screen.hasFrame,
              !screen.offer(Data(repeating:255,count:256000),field:1,generation:previousDisplay) else{
            throw CollectionError.protocolError("Stale renderer generation accepted after restart")
        }
        stopSession()
        try wait("Second stop did not finish",seconds:15){!self.busy && !self.active && !self.blocked}
        print("PASS actual live window GPU drain, black reset, worker restart and stale frame rejection")
    }

    func testInitialState() -> Bool {
        selection.numberOfItems == 3 && selectedGame.id == "lotus2" &&
            choose.isEnabled && !start.isEnabled && !advance.isEnabled && !stopButton.isEnabled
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
