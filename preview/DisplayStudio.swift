import Cocoa
import Metal
import MetalFX

// Public display name. Configuration keys and stable profile IDs are independent.
enum MonicaHD {
    static let name = "Monica HD Engine"
    static let revision = "D18"
    static let studio = "Display Studio"
    static let caption = studio + "   /   " + revision
    static let title = name + "  ·  " + studio + " " + revision
    // A small CRT, a stepped phosphor M and an RGB foot. Drawing in points
    // keeps the symbol sharp on both 1x and Retina backing stores.
    static var logo:NSImage {
        let image=NSImage(size:NSSize(width:24,height:24),flipped:true){ _ in
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ rgb:Int){
                StudioInk.rgb(rgb).setFill()
                let rect=NSRect(x:x,y:y,width:w,height:h)
                NSBezierPath(roundedRect:rect,xRadius:r,yRadius:r).fill()
            }
            box(0,1,24,19,4,0x101931)
            box(1,2,22,17,3,0x61ebd6)
            box(2,3,20,15,2,0x10233c)
            box(3,4,18,13,2,0x091329)
            let steps=[(5,6,3,10),(16,6,3,10),(8,7,2,4),(14,7,2,4),
                       (10,9,1,4),(13,9,1,4),(11,11,2,3)]
            for (x,y,w,h) in steps {
                for row in y..<(y+h) {
                    let shade=row<9 ? 0xf0fffb:(row<12 ? 0x64ffe1:(row<14 ? 0x35d7fb:0x858dff))
                    box(CGFloat(x),CGFloat(row),CGFloat(w),1,0,shade)
                }
            }
            box(5,20,14,4,2,0x101931)
            box(6,21,4,2,1,0xff538e)
            box(10,21,4,2,1,0x54f5ce)
            box(14,21,4,2,1,0x839aff)
            return true
        }
        image.isTemplate=false
        return image
    }
}

enum StudioInk {
    static func rgb(_ hex:Int) -> NSColor {
        NSColor(srgbRed:CGFloat(hex >> 16)/255, green:CGFloat((hex >> 8)&255)/255,
                blue:CGFloat(hex&255)/255, alpha:1)
    }
    static let base=rgb(0x10121f), panel=rgb(0x1b1e31), cyan=rgb(0x69f3dc)
    static let soft=rgb(0xb7bdd5), white=rgb(0xf5f6ff), pink=rgb(0xff77c4)
}

// Crop already-rendered pixels for magnification. Neither zoom nor a divider
// gesture changes the mask's phase, pitch, CRT profile or render resolution.
final class StudioComparison: NSView {
    var pair: (CGImage,CGImage)? { didSet { needsDisplay=true } }
    private var center=CGPoint(x:0.5,y:0.5)
    private var dragOrigin:CGPoint?
    var zoom=1 { didSet {
        if zoom<=1 { center=CGPoint(x:0.5,y:0.5) }
        pan(dx:0,dy:0)
        onZoom?()
    } }
    var onZoom:(()->Void)?
    var currentCrop:CGRect? {
        guard let image=pair?.0 else{return nil}
        let width=image.width/max(1,zoom),height=image.height/max(1,zoom)
        let x=min(image.width-width,max(0,Int((center.x*CGFloat(image.width)-CGFloat(width)/2).rounded())))
        let y=min(image.height-height,max(0,Int((center.y*CGFloat(image.height)-CGFloat(height)/2).rounded())))
        return CGRect(x:x,y:y,width:width,height:height)
    }
    func pan(dx:CGFloat,dy:CGFloat) {
        let half=0.5/CGFloat(max(1,zoom))
        center.x=min(1-half,max(half,center.x+dx/(max(1,bounds.width)*CGFloat(zoom))))
        center.y=min(1-half,max(half,center.y+dy/(max(1,bounds.height)*CGFloat(zoom))))
        needsDisplay=true
    }
    override var acceptsFirstResponder:Bool {zoom>1}
    override func scrollWheel(with event:NSEvent) {
        guard zoom>1 else{super.scrollWheel(with:event);return}
        let step:CGFloat=event.hasPreciseScrollingDeltas ? 1:16
        pan(dx:-event.scrollingDeltaX*step,dy:-event.scrollingDeltaY*step)
    }
    override func keyDown(with event:NSEvent) {
        guard zoom>1 else{super.keyDown(with:event);return}
        switch event.keyCode {
        case 123: pan(dx:-24,dy:0)
        case 124: pan(dx:24,dy:0)
        case 125: pan(dx:0,dy:24)
        case 126: pan(dx:0,dy:-24)
        default: super.keyDown(with:event)
        }
    }
    var split: CGFloat=0.50 { didSet { needsDisplay=true } }
    var metalFX=false { didSet { needsDisplay=true } }
    var positionChanged: ((Double)->Void)?
    override var isOpaque:Bool { true }
    override func resetCursorRects() { addCursorRect(bounds,cursor:.resizeLeftRight) }
    override func mouseDown(with event:NSEvent) {
        dragOrigin=nil
        if zoom>1 {
            window?.makeFirstResponder(self)
            if event.clickCount==2 {center=CGPoint(x:0.5,y:0.5);needsDisplay=true;return}
            if event.modifierFlags.contains(.option){dragOrigin=event.locationInWindow;return}
        }
        move(event)
    }
    override func mouseDragged(with event:NSEvent) {
        if let prior=dragOrigin {
            let point=event.locationInWindow
            pan(dx:prior.x-point.x,dy:point.y-prior.y);dragOrigin=point
        } else {move(event)}
    }
    override func mouseUp(with event:NSEvent){dragOrigin=nil}
    private func move(_ event:NSEvent) {
        split=min(1,max(0,convert(event.locationInWindow,from:nil).x/max(1,bounds.width)))
        positionChanged?(Double(split))
    }
    override func draw(_ dirtyRect:NSRect) {
        StudioInk.rgb(0x090b14).setFill(); bounds.fill()
        guard let (before,after)=pair, let context=NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .none
        guard let crop=currentCrop else{return}
        let x=(bounds.width*split).rounded()
        context.draw(before.cropping(to:crop) ?? before,in:bounds)
        context.saveGState()
        context.clip(to:CGRect(x:x,y:0,width:bounds.width-x,height:bounds.height))
        context.draw(after.cropping(to:crop) ?? after,in:bounds)
        context.restoreGState()
        if x>0 && x<bounds.width {
            StudioInk.white.setFill()
            NSRect(x:x-0.5,y:0,width:1,height:bounds.height).fill()
            let grip=NSRect(x:x-13,y:bounds.midY-13,width:26,height:26)
            StudioInk.base.setFill()
            let path=NSBezierPath(ovalIn:grip);path.fill(); StudioInk.white.setStroke(); path.stroke()
            let arrow=NSBezierPath()
            for sign:CGFloat in [-1,1] {
                arrow.move(to:NSPoint(x:x+3*sign,y:bounds.midY+4))
                arrow.line(to:NSPoint(x:x+7*sign,y:bounds.midY))
                arrow.line(to:NSPoint(x:x+3*sign,y:bounds.midY-4))
            }
            arrow.lineWidth=1.5;arrow.stroke()
        }
        func tag(_ title:String,_ left:Bool) {
            let at:[NSAttributedString.Key:Any]=[.font:NSFont.monospacedSystemFont(ofSize:10,weight:.bold),
                                                  .foregroundColor:left ? StudioInk.white : StudioInk.cyan]
            let size=(title as NSString).size(withAttributes:at), width=ceil(size.width)+16
            guard (left ? x : bounds.width-x) > width+24 else { return }
            let frame=NSRect(x:left ? 12 : bounds.width-width-12,y:bounds.height-33,width:width,height:22)
            StudioInk.base.withAlphaComponent(0.9).setFill()
            NSBezierPath(roundedRect:frame,xRadius:6,yRadius:6).fill()
            (title as NSString).draw(at:NSPoint(x:frame.minX+8,y:frame.minY+5),withAttributes:at)
        }
        tag(metalFX ? "A  NEAREST" : "A  CURRENT",true)
        tag(metalFX ? "B  METALFX" : "B  PREVIEW",false)
    }
}

private final class StudioWorker {
    private let queue=DispatchQueue(label:"display.studio.preview",qos:.userInitiated)
    private var renderer: StudioRenderer?
    func loadMonitors(_ done:@escaping ([CGImage])->Void) {
        queue.async { [self] in
            let pictures=autoreleasepool { () -> [CGImage] in
                do {
                    if renderer == nil {renderer=try StudioRenderer()}
                    return try renderer?.gallery() ?? []
                } catch {return []}
            }
            DispatchQueue.main.async {done(pictures)}
        }
    }
    func request(_ signal:StudioSignal, scale:Int, base:CRTProfile, draft:CRTProfile, fx:Bool,time:Double?,
                 done:@escaping ((CGImage,CGImage)?)->Void) {
        queue.async { [self] in
            let images=autoreleasepool { () -> (CGImage,CGImage)? in
                do {
                    if renderer == nil { renderer=try StudioRenderer() }
                    return try renderer?.pair(signal,scale:scale,original:base,draft:draft,metalFX:fx,time:time)
                } catch { return nil }
            }
            DispatchQueue.main.async { done(images) }
        }
    }
}

final class DisplayStudioView: NSView {
    static let viewSize = NSSize(width:880,height:596)
    override var isFlipped: Bool { true }
    let displayCheck=StudioDisplayCheck(frame:NSRect(x:552,y:74,width:306,height:439))
    let monitors=MonitorGallery(frame:NSRect(x:552,y:74,width:306,height:439))
    private let showTubes=NSButton(title:"CRT monitors…",target:nil,action:nil)
    private let rangeTitle=NSTextField(labelWithString:"")
    private let pause=NSButton(title:"Pause",target:nil,action:nil)
    private var galleryPending=false
    private var motionTimer:Timer?
    private var motionTime=0.0, epoch:Double?
    private var motionPaused=false
    private var moving:Bool {signal.selectedSegment==StudioSignal.sweep.rawValue}
    private let showCheck=NSButton(title:"Display check…",target:nil,action:nil)
    private var pictureControls=[NSView]()
    private let presetBar=NSView(frame:NSRect(x:0,y:0,width:512,height:47))
    private var barHost:NSView?
    private var glassEnabled:Bool?
    private var renderScale:Int?
    private let worker=StudioWorker()
    private let original:CRTProfile
    private(set) var draft: CRTProfile
    private var revision:UInt64=0, rendered:UInt64?
    private var busy=false, closed=false
    private(set) var comparison=StudioComparison()
    private let beam=NSSlider(), amount=NSSlider(), wipe=NSSlider()
    private let mode=NSPopUpButton(), mask=NSPopUpButton(), filter=NSPopUpButton()
    private let beamValue=NSTextField(labelWithString:""), maskValue=NSTextField(labelWithString:"")
    private let hardware=NSTextField(labelWithString:""), display=NSTextField(labelWithString:"")
    private let status=NSTextField(labelWithString:"")
    private let compensate=NSButton(checkboxWithTitle:"Brightness compensation",target:nil,action:nil)
    private let zoom=NSSegmentedControl(), signal=NSSegmentedControl(), pitch=NSSegmentedControl()
    private let fx=NSButton(checkboxWithTitle:"MetalFX comparison",target:nil,action:nil)
    private let apply=NSButton(title:"Apply",target:nil,action:nil)
    private var presetButtons=[NSButton]()
    private var controls=[NSControl]()
    private var device:MTLDevice?
    var onApply:((CRTProfile)->Bool)?
    var onClose:(()->Void)?
    var ready:Bool { rendered == revision && comparison.pair != nil && !closed }
    private var screenScale:Int { (window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 1) >= 1.5 ? 2 : 1 }
    init(profile:CRTProfile) {
        var p=profile;p.normalize()
        original=p;draft=p
        super.init(frame:NSRect(origin:.zero,size:Self.viewSize))
        appearance=NSAppearance(named:.darkAqua)
        wantsLayer=true;layer?.backgroundColor=StudioInk.base.cgColor
        device=MTLCreateSystemDefaultDevice()
        build();refresh();schedule()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(accessibilityChanged),
            name:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(screenEvent),
            name:NSApplication.didChangeScreenParametersNotification,object:nil)
    }
    required init?(coder:NSCoder){fatalError("Use init(profile:)")}
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let names:[Notification.Name]=[NSWindow.didChangeScreenNotification,NSWindow.didChangeScreenProfileNotification,
                                        NSWindow.didChangeOcclusionStateNotification,NSWindow.willCloseNotification]
        for name in names { NotificationCenter.default.removeObserver(self,name:name,object:nil) }
        guard !closed,let window=window else{ stopTimer();if !closed {closeCheck()} else {displayCheck.leave()};return }
        for name in names {
            let handler = name == NSWindow.willCloseNotification ? #selector(closeCheck) : #selector(screenEvent)
            NotificationCenter.default.addObserver(self,selector:handler,name:name,object:window)
        }
        screenEvent()
    }
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if window != nil { screenEvent() }
    }
    @objc private func screenEvent() {
        guard !closed else{return}
        readScreen()
        displayCheck.screenChanged();syncTimer()
        if renderScale != screenScale {schedule()}
    }
    @objc private func closeCheck() {
        if displayCheck.active {toggleDisplayCheck()}
        stopTimer()
    }
    @objc private func readScreen() {
        guard let d=device else { hardware.stringValue="Metal unavailable"; return }
        let family:String
        if #available(macOS 26, *), d.supportsFamily(.metal4) { family="Metal 4" }
        else { family=d.supportsFamily(.metal3) ? "Metal 3" : "Metal" }
        let spatial=MTLFXSpatialScalerDescriptor.supportsDevice(d)
        fx.isEnabled=spatial
        fx.toolTip=spatial ? "Compare unfiltered nearest scaling against MetalFX Spatial on the test signal." :
            "MetalFX Spatial is unavailable on this device."
        hardware.stringValue=d.name+"    /    "+family+"    /    "+(spatial ? "MetalFX Spatial" : "No spatial scaler")
        if #available(macOS 26, *) {
            hardware.toolTip="GPU support only. MetalFX frame interpolation: " +
                (MTLFXFrameInterpolatorDescriptor.supportsDevice(d) ? "available" : "unavailable")
        }
        guard let s=window?.screen ?? NSScreen.main else { display.stringValue="No screen";return }
        let gamut=s.canRepresent(.p3) ? "P3" : "SDR gamut"
        let maximum=Double(s.maximumPotentialExtendedDynamicRangeColorComponentValue)
        let current=Double(s.maximumExtendedDynamicRangeColorComponentValue)
        let edr=maximum>1 ? String(format:"EDR %.1f× now / %.1f× max",current,maximum) : "SDR"
        display.stringValue="\(Int(s.backingScaleFactor))× backing    ·    \(s.maximumFramesPerSecond) Hz max    ·    \(gamut)    ·    \(edr)"
        display.toolTip="The display reports its maximum refresh and available headroom. The preview is SDR."
    }
    private func add(_ v:NSView,_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
        v.frame=NSRect(x:x,y:y,width:w,height:h);addSubview(v)
    }
    private func label(_ text:String,_ x:Int,_ y:Int,_ w:Int,_ size:CGFloat=12,
                       _ color:NSColor=StudioInk.soft,_ bold:Bool=false,_ existing:NSTextField?=nil) {
        let v=existing ?? NSTextField(labelWithString:text)
        v.stringValue=text;v.font=NSFont.systemFont(ofSize:size,weight:bold ? .semibold : .regular)
        v.textColor=color;v.lineBreakMode = .byTruncatingTail
        add(v,x,y,w,Int(ceil(size*1.6)))
    }
    private func option(_ title:String, _ list:[String], _ pop:NSPopUpButton,_ y:Int) {
        label(title,573,y,260,12,StudioInk.soft,true)
        pop.addItems(withTitles:list)
        pop.target=self;pop.action = #selector(edit(_:));pop.setAccessibilityLabel(title)
        add(pop,571,y+20,270,28);controls.append(pop)
    }
    private func segments(_ v:NSSegmentedControl,_ titles:[String],_ text:String,
                          _ x:Int,_ y:Int,_ w:Int,_ action:Selector) {
        v.segmentCount=titles.count;v.trackingMode = .selectOne;v.segmentStyle = .rounded
        for (i,t) in titles.enumerated() { v.setLabel(t,forSegment:i) }
        v.selectedSegment=0;v.target=self;v.action=action;v.setAccessibilityLabel(text)
        v.segmentDistribution = .fillProportionally
        add(v,x,y,w,27)
    }
    private func slider(_ v:NSSlider, _ title:String, _ x:Int, _ y:Int, _ w:Int) {
        v.minValue=0;v.maxValue=1;v.isContinuous=true
        v.target=self;v.action = #selector(edit(_:));v.setAccessibilityLabel(title)
        v.trackFillColor=StudioInk.cyan;add(v,x,y,w,22)
    }
    private func build() {
        let side=NSView();side.wantsLayer=true;side.layer?.backgroundColor=StudioInk.panel.cgColor
        side.layer?.cornerRadius=15;add(side,552,74,306,439)
        let mark=NSImageView()
        mark.image=MonicaHD.logo;mark.imageScaling = .scaleProportionallyUpOrDown
        mark.setAccessibilityElement(false);add(mark,22,14,36,36)
        label(MonicaHD.name,67,7,277,23,StudioInk.white,true)
        label(MonicaHD.caption,68,35,245,12,StudioInk.cyan,true)
        label("",351,14,506,12,StudioInk.white,true,hardware);hardware.alignment = .right
        label("",323,34,534,12,StudioInk.soft,false,display);display.alignment = .right
        label("SDR",22,77,66,12,StudioInk.cyan,true,rangeTitle)
        pause.target=self;pause.action = #selector(pauseMotion)
        add(pause,17,68,78,30)
        segments(signal,["Sunset","Test card","Motion"],"Calibration signal",99,70,272,#selector(signalChanged))
        segments(zoom,["1×","2×","4×"],"Pixel magnification",382,70,152,#selector(zoomChanged))
        comparison.wantsLayer=true;comparison.layer?.cornerRadius=10;comparison.layer?.masksToBounds=true
        add(comparison,22,106,512,320)
        comparison.toolTip="At 2× or 4×, scroll or Option-drag to pan. Double-click to center the image."
        comparison.setAccessibilityLabel("Picture comparison. Use the arrow keys to pan while magnified.")
        comparison.onZoom={ [weak self] in self?.showHelp() }
        comparison.positionChanged={ [weak self] value in self?.wipe.doubleValue=value }
        label("A",23,436,20,13,StudioInk.white,true)
        slider(wipe,"Comparison divider",45,434,466);wipe.doubleValue=0.5;wipe.action = #selector(wipeChanged)
        label("B",521,436,16,13,StudioInk.cyan,true)
        accessibilityChanged()
        for look in StudioLook.allCases {
            let b=NSButton(title:look.name,target:self,action:#selector(preset(_:)))
            b.frame=NSRect(x:6+84*look.rawValue,y:8,width:81,height:30)
            b.bezelStyle = .rounded;b.setButtonType(.pushOnPushOff);b.tag=look.rawValue
            b.font=NSFont.systemFont(ofSize:12,weight:.medium)
            b.toolTip="Preview "+look.name+" without changing the saved picture"
            presetBar.addSubview(b);presetButtons.append(b);controls.append(b)
        }
        option("Picture",CRTMode.allCases.map{$0.name},mode,91)
        label("Scanline intensity",573,149,193,12,StudioInk.soft,true)
        label("",772,149,65,12,StudioInk.cyan,true,beamValue);beamValue.alignment = .right
        slider(beam,"Scanline intensity",572,169,267);controls.append(beam)
        option("Shadow mask",CRTMask.allCases.map{$0.name},mask,204)
        for pattern in CRTMask.allCases {
            let item=mask.item(at:pattern.rawValue)
            let swatch=pattern.swatch(strength:0.72,pitch:1,compensation:true)
            swatch.size=NSSize(width:42,height:16)
            item?.image=swatch;item?.toolTip=pattern.detail
        }
        label("Mask strength",573,263,193,12,StudioInk.soft,true)
        label("",772,263,65,12,StudioInk.cyan,true,maskValue);maskValue.alignment = .right
        slider(amount,"Mask strength",572,283,267);controls.append(amount)
        label("Pitch in physical pixels",573,316,264,12,StudioInk.soft,true)
        segments(pitch,["Auto","1 px","2 px","3 px"],"Mask pitch",571,336,270,#selector(edit(_:)))
        controls.append(pitch)
        compensate.target=self;compensate.action = #selector(edit(_:))
        add(compensate,572,374,270,23);controls.append(compensate)
        option("Scaling filter",DisplayScaleFilter.allCases.map{$0.title}+["MetalFX · Enhanced (2×)"],filter,408)
        fx.target=self;fx.action = #selector(signalChanged);add(fx,572,472,270,23)
        pictureControls=subviews.filter{$0.frame.minX>=552 && $0.frame.minY>=74}
        monitors.isHidden=true
        monitors.onModel={ [weak self] model in self?.selectMonitor(model) }
        monitors.onOptics={ [weak self] optics in
            guard let self=self,!self.closed,self.fx.state == .off else{return}
            self.draft.optics=optics;self.schedule()
        }
        monitors.onMotion={ [weak self] in
            guard let self=self else{return}
            self.signal.selectedSegment=self.moving ? 0:StudioSignal.sweep.rawValue
            self.signalChanged()
        }
        addSubview(monitors)
        showTubes.target=self;showTubes.action = #selector(toggleMonitors)
        showTubes.keyEquivalent="g";showTubes.keyEquivalentModifierMask=[.command]
        showTubes.toolTip="Compare CRT families and edit curvature, convergence and phosphor persistence. Command-G"
        add(showTubes,280,552,157,31)
        displayCheck.isHidden=true
        displayCheck.readHeader={ [weak self] in self?.readScreen() }
        addSubview(displayCheck)
        showCheck.target=self;showCheck.action = #selector(toggleDisplayCheck)
        showCheck.keyEquivalent="i";showCheck.keyEquivalentModifierMask=[.command]
        showCheck.toolTip="Switch between the picture settings and a four-second display check. Command-I"
        add(showCheck,117,552,157,31)
        label("",22,526,830,12,StudioInk.soft,false,status)
        let reset=NSButton(title:"Revert",target:self,action:#selector(revert))
        add(reset,18,552,92,31);controls.append(reset)
        let cancel=NSButton(title:"Cancel",target:self,action:#selector(cancelSheet))
        cancel.keyEquivalent="\u{1b}";add(cancel,658,552,95,31)
        apply.target=self;apply.action = #selector(applySheet);apply.keyEquivalent="\r"
        add(apply,758,552,104,31)
        readScreen()
    }
    @objc func toggleDisplayCheck(){
        guard !closed else{return}
        monitors.isHidden=true;showTubes.title="CRT monitors…"
        let show = !displayCheck.active
        for item in pictureControls { item.isHidden=show }
        showCheck.title=show ? "Picture controls" : "Display check…"
        if show {displayCheck.enter()} else {displayCheck.leave();readScreen()}
        syncTimer()
    }
    @objc func toggleMonitors(){
        guard !closed,fx.state == .off else{return}
        if displayCheck.active {toggleDisplayCheck()}
        let show=monitors.isHidden
        for item in pictureControls {item.isHidden=show}
        monitors.isHidden = !show
        showTubes.title=show ? "Picture controls":"CRT monitors…"
        if show && !monitors.hasImages && !galleryPending {
            galleryPending=true
            worker.loadMonitors { [weak self] pictures in
                guard let self=self,!self.closed else{return}
                self.galleryPending=false
                self.monitors.install(pictures)
                if pictures.isEmpty {self.status.stringValue="Monitor thumbnails unavailable. Reopen the gallery to retry."}
            }
        }
        refresh()
    }
    func selectMonitor(_ model:StudioMonitor) {
        guard !closed,fx.state == .off else{return}
        draft=model.applying(to:draft);schedule()
    }
    private func stopTimer(){
        motionTimer?.invalidate();motionTimer=nil;epoch=nil
    }
    private func syncTimer(){
        rangeTitle.isHidden=moving;pause.isHidden = !moving
        pause.title=motionPaused ? "Play":"Pause"
        guard !closed,moving,!motionPaused,!displayCheck.active,let w=window,
              w.isVisible,w.occlusionState.contains(.visible),!w.isMiniaturized else{stopTimer();return}
        guard motionTimer==nil else{return}
        epoch=ProcessInfo.processInfo.systemUptime-motionTime
        let tick=Timer(timeInterval:1.0/30.0,target:self,selector:#selector(advance),userInfo:nil,repeats:true)
        motionTimer=tick;RunLoop.main.add(tick,forMode:.common)
    }
    @objc private func advance(){
        guard !busy,!closed,let start=epoch,moving,ready else{return}
        motionTime=max(0,ProcessInfo.processInfo.systemUptime-start)
        renderNext()
    }
    @objc private func pauseMotion(){
        motionPaused.toggle();syncTimer()
    }
    @objc private func accessibilityChanged(){
        setBar(reduceTransparency:NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
        if moving && NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            motionPaused=true;syncTimer()
        }
    }
    private func setBar(reduceTransparency:Bool) {
        var glass=false
        if #available(macOS 26,*) {glass = !reduceTransparency}
        guard glassEnabled != glass else{return}
        glassEnabled=glass
        if #available(macOS 26,*),let old=barHost as? NSGlassEffectView {old.contentView=nil}
        presetBar.removeFromSuperview()
        barHost?.removeFromSuperview()
        presetBar.frame=NSRect(x:0,y:0,width:512,height:47)
        if #available(macOS 26,*),glass {
            let view=NSGlassEffectView();view.cornerRadius=15;view.contentView=presetBar
            barHost=view
        } else {
            let view=NSView(frame:presetBar.bounds)
            view.wantsLayer=true;view.layer?.cornerRadius=15
            view.layer?.backgroundColor=StudioInk.panel.cgColor
            view.addSubview(presetBar);barHost=view
        }
        if let host=barHost {add(host,22,466,512,47)}
    }
    private func refresh() {
        let testing=fx.state == .on
        showTubes.isEnabled = !testing
        monitors.update(draft,isMotion:moving)
        for c in controls { c.isEnabled = !testing }
        mode.selectItem(at:draft.mode); mask.selectItem(at:draft.mask)
        filter.selectItem(at:draft.metalFXSpatial == true ? DisplayScaleFilter.allCases.count:(draft.scaleFilter ?? .legacy).rawValue)
        beam.doubleValue=draft.intensity;amount.doubleValue=draft.maskStrength
        beam.isEnabled = !testing && draft.mode != CRTMode.pixel.rawValue
        beamValue.stringValue=draft.mode == 0 ? "Off" : "\(Int((draft.intensity*100).rounded()))%"
        let custom=draft.mask >= 2
        amount.isEnabled = !testing && custom
        maskValue.stringValue=custom ? "\(Int((draft.maskStrength*100).rounded()))%" : "—"
        pitch.selectedSegment=draft.maskPitch;pitch.isEnabled = !testing && custom
        compensate.state=draft.maskCompensation ? .on : .off
        compensate.isEnabled = !testing && custom
        for (i,b) in presetButtons.enumerated() {
            b.state=StudioLook(rawValue:i)?.applying(to:draft)==draft && !testing ? .on : .off
        }
        apply.isEnabled = !testing && ready && draft != original
    }
    @objc private func edit(_ sender:NSControl) {
        guard !closed,fx.state == .off else{return}
        draft.mode=mode.indexOfSelectedItem;draft.mask=mask.indexOfSelectedItem
        draft.maskStrength=amount.doubleValue;draft.intensity=beam.doubleValue
        draft.maskCompensation=compensate.state == .on;draft.maskPitch=pitch.selectedSegment
        let enhanced=filter.indexOfSelectedItem==DisplayScaleFilter.allCases.count
        draft.metalFXSpatial=enhanced ? true:nil
        draft.scaleFilter=enhanced ? .bilinear:DisplayScaleFilter(rawValue:filter.indexOfSelectedItem)
        draft.normalize();schedule()
    }
    @objc private func preset(_ sender:NSButton) {
        guard !closed,fx.state == .off, let look=StudioLook(rawValue:sender.tag) else{return}
        draft=look.applying(to:draft);schedule()
    }
    @objc private func wipeChanged(){ comparison.split=CGFloat(wipe.doubleValue) }
    @objc private func zoomChanged(){ comparison.zoom=1 << zoom.selectedSegment }
    @objc private func signalChanged(){
        stopTimer();motionTime=0
        motionPaused=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        syncTimer();schedule()
    }
    @objc private func revert(){ draft=original;schedule() }
    @objc private func cancelSheet(){ let end=onClose;invalidate();end?() }
    @objc private func applySheet() {
        guard ready,fx.state == .off,draft != original else{return}
        if onApply?(draft)==true { cancelSheet() }
        else { status.stringValue="Settings changed. Close this preview and reopen Display Studio." }
    }
    func invalidate(){
        closed=true;revision &+= 1;onApply=nil;onClose=nil
        stopTimer();displayCheck.leave()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        comparison.pair=nil
    }
    private func schedule() {
        guard !closed else{return}
        revision &+= 1;renderScale=screenScale;syncTimer();refresh()
        status.stringValue="Rendering the test signal…"
        if !busy { renderNext() }
    }
    // Backpressure keeps one request in flight. A newer edit replaces the
    // pending draft without losing the user's last slider value.
    private func renderNext(){
        guard !closed, let scene=StudioSignal(rawValue:signal.selectedSegment) else{return}
        let id=revision, useFX=fx.state == .on
        busy=true
        worker.request(scene,scale:screenScale,base:original,draft:draft,fx:useFX,time:moving ? motionTime:nil) { [weak self] images in
            guard let self=self,!self.closed else{return}
            self.busy=false
            guard self.revision==id else{self.renderNext();return}
            let revised=self.rendered != id
            self.comparison.metalFX=useFX
            self.comparison.pair=images
            self.rendered=images==nil ? nil : id
            if revised || images==nil {self.refresh()}
            if images==nil {
                self.stopTimer()
                self.status.stringValue=useFX ? "MetalFX could not render this signal. Turn comparison off to return to CRT." : "Metal preview unavailable. Your original settings are unchanged."
            } else if revised {self.showHelp()}
        }
    }
    private func showHelp() {
        guard ready else{return}
        if comparison.zoom>1 {
            status.stringValue=(comparison.metalFX ? "MetalFX test" : "Pixel detail")+"   ·   Scroll or Option-drag to pan. Double-click to center. Drag the divider to compare."
        } else if comparison.metalFX {
            status.stringValue="Test only   ·   A  Nearest    /    B  MetalFX Spatial    ·    Turn comparison off to edit the CRT picture."
        } else if moving {
            let ms=Int((draft.optics?.halfLifeMS ?? 0).rounded())
            status.stringValue="Motion test    ·    Phosphor half-life "+(ms>0 ? "\(ms) ms":"off")+"    ·    Drag the divider to compare trails."
        } else {
            let pattern=CRTMask(rawValue:draft.mask) ?? .off
            status.stringValue=(draft.metalFXSpatial == true ? "MetalFX requested · 2× when available.   ":"Drag the divider to compare.   ")+pattern.name+"   ·   "+pattern.detail
        }
    }

    func selectLook(_ look:StudioLook) { preset(presetButtons[look.rawValue]) }

    #if STUDIO_TEST
    // Exercise native target/action paths without taking focus or writing preferences.
    var timerActive:Bool {motionTimer != nil}
    func testPause(){pauseMotion()}
    func testFrame(_ time:Double) {
        precondition(moving && ready && !busy && !timerActive)
        motionTime=time
        revision &+= 1
        renderNext()
    }
    func testRevert(){revert()}
    var testTime:Double {motionTime}
    func testBar() {
        let saved=draft
        for reduced in [true,false,true] {
            setBar(reduceTransparency:reduced)
            if #available(macOS 26,*) {precondition(glassEnabled == !reduced)}
            precondition(presetBar.window === window && presetBar.subviews.count==6 && saved==draft)
        }
        accessibilityChanged()
    }
    func testSignal(_ scene:StudioSignal,fx enabled:Bool) {
        signal.selectedSegment=scene.rawValue;fx.state=enabled ? .on : .off;signalChanged()
    }
    func testActions() {
        selectLook(.grille)
        beam.doubleValue=0.36;edit(beam)
        amount.doubleValue=0.45;edit(amount)
        pitch.selectedSegment=3;edit(pitch)
        mask.selectItem(at:CRTMask.bgrSlot.rawValue);edit(mask)
        filter.selectItem(at:DisplayScaleFilter.bicubic.rawValue);edit(filter)
        precondition(draft.mask==CRTMask.bgrSlot.rawValue && draft.maskPitch==3)
        precondition(draft.intensity==0.36 && draft.maskStrength==0.45 && draft.scaleFilter == .bicubic)
        filter.selectItem(at:DisplayScaleFilter.allCases.count);edit(filter)
        precondition(draft.metalFXSpatial==true && draft.scaleFilter == .bilinear)
        filter.selectItem(at:DisplayScaleFilter.bicubic.rawValue);edit(filter)
        precondition(draft.metalFXSpatial==nil)
        zoom.selectedSegment=2;zoomChanged();wipe.doubleValue=0.24;wipeChanged()
        precondition(comparison.zoom==4 && comparison.split==0.24)
        zoom.selectedSegment=0;zoomChanged();wipe.doubleValue=0.46;wipeChanged()
        revert();precondition(draft==original)
    }
    func testApply(){ applySheet() }
    func testCancel(){ cancelSheet() }
    #endif
}
