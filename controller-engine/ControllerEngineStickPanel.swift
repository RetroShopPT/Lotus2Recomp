// Controller Engine Dev 13. Native, paused calibration with explicit per-player apply.
import AppKit

extension AmigaInputReading {
    var pair: AmigaAxisPair? {
        guard let x = x, let y = y else { return nil }
        return AmigaAxisPair(x,y)
    }
}

private final class AmigaStickPlot: NSView {
    var accent = NSColor.systemTeal
    var raw: AmigaAxisPair?, preview: AmigaAxisPair?
    var peaks: [Double] = []
    var center: AmigaAxisPair?
    override func draw(_ dirtyRect: NSRect) {
        let c = NSPoint(x:bounds.midX,y:bounds.midY)
        let r = min(c.x,c.y)-22
        func point(_ x: Double,_ y: Double) -> NSPoint {
            NSPoint(x:c.x+CGFloat(x)*r,y:c.y+CGFloat(y)*r)
        }
        func dot(_ p:NSPoint, _ size:CGFloat) -> NSBezierPath {
            NSBezierPath(ovalIn:NSRect(x:p.x-size,y:p.y-size,width:size*2,height:size*2))
        }
        let white = NSColor.white
        NSColor.black.withAlphaComponent(0.30).setFill()
        NSBezierPath(roundedRect:bounds,xRadius:14,yRadius:14).fill()
        white.withAlphaComponent(0.10).setStroke()
        for i in 1...4 { dot(c,r*CGFloat(i)/4).stroke() }
        for i in 0..<8 {
            let a = Double(i)*Double.pi/4
            let ray = NSBezierPath()
            ray.move(to:c); ray.line(to:point(cos(a),sin(a)))
            white.withAlphaComponent(i%2==0 ? 0.26:0.11).setStroke()
            ray.stroke()
            let angle = CGFloat(i*45)
            let arc = NSBezierPath()
            arc.appendArc(withCenter:c,radius:r+9,startAngle:angle-20,endAngle:angle+20)
            arc.lineWidth = 6; arc.lineCapStyle = .round
            let hit = peaks.indices.contains(i) && peaks[i]>=0.60
            (hit ? accent:white.withAlphaComponent(0.15)).setStroke()
            arc.stroke()
            if hit {
                let mark = NSBezierPath()
                mark.move(to:point(0.91*cos(a),0.91*sin(a)))
                mark.line(to:point(cos(a),sin(a)))
                mark.lineWidth = 2; mark.stroke()
            }
        }
        if let m = center {
            white.withAlphaComponent(0.6).setStroke()
            let cross = NSBezierPath()
            cross.move(to:point(m.x-0.045,m.y)); cross.line(to:point(m.x+0.045,m.y))
            cross.move(to:point(m.x,m.y-0.045)); cross.line(to:point(m.x,m.y+0.045)); cross.stroke()
        }
        if let p = preview {
            let pos = point(p.x,p.y)
            let line = NSBezierPath()
            line.move(to:c); line.line(to:pos)
            accent.withAlphaComponent(0.6).setStroke()
            line.lineWidth = 2; line.stroke()
            accent.withAlphaComponent(0.18).setFill(); dot(pos,16).fill()
            accent.setFill(); dot(pos,7).fill()
        }
        if let p = raw {
            white.setStroke()
            let outline = dot(point(p.x,p.y),10)
            outline.lineWidth = 2; outline.stroke()
        }
    }
}

final class AmigaStickPanel: NSViewController {
    struct Host {
        let read: () -> [AmigaInputReading?]
        let profiles: () -> [AmigaStickCorrection?]
        let apply: (Int,AmigaStickCorrection) -> Bool
        let remove: (Int) -> Void
    }
    private let host: Host, pt: Bool, finish: () -> Void
    private var clock = { ProcessInfo.processInfo.systemUptime }
    private var trial = AmigaStickTrial()
    private var timer: Timer?, ended = false, denied = false
    private var player: Int { selector.selectedSegment == 1 ? 1:0 }
    private let selector = NSSegmentedControl()
    private let plot = AmigaStickPlot()
    private let start = NSButton(), reset = NSButton(), apply = NSButton(), close = NSButton()
    private let slider = NSSlider()
    private let titleField = NSTextField(labelWithString:""), device = NSTextField(labelWithString:"")
    private let prompt = NSTextField(labelWithString:""), stage = NSTextField(labelWithString:"")
    private let input = NSTextField(labelWithString:""), output = NSTextField(labelWithString:"")
    private let center = NSTextField(labelWithString:""), coverage = NSTextField(labelWithString:"")
    private let zone = NSTextField(labelWithString:""), hint = NSTextField(labelWithString:"")
    private var aqua: NSColor { NSColor(srgbRed:0.24,green:0.94,blue:0.86,alpha:1) }
    private var pink: NSColor { NSColor(srgbRed:1,green:0.53,blue:0.77,alpha:1) }
    private var muted: NSColor { NSColor(srgbRed:0.67,green:0.74,blue:0.83,alpha:1) }
    private func tr(_ en:String,_ translated:String) -> String { pt ? translated:en }
    init(host:Host,portuguese:Bool,finish:@escaping () -> Void) {
        self.host = host; pt = portuguese; self.finish = finish
        super.init(nibName:nil,bundle:nil)
    }
    required init?(coder:NSCoder) { fatalError() }
    override func loadView() {
        let root = NSView(frame:NSRect(x:0,y:0,width:704,height:520))
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor(srgbRed:0.052,green:0.072,blue:0.115,alpha:1).cgColor
        root.appearance = NSAppearance(named:.darkAqua)
        view = root
        func add(_ v:NSView,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) {
            v.frame = NSRect(x:x,y:y,width:w,height:h)
            root.addSubview(v)
        }
        func label(_ f:NSTextField,_ s:String,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ size:CGFloat,
                   _ color:NSColor,_ mono:Bool = false) {
            f.stringValue = s
            f.font = mono ? .monospacedSystemFont(ofSize:size,weight:.medium):.systemFont(ofSize:size,weight:.semibold)
            f.textColor = color; f.lineBreakMode = .byTruncatingTail
            f.maximumNumberOfLines = 1
            add(f,x,y,w,ceil(size*1.35)+2)
        }
        func tag(_ s:String,_ y:CGFloat) {
            label(NSTextField(labelWithString:""),s,358,y,310,11,muted,true)
        }
        func button(_ b:NSButton,_ title:String,_ action:Selector,_ x:CGFloat,_ width:CGFloat) {
            b.bezelStyle = .rounded; b.title = title; b.target = self; b.action = action
            add(b,x,10,width,36)
        }
        label(titleField,tr("Stick calibration","Calibrar analógico"),24,465,470,24,.white)
        label(device,"",25,441,650,13,muted,true)
        selector.segmentCount = 2; selector.trackingMode = .selectOne
        for i in 0..<2 { selector.setLabel("P\(i+1)",forSegment:i); selector.setWidth(67,forSegment:i) }
        selector.selectedSegment = 0; selector.target = self; selector.action = #selector(selectPlayer)
        add(selector,531,470,151,30)
        let card = NSView()
        card.wantsLayer = true; card.layer?.cornerRadius = 14
        card.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.05).cgColor
        add(card,336,125,344,298)
        add(plot,24,125,298,298)
        tag(tr("RAW   ○","LEITURA   ○"),382)
        label(input,"",358,352,310,19,.white,true)
        tag(tr("CORRECTED   ●","CORREÇÃO   ●"),315)
        label(output,"",358,285,310,19,aqua,true)
        tag(tr("MEASURED CENTER","CENTRO MEDIDO"),248)
        label(center,"",358,222,310,16,.white,true)
        label(NSTextField(labelWithString:""),tr("Dead zone","Zona morta"),358,179,187,14,muted)
        label(zone,"",595,179,65,14,.white,true); zone.alignment = .right
        slider.minValue = 3; slider.maxValue = 35; slider.doubleValue = 10
        slider.isContinuous = true; slider.target = self; slider.action = #selector(slide)
        slider.setAccessibilityLabel(tr("Dead zone in percent","Zona morta em percentagem"))
        add(slider,356,140,306,30)
        label(stage,"",25,94,462,13,aqua,true)
        label(coverage,"",485,94,194,13,muted,true); coverage.alignment = .right
        label(prompt,"",25,71,655,14,.white)
        label(hint,tr("Session only. Switching players discards an unfinished test.",
                      "Só nesta sessão. Mudar de jogador cancela o teste em curso."),25,49,655,12,muted)
        button(start,tr("Start","Iniciar"),#selector(begin),17,140)
        button(reset,tr("Reset","Repor"),#selector(clear),160,115)
        button(apply,tr("Apply","Aplicar"),#selector(commit),449,115)
        button(close,tr("Done","Fechar"),#selector(done),566,120)
        close.keyEquivalent = "\u{1b}"
        update()
    }
    override func viewDidAppear() {
        super.viewDidAppear()
        guard !ended, timer == nil else { return }
        let t = Timer(timeInterval:1.0/30,repeats:true) { [weak self] _ in
            guard let self = self else { return }
            self.update(focused:NSApp.isActive && self.view.window?.isKeyWindow == true)
        }
        timer = t
        RunLoop.main.add(t,forMode:.common)
    }
    deinit { timer?.invalidate() }
    func invalidate() {
        ended = true; timer?.invalidate(); timer = nil; trial.interrupt()
    }
    override func viewWillDisappear() { invalidate(); super.viewWillDisappear() }
    @objc private func done() {
        guard !ended else { return }
        invalidate(); finish()
    }
    @objc private func selectPlayer() {
        trial = AmigaStickTrial(); denied = false; update()
    }
    private func current() -> AmigaInputReading? {
        let data = host.read()
        return data.indices.contains(player) ? data[player]:nil
    }
    @objc private func begin() {
        guard !ended, let s = current(), s.pair != nil else { return }
        denied = false
        trial.begin(s.sample)
        update()
    }
    @objc private func clear() {
        guard !ended else { return }
        host.remove(player); selectPlayer()
    }
    @objc private func slide() {
        guard !ended, trial.result != nil else { return }
        trial.setDeadZone(slider.doubleValue.rounded()/100)
        update()
    }
    @objc private func commit() {
        guard !ended else { return }
        update()
        guard apply.isEnabled, let value = trial.result else { return }
        if host.apply(player,value) { selectPlayer() }
        else { denied = true; update() }
    }
    private func update(focused:Bool = true) {
        guard !ended else { return }
        let reading = focused ? current():nil, raw = reading?.pair
        let profiles = host.profiles()
        let saved = profiles.indices.contains(player) ? profiles[player]:nil
        if focused { trial.observe(reading?.sample,axes:raw,at:clock()) }
        else { trial.interrupt() }
        let result = trial.result
        let active = trial.active ? result:saved
        let preview = raw.flatMap { active?.adjusted($0) }
        let accent = player == 0 ? aqua:pink
        stage.textColor = accent; output.textColor = accent
        plot.accent = accent; plot.raw = raw; plot.preview = preview
        plot.peaks = trial.capture.sectorPeaks
        let measured = trial.capture.center ?? active.flatMap { AmigaAxisPair($0.horizontal.center,$0.vertical.center) }
        plot.center = measured; plot.needsDisplay = true
        func axes(_ p: AmigaAxisPair?) -> String {
            guard let p = p else { return "—" }
            return String(format:"X %+.3f   Y %+.3f",p.x,p.y)
        }
        device.stringValue = "P\(player+1)   /   " + (reading?.sample.name ?? tr("No controller","Sem comando"))
        device.toolTip = device.stringValue
        input.stringValue = axes(raw); output.stringValue = axes(preview); center.stringValue = axes(measured)
        let dz = active?.horizontal.deadZone ?? trial.deadZone
        slider.isEnabled = result != nil; slider.doubleValue = (dz*100).rounded()
        zone.stringValue = String(format:"%.0f %%",dz*100)
        start.isEnabled = focused && raw != nil
        start.title = trial.phase == .idle ? tr("Start","Iniciar"):tr("Restart","Recomeçar")
        reset.isEnabled = focused && (saved != nil || trial.phase != .idle)
        apply.isEnabled = raw.flatMap { result?.atRest($0) } == true && reading?.sample.buttons == 0 &&
                          reading?.sample.directions == 0
        let count = trial.capture.coveredSectors
        coverage.stringValue = trial.active ? "\(count) / 8  " + tr("SECTORS","SETORES"):""
        let message: (String,String)
        if !focused { message = (tr("PAUSED","EM PAUSA"),tr("Return to the calibration window.","Volta à janela de calibração.")) }
        else if raw == nil {
            message = (tr("WAITING FOR X/Y","À ESPERA DE X/Y"),
                       tr("Connect a stick and move both axes. Check the player assignment.",
                          "Liga um comando e move os dois eixos. Confirma a atribuição do jogador."))
        } else {
            switch trial.phase {
            case .idle:
                if saved == nil {
                    message = (tr("READY TO START","PRONTO A INICIAR"),
                               tr("Release the stick, then choose Start.","Larga o analógico e escolhe Iniciar."))
                } else {
                    message = (tr("APPLIED","APLICADO"),
                               tr("Move the stick to check the response. Reset restores the default.",
                                  "Move o analógico para testar. Repor recupera a resposta original."))
                }
            case .center:
                message = (tr("01   CENTER","01   CENTRO"),tr("Leave the stick at rest.","Mantém o analógico em repouso."))
            case .sweep:
                message = (tr("02   FULL RANGE","02   CURSO COMPLETO"),
                           tr("Slowly trace a full circle along the outer edge.","Faz um círculo devagar, junto ao limite do curso."))
            case .release:
                message = (tr("03   RETURN","03   REGRESSO"),tr("Release the stick and wait.","Larga o analógico e aguarda."))
            case .ready:
                let status = denied ? tr("CHECK ASSIGNMENT","VERIFICA A ATRIBUIÇÃO"):tr("04   REVIEW","04   PRÉ-VISUALIZAÇÃO")
                let guide = denied ? tr("Check Smart Assign and the connection, then try again.",
                                       "Confirma a ligação e a atribuição do comando e volta a tentar.") :
                            tr("Test the dead zone. Release all controls before you apply.",
                               "Testa a zona morta. Larga todos os controlos antes de aplicar.")
                message = (status,guide)
            case .unstable:
                message = (tr("UNSTABLE CENTER","CENTRO INSTÁVEL"),
                           tr("Release the stick and restart.","Larga o analógico e recomeça."))
            case .interrupted:
                message = (tr("TEST INTERRUPTED","TESTE INTERROMPIDO"),
                           tr("Check the connection and restart.","Confirma a ligação e recomeça."))
            }
        }
        stage.stringValue = message.0; prompt.stringValue = message.1
    }

    static func selfTest() {
        _ = NSApplication.shared
        for pt in [false,true] {
            var now = 0.0, closed = 0, allow = false, calls = 0
            var slots = AmigaStickSession()
            func reading(_ i:Int, _ x:Double,_ y:Double,_ buttons:UInt64=0) -> AmigaInputReading {
                let s = AmigaControllerSample(model:i==0 ? "HID:1234:0001":"GC:Demo",
                    connection:"Demo-\(i)",name:i==0 ? "USB HID   ·   DEMO":"GameController   ·   DEMO",
                    buttons:buttons,directions:0,gameController:i==1)
                return .init(sample:s,x:x,y:y,timing:nil)
            }
            var values: [AmigaInputReading?] = [nil,nil]
            let host = Host(read:{values},profiles:{slots.profiles},apply:{ i,value in
                calls += 1
                guard allow,let r = values[i], let pair = r.pair else { return false }
                return slots.apply(value,player:i,sample:r.sample,axes:pair,verifiedSlot:nil)
            },remove:{slots.remove($0)})
            let p = AmigaStickPanel(host:host,portuguese:pt) { closed += 1 }
            p.clock = { now }
            _ = p.view
            precondition(!p.start.isEnabled && !p.apply.isEnabled)
            let w = NSWindow(contentRect:p.view.bounds,styleMask:.borderless,backing:.buffered,defer:false)
            w.isReleasedWhenClosed = false; w.contentView = p.view
            for index in 0..<2 {
                p.selector.selectedSegment = index; p.selectPlayer()
                func tick(_ x:Double = 0.07,_ y:Double = -0.035,_ buttons:UInt64=0) {
                    now += 1.0/30; values[index] = reading(index,x,y,buttons); p.update()
                }
                tick(); p.start.performClick(nil); p.update(focused:false)
                precondition(p.trial.phase == .interrupted && !p.apply.isEnabled)
                tick(); p.start.performClick(nil)
                for _ in 0..<19 { tick() }
                for j in 0..<8 {
                    let a = Double(j)*Double.pi/4
                    tick(0.07+0.80*cos(a),-0.035+0.77*sin(a))
                }
                for _ in 0..<14 { tick() }
                precondition(p.apply.isEnabled && p.slider.isEnabled)
                p.slider.doubleValue = Double(12+index); p.slide()
                tick(0.07,-0.035,1); precondition(!p.apply.isEnabled)
                tick(0.40,0.61); precondition(!p.apply.isEnabled)
                if pt && index==0, let path = ProcessInfo.processInfo.environment["CE13_DEMO_PNG"] {
                    p.view.layoutSubtreeIfNeeded(); p.view.displayIfNeeded()
                    let rep = p.view.bitmapImageRepForCachingDisplay(in:p.view.bounds)!
                    p.view.cacheDisplay(in:p.view.bounds,to:rep)
                    try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path))
                }
                tick(); allow = false; p.apply.performClick(nil)
                precondition(p.denied && slots.profiles[index] == nil)
                allow = true; p.apply.performClick(nil)
                precondition(slots.profiles[index]?.horizontal.deadZone == Double(12+index)/100)
                precondition(!p.apply.isEnabled && p.reset.isEnabled)
            }
            p.reset.performClick(nil)
            precondition(slots.profiles[0] != nil && slots.profiles[1] == nil && calls == 4)
            p.start.performClick(nil); values[1] = nil; p.update()
            precondition(!p.start.isEnabled && p.trial.phase == .interrupted)
            p.close.performClick(nil); p.done()
            precondition(closed == 1 && p.timer == nil)
            w.contentView = nil
        }
        print("PASS: Dev13 native EN/PT calibration, both players, release gate, rejected apply, reset, focus and disconnect")
    }
}
