import AppKit
import GameController
import SwiftUI

final class CollectionWindow: NSWindowController {
    private let cover = TrilogyCover()
    private let workerQueue = DispatchQueue(label: "com.retroshoppt.trilogy.reference-worker", qos: .userInitiated)
    private let runtime: CollectionSupervisor
    private let manual: ManualWindowController
    private let selection = NSPopUpButton()
    private let visualDefaults:UserDefaults
    private let visualStore:InterfaceGameVisualStore
    private let languageSelector=NSPopUpButton()
    private let browse=NSButton(title:"Browse Games",target:nil,action:nil)
    private let visualLibrary=NSButton(title:"Visual Library…",target:nil,action:nil)
    private var catalogSheet:NSWindow?
    private let presentationSelector=NSPopUpButton()
    private let visualStudio=NSButton(title:"Visual Studio…",target:nil,action:nil)
    private var activeGameID:String?
    private var visualSheet:NSWindow?
    private var invalidateEditor:(()->Void)?
    private var visualEditScope:UUID?
    private var collectionPresentation:InterfacePresentation {
        let mode=InterfacePresentationMode(rawValue:visualDefaults.string(forKey:"InterfaceEngine.Presentation.v1") ?? "") ?? .standard
        return .init(mode:mode,animations:false)
    }
    private var collectionLanguage:InterfaceLanguage {
        InterfaceLanguage.resolve([visualDefaults.string(forKey:"InterfaceEngine.Language.v1") ?? "en"])
    }
    private let information = NSTextField(wrappingLabelWithString: "")
    private let status = NSTextField(wrappingLabelWithString: "")
    private let sourceLabel = NSTextField(labelWithString: "No local reference selected")
    private let screen = CollectionDisplayView()
    private let pauseOverlay = InterfacePauseOverlay(frame:.zero)
    private var pauseState = InterfacePauseState()
    private var displayGeneration:UInt64?
    private var displayFault=false
    private let choose = NSButton(title: "Select Reference ADF…", target: nil, action: nil)
    private let start = NSButton(title: "Start Reference Session", target: nil, action: nil)
    private let advance = NSButton(title: "Advance 8 Fields", target: nil, action: nil)
    private let probe = NSButton(title: "Run Boot Probe", target: nil, action: nil)
    private let stopButton = NSButton(title: "Stop Session", target: nil, action: nil)
    private let liveButton = NSButton(title: "Run Live Preview", target: nil, action: nil)
    private var liveGate = LivePreviewGate()
    private var liveStatus = LiveStatusGate()
    #if TRILOGY_QUALIFICATION
    private var observePath: ((Double, Double, Double, Double) -> Void)?
    #endif
    private var observeField: ((Double, Double, Double) -> Void)?
    private var liveWakeups = 0
    #if TRILOGY_QUALIFICATION
    private let comparePolling = ProcessInfo.processInfo.environment["TRILOGY_POLLING"] == "1"
    #endif
    private var keyboard = LiveKeyboard()
    private var gamepads = LiveGamepads()
    private var panelTimer: Timer?
    private let inputMode = NSPopUpButton()
    private let portStatus = NSTextField(labelWithString: "")
    private var testPads: [GCController]?
    private var liveTimer: LivePreviewTimer?
    private var keyMonitor: Any?
    private var focusObservers: [NSObjectProtocol] = []
    private var liveAudioFrames = 0
    private let stereo: LiveStereo
    private let sound = NSButton(checkboxWithTitle: "Live Stereo", target: nil, action: nil)
    private let soundStatus = NSTextField(labelWithString: "Muted")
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

    init(library: ManualLibrary, worker: URL, defaults:UserDefaults = .standard,
         stereo: LiveStereo = LiveStereo()) {
        self.stereo = stereo
        self.visualDefaults=defaults;self.visualStore=InterfaceGameVisualStore(defaults:defaults)
        runtime = CollectionSupervisor { try PipeGuestWorker(executable: worker, resource: $0) }
        manual = ManualWindowController(library: library,defaults:defaults)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 760),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "Ultimate Lotus Trilogy — Development"
        window.minSize = NSSize(width: 850, height: 680)
        window.center()
        let root = InterfaceStudioSurface()
        window.contentView = root
        root.wantsLayer = true

        InterfaceDesignStudio.style(window)
        let banner = InterfaceStudioBanner(title: "Ultimate Lotus Trilogy",
                                           context: "AmigaRecompKit  ·  Mac", symbol: "car.fill", build: "Preview 0.1.11  ·  DS01")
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
        presentationSelector.addItems(withTitles:["Standard","Big Picture"])
        presentationSelector.selectItem(at:collectionPresentation.mode == .bigPicture ? 1:0)
        presentationSelector.target=self;presentationSelector.action=#selector(changePresentation)
        visualStudio.target=self;visualStudio.action=#selector(openVisualStudio)
        let tools=NSStackView(views:[languageSelector,presentationSelector,browse,visualLibrary,visualStudio])
        tools.orientation = .horizontal;tools.spacing=8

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
        sound.target = self
        sound.action = #selector(changeSound)
        sound.toolTip = "Enable before starting or resuming live preview. Untick to mute immediately."
        soundStatus.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        soundStatus.setAccessibilityLabel("Live audio status")
        soundStatus.lineBreakMode = .byTruncatingTail
        let first = NSStackView(views: [choose, start, stopButton, sound, soundStatus])
        first.orientation = .horizontal
        first.spacing = 8
        inputMode.addItems(withTitles: LiveGamepads.Mode.allCases.map(\.title))
        inputMode.setAccessibilityLabel("Live input mode")
        inputMode.target = self
        inputMode.action = #selector(changeInput)
        portStatus.font = .monospacedSystemFont(ofSize: 11, weight: .medium)
        portStatus.textColor = .secondaryLabelColor
        portStatus.lineBreakMode = .byTruncatingTail
        portStatus.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        portStatus.setAccessibilityLabel("Live input ports")
        let inputHelp = NSButton(title: "?", target: self, action: #selector(openGamepadHelp))
        inputHelp.bezelStyle = .helpButton
        inputHelp.setAccessibilityLabel("Gamepads help")
        let inputs = NSStackView(views: [inputMode, portStatus, inputHelp])
        inputs.orientation = .horizontal
        inputs.spacing = 10
        let second = NSStackView(views: [advance, probe, liveButton, help])
        second.orientation = .horizontal
        second.spacing = 8
        screen.wantsLayer = true
        screen.layer?.backgroundColor = NSColor.black.cgColor
        screen.layer?.cornerRadius = 9
        screen.setAccessibilityLabel("Last valid diagnostic raster")
        pauseOverlay.onAction = { [weak self] action, generation in
            self?.performPauseAction(action, generation: generation)
        }
        pauseOverlay.frame=screen.bounds
        pauseOverlay.autoresizingMask=[.width,.height]
        cover.frame = screen.bounds
        cover.autoresizingMask = [.width,.height]
        screen.addSubview(cover)
        screen.addSubview(pauseOverlay,positioned:.above,relativeTo:nil)
        let warning = NSTextField(wrappingLabelWithString: "PAL PREVIEW   ·   Escape to pause or resume   ·   D-pad or left stick to move   ·   A to fire   ·   Diagnostics stay silent.")
        warning.font = .systemFont(ofSize: 12, weight: .medium)
        warning.textColor = .secondaryLabelColor
        InterfaceDesignStudio.tray(tools)
        InterfaceDesignStudio.tray(inputs)
        cover.pick = { [weak self] index in
            guard let self, self.selection.isEnabled, !self.cover.isHidden else { return }
            self.selection.selectItem(at:index)
            self.selectTitle()
        }
        choose.bezelColor = InterfaceDesignStudio.rose
        information.font = InterfaceDesignStudio.rounded(16)
        let stack = NSStackView(views: [banner, tools, selection, information, sourceLabel,
                                        first, screen, inputs, second, status, warning])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 26),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -26),
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -20),
            banner.widthAnchor.constraint(equalTo: stack.widthAnchor),
            tools.widthAnchor.constraint(equalTo: stack.widthAnchor),
            inputs.widthAnchor.constraint(equalTo: stack.widthAnchor),
            first.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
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
            guard let self = self, event.window === self.window,
                  self.window?.isKeyWindow == true, self.window?.attachedSheet == nil,
                  self.catalogSheet == nil,self.visualSheet == nil else { return event }
            return self.consumePlayKey(event) ? nil : event
        }
        let center = NotificationCenter.default
        focusObservers.append(center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            guard let self = self, let pad = note.object as? GCController else { return }
            self.gamepads.disconnect(pad)
            self.refreshPorts()
        })
        for (name, object) in [(NSWindow.didResignKeyNotification, window as AnyObject),
                               (NSWindow.willCloseNotification, window as AnyObject),
                               (NSApplication.didResignActiveNotification, NSApp as AnyObject)] {
            focusObservers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                self?.pauseLive(message: "Preview paused — focus lost.")
            })
        }
    }

    deinit {
        panelTimer?.invalidate()
        liveTimer?.invalidate()
        if let keyMonitor = keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        for token in focusObservers { NotificationCenter.default.removeObserver(token) }
    }

    required init?(coder: NSCoder) { fatalError("Use init(library:worker:)") }

    private var selectedGame: CatalogGame {
        CatalogGame.entries[max(0, selection.indexOfSelectedItem)]
    }

    private func updatePanelTimer() {
        let needed = !pauseOverlay.isHidden && pauseState.phase == .paused && !liveGate.running &&
            gamepads.mode != .keyboard && !busy && !isQuitting()
        guard needed else {
            panelTimer?.invalidate()
            panelTimer = nil
            return
        }
        guard panelTimer == nil else { return }
        gamepads.resetPanelInput()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.pollPausePanel()
        }
        panelTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    // Poll panel commands without polling guest controls or advancing a field.
    private func pollPausePanel() {
        guard !liveGate.running, pauseState.phase == .paused, let generation = pauseState.generation,
              !pauseOverlay.isHidden, !busy, visualSheet == nil, catalogSheet == nil,
              window?.attachedSheet == nil, NSApp.modalWindow == nil,
              !(window?.firstResponder is NSTextView),
              (stereo.isOffline && testPads != nil) || (NSApp.isActive && window?.isKeyWindow == true) else {
            gamepads.resetPanelInput()
            return
        }
        switch gamepads.panelCommand(paused: true) {
        case .menu: performPauseAction(.resume, generation: generation)
        case .studio: performPauseAction(.visualStudio, generation: generation)
        case nil: break
        }
    }

    private func refreshPausePanel() {
        defer { updatePanelTimer() }
        guard pauseState.phase != .hidden || !pauseOverlay.isHidden else { return }
        let unavailable = busy || blocked || stereo.blocked || isQuitting() || visualSheet != nil || catalogSheet != nil
        let state = unavailable ? InterfacePauseState() : pauseState
        let controls: InterfacePauseOverlay.Controls = visualStudio.isEnabled ? .resumeAndStudio : .resume
        pauseOverlay.update(state, language: collectionLanguage,
                            gameTitle: activeGameID == "lotus2" ? "Lotus Turbo Challenge II" : "Ultimate Lotus Trilogy",
                            bigPicture: collectionPresentation.mode == .bigPicture, controls: controls)
    }

    private func performPauseAction(_ action: InterfacePauseOverlay.Action, generation: UInt64) {
        guard active, !busy, !blocked, !isQuitting(), !stereo.blocked, stereo.retired,
              catalogSheet == nil, visualSheet == nil, window?.attachedSheet == nil,
              !pauseOverlay.isHidden, !liveGate.running, activeGeneration == generation,
              pauseState.mayResume(generation: generation, inFlight: liveGate.inFlight) else { return }
        switch action {
        case .resume:
            if liveButton.isEnabled { toggleLive() }
        case .visualStudio:
            if visualStudio.isEnabled { openVisualStudio() }
        }
    }

    private func refresh() {
        cover.isHidden = active || busy || screen.hasFrame || blocked || displayFault
        defer {
            cover.update(index:selection.indexOfSelectedItem,enabled:selection.isEnabled,subtitle:browse.title)
            refreshPausePanel()
        }
        sound.state = stereo.armed ? .on : .off
        soundStatus.stringValue = stereo.label
        soundStatus.textColor = stereo.problem != nil ? .systemOrange : (stereo.armed ? .systemTeal : .secondaryLabelColor)
        sound.isEnabled = false
        inputMode.isEnabled = false
        refreshPorts()
        if isQuitting() || stereo.blocked {
            [choose, start, advance, probe, stopButton, liveButton, browse, visualLibrary, visualStudio, presentationSelector].forEach { $0.isEnabled = false }
            selection.isEnabled = false;languageSelector.isEnabled=false
            stopButton.isEnabled = !isQuitting() && !busy && !liveGate.inFlight && stereo.blocked
            return
        }
        let eligible = selectedGame.spec != nil
        let quiet = !busy && !liveGate.running && !liveGate.inFlight && catalogSheet==nil && visualSheet==nil
        let toolsAllowed=quiet && !active && !blocked && !displayFault
        browse.isEnabled=toolsAllowed;visualLibrary.isEnabled=toolsAllowed
        languageSelector.isEnabled=toolsAllowed;presentationSelector.isEnabled=toolsAllowed
        browse.title=InterfaceText.gameLibrary.text(collectionLanguage)
        visualLibrary.title=InterfaceText.profiles.text(collectionLanguage)+"…"
        visualStudio.title=InterfaceText.visualStudio.text(collectionLanguage)+"…"
        visualStudio.isEnabled=quiet && stereo.retired && active && !blocked && !displayFault && screen.metalActive &&
            activeGameID=="lotus2" && selectedGame.id==activeGameID
        selection.isEnabled = toolsAllowed
        inputMode.isEnabled = quiet && active && !blocked && !displayFault && activeGameID == "lotus2"
        sound.isEnabled = active && !blocked && !displayFault && activeGameID == "lotus2" &&
            (quiet || (liveGate.running && stereo.armed))
        choose.isEnabled = eligible && quiet
        start.isEnabled = eligible && reference != nil && quiet && !blocked && !displayFault
        stopButton.isEnabled = quiet && (active || blocked)
        advance.isEnabled = active && quiet && !blocked
        probe.isEnabled = active && quiet && !blocked && currentField == 0
        liveButton.title = liveGate.running ? "Pause Live Preview" : "Run Live Preview"
        liveButton.isEnabled = active && !blocked && !busy && visualSheet==nil && catalogSheet==nil && (liveGate.running || !liveGate.inFlight)
    }

    private func refreshPorts() {
        let next: String
        if gamepads.hasPanelController, pauseState.phase == .paused, !busy, active, !blocked {
            let studio = screen.metalActive ? "     X = V · " + InterfaceText.visualStudio.text(collectionLanguage) : ""
            next = "Menu = ESC" + studio
        } else if gamepads.mode != .keyboard && !liveGate.running {
            next = "Release controls before starting the preview"
        } else {
            next = gamepads.summary
        }
        if portStatus.stringValue != next { portStatus.stringValue = next }
    }

    private func resetPorts() {
        gamepads.configure(.keyboard)
        inputMode.selectItem(at: 0)
    }

    @objc private func changeInput() {
        guard inputMode.isEnabled, !liveGate.running, !liveGate.inFlight,
              let next = LiveGamepads.Mode(rawValue: inputMode.indexOfSelectedItem) else {
            inputMode.selectItem(at: gamepads.mode.rawValue)
            return
        }
        keyboard.neutralize()
        gamepads.configure(next)
        refreshPorts()
        updatePanelTimer()
    }

    @objc private func changeSound() {
        guard sound.isEnabled else { refresh(); return }
        if sound.state == .on {
            if !liveGate.running && !liveGate.inFlight { stereo.arm() }
        } else if !stereo.close(disarm: true) {
            pauseLive(message: "Audio shutdown incomplete. Retry Stop Session.")
        }
        refresh()
    }

    @objc private func selectTitle() {
        information.stringValue = selectedGame.note
        sourceLabel.stringValue = reference.map { "Selected Lotus II resource: " + $0.lastPathComponent }
            ?? "No local reference selected"
        refresh()
    }

    @objc private func changeLanguage(){
        guard !busy,!active,!blocked,!displayFault,catalogSheet==nil,
              InterfaceLanguage.allCases.indices.contains(languageSelector.indexOfSelectedItem) else{return}
        visualDefaults.set(InterfaceLanguage.allCases[languageSelector.indexOfSelectedItem].rawValue,forKey:"InterfaceEngine.Language.v1")
        refresh()
    }

    @objc private func changePresentation(){
        guard !busy,!active,!blocked,!displayFault,catalogSheet==nil else{return}
        let mode:InterfacePresentationMode=presentationSelector.indexOfSelectedItem==1 ? .bigPicture:.standard
        visualDefaults.set(mode.rawValue,forKey:"InterfaceEngine.Presentation.v1")
        refresh()
    }

    @MainActor @objc private func openCatalog(){
        guard #available(macOS 12.0,*),!busy,!active,!blocked,!displayFault,!isQuitting(),let parent=window,parent.attachedSheet==nil,
              catalogSheet==nil,let model=CollectionMenuModel(selected:selectedGame.id,language:collectionLanguage,presentation:collectionPresentation,read:{[weak self] in
                guard let self=self,!self.busy,!self.active,!self.blocked,!self.isQuitting() else{return nil}
                return self.selectedGame.id
              }) else{return}
        let large=collectionPresentation.mode == .bigPicture
        let sheet=CollectionMenuWindow(contentRect:NSRect(x:0,y:0,width:large ? 1040:780,height:large ? 650:500),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
        InterfaceDesignStudio.style(sheet)
        sheet.title=InterfaceText.gameLibrary.text(collectionLanguage)
        sheet.isReleasedWhenClosed=false;sheet.contentMinSize=NSSize(width:600,height:400)
        let complete:()->Void={[weak parent,weak sheet] in
            guard let parent=parent,let sheet=sheet,parent.attachedSheet===sheet else{return}
            parent.endSheet(sheet,returnCode:.OK)
        }
        sheet.navigationPage = { model.navigator.snapshot.scope.pageID }
        sheet.route={model.command($0,complete:complete)}
        sheet.contentViewController=NSHostingController(rootView:CollectionMenuSheet(model:model,complete:complete).designStudioSurface())
        catalogSheet=sheet;refresh()
        sheet.controller.start(on: sheet)
        parent.beginSheet(sheet){[weak self,weak sheet] _ in
            let id=model.finish()
            sheet?.endNavigation();sheet?.orderOut(nil)
            guard let self=self else{return}
            self.catalogSheet=nil
            if !self.busy,!self.active,!self.blocked,!self.isQuitting(),let id=id,
               let index=CatalogGame.entries.firstIndex(where:{$0.id==id}) {
                self.selection.selectItem(at:index);self.selectTitle()
            }else{self.refresh()}
        }
    }

    private func visualBoundary(_ scope:UUID,_ generation:UInt64)->CollectionVisualSelection?{
        guard visualEditScope==scope,activeGeneration==generation,active,activeGameID=="lotus2",
              selectedGame.id=="lotus2",!isQuitting(),!blocked,!displayFault,
              !liveGate.running,!liveGate.inFlight,stereo.retired,screen.drained else{return nil}
        return screen.visualSelection
    }

    @MainActor @objc private func openVisualStudio(){
        guard #available(macOS 12.0,*),visualStudio.isEnabled,let parent=window,parent.attachedSheet==nil,
              let generation=activeGeneration else{return}
        let scope=UUID();visualEditScope=scope
        keyboard.neutralize()
        begin("Draining Metal before visual editing…")
        screen.drain{[weak self,weak parent] ok in
            guard let self=self,let parent=parent,self.visualEditScope==scope else{return}
            guard ok else{
                self.visualEditScope=nil;self.displayFault=true
                self.finish("GPU drain incomplete; retry Stop Session.",phase:.blocked,generation:nil);return
            }
            guard !self.isQuitting(),self.visualBoundary(scope,generation) != nil else{
                self.visualEditScope=nil
                if !self.isQuitting(){
                    if self.screen.beginSession(restoreLast:true){self.displayGeneration=self.screen.generation;self.finish("Visual Studio unavailable.",phase:.active,generation:generation)}
                    else{self.displayFault=true;self.finish("Display could not reopen.",phase:.blocked,generation:nil)}
                }
                return
            }
            let model=CollectionVisualEditor(store:self.visualStore,language:self.collectionLanguage,presentation:self.collectionPresentation,
                read:{[weak self] in self?.visualBoundary(scope,generation)},
                commit:{[weak self] expected,proposed in
                    guard let self=self,self.visualBoundary(scope,generation)==expected,self.screen.applyVisual(proposed) else{return nil}
                    return self.screen.visualSelection
                })
            let large=self.collectionPresentation.mode == .bigPicture
            let sheet=CollectionMenuWindow(contentRect:NSRect(x:0,y:0,width:large ? 1040:820,height:large ? 720:600),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
            sheet.title=InterfaceText.visualStudio.text(self.collectionLanguage);sheet.isReleasedWhenClosed=false
            sheet.contentMinSize=NSSize(width:640,height:500)
            let done:()->Void={[weak parent,weak sheet] in
                guard let parent=parent,let sheet=sheet,parent.attachedSheet===sheet else{return}
                parent.endSheet(sheet,returnCode:.OK)
            }
            let typeText:(String)->String?={current in
                let alert=NSAlert()
                let label: InterfaceText = model.keyboard?.purpose == .profileName ? .profileName : .search
                alert.messageText=label.text(model.language)
                let input=NSTextField(string:current);input.frame=NSRect(x:0,y:0,width:300,height:24);alert.accessoryView=input
                alert.window.initialFirstResponder=input
                alert.addButton(withTitle:InterfaceText.done.text(model.language));alert.addButton(withTitle:InterfaceText.cancel.text(model.language))
                return alert.runModal() == .alertFirstButtonReturn ? input.stringValue:nil
            }
            InterfaceDesignStudio.style(sheet)
            sheet.customNavigationAllowed = { model.navigationPage != nil }
            sheet.navigationPage = { model.navigationPage }
            sheet.route = { model.command($0, close: done) }
            self.visualSheet = sheet
            self.invalidateEditor = { [weak sheet] in sheet?.endNavigation(); model.invalidate() }
            sheet.contentViewController = NSHostingController(rootView:
                CollectionVisualEditorSheet(model: model, typeText: typeText, done: done).designStudioSurface())
            sheet.controller.start(on: sheet)
            parent.beginSheet(sheet){[weak self,weak sheet] _ in
                guard let self=self,self.visualEditScope==scope else{return}
                self.invalidateEditor?();self.invalidateEditor=nil;self.visualSheet=nil;self.visualEditScope=nil
                sheet?.orderOut(nil);self.keyboard.neutralize()
                guard !self.isQuitting() else{return}
                if self.activeGeneration==generation,self.screen.beginSession(restoreLast:true){
                    self.displayGeneration=self.screen.generation
                    self.finish("Visual Studio closed — preview remains paused.",phase:.active,generation:generation)
                }else{self.displayFault=true;self.finish("Display could not reopen; retry Stop Session.",phase:.blocked,generation:nil)}
            }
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
        if !active || pauseState.generation != generation { pauseState.clear() }
        if !active { currentField = 0; activeGameID=nil;displayGeneration=nil;screen.clearFrame() }
        status.stringValue = message
        refresh()
    }

    @objc private func startReference() {
        guard !busy, stereo.retired, !liveGate.running, !liveGate.inFlight, catalogSheet==nil,visualSheet==nil,let source = reference else { return }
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
                    self.stereo.reset()
                    self.resetPorts()
                    self.keyboard.neutralize()
                    self.pauseState.clear()
                    self.activeGameID=game.id
                    // A fresh worker never inherits another session's active appearance.
                    if self.screen.metalActive && !self.screen.applyVisual(.baseline){
                        self.displayFault=true;self.finish("Display reset failed.",phase:.blocked,generation:nil);return
                    }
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
        guard stereo.retired else { status.stringValue = "Retry Stop Session."; return }
        stereo.reset()
        resetPorts()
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

    // Called after the local monitor verifies window and sheet ownership.
    private func consumePlayKey(_ event: NSEvent) -> Bool {
        guard !(window?.firstResponder is NSTextView), window?.attachedSheet == nil,
              visualSheet == nil, catalogSheet == nil, NSApp.modalWindow == nil else { return false }
        let down = event.type == .keyDown
        if down && !event.modifierFlags.intersection([.command, .control, .option]).isEmpty { return false }
        if event.keyCode == 53 && down && !event.modifierFlags.contains(.shift) {
            return handleEscape(repeated: event.isARepeat)
        }
        if down, !event.modifierFlags.contains(.shift), pauseState.phase != .hidden,
           event.charactersIgnoringModifiers?.lowercased() == "v", let generation = pauseState.generation {
            if !event.isARepeat { performPauseAction(.visualStudio, generation: generation) }
            return true
        }
        // A held fire key must not activate a focused AppKit button during pause.
        if !liveGate.running {
            return pauseState.phase != .hidden && down && event.isARepeat && LiveKeyboard.map[event.keyCode] != nil
        }
        return keyboard.update(key: event.keyCode, down: down, repeated: down && event.isARepeat)
    }

    @discardableResult private func handleEscape(repeated:Bool) -> Bool {
        guard active,!blocked,!busy,!stereo.blocked,!isQuitting(),catalogSheet==nil,visualSheet==nil,
              let generation=activeGeneration else { return false }
        let owns=liveGate.running || pauseState.generation==generation
        guard owns else{return false}
        if repeated{return true}
        if liveGate.running {
            pauseLive(message:"Preview paused.")
        } else if pauseState.mayResume(generation:generation,inFlight:liveGate.inFlight) {
            toggleLive()
        }
        // Consume an Escape while settling; never queue a deferred resume.
        return true
    }

    @objc private func toggleLive() {
        if liveGate.running { pauseLive(message: "Preview paused."); return }
        guard !busy, active, !blocked, !isQuitting(),catalogSheet==nil,visualSheet==nil,
              stereo.retired, let generation = activeGeneration,
              liveGate.start(now: ProcessInfo.processInfo.systemUptime) else { return }
        liveStatus = LiveStatusGate()
        gamepads.suspend()
        stereo.begin(generation: generation)
        keyboard.neutralize()
        pauseState.clear()
        status.stringValue = "Live PAL preview — nominal 50 fields/s; Escape pauses or resumes."
        liveWakeups = 0
        #if TRILOGY_QUALIFICATION
        let usePolling = comparePolling && stereo.isOffline
        #else
        let usePolling = false
        #endif
        liveTimer = LivePreviewTimer(usePolling: usePolling) { [weak self] owner in
            guard let self = self, self.liveTimer === owner else { return }
            self.liveTick()
        }
        armLiveTimer()
        refresh()
    }

    private func armLiveTimer() {
        guard liveGate.running, !isQuitting() else { return }
        liveTimer?.arm(after: liveGate.wakeDelay(now: ProcessInfo.processInfo.systemUptime,
                                                 watchAudio: stereo.ticket != nil))
    }

    private func pauseLive(message: String?) {
        let wasRunning = liveGate.running
        liveGate.pause()
        liveTimer?.invalidate()
        liveTimer = nil
        stereo.close()
        gamepads.suspend()
        keyboard.neutralize()
        if wasRunning,let generation=activeGeneration {
            pauseState.request(generation:generation,inFlight:liveGate.inFlight)
        }
        if wasRunning, let message = message { status.stringValue = message }
        refresh()
    }

    private func liveTick() {
        guard !isQuitting(), liveGate.running, let generation = activeGeneration else { return }
        let now = ProcessInfo.processInfo.systemUptime
        stereo.checkRoute(now: now)
        if stereo.blocked { pauseLive(message: "Audio shutdown incomplete."); return }
        liveWakeups += 1
        guard liveGate.take(now: now) else { armLiveTimer(); return }
        let soundTicket = stereo.ticket
        let devices: [GCController]
        if gamepads.mode == .keyboard {
            devices = []
        } else if stereo.isOffline {
            devices = testPads ?? []
        } else if NSApp.isActive, NSApp.modalWindow == nil, window?.isKeyWindow == true,
                  window?.attachedSheet == nil, !(window?.firstResponder is NSTextView) {
            devices = GCController.controllers()
        } else {
            liveGate.complete()
            pauseLive(message: "Preview paused — input focus changed.")
            return
        }
        let ports = gamepads.poll(devices: devices, keys: keyboard.ports)
        if gamepads.panelCommand(paused: false) == .menu {
            // take() reserved this interval, but no worker request has been sent.
            liveGate.complete()
            pauseLive(message: "Preview paused.")
            return
        }
        armLiveTimer()
        #if TRILOGY_QUALIFICATION
        let queued = ProcessInfo.processInfo.systemUptime
        #endif
        workerQueue.async {
            do {
                #if TRILOGY_QUALIFICATION
                let started = ProcessInfo.processInfo.systemUptime
                #endif
                let frame = try self.runtime.step(port1: ports.0, port2: ports.1, fields: 1, generation: generation)
                let ready = ProcessInfo.processInfo.systemUptime
                DispatchQueue.main.async {
                    self.liveGate.complete()
                    guard self.activeGeneration == generation, !self.isQuitting() else { return }
                    self.currentField = frame.field
                    self.liveAudioFrames += frame.pcm.count / 4
                    // Present the final valid field even if Escape arrived during the step.
                    // Its audio ticket has already retired and must never reach the next graph.
                    let settling = self.pauseState.generation == generation && self.pauseState.phase == .settling
                    #if TRILOGY_QUALIFICATION
                    if self.liveGate.running {
                        self.screen.probe?.receive(frame.field, hasImage: !frame.rgba.isEmpty,
                                                   visible: self.window?.occlusionState.contains(.visible) == true)
                    }
                    #endif
                    if (self.liveGate.running || settling), !frame.rgba.isEmpty, let token = self.displayGeneration {
                        self.screen.offer(frame.rgba, field: frame.field, generation: token)
                    }
                    if settling { self.pauseState.settle(generation: generation) }
                    if self.liveGate.running {
                        let arrival = ProcessInfo.processInfo.systemUptime
                        self.observeField?(now, ready, arrival)
                        #if TRILOGY_QUALIFICATION
                        self.observePath?(now, queued, started, ready)
                        #endif
                        self.stereo.checkRoute(now: arrival)
                        let trim = self.stereo.receive(frame.pcm, ticket: soundTicket)
                        self.liveGate.adjustNext(by: trim)
                        if self.stereo.blocked { self.pauseLive(message: "Audio shutdown incomplete."); return }
                        self.armLiveTimer()
                        guard self.liveStatus.take(now: arrival, armed: self.stereo.armed,
                                                   problem: self.stereo.problem, hasImage: !frame.rgba.isEmpty) else { return }
                        self.status.stringValue = "PAL | Field \(frame.field) | \(self.liveStatus.meter) | PCM \(self.liveAudioFrames)"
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
        // A modal editing/drain transaction must finish before shutdown.
        guard visualEditScope==nil,catalogSheet==nil else{completion(false);return}
        cancellation.lock(); quitting = true; cancellation.unlock()
        pauseLive(message: nil)
        guard stereo.retired else {
            cancellation.lock(); quitting = false; cancellation.unlock()
            refresh()
            completion(false)
            return
        }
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

    @objc func openGamepadHelp() {
        openManual()
        manual.locateControl("Gamepads + Keys")
    }

    @objc func openStereoHelp() {
        openManual()
        manual.locateStereo()
    }

    @objc func showCollection() { showWindow(nil); window?.makeKeyAndOrderFront(nil) }

    // Qualification uses the real UI owner and timer, not system-wide input.
    func testLiveReference(_ source: URL, audit: StereoAudit) throws {
        guard stereo.isOffline else { throw CollectionError.protocolError("Offline audio required") }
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
        guard stereo.retired, !stereo.armed, stereo.totals.accepted == 0,
              sound.isEnabled, !selection.isEnabled else {
            throw CollectionError.protocolError("Diagnostics started audio or unlocked the title")
        }
        guard inputMode.isEnabled, gamepads.mode == .keyboard else {
            throw CollectionError.protocolError("Live input default or pause controls unavailable")
        }
        if #available(macOS 12.0, *) {
            testPads = [GCController.withExtendedGamepad(), GCController.withExtendedGamepad()]
            inputMode.selectItem(at: LiveGamepads.Mode.automatic.rawValue)
            changeInput()
        }
        defer { testPads = nil }
        sound.state = .on
        changeSound()
        toggleLive()
        // Measure consecutive host deliveries during the first uninterrupted
        // live segment only. Neither display vsync nor physical audio is inferred.
        let requested = ProcessInfo.processInfo.environment["TRILOGY_TIMING_FIELDS"].flatMap(Int.init) ?? 100
        let sampleCount = (100...3000).contains(requested) ? requested : 100
        var sent = [Double](), arrivals = [Double](), service = [Double](), delivery = [Double]()
        observeField = { request, ready, arrival in
            sent.append(request)
            service.append((ready - request) * 1000)
            delivery.append((arrival - ready) * 1000)
            arrivals.append(arrival)
        }
        defer { observeField = nil }
        #if TRILOGY_QUALIFICATION
        var input = [Double](), queue = [Double](), worker = [Double]()
        observePath = { request, queued, started, ready in
            input.append((queued - request) * 1000)
            queue.append((started - queued) * 1000)
            worker.append((ready - started) * 1000)
        }
        defer { observePath = nil }
        LivePresentationProbe.selfTest()
        let presentation = LivePresentationProbe(generation: screen.generation)
        screen.probe = presentation
        defer { presentation.close(); screen.probe = nil }
        #endif
        let firstAudioTicket = stereo.ticket
        guard stereo.armed, firstAudioTicket != nil else { throw CollectionError.protocolError("Audio did not arm") }
        if let pads = testPads {
            try wait("Gamepads did not sample neutral", seconds: 5) { self.currentField >= baseline + 3 }
            pads[0].extendedGamepad?.dpad.setValueForXAxis(-1, yAxis: 0)
            pads[1].extendedGamepad?.buttonA.setValue(1)
            try wait("Two-port gamepad sample unavailable", seconds: 5) { self.gamepads.last == (1, 16) }
            guard !inputMode.isEnabled else { throw CollectionError.protocolError("Mode editable during play") }
        }
        _ = keyboard.update(key: 123, down: true)
        _ = keyboard.update(key: 3, down: true)
        // Route real AppKit event objects locally. No synthetic system input or focus change.
        func key(_ code: UInt16 = 53, repeatKey: Bool = false,
                 flags: NSEvent.ModifierFlags = [], type: NSEvent.EventType = .keyDown) -> Bool {
            guard let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window?.windowNumber ?? 0,
                    context: nil, characters: code == 53 ? "\u{1b}" : (code == 9 ? "v" : " "),
                    charactersIgnoringModifiers: code == 9 ? "v" : "",
                    isARepeat: repeatKey, keyCode: code) else { return false }
            return consumePlayKey(event)
        }
        try wait("Live preview did not reach an outstanding step", seconds: max(12, Double(sampleCount) * 0.12)) {
            self.currentField >= baseline + UInt64(sampleCount) && self.liveGate.inFlight
        }
        let beforePause = currentField
        #if TRILOGY_QUALIFICATION
        observePath = nil
        presentation.finishOffers()
        guard liveStatus.rate != nil, status.stringValue.contains("fields/s"), status.stringValue.contains("Images") else {
            throw CollectionError.protocolError("Live meter did not update")
        }
        #endif
        observeField = nil
        let statusUpdates = liveStatus.updates
        guard !key(flags: .command), !key(flags: .shift), !key(type: .keyUp), liveGate.running,
              key(), !pauseOverlay.isHidden, pauseState.phase == .settling,
              key(), key(9), visualSheet == nil, !liveGate.running, pauseState.phase == .settling else {
            throw CollectionError.protocolError("Escape did not guard the pending step")
        }
        try wait("Live step did not drain", seconds: 10) { !self.liveGate.inFlight }
        guard pauseState.phase == .paused, pauseOverlay.state == pauseState, !pauseOverlay.isHidden,
              pauseOverlay.frame == screen.bounds, screen.subviews.last === pauseOverlay,
              pauseOverlay.bigPicture == (collectionPresentation.mode == .bigPicture),
              currentField == beforePause + 1, screen.field == currentField,
              key(repeatKey: true), key(49, repeatKey: true), !liveGate.running else {
            throw CollectionError.protocolError("Paused field, layout or key repeat mismatch")
        }
        guard stereo.retired, stereo.armed, stereo.totals.retired == 1, audit.compared > 0 else {
            throw CollectionError.protocolError("Pause retained audio")
        }
        guard gamepads.last == (0, 0), inputMode.isEnabled,
              testPads == nil || (portStatus.stringValue.contains("Menu = ESC") && portStatus.stringValue.contains("X = V")) else {
            throw CollectionError.protocolError("Pause retained pad input or omitted pad hints")
        }
        let frozen = currentField
        let gaps = zip(arrivals.dropFirst(), arrivals).map { ($0 - $1) * 1000 }.sorted()
        guard UInt64(arrivals.count) == beforePause - baseline, arrivals.count >= sampleCount,
              let first = arrivals.first, let last = arrivals.last, last > first,
              gaps.allSatisfy({ $0.isFinite && $0 >= 0 }), statusUpdates > 0 else {
            throw CollectionError.protocolError("Incomplete host timing sample")
        }
        let p95 = gaps[(95 * gaps.count + 99) / 100 - 1]
        let rate = Double(gaps.count) / (last - first)
        let long = gaps.filter { $0 > 30 }.count
        let summary = String(format: "%.2f fields/s, p95 %.2f ms", rate, p95)
        print("PASS host sample: \(arrivals.count) fields, \(summary), \(long) gaps over 30 ms, \(statusUpdates) progress refreshes")
        let dispatch = zip(sent.dropFirst(), sent).map { ($0 - $1) * 1000 }
        func percentile(_ values: [Double]) throws -> Double {
            guard !values.isEmpty, values.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
                throw CollectionError.protocolError("Invalid timing segment")
            }
            return values.sorted()[(95 * values.count + 99) / 100 - 1]
        }
        let metrics = try String(format: "request gap %.2f ms, service %.2f ms, handoff %.2f ms",
                                 percentile(dispatch), percentile(service), percentile(delivery))
        #if TRILOGY_QUALIFICATION
        guard worker.count == arrivals.count else { throw CollectionError.protocolError("Missing worker timings") }
        let path = try String(format: "input %.3f ms, queue %.3f ms, worker round trip %.3f ms, main + upload %.3f ms",
                              percentile(input), percentile(queue), percentile(worker), percentile(delivery))
        let over = worker.filter { $0 > 20 }.count
        let late = dispatch.filter { $0 > 30 }.count
        print("PASS field path: p95 \(path), \(over) worker trips over 20 ms, \(late) request gaps over 30 ms")
        let source = comparePolling ? "polling" : "dispatch"
        #else
        let source = "dispatch"
        #endif
        print("PASS \(source) timer: \(liveWakeups) callbacks, p95 \(metrics)")
        let end = ProcessInfo.processInfo.systemUptime + 0.2
        while ProcessInfo.processInfo.systemUptime < end {
            _ = RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
        }
        #if TRILOGY_QUALIFICATION
        screen.probe = nil
        try presentation.report(hostFields: arrivals.count)
        #endif
        guard currentField == frozen, liveTimer == nil, keyboard.ports.0 == 0, keyboard.ports.1 == 0,
              liveAudioFrames > 0, screen.hasFrame else {
            throw CollectionError.protocolError("Pause/input/PCM/raster qualification failed")
        }
        func panelButtons() -> [NSButton] {
            pauseOverlay.layoutSubtreeIfNeeded()
            return pauseOverlay.subviews.compactMap { $0 as? NSButton }.filter { !$0.isHidden && $0.isEnabled }
        }
        guard let pausedGeneration = activeGeneration, panelButtons().count == 2,
              !key(9, flags: .command), !key(9, flags: .shift), key(9, repeatKey: true), visualSheet == nil else {
            throw CollectionError.protocolError("Unavailable actions or modified V opened the studio")
        }
        performPauseAction(.resume, generation: pausedGeneration &+ 1)
        guard !liveGate.running else { throw CollectionError.protocolError("Stale resume") }
        let beforeStudio = audit.compared
        if collectionPresentation.mode == .bigPicture {
            panelButtons()[1].performClick(nil)
        } else if !key(9) {
            throw CollectionError.protocolError("V did not reach the studio")
        }
        try wait("Studio sheet did not attach", seconds: 12) { self.window?.attachedSheet != nil }
        guard let sheet = visualSheet, window?.attachedSheet === sheet, stereo.retired,
              !liveGate.running, screen.drained, panelButtons().isEmpty, !key(), !key(9) else {
            throw CollectionError.protocolError("Studio sheet did not own pause input")
        }
        performPauseAction(.resume, generation: pausedGeneration)
        window?.endSheet(sheet, returnCode: .cancel)
        try wait("Studio sheet did not restore pause", seconds: 12) { self.visualSheet == nil && !self.busy }
        guard !liveGate.running, stereo.retired, audit.compared == beforeStudio,
              currentField == frozen, screen.field == frozen, activeGeneration == pausedGeneration,
              pauseState.phase == .paused, !pauseOverlay.isHidden, panelButtons().count == 2 else {
            throw CollectionError.protocolError("Studio close advanced the paused session")
        }
        print("PASS Copper controls: real Visual Studio sheet, input isolation, frozen field and audio, explicit resume")
        guard key(), liveGate.running, pauseOverlay.isHidden, key(repeatKey: true), liveGate.running else {
            throw CollectionError.protocolError("Escape resume or repeat guard failed")
        }
        guard stereo.ticket != nil, stereo.ticket != firstAudioTicket else {
            throw CollectionError.protocolError("Resume did not create a fresh graph")
        }
        print("PASS Escape pause OSD, final field, pending press, modified keys, held-key repeat guard, neutral input and scoped resume")
        try wait("Resume did not advance", seconds: 8) { self.currentField >= frozen + 20 }
        if let pads = testPads {
            guard gamepads.last == (0, 0) else { throw CollectionError.protocolError("Held input leaked across pause") }
            pads[0].extendedGamepad?.dpad.setValueForXAxis(0, yAxis: 0)
            pads[1].extendedGamepad?.buttonA.setValue(0)
            print("PASS two gamepad snapshots through the AppKit timer, Copper pause and held-input suppression")
        }
        let secondAudioTicket = stereo.ticket
        if let pads = testPads {
            pads[1].extendedGamepad?.buttonMenu.setValue(1)
            try wait("Menu did not pause playback", seconds: 5) { self.pauseState.phase == .paused }
            let menuField = currentField
            pollPausePanel()
            guard currentField == menuField, !liveGate.running, stereo.retired,
                  panelTimer != nil, gamepads.last == (0, 0) else {
                throw CollectionError.protocolError("Held Menu resumed or leaked input")
            }
            pads[1].extendedGamepad?.buttonMenu.setValue(0)
            pollPausePanel()
            pads[0].extendedGamepad?.buttonX.setValue(1)
            try wait("Pad X did not open Studio", seconds: 10) { self.window?.attachedSheet != nil }
            guard let sheet = visualSheet, window?.attachedSheet === sheet, panelTimer == nil else {
                throw CollectionError.protocolError("Panel polling leaked into Studio")
            }
            window?.endSheet(sheet, returnCode: .cancel)
            try wait("Pad Studio did not restore pause", seconds: 10) { self.visualSheet == nil && !self.busy }
            pollPausePanel()
            guard currentField == menuField, !liveGate.running, stereo.retired, visualSheet == nil else {
                throw CollectionError.protocolError("Held X reopened Studio or changed the session")
            }
            pads[0].extendedGamepad?.buttonX.setValue(0)
            print("PASS assigned P2 Menu paused, P1 X opened Studio, held buttons suppressed across sheet dismissal")
        } else {
            pauseLive(message: nil)
        }
        try wait("Resume step did not drain", seconds: 10) { !self.liveGate.inFlight }
        let totals = stereo.totals
        guard stereo.retired, stereo.armed, stereo.problem == nil, audit.error == nil,
              totals.retired == 2, totals.accepted == UInt64(audit.compared),
              totals.pulled == totals.accepted, totals.discarded == 0, totals.padding == 0,
              liveAudioFrames >= audit.compared, liveAudioFrames - audit.compared <= 2 * 1024 else {
            throw CollectionError.protocolError(audit.error ?? "Audio accounting failed")
        }
        print("PASS live PCM offline: \(audit.compared) exact stereo frames, \(totals.retired) graphs, \(liveAudioFrames - audit.compared) late frames excluded")
        try wait("Metal frame did not complete", seconds:5){self.screen.completed>0}
        guard screen.metalActive,screen.errors==0 else{throw CollectionError.protocolError("Metal renderer unavailable or failed")}
        // Exercise the real drained presenter with the same editor callbacks as the modal.
        let comparedBeforeEditing = audit.compared
        let visualSuite="TrilogyIE16VisualTest."+UUID().uuidString
        let visualDefaults=UserDefaults(suiteName:visualSuite)!
        defer{visualDefaults.removePersistentDomain(forName:visualSuite)}
        let initialGeneration=screen.generation,fieldBeforeVisual=currentField,workerGeneration=activeGeneration
        guard !screen.applyVisual(.baseline) else{throw CollectionError.protocolError("Undrained renderer accepted settings")}
        var editDrained:Bool?
        screen.drain{editDrained=$0}
        try wait("Visual edit drain failed",seconds:5){editDrained != nil}
        guard editDrained==true,let workerGeneration=workerGeneration else{throw CollectionError.protocolError("No edit boundary")}
        if #available(macOS 12.0,*) {
            let model=CollectionVisualEditor(store:InterfaceGameVisualStore(defaults:visualDefaults),language:.portuguese,presentation:.init(mode:.bigPicture),
                read:{[weak self] in guard let self=self,self.activeGeneration==workerGeneration,self.stereo.retired,self.screen.drained else{return nil};return self.screen.visualSelection},
                commit:{[weak self] expected,proposed in
                    guard let self=self,self.activeGeneration==workerGeneration,self.stereo.retired,self.screen.visualSelection==expected,self.screen.applyVisual(proposed) else{return nil}
                    return self.screen.visualSelection
                })
            try model.qualificationExercise();model.invalidate()
        }
        guard screen.beginSession(restoreLast:true),screen.generation != initialGeneration,screen.hasFrame,
              currentField==fieldBeforeVisual,activeGeneration==workerGeneration,
              !screen.offer(Data(repeating:255,count:256000),field:1,generation:initialGeneration) else{
            throw CollectionError.protocolError("Visual edit changed worker or accepted stale raster")
        }
        displayGeneration=screen.generation
        try wait("Edited raster did not complete",seconds:5){self.screen.completed>0}
        guard screen.errors==0 else{throw CollectionError.protocolError("Edited raster failed")}
        print("PASS IE16 actual paused Metal visual transaction, restored raster, unchanged worker/field and stale generation rejection")
        let previousDisplay=screen.generation
        print("PASS actual AppKit timer preview: boot=\(baseline), pause=\(frozen), resume=\(currentField), drained PCM=\(liveAudioFrames), Metal completions=\(screen.completed)")
        // A paused studio must leave the graph retired. Resume only on a fresh
        // host command and compare both PCM channels after the edit.
        let restoredSelection = screen.visualSelection
        guard panelButtons().count == 2, stereo.retired, stereo.armed, stereo.ticket == nil, !liveGate.running,
              audit.compared == comparedBeforeEditing, stereo.totals.retired == totals.retired,
              currentField == fieldBeforeVisual, keyboard.ports.0 == 0, keyboard.ports.1 == 0 else {
            throw CollectionError.protocolError("Unexpected change before button resume")
        }
        panelButtons()[0].performClick(nil)
        guard liveGate.running, pauseOverlay.isHidden, panelButtons().isEmpty,
              let third = stereo.ticket, third != firstAudioTicket, third != secondAudioTicket else {
            throw CollectionError.protocolError("Visual edit leaked audio or resumed a stale graph")
        }
        try wait("Post-editor stereo did not advance", seconds: 10) { self.currentField >= fieldBeforeVisual + 20 }
        pauseLive(message: nil)
        try wait("Post-editor request did not settle", seconds: 10) { !self.liveGate.inFlight }
        guard stereo.retired, stereo.armed, stereo.totals.retired == 3,
              audit.error == nil, stereo.problem == nil, audit.compared > comparedBeforeEditing,
              stereo.totals.accepted == UInt64(audit.compared),
              stereo.totals.pulled == stereo.totals.accepted, stereo.totals.discarded == 0,
              stereo.totals.padding == 0, screen.visualSelection == restoredSelection,
              screen.errors == 0, activeGeneration == workerGeneration else {
            throw CollectionError.protocolError("Post-editor settings or stereo readback failed")
        }
        print("PASS IE16 + MG-03D: field \(currentField), \(audit.compared) exact stereo frames across three graphs, paused edits silent, settings retained")
        if let pads = testPads {
            let atMenu = currentField
            pollPausePanel()
            pads[0].extendedGamepad?.buttonMenu.setValue(1)
            try wait("P1 Menu did not resume", seconds: 5) { self.currentField >= atMenu + 4 }
            guard panelTimer == nil, liveGate.running, stereo.ticket != nil, !portStatus.stringValue.contains("Menu = ESC") else {
                throw CollectionError.protocolError("Menu toggled twice or failed to start fresh audio")
            }
            pads[0].extendedGamepad?.buttonMenu.setValue(0)
            pauseLive(message: nil)
            try wait("Final pad request did not settle", seconds: 10) { !self.liveGate.inFlight }
            guard stereo.retired, stereo.totals.retired == 4, audit.error == nil,
                  stereo.totals.pulled == UInt64(audit.compared), stereo.totals.padding == 0,
                  screen.visualSelection == restoredSelection, !liveGate.running else {
                throw CollectionError.protocolError("Pad resume failed audio or mask verification")
            }
            print("PASS P1 Menu resume, \(audit.compared) exact stereo frames across four graphs, D14 profile retained")
        }
        stopSession()
        try wait("Worker stop did not finish", seconds: 15) { !self.busy && !self.active && !self.blocked }
        guard screen.drained,!screen.hasFrame,pauseOverlay.isHidden,panelTimer == nil,pauseState.phase == .hidden else{
            throw CollectionError.protocolError("Display or pause overlay did not drain/clear")
        }
        startReference()
        try wait("Reference restart did not finish",seconds:15){!self.busy && self.active}
        guard gamepads.mode == .keyboard, gamepads.last == (0, 0),
              stereo.retired, !stereo.armed, stereo.totals.accepted == 0,
              screen.generation != previousDisplay,!screen.hasFrame,pauseOverlay.isHidden,screen.visualSelection == .baseline,
              !screen.offer(Data(repeating:255,count:256000),field:1,generation:previousDisplay) else{
            throw CollectionError.protocolError("Stale renderer generation accepted after restart")
        }
        stopSession()
        try wait("Second stop did not finish",seconds:15){!self.busy && !self.active && !self.blocked}
        print("PASS actual live window GPU drain, black reset, worker restart and stale frame rejection")
    }

    func testStudioCards() -> Bool {
        guard !cover.isHidden, cover.cards.count == 3 else { return false }
        for i in [0,2,1] {
            cover.cards[i].performClick(nil)
            guard selection.indexOfSelectedItem == i, cover.cards[i].selected,
                  choose.isEnabled == (i == 1) else { return false }
        }
        return true
    }

    func testInitialState() -> Bool {
        !inputMode.isEnabled && gamepads.mode == .keyboard &&
            stereo.retired && !sound.isEnabled && !stereo.armed && selection.numberOfItems == 3 && selectedGame.id == "lotus2" &&
            choose.isEnabled && !start.isEnabled && !advance.isEnabled && !stopButton.isEnabled && browse.isEnabled && visualLibrary.isEnabled && !visualStudio.isEnabled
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
        let stereoHelp = NSMenuItem(title: "Live Stereo", action: #selector(CollectionWindow.openStereoHelp), keyEquivalent: "")
        stereoHelp.target = window
        menu.addItem(stereoHelp)
        let gamepadHelp = NSMenuItem(title: "Gamepads", action: #selector(CollectionWindow.openGamepadHelp), keyEquivalent: "")
        gamepadHelp.target = window
        menu.addItem(gamepadHelp)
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

/// Host-only library. The renderer never receives the view hierarchy.
private final class TrilogyCover: NSView {
    var pick: ((Int)->Void)?
    let heading = NSTextField(labelWithString:"")
    let detail = NSTextField(labelWithString:"")
    var cards = [InterfaceStudioCard]()
    override var isFlipped: Bool { true }
    override init(frame:NSRect) {
        super.init(frame:frame)
        heading.font = InterfaceDesignStudio.rounded(25)
        detail.font = .systemFont(ofSize:13,weight:.medium)
        detail.textColor = .secondaryLabelColor
        addSubview(heading)
        addSubview(detail)
        let colors:[NSColor] = [.systemTeal,InterfaceDesignStudio.rose,.systemBlue]
        for (i,g) in CatalogGame.entries.enumerated() {
            let item = InterfaceStudioCard(title:g.title,subtitle:"\(g.year)   ·   Amiga",symbol:["flag.fill","car.fill","map.fill"][i],color:colors[i])
            item.tag = i
            item.target = self
            item.action = #selector(selectCard(_:))
            cards.append(item)
            addSubview(item)
        }
    }
    required init?(coder:NSCoder) { fatalError() }
    @objc private func selectCard(_ item: NSButton) { pick?(item.tag) }
    func update(index:Int,enabled:Bool,subtitle:String) {
        heading.stringValue = subtitle
        detail.stringValue = CatalogGame.entries[index].title
        for item in cards {
            item.selected = item.tag == index
            item.setAccessibilityValue(item.selected ? 1 : 0)
            item.isEnabled = enabled
        }
    }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        let inset:CGFloat = 18
        let height = min(145,max(100,h-100))
        let top = max(10,(h-height-66)/2)
        heading.frame = NSRect(x:inset,y:top,width:max(0,w-36),height:32)
        detail.frame = NSRect(x:inset,y:top+34,width:max(0,w-36),height:20)
        let span = max(0,(w-2*inset-24)/3)
        for item in cards {
            item.frame = NSRect(x:inset+CGFloat(item.tag)*(span+12),y:top+66,width:span,height:height)
        }
    }
    override func draw(_ dirtyRect:NSRect) {
        NSColor.controlBackgroundColor.setFill()
        bounds.fill()
        NSColor.separatorColor.setStroke()
        NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:10,yRadius:10).stroke()
    }
}
