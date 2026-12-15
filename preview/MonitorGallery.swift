import Cocoa

// The miniature screens are rendered by StudioRenderer. The enclosures
// are drawn locally and do not depend on bundled photographs or logos.
private final class TubeChoice:NSButton {
    let model:StudioMonitor
    var thumbnail:NSImage? {didSet {needsDisplay=true}}
    var selected=false {didSet {if oldValue != selected {needsDisplay=true}}}
    init(_ monitor:StudioMonitor) {
        model=monitor
        super.init(frame:.zero)
        isBordered=false;title=monitor.name;tag=monitor.rawValue
        setButtonType(.momentaryPushIn);toolTip=monitor.details
        setAccessibilityLabel(monitor.name);setAccessibilityHelp(monitor.details)
    }
    required init?(coder:NSCoder){fatalError("Use init(_:)")}
    override var isFlipped:Bool {true}
    override func draw(_ dirtyRect:NSRect) {
        let outer=NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:9,yRadius:9)
        (selected || isHighlighted ? StudioInk.rgb(0x1e424d):StudioInk.base).setFill();outer.fill()
        if selected {StudioInk.cyan.setStroke();outer.lineWidth=1.6;outer.stroke()}
        let color=StudioInk.rgb(model.casing)
        func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ ink:NSColor) {
            ink.setFill();NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r).fill()
        }
        let black=StudioInk.rgb(0x070c18)
        let light=color.blended(withFraction:0.22,of:.white) ?? color
        let shade=color.blended(withFraction:0.37,of:.black) ?? color
        box(21,51,48,5,2,shade);box(15,9,60,44,5,shade);box(15,7,60,43,5,color)
        box(18,8,54,1.5,0.75,light)
        box(18,11,54,35,4,black)
        if let image=thumbnail {
            NSGraphicsContext.saveGraphicsState()
            let face=NSRect(x:20,y:12,width:50,height:32)
            NSBezierPath(roundedRect:face,xRadius:3,yRadius:3).addClip()
            image.draw(in:face,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.high.rawValue])
            NSGraphicsContext.restoreGraphicsState()
        }
        for x in 0..<7 {box(20+3*CGFloat(x),47,1.5,2,0.6,shade)}
        box(63,47,5,2,1,selected ? StudioInk.cyan:black)
        let attr:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:11,weight:.semibold),
                                              .foregroundColor:selected ? StudioInk.cyan:StudioInk.white]
        let label=model.name as NSString
        label.draw(at:NSPoint(x:floor((bounds.width-label.size(withAttributes:attr).width)/2),y:58),withAttributes:attr)
    }
}

final class MonitorGallery:NSView {
    override var isFlipped:Bool {true}
    private var cards=[TubeChoice](), knobs=[NSSlider](), values=[NSTextField]()
    var onModel:((StudioMonitor)->Void)?
    var onOptics:((CRTOptics?)->Void)?
    var onMotion:(()->Void)?
    var hasImages:Bool {cards.allSatisfy{$0.thumbnail != nil}}
    private var titles=[NSTextField]()
    private var current=CRTOptics()
    private var surfacePage=false
    private let page=NSButton(title:"Surface ›",target:nil,action:nil)
    private let motion=NSButton(title:"Motion test",target:nil,action:nil)
    override init(frame:NSRect) {
        super.init(frame:frame)
        wantsLayer=true;layer?.backgroundColor=StudioInk.panel.cgColor;layer?.cornerRadius=15
        func put(_ v:NSView,_ x:Int,_ y:Int,_ width:Int,_ h:Int){
            v.frame=NSRect(x:x,y:y,width:width,height:h);addSubview(v)
        }
        func label(_ name:String,_ size:CGFloat=12)->NSTextField {
            let item=NSTextField(labelWithString:name)
            item.font=NSFont.systemFont(ofSize:size,weight:.semibold)
            item.textColor=StudioInk.white;return item
        }
        put(label("CRT monitors",17),16,10,207,24)
        page.target=self;page.action = #selector(switchPage)
        page.toolTip="Switch between tube geometry and surface effects"
        put(page,208,9,83,27)
        for model in StudioMonitor.allCases {
            let b=TubeChoice(model)
            b.target=self;b.action = #selector(choose(_:))
            put(b,12+(model.rawValue%3)*96,39+(model.rawValue/3)*81,90,77)
            cards.append(b)
        }
        let config:[(String,Double,Double)]=[("Screen curvature",0,1),("Red shift",-1.5,1.5),
                                             ("Blue shift",-1.5,1.5),("Phosphor half-life",0,100)]
        for (i,spec) in config.enumerated() {
            let y=207+i*47
            let title=label(spec.0);title.textColor=StudioInk.soft
            put(title,18,y,176,18);titles.append(title)
            let value=label("")
            value.font=NSFont.monospacedDigitSystemFont(ofSize:12,weight:.semibold)
            value.textColor=StudioInk.cyan;value.alignment = .right
            put(value,188,y,100,18);values.append(value)
            let slider=NSSlider()
            slider.tag=i;slider.isContinuous=true
            slider.minValue=spec.1;slider.maxValue=spec.2
            slider.trackFillColor=[StudioInk.cyan,StudioInk.pink,StudioInk.rgb(0x7caaff),StudioInk.cyan][i]
            slider.setAccessibilityLabel(spec.0)
            slider.target=self;slider.action = #selector(adjust(_:))
            if i==1 || i==2 {slider.toolTip="Horizontal source pixels relative to green. Positive moves right."}
            if i==3 {slider.toolTip="Time for a highlight to fall to half of its linear brightness. Zero disables trails."}
            put(slider,16,y+18,273,21);knobs.append(slider)
        }
        let flat=NSButton(title:"Zero effects",target:self,action:#selector(zero))
        flat.toolTip="Clear all tube and surface adjustments and keep the selected mask."
        put(flat,12,399,133,30)
        motion.target=self;motion.action = #selector(play)
        put(motion,148,399,146,30)
    }
    required init?(coder:NSCoder){fatalError("Use init(frame:)")}
    func install(_ pictures:[CGImage]){
        for (item,picture) in zip(cards,pictures) {item.thumbnail=NSImage(cgImage:picture,size:.zero)}
    }
    func update(_ draft:CRTProfile,isMotion:Bool) {
        for card in cards {
            card.selected=card.model.applying(to:draft)==draft
            card.setAccessibilityValue(card.selected ? "Selected":"")
        }
        current=draft.optics ?? CRTOptics()
        refreshControls()
        motion.title=isMotion ? "Still image":"Motion test"
    }
    private func refreshControls(){
        let optics=current
        let config:[(String,Double,Double,String)] = surfacePage ?
            [("Highlight bloom",0,1,"Linear-light highlight diffusion"),("Glass reflection",0,1,"Subtle simulated faceplate reflection"),("Beam shaping",0,1,"Luminance-sensitive scanline profile; requires scanlines"),("Mask softness",0,1,"Physical-pixel mask filtering; requires a shadow mask")] :
            [("Screen curvature",0,1,"Screen geometry"),("Red shift",-1.5,1.5,"Horizontal source pixels relative to green"),("Blue shift",-1.5,1.5,"Horizontal source pixels relative to green"),("Phosphor half-life",0,100,"Linear-light decay in milliseconds")]
        for (i,spec) in config.enumerated(){
            titles[i].stringValue=spec.0;knobs[i].setAccessibilityLabel(spec.0)
            knobs[i].minValue=spec.1;knobs[i].maxValue=spec.2;knobs[i].toolTip=spec.3
        }
        page.title=surfacePage ? "‹ Tube":"Surface ›"
        let settings=surfacePage ? [optics.halo ?? 0,optics.glass ?? 0,optics.beamShape ?? 0,optics.maskSoftness ?? 0] :
            [optics.curvature,optics.red,optics.blue,optics.halfLifeMS]
        for (i,slider) in knobs.enumerated(){slider.doubleValue=settings[i]}
        if surfacePage {
            for i in 0..<4 {values[i].stringValue=String(format:"%.0f%%",settings[i]*100)}
            return
        }
        values[0].stringValue=String(format:"%.0f%%",optics.curvature*100)
        for i in [1,2]{values[i].stringValue=String(format:"%+.2f px",settings[i])}
        values[3].stringValue=optics.halfLifeMS>0 ? String(format:"%.0f ms",optics.halfLifeMS):"Off"
    }
    @objc private func switchPage(){surfacePage.toggle();refreshControls()}
    @objc private func choose(_ sender:TubeChoice){onModel?(sender.model)}
    @objc private func adjust(_ sender:NSSlider) {
        let v=knobs.map{$0.doubleValue}
        func step(_ x:Double)->Double { (x*100).rounded()/100 }
        var next=current
        if surfacePage {
            next.halo=step(v[0]);next.glass=step(v[1]);next.beamShape=step(v[2]);next.maskSoftness=step(v[3])
        } else {
            next.curvature=step(v[0]);next.red=step(v[1]);next.blue=step(v[2]);next.halfLifeMS=v[3].rounded()
        }
        current=next.canonical ?? CRTOptics()
        onOptics?(next.canonical)
    }
    @objc private func zero(){onOptics?(nil)}
    @objc private func play(){onMotion?()}
    #if STUDIO_TEST
    func testChoose(_ index:Int){choose(cards[index])}
    func testSlider(_ index:Int,_ value:Double){knobs[index].doubleValue=value;adjust(knobs[index])}
    func testPage(){switchPage()}
    func testClear(){zero()}
    func testMotion(){play()}
    #endif
}
