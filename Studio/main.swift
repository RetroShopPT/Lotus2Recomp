import AppKit
import GameController
import UniformTypeIdentifiers

extension Panel {
  func alert(_ title: String, _ message: String) {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = message
    a.addButton(withTitle: "OK")
    if let w = window { a.beginSheetModal(for: w) }
  }
  func choose() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = false
    panel.canChooseFiles = true
    panel.allowedContentTypes = [.applicationBundle]
    panel.prompt = "Escolher"
    panel.message = "Seleciona " + game.name + " para macOS."
    guard panel.runModal() == .OK, let url = panel.url else { return }
    guard game.accepts(url) else {
      alert(
        "Aplicação incompatível", "A aplicação selecionada não corresponde a " + game.name + ".")
      return
    }
    settings.set(url.path, forKey: game.location)
    refresh()
  }
  func appAction() { reveal() }
  func reveal() {
    if let u = targetURL { NSWorkspace.shared.activateFileViewerSelecting([u]) } else { choose() }
  }
  func saves() {
    if let u = game.saveFolder() {
      NSWorkspace.shared.open(u)
    } else {
      alert("Sem gravações", "Abre o jogo e guarda uma partida para criar o perfil.")
    }
  }
  func options() {
    let menu = NSMenu()
    for (i, t) in [
      "Escolher aplicação…", "Mostrar aplicação no Finder", "Usar deteção automática",
      "Sobre o launcher",
    ].enumerated() {
      if i == 3 { menu.addItem(.separator()) }
      let item = menu.addItem(withTitle: t, action: #selector(option(_:)), keyEquivalent: "")
      item.tag = i
      item.target = self
    }
    menu.popUp(positioning: nil, at: CGPoint(x: 762, y: 52), in: self)
  }
  @objc func option(_ item: NSMenuItem) {
    switch item.tag {
    case 0: choose()
    case 1: reveal()
    case 2:
      settings.removeObject(forKey: game.location)
      refresh()
    default:
      alert(
        "Lotus 2 Studio · 0.4",
        "Studio para Apple Silicon\n\n1 a 3   Escolher perfil\nSetas   Mudar perfil\nEspaço   Pausar animação\nReturn   Jogar\n\nComando compatível\n← → ↑ ↓   Perfil\nA   Jogar\n\nMenu original abre o jogo sem aplicar o perfil."
      )
    }
  }
  func launch(original: Bool = false) {
    guard !sample, !opening else { return }
    if let app = NSRunningApplication.runningApplications(withBundleIdentifier: game.bundle).first(
      where: { !$0.isTerminated })
    {
      if app.activate(options: [.activateAllWindows]) {
        NSApp.terminate(nil)
      } else {
        alert("Não foi possível retomar", "Seleciona o jogo na Dock.")
      }
      return
    }
    guard let u = targetURL, game.accepts(u) else {
      choose()
      return
    }
    opening = true
    let arguments = game.launchArguments(
      choice, edition: edition, destination: u, original: original)
    let expected = game.bundle
    timer?.invalidate()
    openGame(u, arguments: arguments) { app, error in
      DispatchQueue.main.async {
        if let a = app, a.bundleIdentifier == expected && error == nil {
          NSApp.terminate(nil)
        } else {
          self.opening = false
          self.alert(
            "Não foi possível abrir o jogo",
            error?.localizedDescription ?? "Confirma a aplicação selecionada.")
          self.motion()
        }
      }
    }
  }
  func listen() {
    watch = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let s = self, s.window?.isKeyWindow == true, s.window?.attachedSheet == nil, !s.opening
      else { return e }
      if let digit = Int(e.charactersIgnoringModifiers ?? "") {
        if e.modifierFlags.contains(.command) { return e }
        if (1...3).contains(digit) {
          s.pick(digit - 1)
          return nil
        }
      }
      switch e.keyCode {
      case 123: s.navigate(.left)
      case 124: s.navigate(.right)
      case 125: s.navigate(.down)
      case 126: s.navigate(.up)
      case 49: s.pause()
      case 36, 76: s.launch()
      case 53: s.window?.performClose(nil)
      default: return e
      }
      return nil
    }
    for name in [
      NSNotification.Name.GCControllerDidConnect, NSNotification.Name.GCControllerDidDisconnect,
    ] {
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
        [weak self] _ in self?.connectPads()
      }
    }
  }
}

func savePNG(_ rep: NSBitmapImageRep, _ url: URL) throws {
  guard let bytes = rep.representation(using: .png, properties: [:]) else {
    throw CocoaError(.fileWriteUnknown)
  }
  try bytes.write(to: url, options: .atomic)
}

final class Studio: NSObject, NSApplicationDelegate, NSWindowDelegate {
  var window: NSWindow!
  var panel: Panel!
  func applicationDidFinishLaunching(_ note: Notification) {
    do { try setup() } catch {
      fputs("Studio: \(error)\n", stderr)
      exit(1)
    }
  }
  func setup() throws {
    let game = try readGame()
    let args = CommandLine.arguments
    panel = Panel(game)
    if let i = args.firstIndex(of: "--render"), i + 1 < args.count {
      panel.prepare(true)
      panel.paused = false
      let folder = URL(fileURLWithPath: args[i + 1])
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      func capture(_ path: String) throws {
        panel.needsDisplay = true
        let image = panel.bitmapImageRepForCachingDisplay(in: panel.bounds)!
        panel.cacheDisplay(in: panel.bounds, to: image)
        try savePNG(image, folder.appendingPathComponent(path + ".png"))
      }
      panel.time = 1
      try capture(game.key)
      try savePNG(
        NSBitmapImageRep(cgImage: dockIcon(game)),
        folder.appendingPathComponent(game.key + "-icon.png"))
      if args.contains("--profiles") {
        panel.time = 1.35
        panel.changeMotion(true)
        for index in 0..<3 {
          panel.pick(index)
          try capture("profile-\(index + 1)")
        }
        panel.pick(0)
        panel.changeMotion(false)
      }
      let tour = args.contains("--tour")
      if tour || args.contains("--frames") {
        for n in 0..<(tour ? 180 : 72) {
          try autoreleasepool {
            panel.time = F(n) / 30
            if n == (tour ? 60 : 36) { panel.pick(1) }
            if n == (tour ? 120 : 54) { panel.pick(2) }
            try capture(String(format: "frame%03d", n))
          }
        }
      }
      exit(0)
    }
    let menu = NSMenu()
    let item = menu.addItem(withTitle: "Studio", action: nil, keyEquivalent: "")
    let m = NSMenu()
    item.submenu = m
    m.addItem(
      withTitle: "Ocultar Lotus 2 Studio", action: #selector(NSApplication.hide(_:)),
      keyEquivalent: "h")
    m.addItem(
      withTitle: "Sair de Lotus 2 Studio", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    NSApp.mainMenu = menu
    window = NSWindow(
      contentRect: panel.bounds,
      styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
      defer: false)
    window.title = "Lotus 2 Studio"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.appearance = NSAppearance(named: .darkAqua)
    window.isMovableByWindowBackground = true
    window.delegate = self
    window.isReleasedWhenClosed = false
    window.contentView = panel
    panel.prepare(args.contains("--check"))
    if args.contains("--check") {
      try testLibrary(game)
      window.contentView?.superview?.layoutSubtreeIfNeeded()
      try testWindow(panel)
      testPanel(panel)
      exit(0)
    }
    panel.listen()
    panel.connectPads()
    window.center()
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    panel.motion()
  }
  func windowDidChangeOcclusionState(_ notification: Notification) { panel?.motion() }
  func applicationDidBecomeActive(_ notification: Notification) {
    panel?.refresh()
    panel?.motion()
  }
  func applicationDidResignActive(_ notification: Notification) { panel?.timer?.invalidate() }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

func testLibrary(_ g: Game) throws {
  let fm = FileManager.default
  let fake = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? fm.removeItem(at: fake) }
  do {
    precondition(g.resolve(home: fake, lookup: false) == nil && g.saveFolder(home: fake) == nil)
    let s = fake.appendingPathComponent("Library/Application Support/" + g.support)
    try fm.createDirectory(at: s, withIntermediateDirectories: true)
    precondition(g.saveFolder(home: fake)?.path == s.path)
    precondition(!g.accepts(Bundle.main.bundleURL))
    let actual = g.resolve()
    if let url = actual { precondition(g.accepts(url)) }
    print(g.key, actual == nil ? "missing" : "available")
  }
  print("PASS", g.key, "identity, resolver, profiles")
}

// Use the real window hierarchy, including the transparent title bar, off screen.
func testWindow(_ panel: Panel) throws {
  guard let frame = panel.superview else { throw CocoaError(.coderInvalidValue) }
  do {
    for item in panel.subviews {
      let pt = panel.convert(CGPoint(x: item.frame.midX, y: item.frame.midY), to: frame)
      guard frame.hitTest(pt) === item else {
        print("Hit test failed", panel.game.key, item.toolTip ?? "button")
        throw CocoaError(.coderInvalidValue)
      }
    }
  }
  print("PASS", panel.subviews.count, "window hit tests")
}

func testPanel(_ panel: Panel) {
  panel.sample = true
  do {
    precondition(panel.subviews.count == 9)
    panel.paused = false
    func bitmap(_ t: F) -> CFData {
      panel.time = t
      return still(1) { c in
        c.translateBy(x: 0, y: -60)
        panel.drawBanner(c)
      }.dataProvider!.data!
    }
    let tile = panel.renderer.image(time: 1, arrival: 1, boost: 0)
    precondition(tile.width == 320 && tile.height == 114 && !tile.shouldInterpolate)
    let entry = bitmap(0.1)
    let settled = bitmap(1)
    precondition(!CFEqual(entry, settled))
    precondition(CFEqual(settled, bitmap(1)))
    precondition(!CFEqual(settled, bitmap(1.25)))
    panel.time = 1
    panel.pick(1)
    let middle = bitmap(1.09)
    precondition(panel.cursor > 0 && panel.cursor < 1)
    let end = bitmap(1.5)
    precondition(!CFEqual(middle, end) && panel.cursor == 1)
    for j in 0..<3 {
      let controls = panel.subviews.compactMap { $0 as? Control }
      let buttons = controls.filter { $0.kind == .profile }
      precondition(buttons.count == 3)
      buttons[j].performClick(nil)
      precondition(panel.choice == j)
    }
    panel.navigate(.down)
    precondition(panel.choice == 0)
    panel.navigate(.up)
    precondition(panel.choice == 2)
    panel.navigate(.right)
    precondition(panel.choice == 0)
    panel.navigate(.left)
    precondition(panel.choice == 2)
    panel.pause()
    precondition(panel.paused && panel.timer == nil && panel.progress == 1)
    // Keep the frame, title, version, controls and play clock fixed. Compare
    // only the playfield so button highlighting cannot pass this test.
    func field(_ j: Int) -> Data {
      panel.pick(j)
      precondition(panel.progress == 1 && panel.timer == nil)
      let data = bitmap(1.35) as Data
      var result = Data()
      for y in 0..<340 {
        let offset = (y * 960 + 510) * 4
        result.append(data[offset..<(offset + 450 * 4)])
      }
      return result
    }
    let frames = (0..<3).map(field)
    precondition(Set(frames).count == 3)
    precondition(field(0) == frames[0])
    panel.changeMotion(false)
    panel.pick(1)
    panel.time += 0.12
    panel.pick(2)
    _ = bitmap(1.59)
    panel.changeMotion(true)
    precondition(field(2) == frames[2])
    ProfilePreview.check()
    print("PASS three distinct paused previews, repeat selection and interrupted wipe")
  }
  print("PASS buttons, navigation, entrance, profile transition and pause")
}

let app = NSApplication.shared
let delegate = Studio()
app.delegate = delegate
app.setActivationPolicy(
  CommandLine.arguments.contains("--render") || CommandLine.arguments.contains("--check")
    ? .prohibited : .regular)
app.run()
