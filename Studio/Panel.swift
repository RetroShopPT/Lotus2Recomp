import AppKit
import GameController

func glyph(_ name: String, _ size: F, _ color: NSColor, _ frame: CGRect) {
  guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil),
    let image = base.withSymbolConfiguration(.init(pointSize: size, weight: .semibold)),
    let c = NSGraphicsContext.current?.cgContext
  else { return }
  let w = image.size.width
  let h = image.size.height
  let pos = CGRect(x: floor(frame.midX - w / 2), y: floor(frame.midY - h / 2), width: w, height: h)
  c.saveGState()
  c.beginTransparencyLayer(auxiliaryInfo: nil)
  image.draw(
    in: pos, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
  c.setBlendMode(.sourceIn)
  c.setFillColor(color.cgColor)
  c.fill(pos)
  c.endTransparencyLayer()
  c.restoreGState()
}

final class Control: NSButton {
  enum Kind { case tab, profile, play, link, icon }
  var kind: Kind = .link
  var callback: (() -> Void)?
  var accent: Int = 0xffffff
  var sf = ""
  var selected = false
  private var hot = false
  private var tracking: NSTrackingArea?
  override var isFlipped: Bool { true }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let t = tracking { removeTrackingArea(t) }
    let t = NSTrackingArea(
      rect: bounds, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect],
      owner: self, userInfo: nil)
    tracking = t
    addTrackingArea(t)
  }
  override func mouseEntered(with event: NSEvent) {
    hot = true
    needsDisplay = true
  }
  override func mouseExited(with event: NSEvent) {
    hot = false
    needsDisplay = true
  }
  override func resetCursorRects() {
    addCursorRect(bounds, cursor: isEnabled ? .pointingHand : .arrow)
  }
  @objc func clickMe() { callback?() }
  override func draw(_ dirtyRect: NSRect) {
    guard let c = NSGraphicsContext.current?.cgContext else { return }
    c.saveGState()
    if !isEnabled { c.setAlpha(0.48) }
    if isHighlighted { c.translateBy(x: 0, y: 1) }
    let b = bounds.insetBy(dx: 1.5, dy: 1.5)
    let lit = hot || isHighlighted
    let color = hue(
      kind == .play
        ? 0x091224 : selected ? accent : lit ? 0xffffff : kind == .profile ? 0xd4daef : 0xb9c2da)
    if kind == .play {
      let path = CGPath(roundedRect: b, cornerWidth: 12, cornerHeight: 12, transform: nil)
      fill(c, path, [lit ? 0xffffff : 0xe9ffff, accent, accent])
      studioBox(
        c, CGRect(x: b.minX + 12, y: b.minY, width: b.width - 24, height: 1), 0, 0xffffff, 0.65)
    } else if kind == .profile || selected || lit {
      studioBox(
        c, b, kind == .tab ? 8 : 10, selected ? accent : lit ? 0x2a344c : 0x192136,
        selected ? (lit ? 0.23 : 0.115) : 1)
      if kind == .profile {
        c.setLineWidth(selected ? 1.65 : 1)
        c.setStrokeColor(hue(selected ? accent : 0x33405c).cgColor)
        c.addPath(CGPath(roundedRect: b, cornerWidth: 10, cornerHeight: 10, transform: nil))
        c.strokePath()
      }
    }
    let font = NSFont.systemFont(
      ofSize: kind == .play ? 20 : kind == .profile ? 15 : 13,
      weight: kind == .play ? .black : kind == .profile || selected ? .bold : .semibold)
    let at: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: color, .kern: kind == .play ? 1.3 : 0,
    ]
    let label = title as NSString
    let size = label.size(withAttributes: at)
    let iconW: F = sf.isEmpty ? 0 : kind == .play ? 33 : 25
    let start = round((bounds.width - size.width - iconW) / 2)
    if !sf.isEmpty {
      let center = CGRect(
        x: title.isEmpty ? bounds.midX - 10 : start, y: 0, width: 20, height: bounds.height)
      glyph(sf, kind == .play ? 18 : kind == .profile || kind == .icon ? 16 : 14, color, center)
    }
    label.draw(
      at: CGPoint(x: start + iconW, y: round(bounds.midY - size.height / 2)), withAttributes: at)
    if kind == .play {
      glyph(
        "return", 13, hue(0x0d1525, 0.69),
        CGRect(x: bounds.width - 42, y: 0, width: 20, height: bounds.height))
    }
    c.restoreGState()
  }
}

final class Panel: NSView {
  let games: [Game]
  var index: Int, choice = 0, edition = 0
  var game: Game { games[index] }
  var time: F = 0
  var poster: CGImage!
  var targetURL: URL?
  var release = ""
  var controller = ""
  var paused = false
  var running = false
  var sample = false
  var opening = false
  let settings = UserDefaults(suiteName: "pt.retroshoppt.collection.preferences") ?? .standard
  var timer: Timer?
  var watch: Any?
  var since = ProcessInfo.processInfo.systemUptime
  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }
  override var isOpaque: Bool { true }
  init(_ list: [Game], _ start: Int) {
    games = list
    index = start
    super.init(frame: NSRect(x: 0, y: 0, width: 960, height: 600))
    paused =
      settings.bool(forKey: "freeze") || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    setAccessibilityLabel("Ultimate Collection")
  }
  required init?(coder: NSCoder) { fatalError() }
  func put(
    _ role: Control.Kind, _ name: String, _ sf: String, _ frame: CGRect, _ help: String,
    _ on: Bool = false, _ act: @escaping () -> Void
  ) {
    let v = Control(frame: frame)
    v.kind = role
    v.title = name
    v.sf = sf
    v.accent = game.accent
    v.selected = on
    v.setButtonType(.momentaryChange)
    v.isBordered = false
    v.focusRingType = .exterior
    v.setAccessibilityLabel(help + (on ? " · selecionado" : ""))
    v.toolTip = help
    v.action = #selector(Control.clickMe)
    v.target = v
    v.callback = act
    if role == .play {
      v.keyEquivalent = "\r"
      v.keyEquivalentModifierMask = []
    }
    addSubview(v)
  }
  func select(_ i: Int) {
    index = (i + games.count) % games.count
    choice = min(2, max(0, settings.integer(forKey: game.setting)))
    edition = game.key == "offroad" ? min(6, max(0, settings.integer(forKey: "edition"))) : 0
    poster = still(2) { c in plate(c, game) }
    refresh()
  }
  func refresh() {
    targetURL = game.resolve(settings: settings)
    running = NSRunningApplication.runningApplications(withBundleIdentifier: game.bundle).contains {
      !$0.isTerminated
    }
    if let url = targetURL, let info = Bundle(url: url)?.infoDictionary {
      let version = info["CFBundleShortVersionString"] as? String ?? "—"
      let build = info["CFBundleVersion"] as? String ?? ""
      release = String(
        ("v" + version + (build.isEmpty || build == version ? "" : "   /   BUILD " + build)).prefix(
          40))
    } else {
      release = "Selecionar aplicação"
    }
    controller = GCController.controllers().first?.vendorName ?? ""
    if sample {
      running = false
      controller = ""
      release = "ULTIMATE COLLECTION   /   macOS"
    }
    controls()
  }
  func controls() {
    subviews.forEach { $0.removeFromSuperview() }
    for i in games.indices {
      put(
        .tab, games[i].tab, "", CGRect(x: 339 + F(i) * 111, y: 12, width: 107, height: 36),
        games[i].name + "  ⌘" + String(i + 1), i == index
      ) { [weak self] in self?.select(i) }
    }
    put(
      .icon, "", paused ? "play.fill" : "pause.fill", CGRect(x: 836, y: 11, width: 39, height: 38),
      paused ? "Retomar animação" : "Pausar animação"
    ) { [weak self] in self?.pause() }
    put(
      .icon, "", "ellipsis.circle", CGRect(x: 886, y: 11, width: 39, height: 38),
      "Opções da aplicação"
    ) { [weak self] in self?.options() }
    for j in game.profiles.indices {
      let p = game.profiles[j]
      put(
        .profile, p.label, p.symbol, CGRect(x: 35 + F(j) * 192, y: 450, width: 182, height: 58),
        p.label + "   " + String(j + 1), choice == j
      ) { [weak self] in self?.pick(j) }
    }
    let available = targetURL != nil || sample || running
    let label = running ? "RETOMAR" : available ? "JOGAR" : "LOCALIZAR"
    put(
      .play, label, available ? "play.fill" : "folder.fill",
      CGRect(x: 648, y: 431, width: 277, height: 78), label + "  ↵"
    ) { [weak self] in self?.launch() }
    put(
      .link, "Gravações", "folder", CGRect(x: 22, y: 545, width: 133, height: 37),
      "Abrir gravações no Finder"
    ) { [weak self] in self?.saves() }
    put(
      .link, game.key == "offroad" ? editions[edition] : "Aplicação",
      game.key == "offroad" ? "square.stack" : "app",
      CGRect(x: 157, y: 545, width: 151, height: 37),
      game.key == "offroad"
        ? "Escolher edição · " + editions[edition] : "Mostrar aplicação no Finder"
    ) { [weak self] in self?.appAction() }
    put(
      .link, "Menu original", "arrow.up.forward.app",
      CGRect(x: 312, y: 545, width: 156, height: 37),
      "Abrir sem argumentos para aceder às opções do jogo"
    ) { [weak self] in self?.launch(original: true) }
    needsDisplay = true
  }
  func pick(_ j: Int) {
    choice = j
    if !sample { settings.set(j, forKey: game.setting) }
    controls()
  }
  func pause() {
    paused.toggle()
    if !sample { settings.set(paused, forKey: "freeze") }
    controls()
    motion()
  }
  func motion() {
    timer?.invalidate()
    timer = nil
    guard !opening, !paused, window?.isVisible == true,
      window?.occlusionState.contains(.visible) == true, NSApp.isActive
    else { return }
    since = ProcessInfo.processInfo.systemUptime
    let tick = Timer(timeInterval: 1.0 / 24, repeats: true) { [weak self] _ in
      guard let s = self else { return }
      let now = ProcessInfo.processInfo.systemUptime
      s.time += F(min(now - s.since, 0.1))
      s.since = now
      s.setNeedsDisplay(NSRect(x: 0, y: 60, width: 960, height: 340))
    }
    tick.tolerance = 0.005
    timer = tick
    RunLoop.main.add(tick, forMode: .common)
  }
  override func draw(_ dirtyRect: NSRect) {
    guard let c = NSGraphicsContext.current?.cgContext else { return }
    let k = game.accent
    let d = Ink(c: c)
    d.box(0, 0, 960, 600, 0x0b1020)
    if dirtyRect.minY < 60 {
      d.box(0, 0, 960, 60, 0x090d1a)
      for i in 0...2 {
        let x = F(100 + i * 9)
        d.poly([x, 39, x + 6, 39, x + 14, 21, x + 8, 21], k, 1 - F(i) * 0.23)
      }
      letters("ULTIMATE", 13, .black, hue(0xf6fbff), 139, 22, 0.7)
      letters("COLLECTION", 12, .bold, hue(0x98a7be), 218, 23, 0.5)
      d.box(315, 19, 1, 22, 0x28334b)
      d.box(808, 19, 1, 22, 0x28334b)
      if sample { for j in 0...2 { d.orb(F(21 + 20 * j), 30, 6, [0x48536d, 0x39435c]) } }
    }
    c.saveGState()
    c.translateBy(x: 0, y: 60)
    layerImage(c, poster)
    animateArt(c, game, time)
    letters(release, 13, .bold, mono: true, hue(0xffffff, 0.9), 73, 286, 1.1)
    c.restoreGState()
    if dirtyRect.maxY > 400 {
      letters(
        running ? "PERFIL NO PRÓXIMO ARRANQUE" : "PERFIL DE JOGO", 12, .bold, mono: true,
        hue(0xb1c3de), 38, 423, 1.35)
      d.box(36, 530, 888, 1, 0x28324a)
      d.box(155, 555, 1, 16, 0x303950)
      d.box(310, 555, 1, 16, 0x303950)
      let attached = !controller.isEmpty
      let desc = attached ? String(controller.prefix(32)) : "Teclado"
      let w = (desc as NSString).size(withAttributes: [
        .font: NSFont.systemFont(ofSize: 13, weight: .medium)
      ]).width
      glyph(
        attached ? "gamecontroller.fill" : "keyboard", 15, hue(attached ? k : 0x9caec9),
        CGRect(x: 893 - w, y: 546, width: 20, height: 34))
      letters(desc, 13, .medium, hue(0xb5c4db), 922 - w, 555)
    }
  }
}
