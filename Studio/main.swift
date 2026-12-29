import AppKit
import GameController
import UniformTypeIdentifiers

let editions = [
  "Arcade", "Track Pak", "SNES · EUA", "SNES · Europa", "SNES · Japão", "NES · EUA", "NES · Europa",
]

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
  func appAction() {
    if game.key == "offroad" {
      let menu = NSMenu()
      for i in editions.indices {
        let item = menu.addItem(
          withTitle: editions[i], action: #selector(setEdition(_:)), keyEquivalent: "")
        item.tag = i
        item.target = self
        item.state = i == edition ? .on : .off
      }
      menu.popUp(positioning: nil, at: CGPoint(x: 167, y: 552), in: self)
    } else {
      reveal()
    }
  }
  @objc func setEdition(_ item: NSMenuItem) {
    applyEdition(item.tag)
  }
  func applyEdition(_ i: Int) {
    edition = i
    if !sample { settings.set(edition, forKey: "edition") }
    controls()
  }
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
        "Ultimate Collection · 0.1",
        "Studio para Apple Silicon\n\n⌘1 a ⌘4   Escolher jogo\n1 a 3   Escolher perfil\nSetas   Mudar jogo ou perfil\nEspaço   Pausar animação\nReturn   Jogar\n\nComando compatível\n← →   Jogo     ↑ ↓   Perfil\nA   Jogar     X   Edição do Off Road\n\nMenu original abre o jogo sem aplicar o perfil."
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
        if e.modifierFlags.contains(.command) && (1...4).contains(digit) {
          s.select(digit - 1)
          return nil
        }
        if (1...3).contains(digit) {
          s.pick(digit - 1)
          return nil
        }
      }
      switch e.keyCode {
      case 123: s.select(s.index - 1)
      case 124: s.select(s.index + 1)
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
    let games = try readGames()
    let key = Bundle.main.object(forInfoDictionaryKey: "UCGame") as? String
    guard let start = games.firstIndex(where: { $0.key == key }) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    let args = CommandLine.arguments
    panel = Panel(games, start)
    if let i = args.firstIndex(of: "--render"), i + 1 < args.count {
      panel.sample = true
      let folder = URL(fileURLWithPath: args[i + 1])
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      for j in games.indices {
        panel.select(j)
        panel.choice = 0
        panel.paused = false
        panel.edition = 0
        panel.controls()
        let rep = panel.bitmapImageRepForCachingDisplay(in: panel.bounds)!
        panel.cacheDisplay(in: panel.bounds, to: rep)
        try savePNG(rep, folder.appendingPathComponent(games[j].key + ".png"))
        let square = dockIcon(games[j])
        try savePNG(
          NSBitmapImageRep(cgImage: square),
          folder.appendingPathComponent(games[j].key + "-icon.png"))
      }
      exit(0)
    }
    let menu = NSMenu()
    let item = menu.addItem(withTitle: "Studio", action: nil, keyEquivalent: "")
    let m = NSMenu()
    item.submenu = m
    m.addItem(
      withTitle: "Ocultar Ultimate Collection", action: #selector(NSApplication.hide(_:)),
      keyEquivalent: "h")
    m.addItem(
      withTitle: "Sair de Ultimate Collection", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    NSApp.mainMenu = menu
    window = NSWindow(
      contentRect: panel.bounds,
      styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
      defer: false)
    window.title = "Ultimate Collection"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.appearance = NSAppearance(named: .darkAqua)
    window.isMovableByWindowBackground = true
    window.delegate = self
    window.isReleasedWhenClosed = false
    window.contentView = panel
    panel.select(start)
    if args.contains("--check") {
      try testLibrary(games, start)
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

func testLibrary(_ games: [Game], _ index: Int) throws {
  let fm = FileManager.default
  let fake = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? fm.removeItem(at: fake) }
  for g in games {
    precondition(g.resolve(home: fake, lookup: false) == nil && g.saveFolder(home: fake) == nil)
    let s = fake.appendingPathComponent("Library/Application Support/" + g.support)
    try fm.createDirectory(at: s, withIntermediateDirectories: true)
    precondition(g.saveFolder(home: fake)?.path == s.path)
    precondition(!g.accepts(Bundle.main.bundleURL))
    let actual = g.resolve()
    if let url = actual { precondition(g.accepts(url)) }
    print(g.key, actual == nil ? "missing" : "available")
  }
  for i in 0...6 {
    for p in 0...2 {
      precondition(
        games[3].arguments(p, edition: i) == ["--edition-index", String(i), ["5", "4", "1"][p]])
    }
  }
  let root = fake.appendingPathComponent("Library/CodexBuilds/DonPachi-v0.19.2")
  let rom = root.appendingPathComponent("source/rom/donpachi.zip")
  try fm.createDirectory(at: rom.deletingLastPathComponent(), withIntermediateDirectories: true)
  let destination = root.appendingPathComponent("staging/DonPachi.app")
  func caveArgs(_ original: Bool = false) -> [String] {
    games[2].launchArguments(
      0, edition: 0, destination: destination, original: original, home: fake)
  }
  precondition(caveArgs() == ["--arcade-timing"])
  try Data([0]).write(to: rom)
  precondition(caveArgs() == ["--arcade-timing", "--rom", rom.resolvingSymlinksInPath().path])
  precondition(caveArgs(true).isEmpty)
  try Data([1]).write(
    to: fake.appendingPathComponent("Library/Application Support/DonPachi/donpachi_usa.dat"))
  precondition(caveArgs() == ["--arcade-timing"])
  print("PASS", games[index].key, "identity, resolver, profiles, edition matrix")
}

// Use the real window hierarchy, including the transparent title bar, off screen.
func testWindow(_ panel: Panel) throws {
  guard let frame = panel.superview else { throw CocoaError(.coderInvalidValue) }
  let start = panel.index
  for i in panel.games.indices {
    panel.select(i)
    for item in panel.subviews {
      let pt = panel.convert(CGPoint(x: item.frame.midX, y: item.frame.midY), to: frame)
      guard frame.hitTest(pt) === item else {
        print("Hit test failed", panel.game.key, item.toolTip ?? "button")
        throw CocoaError(.coderInvalidValue)
      }
    }
  }
  panel.select(start)
  print("PASS 52 window hit tests")
}

func testPanel(_ panel: Panel) {
  panel.sample = true
  for i in panel.games.indices {
    panel.select(i)
    precondition(panel.index == i && panel.subviews.count == 13)
    let art1 = still(1) { animateArt($0, panel.game, 0) }
    let art2 = still(1) { animateArt($0, panel.game, 0.5) }
    precondition(!CFEqual(art1.dataProvider!.data!, art2.dataProvider!.data!))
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
    precondition(panel.index == (i + 1) % 4)
    panel.navigate(.left)
    precondition(panel.index == i)
    let old = panel.paused
    panel.pause()
    precondition(panel.paused != old && panel.timer == nil)
  }
  panel.applyEdition(0)
  for i in 1...7 {
    panel.navigate(.edition)
    precondition(panel.edition == i % 7)
  }
  print("PASS buttons, navigation, animation, pause and edition cycle")
}

let app = NSApplication.shared
let delegate = Studio()
app.delegate = delegate
app.setActivationPolicy(
  CommandLine.arguments.contains("--render") || CommandLine.arguments.contains("--check")
    ? .prohibited : .regular)
app.run()
