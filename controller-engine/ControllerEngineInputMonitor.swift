// Controller Engine Dev 12. Read-only diagnostics for a paused two-player host.
import AppKit

struct AmigaInputReading {
    struct Timing {
        let count: Int
        let median, p95, maximum: Double
        let superseded, discarded: UInt64
        var valid: Bool {
            (1...128).contains(count) && median.isFinite && p95.isFinite && maximum.isFinite &&
                0 <= median && median <= p95 && p95 <= maximum && maximum <= 1000
        }
    }
    let sample: AmigaControllerSample
    let x, y: Double?
    let timing: Timing?
    static func axis(_ value: Double?) -> Double? {
        guard let v = value, v.isFinite, (-1.0...1.0).contains(v) else { return nil }
        return v
    }

    // Work on a copy. Inspecting the sheet cannot claim or alter a slot.
    static func slots(_ samples: [AmigaControllerSample], session: AmigaMixedGameSession?) -> [AmigaControllerSample?] {
        if var selected = session { return selected.resolve(samples).map { $0?.sample } }
        return (0..<2).map { samples.indices.contains($0) ? samples[$0] : nil }
    }
}

private final class AmigaInputPlot: NSView {
    var accent = NSColor.systemTeal
    private var x: Double?, y: Double?
    func update(_ newX: Double?, _ newY: Double?) {
        guard x != newX || y != newY else { return }
        x = newX; y = newY
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 4, dy: 4)
        let middle = NSPoint(x: rect.midX, y: rect.midY)
        NSColor.black.withAlphaComponent(0.35).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 9, yRadius: 9).fill()
        let grid = NSBezierPath()
        for i in 0...4 {
            let px = rect.minX + CGFloat(i)*rect.width/4
            let py = rect.minY + CGFloat(i)*rect.height/4
            grid.move(to: NSPoint(x: px, y: rect.minY)); grid.line(to: NSPoint(x: px, y: rect.maxY))
            grid.move(to: NSPoint(x: rect.minX, y: py)); grid.line(to: NSPoint(x: rect.maxX, y: py))
        }
        NSColor.white.withAlphaComponent(0.11).setStroke()
        grid.stroke()
        NSColor.white.withAlphaComponent(0.27).setStroke()
        NSBezierPath(ovalIn: rect).stroke()
        let px = x.map { middle.x + CGFloat($0)*rect.width/2 }
        let py = y.map { middle.y + CGFloat($0)*rect.height/2 }
        accent.setStroke(); accent.setFill()
        let cross = NSBezierPath()
        if let px = px {
            cross.move(to: NSPoint(x: px,y: rect.minY)); cross.line(to: NSPoint(x: px,y: rect.maxY))
        }
        if let py = py {
            cross.move(to: NSPoint(x: rect.minX,y: py)); cross.line(to: NSPoint(x: rect.maxX,y: py))
        }
        cross.stroke()
        if let px = px, let py = py {
            NSBezierPath(ovalIn:NSMakeRect(px-4,py-4,8,8)).fill()
        }
    }
}

final class AmigaInputMonitorPanel: NSViewController {
    struct Host {
        let read: () -> [AmigaInputReading?]
        let reset: () -> Void
    }
    private final class Card {
        let title = NSTextField(labelWithString: "")
        let source = NSTextField(labelWithString: "")
        let plot = AmigaInputPlot()
        let x = NSTextField(labelWithString: "")
        let y = NSTextField(labelWithString: "")
        let dpad = NSTextField(labelWithString: "")
        let buttons = NSTextField(labelWithString: "")
        let total = NSTextField(labelWithString: "")
        let stats = NSTextField(labelWithString: "")
        let losses = NSTextField(labelWithString: "")
    }
    private let cards = [Card(),Card()]
    private let resetButton = NSButton()
    private let closeButton = NSButton()
    private let host: Host
    private let finish: () -> Void
    private let pt: Bool
    private var timer: Timer?
    private var ended = false
    init(host: Host, portuguese: Bool, finish: @escaping () -> Void) {
        self.host = host; self.pt = portuguese; self.finish = finish
        super.init(nibName:nil, bundle:nil)
    }
    required init?(coder: NSCoder) { fatalError("Programmatic interface") }
    private func tr(_ en: String, _ local: String) -> String { pt ? local : en }
    override func loadView() {
        let root = NSView(frame: NSMakeRect(0,0,690,524))
        root.appearance = NSAppearance(named:.darkAqua)
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor(srgbRed:0.038,green:0.055,blue:0.093,alpha:1).cgColor
        func field(_ parent: NSView, _ f: NSTextField, _ rect: NSRect, _ size: CGFloat,
                   _ style: NSFont.Weight = .regular, _ color: NSColor = .white, mono: Bool = false) {
            f.frame = rect
            f.font = mono ? .monospacedDigitSystemFont(ofSize:size,weight:style) : .systemFont(ofSize:size,weight:style)
            f.lineBreakMode = .byTruncatingTail
            f.textColor = color
            parent.addSubview(f)
        }
        let heading = NSTextField(labelWithString:tr("Input Monitor","Monitor de comandos"))
        field(root,heading,NSMakeRect(22,469,445,34),25,.bold)
        let badge = NSTextField(labelWithString:tr("LIVE INPUT   /   PAUSED","ENTRADA EM DIRETO   /   PAUSA"))
        badge.alignment = .right
        field(root,badge,NSMakeRect(396,476,271,20),12,.semibold,.lightGray)
        let accents = [NSColor(srgbRed:0.27,green:0.91,blue:0.97,alpha:1),
                       NSColor(srgbRed:1,green:0.52,blue:0.76,alpha:1)]
        for (i,c) in cards.enumerated() {
            let panel = NSView(frame:NSMakeRect(20 + CGFloat(i)*333,122,317,333))
            panel.wantsLayer = true
            panel.layer?.backgroundColor = accents[i].withAlphaComponent(0.07).cgColor
            panel.layer?.cornerRadius = 13
            panel.layer?.borderWidth = 1
            panel.layer?.borderColor = accents[i].withAlphaComponent(0.34).cgColor
            root.addSubview(panel)
            let player = NSTextField(labelWithString:"P\(i+1)")
            field(panel,player,NSMakeRect(16,292,40,26),20,.bold,accents[i])
            field(panel,c.title,NSMakeRect(56,293,245,23),16,.semibold)
            field(panel,c.source,NSMakeRect(17,269,282,19),12,.medium,.lightGray)
            c.plot.accent = accents[i]
            c.plot.frame = NSMakeRect(18,143,112,112)
            panel.addSubview(c.plot)
            field(panel,c.x,NSMakeRect(151,222,148,23),17,.medium,.white,mono:true)
            field(panel,c.y,NSMakeRect(151,193,148,23),17,.medium,.white,mono:true)
            field(panel,c.dpad,NSMakeRect(151,153,148,28),20,.semibold,accents[i])
            field(panel,c.buttons,NSMakeRect(17,111,284,21),13,.medium)
            field(panel,c.total,NSMakeRect(17,74,284,22),13,.semibold,accents[i])
            field(panel,c.stats,NSMakeRect(17,47,284,21),13,.medium,.white,mono:true)
            field(panel,c.losses,NSMakeRect(17,19,284,20),12,.regular,.lightGray)
        }
        let hint = NSTextField(labelWithString:tr("HID timing covers the last 128 digital changes sampled during play.",
                                                     "Os tempos HID abrangem as últimas 128 mudanças digitais lidas durante o jogo."))
        field(root,hint,NSMakeRect(22,87,650,21),13,.medium)
        let scope = NSTextField(labelWithString:tr("From the macOS callback to host input sampling. Display and USB transport are excluded.",
                                                      "Da receção no macOS à leitura pela aplicação. Exclui o transporte USB e o ecrã."))
        field(root,scope,NSMakeRect(22,66,650,20),12,.regular,.lightGray)
        resetButton.title = tr("Reset HID timing","Limpar tempos HID")
        resetButton.frame = NSMakeRect(14,15,190,34)
        resetButton.target = self; resetButton.action = #selector(resetTiming)
        closeButton.title = tr("Done","Fechar")
        closeButton.frame = NSMakeRect(535,15,140,34)
        closeButton.target = self; closeButton.action = #selector(done)
        closeButton.keyEquivalent = "\r"
        for b in [resetButton,closeButton] { b.bezelStyle = .rounded; root.addSubview(b) }
        view = root
        update()
    }
    override func viewDidAppear() {
        super.viewDidAppear()
        guard !ended, timer == nil else { return }
        let t = Timer(timeInterval:1.0/15,repeats:true) { [weak self] _ in
            guard let self = self, !self.ended, NSApp.isActive, self.view.window?.isKeyWindow == true else { return }
            self.update()
        }
        timer = t
        RunLoop.main.add(t,forMode:.common)
    }
    deinit { timer?.invalidate() }
    func invalidate() { ended = true; timer?.invalidate(); timer = nil }
    override func viewWillDisappear() { invalidate(); super.viewWillDisappear() }
    @objc private func resetTiming() {
        guard !ended, resetButton.isEnabled else { return }
        host.reset()
        update()
    }
    @objc private func done() {
        guard !ended else { return }
        invalidate()
        finish()
    }
    private func update() {
        let readings = host.read()
        resetButton.isEnabled = false
        for (i,c) in cards.enumerated() {
            let item = readings.indices.contains(i) ? readings[i] : nil
            let s = item?.sample
            let x = AmigaInputReading.axis(item?.x), y = AmigaInputReading.axis(item?.y)
            c.plot.update(x,y)
            c.title.stringValue = s?.name ?? tr("No controller","Sem comando")
            c.title.toolTip = c.title.stringValue
            c.source.stringValue = s.map { $0.gameController ? "GameController" :
                ($0.blissBoxPort.map { "GPA / Bliss-Box · USB \($0)" } ?? "Classic USB HID") } ?? "—"
            c.x.stringValue = "X   " + (x.map { String(format:"%+.3f",$0) } ?? "—")
            c.y.stringValue = "Y   " + (y.map { String(format:"%+.3f",$0) } ?? "—")
            let arrows = (0..<4).map { j in
                ((s?.directions ?? 0) & (1 << UInt32(j))) != 0 ? ["←","→","↑","↓"][j] : "·"
            }
            c.dpad.stringValue = arrows.joined(separator:"   ")
            let buttons = (s?.active ?? []).filter { $0 <= 64 }.sorted().map(String.init)
            c.buttons.stringValue = tr("Buttons   ","Botões   ") + (buttons.isEmpty ? "—" : buttons.joined(separator:"  "))
            c.buttons.toolTip = c.buttons.stringValue
            c.stats.toolTip = nil
            c.stats.stringValue = "—"
            c.losses.stringValue = ""
            guard let reading = item, !reading.sample.gameController, let t = reading.timing else {
                c.total.stringValue = s == nil ? "—" : tr("HID timing unavailable","Tempos HID indisponíveis")
                continue
            }
            resetButton.isEnabled = true
            c.losses.stringValue = tr("Superseded ","Substituídas ") + String(t.superseded) +
                tr("   ·   Discarded ","   ·   Descartadas ") + String(t.discarded)
            c.total.stringValue = t.count == 0 ? tr("Waiting for gameplay","A aguardar entradas em jogo") :
                tr("HID timing unavailable","Tempos HID indisponíveis")
            if t.valid {
                c.total.stringValue = "HID    ·    \(t.count) " + tr("samples","amostras")
                c.stats.stringValue = String(format:"P50 %.2f   P95 %.2f   Max %.2f ms",t.median,t.p95,t.maximum)
                c.stats.toolTip = c.stats.stringValue
            } else { c.stats.toolTip = nil }
        }
    }

    static func selfTest() {
        _ = NSApplication.shared
        let a = AmigaControllerSample(model:"HID:1234:0001",connection:"hid-1",name:"USB · Test 01",
            buttons:5,directions:6,gameController:false)
        let b = AmigaControllerSample(model:"GC:Pad",connection:"gc-2",name:"Pad · Test 02",
            buttons:UInt64(1)<<63,directions:1,gameController:true)
        let slot = AmigaMixedGameSession.Slot.make(a,identity:nil,profile:.defaults(for:a,hidFire:0))!
        let manual = AmigaMixedGameSession([nil,slot],confirmedDistinct:true)!
        precondition(AmigaInputReading.slots([a,b],session:nil) == [a,b])
        precondition(AmigaInputReading.slots([b,a],session:manual) == [nil,a])
        precondition(AmigaInputReading.slots([a,a],session:manual) == [nil,nil] && manual.slots[1] == slot)
        for pt in [false,true] {
            var resets = 0, closed = 0
            let data = AmigaInputReading.Timing(count:128,median:6.25,p95:14.81,maximum:16.44,superseded:2,discarded:1)
            var values: [AmigaInputReading?] = [
                .init(sample:a,x:0.38,y:0.59,timing:data),
                .init(sample:b,x:-0.68,y:-0.21,timing:nil)]
            let p = AmigaInputMonitorPanel(host:Host(read:{values},reset:{resets += 1}),portuguese:pt) { closed += 1 }
            _ = p.view
            precondition(p.cards[0].stats.stringValue.contains("14.81") && p.cards[1].stats.stringValue == "—")
            precondition(p.cards[1].buttons.stringValue.hasSuffix("64"))
            if pt, let path = ProcessInfo.processInfo.environment["CE12_DEMO_PNG"] {
                let demo = AmigaInputMonitorPanel(host:Host(read:{values},reset:{}),portuguese:true) {}
                let w = NSWindow(contentRect:demo.view.bounds,styleMask:.borderless,backing:.buffered,defer:false)
                w.isReleasedWhenClosed = false
                w.contentView = demo.view
                demo.view.layoutSubtreeIfNeeded()
                demo.view.displayIfNeeded()
                let rep = demo.view.bitmapImageRepForCachingDisplay(in:demo.view.bounds)!
                demo.view.cacheDisplay(in:demo.view.bounds,to:rep)
                try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path))
                w.contentView = nil
            }
            p.resetButton.performClick(nil)
            precondition(resets == 1)
            values = [.init(sample:a,x:.nan,y:2,timing:.init(count:0,median:0,p95:0,maximum:0,superseded:0,discarded:0))]
            p.update()
            precondition(p.cards[0].x.stringValue.contains("—") && p.cards[0].y.stringValue.contains("—"))
            precondition(p.cards[0].stats.stringValue == "—" && p.cards[1].buttons.stringValue.hasSuffix("—"))
            values = [nil,nil]; p.update()
            precondition(!p.resetButton.isEnabled)
            p.closeButton.performClick(nil); p.done()
            precondition(closed == 1)
        }
        print("PASS: Dev12 input monitor EN/PT, missing axes, timing, slot isolation, button 64, reset and one-shot close")
    }
}
