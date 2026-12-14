import Foundation

/// A host reports the pause boundary; the overlay never runs, stops or
/// resumes guest work. Each request is scoped to the current session.
struct InterfacePauseState: Equatable {
    enum Phase: Equatable { case hidden, settling, paused }
    private(set) var phase: Phase = .hidden
    private(set) var generation: UInt64?
    mutating func request(generation: UInt64, inFlight: Bool) {
        guard generation != 0 else { return }
        self.generation = generation
        phase = inFlight ? .settling : .paused
    }
    mutating func settle(generation: UInt64) {
        guard self.generation == generation, phase == .settling else { return }
        phase = .paused
    }
    func mayResume(generation: UInt64, inFlight: Bool) -> Bool {
        self.generation == generation && phase == .paused && !inFlight
    }
    mutating func clear() { phase = .hidden; generation = nil }
}

struct InterfacePauseCopy {
    let title: String
    let hint: String
    static func text(_ phase: InterfacePauseState.Phase, language: InterfaceLanguage) -> Self {
        let settling = phase == .settling
        switch language {
        case .english: return .init(title: settling ? "PAUSING…" : "PAUSED", hint: settling ? "Finishing current frame" : "Press Escape to resume")
        case .portuguese: return .init(title: settling ? "A PAUSAR…" : "PAUSA", hint: settling ? "A concluir o fotograma atual" : "Carrega em Escape para continuar")
        case .spanish: return .init(title: settling ? "PAUSANDO…" : "PAUSA", hint: settling ? "Terminando el fotograma actual" : "Pulsa Escape para continuar")
        case .french: return .init(title: settling ? "PAUSE EN COURS…" : "PAUSE", hint: settling ? "Fin de l’image en cours" : "Échap pour reprendre")
        case .italian: return .init(title: settling ? "IN PAUSA…" : "PAUSA", hint: settling ? "Completamento del fotogramma" : "Premi Esc per riprendere")
        case .german: return .init(title: settling ? "PAUSIERT GLEICH…" : "PAUSE", hint: settling ? "Aktuelles Bild wird beendet" : "Esc drücken zum Fortsetzen")
        case .japanese: return .init(title: settling ? "一時停止中…" : "一時停止", hint: settling ? "現在のフレームを処理中" : "Esc キーで再開")
        }
    }
}

#if canImport(AppKit)
import AppKit

/// Passive AppKit OSD. Place above the game's presentation view, not inside
/// its drawable or guest raster. No monitor, timer, audio or input ownership.
final class InterfacePauseOverlay: NSView {
    private(set) var state = InterfacePauseState()
    private var language: InterfaceLanguage = .english
    private var gameTitle = ""
    override var isOpaque: Bool { false }
    override var isFlipped: Bool { true }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        isHidden = true
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }
    required init?(coder: NSCoder) { fatalError("Use init(frame:)") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    func update(_ state: InterfacePauseState, language: InterfaceLanguage, gameTitle: String) {
        self.state = state; self.language = language
        self.gameTitle = String(gameTitle.prefix(64))
        isHidden = state.phase == .hidden
        let text = InterfacePauseCopy.text(state.phase,language:language)
        setAccessibilityLabel(isHidden ? nil : "\(text.title). \(text.hint)")
        needsDisplay = true
    }
    private func color(_ r: CGFloat,_ g: CGFloat,_ b: CGFloat,_ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed:r,green:g,blue:b,alpha:a)
    }
    private func centered(_ string: String, in rect: NSRect, font: NSFont, ink: NSColor) {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        (string as NSString).draw(in:rect,withAttributes:[.font:font,.foregroundColor:ink,.paragraphStyle:style])
    }
    override func draw(_ dirtyRect: NSRect) {
        guard state.phase != .hidden,bounds.width >= 120,bounds.height >= 90 else { return }
        let b = bounds
        color(0.01,0.012,0.04,0.66).setFill(); b.fill()
        let w = min(460,max(100,b.width-28)), h = min(190,max(82,b.height-20))
        let card = NSRect(x:b.midX-w/2,y:b.midY-h/2,width:w,height:h)
        let path = NSBezierPath(roundedRect:card,xRadius:10,yRadius:10)
        NSGradient(starting:color(0.055,0.09,0.19,0.98),ending:color(0.105,0.035,0.18,0.98))?.draw(in:path,angle:90)
        color(0.30,0.76,0.95,0.85).setStroke();path.lineWidth=1;path.stroke()
        // Static copper-inspired accent bars; no animated timer or flashing.
        let colors = [color(0.14,0.65,0.97),color(0.33,0.48,1),color(0.67,0.24,0.94),color(0.94,0.32,0.68),color(1,0.62,0.23)]
        let span = max(0,w-32)/CGFloat(colors.count)
        for (i,c) in colors.enumerated() {
            c.setFill()
            NSRect(x:card.minX+16+CGFloat(i)*span,y:card.minY+8,width:span,height:3).fill()
        }
        let compact = h<135
        let titleFont = NSFont.monospacedSystemFont(ofSize:min(compact ? 19 : 34, max(14,w/13)),weight:.heavy)
        let hintFont = NSFont.systemFont(ofSize:compact ? 11 : 14,weight:.medium)
        let copy = InterfacePauseCopy.text(state.phase,language:language)
        if !compact {
            centered(gameTitle.uppercased(),in:NSRect(x:card.minX+12,y:card.minY+20,width:w-24,height:18),
                     font:.monospacedSystemFont(ofSize:11,weight:.semibold),ink:color(0.55,0.78,1))
        }
        let barY=card.minY+(compact ? 15 : 45)
        for dx in [-9.0,2.0] {
            color(0.38,0.82,1).setFill()
            NSBezierPath(roundedRect:NSRect(x:card.midX+dx,y:barY,width:7,height:compact ? 12 : 23),xRadius:1.5,yRadius:1.5).fill()
        }
        let titleY=card.minY+(compact ? 32 : 76)
        centered(copy.title,in:NSRect(x:card.minX+8,y:titleY,width:w-16,height:compact ? 25 : 45),
                 font:titleFont,ink:color(0.95,0.97,1))
        let hintY=card.minY+(compact ? 58 : 131)
        centered(copy.hint,in:NSRect(x:card.minX+8,y:hintY,width:w-16,height:max(18,h-hintY+card.minY-8)),
                 font:hintFont,ink:color(0.75,0.88,1))
    }
}
#endif
