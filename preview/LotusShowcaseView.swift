import Cocoa

// Original, silent scene artwork; authentic footage is only the user's
// captured guest frames. Host animation runs only in the visible panel.
final class LotusShowcaseView:NSView {
    enum Mode {case presentation,replay,attract}
    private var mode:Mode = .presentation
    private var frames:[Data]
    private var attractPlan:LotusAttractPlan
    private var timer:Timer?,startTime:Double?,position=0.0
    private let cyan=NSColor(srgbRed:0.14,green:0.91,blue:0.96,alpha:1)
    private let yellow=NSColor(srgbRed:0.97,green:0.83,blue:0.14,alpha:1)
    private let green=NSColor(srgbRed:0.05,green:0.40,blue:0.29,alpha:1)
    private let ink=NSColor(srgbRed:0.90,green:0.95,blue:1,alpha:1)
    override var isFlipped:Bool{true}
    init(frames:[Data]){
        let valid=Array(frames.prefix(LotusAttractCapture.maxFrames)).filter{$0.count==LotusAttractCapture.bytes}
        self.frames=valid;self.attractPlan=LotusAttractPlan(frameCount:valid.count)
        super.init(frame:.zero);wantsLayer=true;layer?.cornerRadius=8;layer?.masksToBounds=true
        setAccessibilityLabel("Lotus Demoscene showcase. Original artwork or captured game frames.")
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    deinit{timer?.invalidate()}
    override func viewWillMove(toWindow newWindow:NSWindow?){if newWindow==nil{pause()};super.viewWillMove(toWindow:newWindow)}
    private var time:Double{position+(startTime.map{max(0,ProcessInfo.processInfo.systemUptime-$0)} ?? 0)}
    var hasReplay:Bool{!frames.isEmpty}
    func play(_ value:Mode){
        guard value != .replay || hasReplay else{return}
        pause();mode=value;position=0;needsDisplay=true
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else{return}
        startTime=ProcessInfo.processInfo.systemUptime
        let t=Timer(timeInterval:1.0/30,repeats:true){[weak self] _ in
            guard let self=self else{return}
            guard let w=self.window,w.isVisible,w.isKeyWindow,!w.isMiniaturized,!self.isHiddenOrHasHiddenAncestor,
                  !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else{self.pause();return}
            self.needsDisplay=true
        };timer=t;RunLoop.main.add(t,forMode:.common)
    }
    func pause(){position=time;startTime=nil;timer?.invalidate();timer=nil}
    func next(){pause();switch mode{case .presentation:position=LotusShowcaseTimeline.nextScene(position);case .replay:position+=LotusAttractCapture.interval;case .attract:position=attractPlan.next(position)};needsDisplay=true}
    func eraseReplay(){pause();frames.removeAll();attractPlan=LotusAttractPlan(frameCount:0);mode = .presentation;position=0;needsDisplay=true}
    private func fill(_ r:NSRect,_ c:NSColor){c.setFill();NSBezierPath(rect:r).fill()}
    private func label(_ text:String,_ rect:NSRect,size:CGFloat,color:NSColor,weight:NSFont.Weight = .medium,mono:Bool=true){
        let font=mono ? NSFont.monospacedSystemFont(ofSize:size,weight:weight):NSFont.systemFont(ofSize:size,weight:weight)
        let p=NSMutableParagraphStyle();p.lineBreakMode = .byTruncatingTail
        (text as NSString).draw(in:rect,withAttributes:[.font:font,.foregroundColor:color,.paragraphStyle:p])
    }
    private func polygon(_ points:[NSPoint],_ color:NSColor){
        guard let first=points.first else{return};let p=NSBezierPath();p.move(to:first);points.dropFirst().forEach{p.line(to:$0)};p.close();color.setFill();p.fill()
    }
    override func draw(_ dirtyRect:NSRect){
        guard bounds.width>0,bounds.height>0,let context=NSGraphicsContext.current else{return}
        fill(bounds,NSColor(srgbRed:0.025,green:0.035,blue:0.075,alpha:1))
        NSGraphicsContext.saveGraphicsState();defer{NSGraphicsContext.restoreGraphicsState()}
        let scale=min(bounds.width/800,bounds.height/300)
        let transform=NSAffineTransform();transform.translateX(by:(bounds.width-800*scale)/2,yBy:(bounds.height-300*scale)/2);transform.scale(by:scale);transform.concat()
        let canvas=NSRect(x:0,y:0,width:800,height:300)
        NSBezierPath(rect:canvas).addClip()
        let segment=mode == .attract ? attractPlan.playlist.position(time):nil
        let t=segment?.elapsed ?? time
        if (mode == .replay || segment?.id == "replay"),let i=LotusShowcaseTimeline.frameIndex(t,count:frames.count){
            // Pixels are taken directly from FramePacket.rgba, not Metal filters.
            if let provider=CGDataProvider(data:frames[i] as CFData),
               let cg=CGImage(width:320,height:200,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:1280,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent){
                let image=NSImage(cgImage:cg,size:NSSize(width:320,height:200));context.imageInterpolation = .none
                image.draw(in:NSRect(x:216,y:15,width:368,height:230),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
                label("ACTUAL GUEST CAPTURE  /  \(i+1) OF \(frames.count)",NSRect(x:22,y:257,width:756,height:23),size:15,color:cyan)
                label("8 samples/s max • silent preview • memory only",NSRect(x:22,y:280,width:756,height:18),size:11,color:ink)
            }
            return
        }
        let press=segment?.id == "press"
        let phase=LotusShowcaseTimeline.phase(t),chapter=press ? 2:LotusShowcaseTimeline.scene(t)
        // Smooth parallax, no strobing or external artwork.
        for i in 0..<62{
            let y=CGFloat((i*37+9)%126),speed=Double(6+(i%5)*7)
            let x=CGFloat((Double((i*127+11)%800)+phase*speed).truncatingRemainder(dividingBy:800))
            fill(NSRect(x:x,y:y,width:i%7==0 ? 2:1,height:1),cyan.withAlphaComponent(0.25+CGFloat(i%4)*0.14))
        }
        // Sunset, vector mountain silhouettes and original perspective road.
        for i in 0..<9{fill(NSRect(x:0,y:112+CGFloat(i*6),width:800,height:6),green.withAlphaComponent(0.13+CGFloat(i)*0.035))}
        polygon([.init(x:0,y:155),.init(x:100,y:111),.init(x:195,y:146),.init(x:285,y:95),.init(x:392,y:155)],green.withAlphaComponent(0.7))
        polygon([.init(x:415,y:155),.init(x:543,y:98),.init(x:653,y:142),.init(x:748,y:109),.init(x:800,y:143),.init(x:800,y:155)],green.withAlphaComponent(0.55))
        polygon([.init(x:394,y:153),.init(x:406,y:153),.init(x:750,y:300),.init(x:50,y:300)],NSColor(white:0.10,alpha:1))
        for j in 0..<11{
            let z=(Double(j)/11+phase*0.35).truncatingRemainder(dividingBy:1),p=CGFloat(z*z)
            let y=153+147*p,half=6+344*p
            fill(NSRect(x:400-half,y:y,width:2+4*p,height:1+5*p),yellow.withAlphaComponent(0.8))
            fill(NSRect(x:400+half-2,y:y,width:2+4*p,height:1+5*p),yellow.withAlphaComponent(0.8))
            fill(NSRect(x:399-3*p,y:y,width:2+6*p,height:1+7*p),ink.withAlphaComponent(0.65))
        }
        fill(NSRect(x:0,y:0,width:800,height:30),NSColor.black.withAlphaComponent(0.75))
        label("ULTIMATE STUDIO  //  AMIGA RECOMP KIT",NSRect(x:16,y:7,width:768,height:22),size:13,color:cyan,weight:.semibold)
        fill(NSRect(x:25,y:49,width:750,height:123),NSColor.black.withAlphaComponent(0.82))
        switch chapter {
        case 0:
            label("ULTIMATE LOTUS 2",NSRect(x:44,y:65,width:710,height:60),size:46,color:yellow,weight:.heavy)
            label("TURBO CHALLENGE II  /  COMMODORE AMIGA  /  1991",NSRect(x:47,y:132,width:704,height:26),size:17,color:ink)
        case 1:
            label("MAGNETIC FIELDS",NSRect(x:44,y:62,width:710,height:48),size:36,color:yellow,weight:.heavy)
            label("SHAUN SOUTHERN  •  ANDREW MORRIS  •  BARRY LEITCH",NSRect(x:47,y:113,width:704,height:23),size:16,color:ink)
            label("ORIGINAL PUBLISHER: GREMLIN GRAPHICS",NSRect(x:47,y:138,width:704,height:22),size:14,color:cyan)
        case 2:
            let reviews=LotusPressReview.original1991
            let index=min(reviews.count-1,Int(press ? t/2:(phase-12)/2))
            let r=reviews[max(0,index)]
            label("THE PRESS  /  1991",NSRect(x:44,y:61,width:710,height:26),size:18,color:cyan)
            label(r.magazine.uppercased()+"   "+r.score,NSRect(x:44,y:91,width:710,height:43),size:30,color:yellow,weight:.heavy)
            label(r.date+"  •  ISSUE "+r.edition+"  •  P. "+r.page,NSRect(x:47,y:140,width:704,height:21),size:14,color:ink)
        default:
            label("NEO68K  //  ARM64",NSRect(x:44,y:67,width:710,height:47),size:35,color:yellow,weight:.heavy)
            label("METAL PRESENTATION   /   PAULA AUDIO",NSRect(x:47,y:116,width:704,height:22),size:18,color:ink)
            label("INTERFACE STUDIO   •   ORIGINAL GAME ARCHIVE",NSRect(x:47,y:141,width:704,height:22),size:14,color:cyan)
        }
        fill(NSRect(x:0,y:265,width:800,height:35),NSColor.black.withAlphaComponent(0.9))
        let scrollText="ORIGINAL PROCEDURAL DEMOSCENE   ///   LOTUS 1991   ///   PRESS ARCHIVE   ///   CAPTURED REPLAY   ///   "
        let x=CGFloat((phase*44).truncatingRemainder(dividingBy:850))
        // Two copies keep the original text scroller moving within a clipped strip.
        label(scrollText,NSRect(x:16-x,y:272,width:1120,height:22),size:14,color:cyan)
        label(scrollText,NSRect(x:866-x,y:272,width:1120,height:22),size:14,color:cyan)
    }
}
