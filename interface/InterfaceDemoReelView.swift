import Cocoa

// A small header-only native animation. No Metal view, guest clock or GPU jobs.
final class InterfaceDemoReelView:NSView {
    private var director=InterfaceDemoDirector(seed:UInt64.random(in:UInt64.min...UInt64.max))
    private var timer:Timer?,lastTime:Double?
    private var observers:[NSObjectProtocol]=[]
    private var accessibilityObserver:NSObjectProtocol?
    private var preview:(InterfaceDemoScene,Double)?
    var sceneChanged:((InterfaceDemoScene)->Void)?
    var theme=InterfaceTheme.motorsport {didSet{sync();needsDisplay=true}}
    var enabled=true {didSet{sync()}}
    var scene:InterfaceDemoScene{preview?.0 ?? director.scene}
    var phase:Double{preview?.1 ?? director.elapsed}
    var animating:Bool{timer != nil}
    private let scrollFont=NSFont(name:"Menlo-Bold",size:10) ?? .monospacedSystemFont(ofSize:10,weight:.bold)
    deinit{stop();removeObservers()}
    private func removeObservers(){
        for o in observers{NotificationCenter.default.removeObserver(o)};observers.removeAll()
        if let o=accessibilityObserver{NSWorkspace.shared.notificationCenter.removeObserver(o);accessibilityObserver=nil}
    }
    override func viewDidMoveToWindow(){
        super.viewDidMoveToWindow();removeObservers()
        if let window=window{
            let center=NotificationCenter.default
            for name in [NSWindow.didBecomeKeyNotification,NSWindow.didResignKeyNotification,NSWindow.didMiniaturizeNotification,NSWindow.didDeminiaturizeNotification,NSWindow.didChangeOcclusionStateNotification]{
                observers.append(center.addObserver(forName:name,object:window,queue:.main){[weak self] _ in self?.sync()})
            }
            for name in [NSApplication.didBecomeActiveNotification,NSApplication.didResignActiveNotification]{
                observers.append(center.addObserver(forName:name,object:NSApp,queue:.main){[weak self] _ in self?.sync()})
            }
            accessibilityObserver=NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,object:nil,queue:.main){[weak self] _ in self?.sync()}
        }
        sync()
    }
    func stop(){timer?.invalidate();timer=nil;lastTime=nil}
    func sync(){
        let visible=window.map{$0.isVisible && !$0.isMiniaturized && $0.occlusionState.contains(.visible)} ?? false
        let allowed=preview==nil && InterfaceDemoDirector.canAnimate(enabled:enabled,demoscene:theme == .demoscene,visible:visible && !isHiddenOrHasHiddenAncestor,key:window?.isKeyWindow==true,active:NSApp.isActive,reduced:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        guard allowed else{stop();needsDisplay=true;return}
        guard timer==nil else{return}
        lastTime=ProcessInfo.processInfo.systemUptime
        let t=Timer(timeInterval:1.0/15,repeats:true){[weak self] _ in self?.step()}
        t.tolerance=0.01;timer=t;RunLoop.main.add(t,forMode:.common)
    }
    private func step(){
        sync();guard timer != nil else{return}
        let now=ProcessInfo.processInfo.systemUptime,dt=lastTime.map{now-$0} ?? 0;lastTime=now
        if director.tick(dt){sceneChanged?(director.scene)}
        needsDisplay=true
    }
    func next(){preview=nil;director.next();sceneChanged?(director.scene);needsDisplay=true;sync()}
    func fixture(scene:InterfaceDemoScene,phase:Double){
        preview=(scene,max(0,min(17.99,phase.isFinite ? phase:0)));stop();sceneChanged?(scene);needsDisplay=true
    }
    private func color(_ rgb:UInt32)->NSColor{InterfaceDemosceneFX.color(rgb)}
    override func draw(_ dirtyRect:NSRect){
        guard theme == .demoscene,bounds.width>0,bounds.height>22,let context=NSGraphicsContext.current?.cgContext else{return}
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
                NSBezierPath(rect:NSRect(x:x,y:y,width:depth*0.65,height:depth*0.65)).fill()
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
                    color(accent).withAlphaComponent(0.12+0.24*z).setFill()
                    NSBezierPath(ovalIn:CGRect(x:center.x+cos(a)*rx,y:center.y+sin(a)*ry,width:1+z,height:1+z)).fill()
                }
            }
        case .plasma:
            for x in 0..<32 {for y in 0..<5{
                let a=sin(Double(x)*0.36+t*0.42)+sin(Double(y)*0.84-t*0.29)+sin(Double(x+y)*0.25+t*0.21)
                let p=(a+3)/6
                color(InterfaceDemosceneFX.copper[min(5,max(0,Int(p*6)))]).withAlphaComponent(0.045+p*0.14).setFill()
                NSBezierPath(rect:CGRect(x:w*CGFloat(x)/32,y:20+(h-20)*CGFloat(y)/5,width:w/32+0.5,height:(h-20)/5+0.5)).fill()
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
        let message=scene.title+"  ///  "+scene.message+"   ///   "
        let chars=Array(message),advance:CGFloat=6.25,span=CGFloat(chars.count)*advance
        let shift=CGFloat((t*42).truncatingRemainder(dividingBy:Double(max(1,span))))
        let wave=scene == .copper || scene == .vectors
        // At time zero text starts immediately. Draw only the visible glyphs.
        let first=max(0,Int(floor(Double(shift/advance)))-1)
        let count=min(320,Int(ceil(Double(w/advance)))+3)
        for i in first..<(first+count){
            let x=9+CGFloat(i)*advance-shift
            let y=5+(wave ? CGFloat(sin(t*2.0+Double(i)*0.28))*1.6:0)
            let ink=(i%11<5) ? accent:0xDBE9FF
            String(chars[i%chars.count]).draw(at:CGPoint(x:x,y:y),withAttributes:[.font:scrollFont,.foregroundColor:color(ink)])
        }
        context.restoreGState()
        for (i,rgb) in InterfaceDemosceneFX.copper.enumerated(){
            let band=CGRect(x:w*CGFloat(i)/6,y:0,width:w/6+0.5,height:3)
            context.saveGState();context.clip(to:band)
            InterfaceDemosceneFX.gradient(context,rect:band,colors:[0x281332,rgb,0xDFF7FF],locations:[0,0.5,1]);context.restoreGState()
        }
    }
}
