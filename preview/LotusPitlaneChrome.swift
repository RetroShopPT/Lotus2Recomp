import Cocoa

// Original, game-specific branding. No artwork or pixels from the Amiga game.
private final class PitlaneHeaderSurface:NSView {
    var theme=InterfaceTheme.motorsport {didSet{needsDisplay=true}}
    private var palette:InterfacePalette{theme.palette}
    private func color(_ rgb:UInt32)->NSColor {NSColor(srgbRed:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)}
    override func draw(_ dirtyRect:NSRect){
        let base=color(palette.sidebar),accent=color(palette.accent)
        base.setFill();NSBezierPath(roundedRect:bounds,xRadius:10,yRadius:10).fill()
        NSGraphicsContext.saveGraphicsState();defer{NSGraphicsContext.restoreGraphicsState()}
        NSBezierPath(roundedRect:bounds,xRadius:10,yRadius:10).addClip()
        if theme == .demoscene,let context=NSGraphicsContext.current?.cgContext {
            InterfaceDemosceneFX.gradient(context,rect:bounds,colors:[0x0B0B23,0x251A52,0x101C43],locations:[0,0.48,1])
            // Restrained stars and a wireframe horizon behind the typography.
            for i in 0..<72 {
                let x=CGFloat((i*137+17)%1139)/1139*bounds.width
                let y=CGFloat((i*47+11)%79)/79*(bounds.height-8)+4
                color(i%4==0 ? 0xFB72D7:0x84E7FF).withAlphaComponent(i%5==0 ? 0.45:0.19).setFill()
                NSBezierPath(rect:NSRect(x:x,y:y,width:i%7==0 ? 1.5:0.75,height:1)).fill()
            }
            let horizon=NSBezierPath();let vx=bounds.midX+100
            for i in -5...5 {horizon.move(to:NSPoint(x:vx+CGFloat(i)*14,y:25));horizon.line(to:NSPoint(x:vx+CGFloat(i)*85,y:4))}
            for y in [CGFloat(5),9,15,24] {horizon.move(to:NSPoint(x:bounds.midX-150,y:y));horizon.line(to:NSPoint(x:bounds.midX+260,y:y))}
            color(0x4F8CF5).withAlphaComponent(0.13).setStroke();horizon.lineWidth=0.6;horizon.stroke()
            let colors=InterfaceDemosceneFX.copper
            for (i,rgb) in colors.enumerated(){
                let x=bounds.width*CGFloat(i)/CGFloat(colors.count),end=bounds.width*CGFloat(i+1)/CGFloat(colors.count)
                let band=CGRect(x:x,y:0,width:end-x,height:4)
                context.saveGState();context.clip(to:band)
                InterfaceDemosceneFX.gradient(context,rect:band,colors:[0x251432,rgb,0xDFF7FF],locations:[0,0.44,1])
                context.restoreGState()
            }
            color(0x33DEFF).withAlphaComponent(0.45).setFill();NSBezierPath(rect:NSRect(x:0,y:0,width:2,height:bounds.height)).fill()
            return
        }
        // Static, low-contrast motorsport diagonals; no animation over gameplay.
        for i in 0..<4 {
            let x=bounds.width-260+CGFloat(i)*28
            let p=NSBezierPath();p.move(to:NSPoint(x:x,y:0));p.line(to:NSPoint(x:x+12,y:0));p.line(to:NSPoint(x:x+58,y:bounds.height));p.line(to:NSPoint(x:x+46,y:bounds.height));p.close()
            accent.withAlphaComponent(0.055).setFill();p.fill()
        }
        accent.setFill();NSBezierPath(rect:NSRect(x:0,y:0,width:4,height:bounds.height)).fill()
        accent.withAlphaComponent(0.35).setFill();NSBezierPath(rect:NSRect(x:0,y:0,width:bounds.width,height:1)).fill()
    }
}

/// The game's window chrome only. All controls retain the original host actions.
final class LotusPitlaneChrome {
    let header=NSView(), toolbar=NSStackView(), footer=NSStackView()
    let status=NSTextField(labelWithString:"Starting…"), picture=NSTextField(labelWithString:"")
    private let surface=PitlaneHeaderSurface()
    private let reel=InterfaceDemoReelView()
    private let brand=InterfaceChromeWordmark("LOTUS II"), eyebrow=NSTextField(labelWithString:"ULTIMATE  /  AMIGA 1991")
    private let kit=NSTextField(labelWithString:"AMIGARECOMPKIT"), version=NSTextField(labelWithString:"")
    private let help=NSTextField(labelWithString:"F1 Quick  ·  Esc Pause  ·  ⌘, Studio")
    private let backend=NSTextField(labelWithString:"")
    private let pause:NSButton,buttons:[NSButton]
    private weak var root:NSView?
    private(set) var theme:InterfaceTheme
    private static func color(_ rgb:UInt32)->NSColor {NSColor(srgbRed:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)}
    static func button(_ title:String,symbol:String,target:AnyObject?,action:Selector?)->NSButton {
        let b=NSButton(title:title,target:target,action:action)
        b.image=NSImage(systemSymbolName:symbol,accessibilityDescription:title);b.imagePosition = .imageLeading
        b.bezelStyle = .rounded;b.controlSize = .regular;b.font=NSFont.systemFont(ofSize:13,weight:.medium)
        b.refusesFirstResponder=true;b.setAccessibilityLabel(title)
        return b
    }
    init(root:NSView,theme:InterfaceTheme,build:String,backendTitle:String,buttons:[NSButton],pause:NSButton){
        self.root=root;self.theme=theme;self.buttons=buttons;self.pause=pause
        version.stringValue=build;backend.stringValue=backendTitle
        for t in [eyebrow,kit,version,backend,help]{t.font=NSFont.monospacedSystemFont(ofSize:10,weight:.semibold)}
        status.font=NSFont.systemFont(ofSize:12,weight:.semibold);picture.font=NSFont.systemFont(ofSize:11,weight:.medium)
        for t in [status,picture,backend,help,kit,version,eyebrow]{t.lineBreakMode = .byTruncatingTail;t.maximumNumberOfLines=1}
        status.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        picture.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        help.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        let left=NSStackView(views:[eyebrow,brand]);left.orientation = .vertical;left.alignment = .leading;left.spacing = -1
        let right=NSStackView(views:[kit,version]);right.orientation = .vertical;right.alignment = .trailing;right.spacing=5
        kit.font=NSFont(name:"AvenirNext-HeavyItalic",size:15) ?? .systemFont(ofSize:15,weight:.heavy)
        for v in [surface,reel,left,right]{v.translatesAutoresizingMaskIntoConstraints=false;header.addSubview(v)}
        NSLayoutConstraint.activate([surface.leadingAnchor.constraint(equalTo:header.leadingAnchor),surface.trailingAnchor.constraint(equalTo:header.trailingAnchor),surface.topAnchor.constraint(equalTo:header.topAnchor),surface.bottomAnchor.constraint(equalTo:header.bottomAnchor),reel.leadingAnchor.constraint(equalTo:header.leadingAnchor),reel.trailingAnchor.constraint(equalTo:header.trailingAnchor),reel.topAnchor.constraint(equalTo:header.topAnchor),reel.bottomAnchor.constraint(equalTo:header.bottomAnchor),left.leadingAnchor.constraint(equalTo:header.leadingAnchor,constant:18),left.topAnchor.constraint(equalTo:header.topAnchor,constant:3),left.bottomAnchor.constraint(lessThanOrEqualTo:header.bottomAnchor,constant:-20),right.trailingAnchor.constraint(equalTo:header.trailingAnchor,constant:-17),right.centerYAnchor.constraint(equalTo:left.centerYAnchor),right.bottomAnchor.constraint(lessThanOrEqualTo:header.bottomAnchor,constant:-20),right.leadingAnchor.constraint(greaterThanOrEqualTo:left.trailingAnchor,constant:16)])
        header.heightAnchor.constraint(equalToConstant:84).isActive=true
        toolbar.orientation = .horizontal;toolbar.alignment = .centerY;toolbar.spacing=8
        for b in buttons{toolbar.addArrangedSubview(b)}
        toolbar.addArrangedSubview(NSView());toolbar.addArrangedSubview(backend)
        toolbar.heightAnchor.constraint(equalToConstant:32).isActive=true
        footer.orientation = .horizontal;footer.alignment = .centerY;footer.spacing=10
        footer.edgeInsets=NSEdgeInsets(top:3,left:9,bottom:3,right:9)
        footer.wantsLayer=true;footer.layer?.cornerRadius=6
        for v in [status,NSView(),help,picture]{footer.addArrangedSubview(v)}
        footer.heightAnchor.constraint(equalToConstant:26).isActive=true
        reel.sceneChanged={[weak self] scene in self?.brand.scene=scene}
        brand.scene=reel.scene
        apply(theme)
    }
    func apply(_ value:InterfaceTheme){
        theme=value;let p=value.palette;surface.theme=value;brand.theme=value;reel.isHidden=value != .demoscene;reel.theme=value;reel.sync()
        root?.wantsLayer=true;root?.layer?.backgroundColor=Self.color(p.background).cgColor
        eyebrow.textColor=Self.color(p.accent);kit.textColor=Self.color(p.accent);version.textColor=Self.color(p.muted)
        backend.textColor=Self.color(p.accent);help.textColor=Self.color(p.muted);picture.textColor=Self.color(p.muted);status.textColor=Self.color(p.ink)
        footer.layer?.backgroundColor=Self.color(p.sidebar).cgColor
        for b in buttons{
            b.contentTintColor=Self.color(p.ink)
            b.wantsLayer=true;b.layer?.cornerRadius=6
            b.layer?.borderWidth=value == .demoscene ? 0.8:0
            b.layer?.borderColor=Self.color(0x6256A0).withAlphaComponent(0.65).cgColor
        }
        footer.layer?.borderWidth=value == .demoscene ? 0.8:0
        footer.layer?.borderColor=Self.color(0x6256A0).withAlphaComponent(0.65).cgColor
    }
    func setDemoEffects(_ enabled:Bool){reel.enabled=enabled}
    func setDemoRate(_ value:InterfaceDemoRate){reel.refreshMode=value}
    func nextDemo(){reel.next()}
    func syncDemoEffects(){reel.sync()}
    func stopDemoEffects(){reel.stop()}
    func previewDemo(scene:InterfaceDemoScene,phase:Double){reel.fixture(scene:scene,phase:phase)}
    var demoAnimating:Bool{reel.animating}
    func setPaused(_ value:Bool){
        pause.title=value ? "Resume":"Pause"
        pause.image=NSImage(systemSymbolName:value ? "play.fill":"pause.fill",accessibilityDescription:pause.title)
        pause.setAccessibilityLabel(pause.title)
    }
    func styleHUD(_ label:NSTextField){
        label.font=NSFont.monospacedDigitSystemFont(ofSize:11,weight:.semibold);label.textColor=Self.color(theme.palette.ink)
        label.drawsBackground=true;label.backgroundColor=Self.color(theme.palette.background).withAlphaComponent(0.92)
        label.wantsLayer=true;label.layer?.cornerRadius=5;label.layer?.masksToBounds=true
        label.lineBreakMode = .byTruncatingTail;label.maximumNumberOfLines=1;label.alignment = .center
        label.layer?.borderWidth=theme == .demoscene ? 0.75:0;label.layer?.borderColor=Self.color(theme.palette.accent).withAlphaComponent(0.45).cgColor
        label.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
    }
    static func rateText(_ render:Double,_ guest:Double)->String {
        guard render.isFinite,guest.isFinite,(0...10000).contains(render),(0...10000).contains(guest) else{return "  RENDER —   GUEST —  "}
        return String(format:"  R %.0f FPS   G %.0f Hz  ",render,guest)
    }
    static func motionReading(interpolated:Double?,repeated:Double?,stamp:Double?,now:Double)->InterfaceReading{
        let i=InterfaceReading.rate("Interpolation",interpolated,unit:"/s",sampledAt:stamp,now:now)
        let r=InterfaceReading.rate("Repeated",repeated,unit:"/s",sampledAt:stamp,now:now)
        let value=i.origin == .snapshot || r.origin == .snapshot ? "Interpolated \(i.value) · Repeated \(r.value)":nil
        return InterfaceReading("Motion draws",value,.snapshot)
    }
    static func constraints(root:NSView,game:NSView,chrome:LotusPitlaneChrome)->[NSLayoutConstraint]{
        let h=chrome.header,t=chrome.toolbar,f=chrome.footer
        return [h.topAnchor.constraint(equalTo:root.topAnchor,constant:8),h.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:14),h.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-14),t.leadingAnchor.constraint(equalTo:h.leadingAnchor),t.trailingAnchor.constraint(equalTo:h.trailingAnchor),t.topAnchor.constraint(equalTo:h.bottomAnchor,constant:4),game.leadingAnchor.constraint(equalTo:h.leadingAnchor),game.trailingAnchor.constraint(equalTo:h.trailingAnchor),game.topAnchor.constraint(equalTo:t.bottomAnchor,constant:4),f.leadingAnchor.constraint(equalTo:h.leadingAnchor),f.trailingAnchor.constraint(equalTo:h.trailingAnchor),f.topAnchor.constraint(equalTo:game.bottomAnchor,constant:4),f.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-8)]
    }
    static func selfTest(){
        _=NSApplication.shared
        for theme in InterfaceTheme.allCases {for size in [NSSize(width:840,height:440),NSSize(width:960,height:680),NSSize(width:1440,height:900)]{
            let root=NSView(frame:NSRect(origin:.zero,size:size)),game=NSView()
            let b=[button("Studio",symbol:"slider.horizontal.3",target:nil,action:nil),button("Quick Settings",symbol:"gearshape",target:nil,action:nil),button("Dashboard",symbol:"gauge.with.dots.needle.67percent",target:nil,action:nil),button("Pause",symbol:"pause.fill",target:nil,action:nil),button("Full Screen",symbol:"arrow.up.left.and.arrow.down.right",target:nil,action:nil)]
            let c=LotusPitlaneChrome(root:root,theme:theme,build:"0.27  /  ARM64 · METAL",backendTitle:"NEO68K · PAL",buttons:b,pause:b[3])
            for v in [c.header,c.toolbar,game,c.footer]{v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
            NSLayoutConstraint.activate(constraints(root:root,game:game,chrome:c));root.layoutSubtreeIfNeeded()
            for v in [c.header,c.toolbar,game,c.footer]{precondition(root.bounds.insetBy(dx:-1,dy:-1).contains(v.frame) && v.frame.width>0 && v.frame.height>0)}
            precondition(game.frame.height>size.height*0.60 && !c.header.hasAmbiguousLayout && !c.toolbar.hasAmbiguousLayout && !c.footer.hasAmbiguousLayout)
            c.setPaused(true);root.layoutSubtreeIfNeeded();precondition(b[3].title=="Resume");c.setPaused(false);precondition(b[3].title=="Pause")
            for button in b{precondition(button.frame.width>=button.intrinsicContentSize.width-2)}
            // Scroll strip has its own 19 points, never under a logo or version label.
            let mark=c.brand.convert(c.brand.bounds,to:c.header)
            let ver=c.version.convert(c.version.bounds,to:c.header)
            precondition(mark.minY>=19 && ver.minY>=19)
            for scene in InterfaceDemoScene.allCases{c.previewDemo(scene:scene,phase:3);precondition(!c.demoAnimating)}
            c.apply(.classic);precondition(c.theme == .classic)
        }}
        precondition(rateText(120,50).contains("120 FPS") && rateText(120,50).contains("50 Hz"))
        precondition(rateText(.nan,50).contains("—") && rateText(10001,50).contains("—"))
        precondition(motionReading(interpolated:10,repeated:20,stamp:1,now:2).value.contains("20.0 /s"))
        precondition(motionReading(interpolated:10,repeated:20,stamp:1,now:5).origin == .unavailable)
        InterfaceDemoDirector.selfTest()
        InterfaceDemoRate.selfTest()
        InterfaceDemoMotion.selfTest()
        print("PASS: Pitlane chrome layout, three window sizes x three themes, pause action labels, bounded FPS text")
    }
}
