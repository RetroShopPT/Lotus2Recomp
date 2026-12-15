// Controller Engine Dev 11. Native, session-only two-player assignment sheet.
import AppKit

final class AmigaSmartAssignPanel: NSViewController {
    struct Host {
        let session: AmigaMixedGameSession?
        let sample: () -> [AmigaControllerSample]
        let identity: AmigaSmartAssign.Identity
        let suggest: AmigaSmartAssign.Suggest
        let family: (UInt8) -> String
        let apply: (AmigaMixedGameSession?) -> Bool
    }
    private let host: Host
    private let pt: Bool
    private let finish: (Bool) -> Void
    private var draft: AmigaSmartAssign
    private var automatic: Bool
    private var timer: Timer?
    private var ended = false
    private var stale = false
    private let message = NSTextField(labelWithString: "")
    private let mode = NSTextField(labelWithString: "")
    private let confirm = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let learn = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let accept = NSButton()
    private let auto = NSButton()
    private let cancel = NSButton()
    private final class Card {
        let player = NSTextField(labelWithString: "")
        let name = NSTextField(labelWithString: "")
        let detail = NSTextField(labelWithString: "")
        let mapping = NSTextField(labelWithString: "")
        let keys = ["←","→","↑","↓","Fire"].map { NSTextField(labelWithString: $0) }
        let choose = NSButton()
        let clear = NSButton()
    }
    private let cards = [Card(), Card()]
    private let colors = [NSColor(srgbRed: 0.26, green: 0.89, blue: 1, alpha: 1),
                          NSColor(srgbRed: 1, green: 0.51, blue: 0.78, alpha: 1)]
    init(host: Host, portuguese: Bool, finish: @escaping (Bool) -> Void) {
        self.host = host
        self.pt = portuguese
        self.finish = finish
        draft = AmigaSmartAssign(current: host.session)
        automatic = host.session == nil
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("Programmatic interface") }
    private func tr(_ en: String, _ local: String) -> String { pt ? local : en }
    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 660, height: 456))
        root.appearance = NSAppearance(named: .darkAqua)
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor(srgbRed: 0.045, green: 0.065, blue: 0.11, alpha: 1).cgColor
        func label(_ parent: NSView, _ field: NSTextField, _ rect: NSRect, _ size: CGFloat,
                   _ weight: NSFont.Weight = .regular, _ color: NSColor = .white) {
            field.frame = rect
            field.font = NSFont.systemFont(ofSize: size, weight: weight)
            field.textColor = color
            field.lineBreakMode = .byTruncatingTail
            parent.addSubview(field)
        }
        func button(_ parent: NSView, _ b: NSButton, _ title: String, _ action: Selector, _ rect: NSRect) {
            b.frame = rect
            b.title = title
            b.target = self
            b.action = action
            b.bezelStyle = .rounded
            parent.addSubview(b)
        }
        let heading = NSTextField(labelWithString: tr("Smart Assign", "Atribuir comandos"))
        label(root, heading, NSMakeRect(22,406,370,32), 23, .bold)
        label(root, mode, NSMakeRect(392,411,244,20), 12, .semibold)
        mode.alignment = .right
        for (i,c) in cards.enumerated() {
            let box = NSView(frame: NSMakeRect(20 + CGFloat(i)*318, 184, 302, 209))
            box.wantsLayer = true
            box.layer?.cornerRadius = 13
            box.layer?.backgroundColor = colors[i].withAlphaComponent(0.075).cgColor
            box.layer?.borderColor = colors[i].withAlphaComponent(0.46).cgColor
            box.layer?.borderWidth = 1
            root.addSubview(box)
            c.player.stringValue = "P\(i+1)"
            label(box, c.player, NSMakeRect(15,170,54,24), 19, .bold, colors[i])
            label(box, c.name, NSMakeRect(59,171,228,21), 15, .semibold)
            label(box, c.detail, NSMakeRect(15,144,272,18), 12, .regular, .lightGray)
            label(box, c.mapping, NSMakeRect(15,122,272,18), 12)
            for (j,key) in c.keys.enumerated() {
                key.alignment = .center
                key.wantsLayer = true
                key.layer?.cornerRadius = 6
                key.layer?.masksToBounds = true
                label(box, key, NSMakeRect(15+CGFloat(j)*51,79,j == 4 ? 68 : 43,28), 18, .bold)
            }
            c.choose.tag = i
            c.clear.tag = i
            button(box, c.choose, "", #selector(choose(_:)), NSMakeRect(8,17,177,34))
            button(box, c.clear, tr("Clear","Limpar"), #selector(clear(_:)), NSMakeRect(186,17,108,34))
        }
        label(root, message, NSMakeRect(22,145,618,25), 14, .semibold)
        learn.title = tr("Use the next identification button as Fire for this session",
                         "Usar o próximo botão de identificação como Fire nesta sessão")
        confirm.title = tr("I have checked the players and that each uses a different controller.",
                           "Confirmei os jogadores e que cada um usa um comando diferente.")
        for (i,box) in [learn,confirm].enumerated() {
            box.frame = NSMakeRect(22,111-CGFloat(i)*28,616,23)
            box.target = self
            box.action = #selector(toggled(_:))
            root.addSubview(box)
        }
        button(root, auto, tr("Automatic order","Ordem automática"), #selector(useAuto), NSMakeRect(14,17,189,34))
        button(root, cancel, tr("Cancel","Cancelar"), #selector(discard), NSMakeRect(400,17,113,34))
        cancel.keyEquivalent = "\u{1b}"
        button(root, accept, tr("Apply","Aplicar"), #selector(apply), NSMakeRect(513,17,136,34))
        accept.keyEquivalent = "\r"
        view = root
        update(host.sample())
    }
    override func viewDidAppear() {
        super.viewDidAppear()
        guard timer == nil, !ended else { return }
        let t = Timer(timeInterval: 1.0/30, repeats: true) { [weak self] _ in
            guard let self = self, !self.ended else { return }
            if self.view.window?.isKeyWindow != true || !NSApp.isActive {
                if self.draft.listening != nil { self.draft.stop(); self.confirm.state = .off; self.update([]) }
                return
            }
            self.poll()
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }
    override func viewWillDisappear() { invalidate(); super.viewWillDisappear() }
    deinit { timer?.invalidate() }
    func invalidate() { ended = true; timer?.invalidate(); timer = nil }
    private func poll() {
        let samples = host.sample()
        let previous = draft.slots
        let listening = draft.listening
        draft.observe(samples, identity: host.identity, suggest: host.suggest)
        if previous != draft.slots { confirm.state = .off }
        if listening != nil && draft.listening == nil && draft.feedback == .captured {
            learn.state = .off
        }
        update(samples)
    }
    @objc private func choose(_ sender: NSButton) {
        guard !ended else { return }
        automatic = false
        confirm.state = .off
        if draft.listening == sender.tag { draft.stop() }
        else { draft.listen(sender.tag, bindFire: learn.state == .on) }
        update(host.sample())
    }
    @objc private func clear(_ sender: NSButton) {
        draft.clear(sender.tag)
        confirm.state = .off
        update(host.sample())
    }
    @objc private func toggled(_ sender: NSButton) { update(host.sample()) }
    @objc private func useAuto() {
        automatic = true
        draft = AmigaSmartAssign()
        confirm.state = .off
        learn.state = .off
        update(host.sample())
    }
    @objc private func discard() {
        guard !ended else { return }
        invalidate()
        finish(false)
    }
    @objc private func apply() {
        guard !ended, !stale else { return }
        var result: AmigaMixedGameSession?
        if !automatic {
            result = draft.review(confirmed: confirm.state == .on, sample: host.sample, identity: host.identity)
            guard result != nil else { confirm.state = .off; update(host.sample()); return }
        }
        guard host.apply(result) else { stale = true; update([]); return }
        invalidate()
        finish(true)
    }
    private var prompt: String {
        if stale { return tr("Session changed. Cancel and reopen.", "A sessão mudou. Cancela e volta a abrir.") }
        if automatic { return tr("Automatic follows the device order. Choose a player to pin a controller.",
                                 "A ordem automática segue os dispositivos. Escolhe um jogador para fixar o comando.") }
        switch draft.feedback {
        case .idle: return tr("Choose a player, or check the assignment and apply.", "Escolhe um jogador ou confirma a atribuição e aplica.")
        case .release: return tr("Release all buttons and directions.", "Solta todos os botões e direções.")
        case .press: return tr("Press one button on the chosen controller.", "Prime um botão no comando pretendido.")
        case .hold: return tr("Hold briefly…", "Mantém premido um instante…")
        case .conflict: return tr("Ambiguous input. Release everything and retry.", "Entrada ambígua. Solta tudo e tenta novamente.")
        case .unavailable: return tr("Controller or adapter status unavailable. Check the connection.", "Comando ou estado do adaptador indisponível. Verifica a ligação.")
        case .duplicate: return tr("Already assigned. Release and use another controller.", "Já atribuído. Solta o botão e usa outro comando.")
        case .captured: return tr("Check the indicators, release all controls and confirm.", "Verifica os indicadores, solta os comandos e confirma.")
        case .changed: return tr("Controller changed. Choose the affected player again.", "O comando mudou. Volta a escolher o jogador afetado.")
        case .busy: return tr("Release the selected controllers before applying.", "Solta os comandos selecionados antes de aplicar.")
        }
    }
    private func update(_ samples: [AmigaControllerSample]) {
        let any = draft.slots.contains { $0 != nil }
        mode.stringValue = automatic ? tr("AUTOMATIC", "AUTOMÁTICO") : tr("SESSION ONLY", "APENAS NESTA SESSÃO")
        message.stringValue = prompt
        message.toolTip = message.stringValue
        confirm.isEnabled = !automatic && any && draft.listening == nil && !stale
        learn.isEnabled = draft.listening == nil && !stale
        accept.isEnabled = !stale && (automatic || (confirm.isEnabled && confirm.state == .on))
        for (i,c) in cards.enumerated() {
            let slot = draft.slots[i]
            let sample = slot.flatMap { draft.unique($0, in: samples) }
            c.clear.isEnabled = slot != nil
            c.choose.title = draft.listening == i ? tr("Stop","Parar") : tr("Choose P", "Escolher P") + "\(i+1)"
            c.name.stringValue = sample?.name ?? (automatic ? tr("Automatic","Automático") : tr("Unassigned","Por atribuir"))
            c.detail.stringValue = sample.map { $0.gameController ? "GameController" : $0.model } ?? "—"
            c.mapping.stringValue = "—"
            if let slot = slot {
                let key = slot.scope.diagnostic
                if let type = key.device.controllerType, let major = key.device.firmwareMajor,
                   let minor = key.device.firmwareMinor {
                    c.name.stringValue = host.family(type)
                    c.detail.stringValue = String(format: "GPA / BB  P%d   •   FW %d.%02d   •   %02X / %02X",
                                                  sample?.blissBoxPort ?? 0, Int(major), Int(minor), Int(type), Int(key.modeFlags))
                }
                let buttons = [4,9].flatMap { slot.profile.bindings[$0].sources }
                let codes = buttons.map { $0 == 0 ? tr("Any","Qualquer") : "#\($0)" }
                c.mapping.stringValue = "Fire   " + (codes.isEmpty ? "—" : codes.joined(separator: "  "))
            }
            for field in [c.name,c.detail,c.mapping] { field.toolTip = field.stringValue }
            for (j,key) in c.keys.enumerated() {
                let lit: Bool
                if let s = sample, let profile = slot?.profile {
                    lit = [j,j+5].contains { profile.bindings[$0].sources.contains(where: s.pressed) }
                } else { lit = false }
                key.textColor = lit ? .black : .lightGray
                key.layer?.backgroundColor = (lit ? colors[i] : NSColor.white.withAlphaComponent(0.09)).cgColor
                key.setAccessibilityValue(lit ? tr("Pressed","Premido") : tr("Released","Solto"))
            }
        }
    }

    // Exercise actual controls without opening a device, changing defaults or showing a window.
    static func selfTest() {
        _ = NSApplication.shared
        for pt in [false,true] {
            var buttons: UInt64 = 0
            var saved: AmigaMixedGameSession?
            var commits = 0, finishes = 0
            let sample: () -> [AmigaControllerSample] = {
                [.init(model:"GC:Pad",connection:"gc-1",name:"Twin",buttons:buttons,directions:0,gameController:true)]
            }
            let host = Host(session:nil, sample:sample, identity:{ _ in preconditionFailure() },
                suggest:{ s,_ in .defaults(for:s,hidFire:0) }, family:{ _ in "Unknown" },
                apply:{ saved = $0; commits += 1; return true })
            let panel = Self(host:host, portuguese:pt) { if $0 { finishes += 1 } }
            _ = panel.view
            func click(_ b: NSButton) { precondition(b.isEnabled); b.performClick(nil) }
            click(panel.learn)
            click(panel.cards[1].choose)
            panel.poll(); panel.poll()
            buttons = 8; panel.poll(); panel.poll()
            precondition(panel.cards[1].mapping.stringValue.contains("#4") && !panel.accept.isEnabled)
            buttons = 0; panel.poll(); click(panel.confirm); click(panel.accept)
            precondition(commits == 1 && finishes == 1 && saved?.slots[0] == nil && saved?.slots[1] != nil)
            panel.apply()
            precondition(commits == 1)
            let other = Self(host:host, portuguese:pt) { precondition(!$0) }
            _ = other.view
            click(other.cards[0].choose); click(other.auto); click(other.cancel)
            precondition(commits == 1)
        }
        print("PASS: Dev11 Smart Assign EN/PT-PT, real AppKit buttons, P2-only Fire, one-shot Apply and Cancel")
    }
}
