import Cocoa
import QuartzCore
import CoreText

private protocol DemoFrameClock:AnyObject{func invalidate()}

// View-bound display link: follows the actual monitor, not a global timer.
// The view owns the wrapper; the callback holds a weak view reference.
@available(macOS 14.0, *)
private final class DemoVSyncClock:NSObject,DemoFrameClock{
    private var link:CADisplayLink?
    private let tick:(Double)->Void
    init(view:NSView,target:Int,automatic:Bool,tick:@escaping(Double)->Void){
        self.tick=tick;super.init()
        let display=view.displayLink(target:self,selector:#selector(fire(_:)))
        let requested=Float(target),minimum=automatic ? min(60,requested):requested
        display.preferredFrameRateRange=CAFrameRateRange(minimum:minimum,maximum:requested,preferred:requested)
        link=display;display.add(to:.main,forMode:.common)
    }
    @objc private func fire(_ sender:CADisplayLink){tick(sender.targetTimestamp)}
    func invalidate(){link?.invalidate();link=nil}
}
private final class DemoTimerClock:DemoFrameClock{
    private var timer:Timer?
    init(target:Int,tick:@escaping(Double)->Void){
        let t=Timer(timeInterval:1.0/Double(target),repeats:true){_ in tick(CACurrentMediaTime())}
        t.tolerance=0.001;timer=t;RunLoop.main.add(t,forMode:.common)
    }
    func invalidate(){timer?.invalidate();timer=nil}
    deinit{invalidate()}
}

// Cache the glyph codes, font and colour runs once, then draw two CoreText
// batches per frame. Fractional glyph positions keep the scroll subpixel smooth.
private final class DemoScrollGlyphs{
    let font=CTFontCreateWithName("Menlo-Bold" as CFString,10,nil)
    private var messages:[InterfaceDemoScene:[CGGlyph]]=[:]
    func glyphs(_ scene:InterfaceDemoScene)->[CGGlyph]{
        if let g=messages[scene]{return g}
        let chars=Array((scene.title+"  ///  "+scene.message+"   ///   ").utf16)
        var g=[CGGlyph](repeating:0,count:chars.count)
        _=CTFontGetGlyphsForCharacters(font,chars,&g,chars.count)
        messages[scene]=g;return g
    }
    func draw(context:CGContext,scene:InterfaceDemoScene,phase:Double,width:CGFloat){
        let glyphs=glyphs(scene);guard !glyphs.isEmpty,width>18 else{return}
        let advance:CGFloat=6.25,span=CGFloat(glyphs.count)*advance
        let shift=CGFloat((phase*42).truncatingRemainder(dividingBy:Double(span)))
        let first=max(0,Int(floor(Double(shift/advance)))-1)
        let count=min(320,Int(ceil(Double(width/advance)))+3)
        let wave=scene == .copper || scene == .vectors
        var accentGlyphs=[CGGlyph](),accentPositions=[CGPoint](),inkGlyphs=[CGGlyph](),inkPositions=[CGPoint]()
        accentGlyphs.reserveCapacity(count);accentPositions.reserveCapacity(count)
        inkGlyphs.reserveCapacity(count);inkPositions.reserveCapacity(count)
        for i in first..<(first+count){
            let point=CGPoint(x:9+CGFloat(i)*advance-shift,y:6.5+(wave ? CGFloat(sin(phase*2+Double(i)*0.28))*1.6:0))
            let g=glyphs[i%glyphs.count]
            if i%11<5{accentGlyphs.append(g);accentPositions.append(point)}
            else{inkGlyphs.append(g);inkPositions.append(point)}
        }
        context.textMatrix = .identity
        context.setShouldSubpixelPositionFonts(true);context.setShouldSubpixelQuantizeFonts(false)
        for (g,p,rgb) in [(accentGlyphs,accentPositions,scene.accent),(inkGlyphs,inkPositions,UInt32(0xDBE9FF))] where !g.isEmpty{
            context.setFillColor(InterfaceDemosceneFX.color(rgb).cgColor)
            CTFontDrawGlyphs(font,g,p,g.count,context)
        }
    }
}

// A small header-only native animation. No Metal view or guest clock dependency.
final class InterfaceDemoReelView:NSView {
    private var director=InterfaceDemoDirector(seed:UInt64.random(in:UInt64.min...UInt64.max))
    private var clock:DemoFrameClock?,lastTime:Double?
    private var clockTarget=0
    var refreshMode=InterfaceDemoRate.automatic {didSet{if oldValue != refreshMode{stop();sync()}}}
    var requestedRate:Int{
        let maximum=window?.screen?.maximumFramesPerSecond ?? 60
        if #available(macOS 14.0, *){return refreshMode.target(screenMaximum:maximum,nativeLink:true)}
        return refreshMode.target(screenMaximum:maximum,nativeLink:false)
    }
    private(set) var callbackCount:UInt64=0
    private(set) var drawCount:UInt64=0
    var measureDrawTime=false
    private(set) var drawTimes:[Double]=[]
    private let scroll=DemoScrollGlyphs()
    private var observers:[NSObjectProtocol]=[]
    private var accessibilityObserver:NSObjectProtocol?
    private var preview:(InterfaceDemoScene,Double)?
    var sceneChanged:((InterfaceDemoScene)->Void)?
    var theme=InterfaceTheme.motorsport {didSet{sync();needsDisplay=true}}
    var enabled=true {didSet{sync()}}
    var scene:InterfaceDemoScene{preview?.0 ?? director.scene}
    var phase:Double{preview?.1 ?? director.elapsed}
    var animating:Bool{clock != nil}
    deinit{stop();removeObservers()}
    private func removeObservers(){
        for o in observers{NotificationCenter.default.removeObserver(o)};observers.removeAll()
        if let o=accessibilityObserver{NSWorkspace.shared.notificationCenter.removeObserver(o);accessibilityObserver=nil}
    }
    override func viewDidMoveToWindow(){
        super.viewDidMoveToWindow();removeObservers()
        if let window=window{
            let center=NotificationCenter.default
            for name in [NSWindow.didBecomeKeyNotification,NSWindow.didResignKeyNotification,NSWindow.didMiniaturizeNotification,NSWindow.didDeminiaturizeNotification,NSWindow.didChangeOcclusionStateNotification,NSWindow.didChangeScreenNotification]{
                observers.append(center.addObserver(forName:name,object:window,queue:.main){[weak self] _ in self?.sync()})
            }
            for name in [NSApplication.didBecomeActiveNotification,NSApplication.didResignActiveNotification]{
                observers.append(center.addObserver(forName:name,object:NSApp,queue:.main){[weak self] _ in self?.sync()})
            }
            accessibilityObserver=NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil,queue:.main){[weak self] _ in self?.sync()}
        }
        sync()
    }
    func stop(){clock?.invalidate();clock=nil;clockTarget=0;lastTime=nil}
    private var allowed:Bool{
        let visible=window.map{$0.isVisible && !$0.isMiniaturized && $0.occlusionState.contains(.visible)} ?? false
        return preview==nil && InterfaceDemoDirector.canAnimate(enabled:enabled,demoscene:theme == .demoscene,visible:visible && !isHiddenOrHasHiddenAncestor,key:window?.isKeyWindow==true,active:NSApp.isActive,reduced:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }
    func sync(){
        guard allowed else{stop();needsDisplay=true;return}
        let target=requestedRate
        guard clock==nil || clockTarget != target else{return}
        stop();clockTarget=target
        if #available(macOS 14.0, *){
            clock=DemoVSyncClock(view:self,target:target,automatic:refreshMode == .automatic){[weak self] in self?.step($0)}
        }else{
            clock=DemoTimerClock(target:target){[weak self] in self?.step($0)}
        }
    }
    private func step(_ timestamp:Double){
        // Notifications handle focus, monitor changes, and Reduce Motion.
        // Recheck the gate so a hidden view never keeps a high-rate clock.
        guard allowed else{stop();return}
        guard timestamp.isFinite else{return}
        callbackCount &+= 1
        if let last=lastTime{
            // A duplicate or backwards target timestamp must not jump the phase.
            guard timestamp>last else{return}
            if director.tick(timestamp-last){sceneChanged?(director.scene)}
        }
        lastTime=timestamp;needsDisplay=true
    }
    func next(){preview=nil;director.next();sceneChanged?(director.scene);needsDisplay=true;sync()}
    func fixture(scene:InterfaceDemoScene,phase:Double){
        preview=(scene,max(0,min(17.99,phase.isFinite ? phase:0)));stop();sceneChanged?(scene);needsDisplay=true
    }
    private func color(_ rgb:UInt32)->NSColor{InterfaceDemosceneFX.color(rgb)}
    override func draw(_ dirtyRect:NSRect){
        guard theme == .demoscene,bounds.width>0,bounds.height>22,let context=NSGraphicsContext.current?.cgContext else{return}
        drawCount &+= 1
        let start=measureDrawTime ? CACurrentMediaTime():0
        defer{if measureDrawTime && drawTimes.count<4096{drawTimes.append(CACurrentMediaTime()-start)}}
        let t=phase,scene=scene,accent=scene.accent,w=bounds.width,h=bounds.height
        context.saveGState();defer{context.restoreGState()}
        NSBezierPath(roundedRect:bounds,xRadius:10,yRadius:10).addClip()
        InterfaceDemosceneFX.gradient(context,rect:bounds,colors:scene.colors,locations:[0,0.48,1])
        switch scene {
        case .stars:
            for i in 0..<80{
                let depth=Double(i%3+1),speed=depth*11
                let base=Double((i*137+17)%1139)/1139*Double(w)
                let x=(base+t*speed).truncatingRemainder(dividingBy:Double(w))
                let y=Double((i*47+11)%79)/79*Double(h-24)+20
                color(i%4==0 ? 0xFB72D7:0x84E7FF).withAlphaComponent(0.12+depth*0.12).setFill()
                context.fill(CGRect(x:x,y:y,width:depth*0.65,height:depth*0.65))
            }
        case .copper:
            for i in 0..<7{
                let y=20+CGFloat(0.5+0.5*sin(t*0.72+Double(i)*0.63))*(h-28)
                let band=CGRect(x:0,y:y,width:w,height:5)
                context.saveGState();context.clip(to:band);context.setAlpha(0.24)
                InterfaceDemosceneFX.gradient(context,rect:band,colors:[0x210D33,InterfaceDemosceneFX.copper[i%6],0xFFE6B7],locations:[0,0.48,1])
                context.restoreGState()
            }
        case .tunnel:
            let center=CGPoint(x:w*0.56,y:h*0.58)
            for i in 0..<9{
                let z=(Double(i)/9+t*0.08).truncatingRemainder(dividingBy:1)
                let rx=CGFloat(z*z)*w*0.47+4,ry=CGFloat(z*z)*(h-15)*0.62+3
                for j in 0..<14{
                    let a=Double(j)*Double.pi/7+t*0.12
                    color(accent).withAlphaComponent((0.12+0.24*z)*InterfaceDemoMotion.tunnelEnvelope(z)).setFill()
                    context.fillEllipse(in:CGRect(x:center.x+cos(a)*rx,y:center.y+sin(a)*ry,width:1+z,height:1+z))
                }
            }
        case .plasma:
            for x in 0..<32 {for y in 0..<5{
                let a=sin(Double(x)*0.36+t*0.42)+sin(Double(y)*0.84-t*0.29)+sin(Double(x+y)*0.25+t*0.21)
                let p=(a+3)/6
                // Interpolate between adjacent palette entries instead of jumping
                // to the next colour band. Keep the deliberate low-res demo look.
                let value=min(5,max(0,p*5)),index=Int(value),next=min(5,index+1)
                let rgb=InterfaceDemoMotion.mixedRGB(InterfaceDemosceneFX.copper[index],InterfaceDemosceneFX.copper[next],value-Double(index))
                color(rgb).withAlphaComponent(0.045+p*0.14).setFill()
                context.fill(CGRect(x:w*CGFloat(x)/32,y:20+(h-20)*CGFloat(y)/5,width:w/32+0.5,height:(h-20)/5+0.5))
            }}
        case .vectors:
            // Three original projected wireframe cubes, bounded perspective.
            for k in 0..<3{
                let a=t*0.55+Double(k)*0.8,b=t*0.35+Double(k)*0.4
                let center=CGPoint(x:w*(0.39+CGFloat(k)*0.13),y:h*0.59)
                var points:[CGPoint]=[]
                for i in 0..<8{
                    let x=Double(i&1 == 0 ? -1:1),y=Double(i&2 == 0 ? -1:1),z=Double(i&4 == 0 ? -1:1)
                    let u=x*cos(a)+z*sin(a),d=z*cos(a)-x*sin(a)
                    let v=y*cos(b)-d*sin(b),depth=d*cos(b)+y*sin(b),scale=18/(3.8+depth)
                    points.append(CGPoint(x:center.x+u*scale*3,y:center.y+v*scale*2))
                }
                let path=NSBezierPath()
                for i in 0..<8{for bit in [1,2,4] where i&bit==0{path.move(to:points[i]);path.line(to:points[i|bit])}}
                color(k%2==0 ? accent:0xA991FF).withAlphaComponent(0.38).setStroke();path.lineWidth=0.9;path.stroke()
            }
        }
        let strip=CGRect(x:0,y:0,width:w,height:19)
        color(0x080A19).withAlphaComponent(0.96).setFill();NSBezierPath(rect:strip).fill()
        context.saveGState();context.clip(to:CGRect(x:9,y:3,width:max(0,w-18),height:15))
        scroll.draw(context:context,scene:scene,phase:t,width:w)
        context.restoreGState()
        for (i,rgb) in InterfaceDemosceneFX.copper.enumerated(){
            let band=CGRect(x:w*CGFloat(i)/6,y:0,width:w/6+0.5,height:3)
            context.saveGState();context.clip(to:band)
            InterfaceDemosceneFX.gradient(context,rect:band,colors:[0x281332,rgb,0xDFF7FF],locations:[0,0.5,1]);context.restoreGState()
        }
    }
}
