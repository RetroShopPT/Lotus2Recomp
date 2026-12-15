import Cocoa
import Metal
import MetalFX

@main struct DisplayStudioTest {
    static func bytes(_ image:CGImage) -> Data { image.dataProvider!.data! as Data }
    static func checkMasks() throws {
        let keys=["original","off","rgb","bgr","fine","slot","dot","delta","arcade","mono","wide-grille","fine-slot","cluster","neutral-grid"]
        precondition(CRTMask.allCases.prefix(keys.count).map{$0.key} == keys)
        precondition(CRTMask.allCases.count==18 && Set(CRTMask.allCases.map{$0.key}).count==18)
        for mask in CRTMask.allCases {
            var p=CRTProfile.clean;p.mask=mask.rawValue;p.maskStrength=0.78
            let data=try JSONEncoder().encode(p)
            let restored=try JSONDecoder().decode(CRTProfile.self,from:data)
            precondition(restored==p)
            for y in 0..<24 {
                for x in 0..<24 {
                    precondition(mask.cell(x,y)==mask.cell(x+24,y+24))
                    let rgb=CRTMask.rgbSlot.cell(x,y), bgr=CRTMask.bgrSlot.cell(x,y)
                    precondition(rgb.x==bgr.z && rgb.y==bgr.y && rgb.z==bgr.x)
                }
            }
        }
        print("PASS D14 stable legacy IDs, 18 profile round trips, periodicity and mirrored RGB/BGR slots")
    }
    static func checkOptics() throws {
        var p=CRTProfile.clean
        let legacy=try JSONEncoder().encode(p)
        precondition(!String(decoding:legacy,as:UTF8.self).contains("optics"))
        let old=try JSONDecoder().decode(CRTProfile.self,from:legacy)
        precondition(old==p && old.optics==nil)
        let bad=CRTOptics(curvature:2,red:-3,blue:3,halfLifeMS:.nan)
        precondition(bad.canonical==CRTOptics(curvature:1,red:-1.5,blue:1.5,halfLifeMS:0))
        precondition(CRTOptics().canonical==nil)
        var variants=[Data]()
        let renderer=try StudioRenderer()
        let miniatures=try renderer.gallery()
        precondition(miniatures.count==6)
        for monitor in StudioMonitor.allCases {
            p=monitor.applying(to:.clean)
            precondition(monitor.applying(to:p)==p)
            let json=try JSONEncoder().encode(p)
            let decoded=try JSONDecoder().decode(CRTProfile.self,from:json)
            precondition(decoded==p && p.options.optics==p.optics)
            let direct=try renderer.render(.horizon,scale:1,profile:p,metalFX:false)
            let data=bytes(direct)
            precondition(bytes(miniatures[monitor.rawValue])==data && !variants.contains(data))
            variants.append(data)
        }
        let layout=RTGSurfaceLayout(width:256,height:160)!
        let white=try renderer.solid(layout,level:255)
        let black=try renderer.solid(layout,level:0)
        var lines=Data(repeating:0,count:256*160*4)
        for n in 0..<(256*160) {
            lines[n*4+3]=255
            if n%256==128 {for channel in 0...2 {lines[n*4+channel]=255}}
        }
        let bar=try renderer.testTexture(lines,layout:layout)
        func draw(_ src:MTLTexture,_ optics:CRTOptics?,_ time:Double=0,_ history:CRTPhosphor?=nil) throws->Data {
            var profile=CRTProfile.clean
            profile.optics=optics
            let result=try renderer.render(.horizon,scale:1,profile:profile,metalFX:false,input:src,history:history,time:time)
            return bytes(result)
        }
        func pixel(_ b:Data,_ x:Int=256,_ y:Int=160)->[UInt8] {
            let at=(y*512+x)*4
            return [b[at+2],b[at+1],b[at]]
        }
        let native=try draw(bar,nil),flat=try draw(bar,CRTOptics())
        precondition(native==flat && pixel(native)==[255,255,255])
        let zero=try draw(bar,CRTOptics(halo:0,glass:0,beamShape:0,maskSoftness:0))
        precondition(zero==native)
        let bloom=try draw(bar,CRTOptics(halo:1))
        precondition(pixel(bloom,254).contains{$0>10} && pixel(bloom,220)==[0,0,0])
        let glass=try draw(black,CRTOptics(glass:1))
        let flatBlack=try draw(black,nil)
        precondition(glass != flatBlack)
        var tube=StudioMonitor.arcade.applying(to:.clean)
        tube.optics=nil
        let unfiltered=bytes(try renderer.render(.chart,scale:2,profile:tube,metalFX:false))
        for surface in [CRTOptics(beamShape:1),CRTOptics(maskSoftness:1)] {
            tube.optics=surface
            let filtered=bytes(try renderer.render(.chart,scale:2,profile:tube,metalFX:false))
            precondition(filtered != unfiltered)
        }
        let d17=CRTOptics(curvature:0.4,halo:0.7,glass:0.2,beamShape:0.5,maskSoftness:0.3)
        let decoded=try JSONDecoder().decode(CRTOptics.self,from:JSONEncoder().encode(d17))
        precondition(decoded==d17 && decoded.surfaceVector==SIMD4<Float>(0.7,0.2,0.5,0.3))
        precondition(CRTOptics(halo:.infinity,glass:-1,beamShape:0,maskSoftness:0).canonical==nil)
        let legacyTube=try JSONDecoder().decode(CRTOptics.self,from:Data("{\"curvature\":0.4,\"red\":0,\"blue\":0,\"halfLifeMS\":0}".utf8))
        precondition(legacyTube.surfaceVector == .zero)
        print("PASS D17 zero bypass, D16 JSON, bounded bloom, glass, beam and physical mask")
        let split=try draw(bar,CRTOptics(red:1,blue:-1))
        precondition(pixel(split,254)==[0,0,255] && pixel(split)==[0,255,0] && pixel(split,258)==[255,0,0])
        let rounded=try draw(white,CRTOptics(curvature:1))
        for x in [0,511] {for y in [0,319]{precondition(pixel(rounded,x,y)==[0,0,0])}}
        precondition(pixel(rounded)==[255,255,255] && pixel(rounded,256,2)==[255,255,255])
        let hold=CRTOptics(halfLifeMS:50)
        let playback=CRTPhosphor()
        let none=try draw(black,nil,0,playback)
        precondition(playback.surfaceCount==0 && pixel(none)==[0,0,0])
        let full=try draw(white,hold,1,playback)
        let half=try draw(black,hold,1.05,playback)
        let quarter=try draw(black,hold,1.10,playback)
        precondition(pixel(full)==[255,255,255] && pixel(half).allSatisfy{abs(Int($0)-188)<=1})
        precondition(pixel(quarter).allSatisfy{abs(Int($0)-137)<=1} && playback.surfaceCount==2)
        let reset=try draw(black,hold,1.75,playback)
        precondition(reset==none)
        _=try draw(white,hold,2,playback)
        let rewind=try draw(black,hold,1,playback)
        precondition(rewind==none)
        for hz in [30,60,120] {
            playback.reset()
            _=try draw(white,hold,0,playback)
            var last=Data()
            for step in 1...(hz/10) {last=try draw(black,hold,Double(step)/Double(hz),playback)}
            precondition(pixel(last).allSatisfy{abs(Int($0)-137)<=1})
        }
        _=try draw(black,nil,2,playback)
        precondition(playback.surfaceCount==0)
        let moving=StudioMonitor.longGlow.applying(to:.clean)
        var direct=moving;direct.optics?.halfLifeMS=0
        let t0=try renderer.pair(.sweep,scale:1,original:direct,draft:moving,metalFX:false,time:0)
        let t1=try renderer.pair(.sweep,scale:1,original:direct,draft:moving,metalFX:false,time:1.0/30)
        precondition(zip(bytes(t0.0),bytes(t0.1)).allSatisfy{abs(Int($0.0)-Int($0.1))<=2})
        precondition(zip(bytes(t1.0),bytes(t1.1)).filter{Int($0.1)-Int($0.0)>30}.count>500)
        let restart=try renderer.pair(.sweep,scale:1,original:direct,draft:moving,metalFX:false,time:0)
        precondition(bytes(restart.1)==bytes(t0.1))
        print("PASS D16 six distinct Metal previews, old profile bypass, curvature, red/green/blue positions and independent histories")
        print("PASS D16 linear decay to 188 and 137, 30/60/120 Hz parity, two history surfaces, discontinuity and disabled release")
    }
    static func checkMetal() throws {
        let renderer=try StudioRenderer()
        for signal in StudioSignal.allCases {
            for factor in 1...2 {
                let plain=try renderer.render(signal,scale:factor,profile:.clean,metalFX:false)
                precondition(plain.width==512*factor && plain.height==320*factor)
                let reference=bytes(plain)
                precondition(Set(reference).count>32)
                for look in StudioLook.allCases {
                    let p=look.applying(to:.clean)
                    precondition(look.applying(to:p)==p)
                    let (a,b)=try renderer.pair(signal,scale:factor,original:.clean,draft:p,metalFX:false)
                    precondition(bytes(a)==reference && (bytes(b)==reference) == (look == .clean))
                }
                if MTLFXSpatialScalerDescriptor.supportsDevice(renderer.device) {
                    let (a,b)=try renderer.pair(signal,scale:factor,original:.clean,draft:.clean,metalFX:true)
                    let scaled=bytes(b)
                    precondition(bytes(a)==reference && scaled != reference && Set(scaled).count>32)
                    print("PASS MetalFX Spatial",signal,plain.width,plain.height)
                }
            }
        }
        if MTLFXSpatialScalerDescriptor.supportsDevice(renderer.device) {
            var profile=StudioLook.slot.applying(to:.clean)
            profile.scaleFilter = .bilinear
            profile.optics=CRTOptics(curvature:0.25,halo:0.4,glass:0.2,beamShape:0.5,maskSoftness:0.25)
            let native=bytes(try renderer.render(.chart,scale:2,profile:profile,metalFX:false))
            profile.metalFXSpatial=true
            let count=renderer.testSpatialFrames
            let enhanced=bytes(try renderer.render(.chart,scale:2,profile:profile,metalFX:false))
            precondition(renderer.testSpatialFrames==count+1 && enhanced != native)
            let repeated=bytes(try renderer.render(.chart,scale:2,profile:profile,metalFX:false))
            precondition(repeated==enhanced && renderer.testSpatialFrames==count+2 && renderer.testSpatialPool.hits>0)
            let decoded=try JSONDecoder().decode(CRTProfile.self,from:JSONEncoder().encode(profile))
            precondition(decoded==profile && decoded.options.metalFXSpatial==true)
            // With a uniform source, source-row scanline phase and physical mask pixel pattern
            // are unchanged by the scaler (allow small UNORM conversion error).
            let layout=RTGSurfaceLayout(width:256,height:160)!
            let white=try renderer.solid(layout,level:255)
            var flat=StudioLook.slot.applying(to:.clean);flat.scaleFilter = .bilinear
            let a=bytes(try renderer.render(.chart,scale:2,profile:flat,metalFX:false,input:white))
            flat.metalFXSpatial=true
            let b=bytes(try renderer.render(.chart,scale:2,profile:flat,metalFX:false,input:white))
            precondition(zip(a,b).allSatisfy{abs(Int($0.0)-Int($0.1))<=2})
            // Phosphor produces RGBA16Float, deliberately bypasses spatial
            // rather than down-converting history or changing persistence.
            let before=renderer.testSpatialFrames
            flat.optics=CRTOptics(halfLifeMS:35)
            _=try renderer.render(.chart,scale:2,profile:flat,metalFX:false,input:white,history:CRTPhosphor(),time:1)
            precondition(renderer.testSpatialFrames==before)
            print("PASS D18 composed MetalFX+CRT, deterministic output, original beam/mask pitch, pooled reuse and persistence fallback")
        }
        let base=try renderer.render(.chart,scale:2,profile:.clean,metalFX:false)
        for mask in CRTMask.allCases where mask.rawValue >= 14 {
            for pitch in 1...3 {
                var p=CRTProfile.clean;p.mask=mask.rawValue;p.maskPitch=pitch;p.maskStrength=0.7
                let masked=try renderer.render(.chart,scale:2,profile:p,metalFX:false)
                precondition(bytes(masked) != bytes(base))
                p.maskStrength=0
                let neutral=try renderer.render(.chart,scale:2,profile:p,metalFX:false)
                precondition(bytes(neutral)==bytes(base))
            }
        }
        print("PASS D16 three signals at both backing scales, six looks, four masks across three pitches and zero bypass")
    }
    @MainActor static func wait(_ view:DisplayStudioView) {
        let deadline=Date().addingTimeInterval(45)
        while !view.ready && Date()<deadline { RunLoop.main.run(until:Date().addingTimeInterval(0.03)) }
        precondition(view.ready,"Studio preview deadline")
    }
    @MainActor static func snapshot(_ view:DisplayStudioView,_ name:String) throws {
        guard let folder=ProcessInfo.processInfo.environment["STUDIO_PROOF_DIR"] else{return}
        view.layoutSubtreeIfNeeded();view.displayIfNeeded()
        guard let rep=view.bitmapImageRepForCachingDisplay(in:view.bounds) else{throw PreviewError.mismatch}
        view.cacheDisplay(in:view.bounds,to:rep)
        guard let image=rep.representation(using:.png,properties:[:]),image.count>18000 else{throw PreviewError.mismatch}
        let url=URL(fileURLWithPath:folder).appendingPathComponent(name+".png")
        try image.write(to:url,options:.atomic)
        print("PASS native preview",name,rep.pixelsWide,rep.pixelsHigh,image.count)
    }
    static func checkSamples() throws {
        var s=StudioSample(generation:41)
        precondition(!s.record(Double.nan) && !s.record(0))
        for index in 0...240 {
            let time=100.0+Double(index)/60
            precondition(s.record(time) && !s.record(time))
            s.submittedFrame()
            s.receive(time,generation:40)
            if index<228 {s.receive(time,generation:41)}
        }
        precondition(!s.reliable && s.stale==241)
        s.receive(.infinity,generation:41);s.receive(0,generation:41)
        s.receive(100,generation:41)
        precondition(!s.reliable && s.rejected==2)
        s.receive(100+228.0/60,generation:41)
        precondition(s.reliable && abs(StudioSample.rate(s.sortedTimes)!-60)<0.001)
        precondition(abs(s.p95!-1000/60)<0.001)
        var r=StudioSample(generation:12)
        for i in 0...480 {
            let t=10+Double(i)/120
            precondition(r.record(t))
            if i<400 {r.submittedFrame();r.receive(t,generation:12)}
        }
        precondition(!r.reliable && r.coverage==1 && abs(StudioSample.rate(r.callbacks)!-120)<0.001)
        precondition(StudioSample.request(0,limit:120)==nil && StudioSample.request(2,limit:120)==120)
        precondition(StudioSample.request(1,limit:48)==48 && StudioSample.request(1,limit:120)==60)
        let internalID=StudioScreenID(number:1,scale:2,maximumHz:120,supportsEDR:true)
        let externalID=StudioScreenID(number:2,scale:1,maximumHz:60,supportsEDR:false)
        precondition(internalID != externalID)
        precondition(!StudioSample(generation:42).reliable)
        precondition(Double(StudioSteps.levels(1.1259).last!)<=1.1259)
        for (now,cap,expected) in [(1.0,16.0,1.0),(1.6,16,1.6),(12,16,2),(-1,4,1),(4,1,1),(Double.nan,4,1),(2,Double.infinity,1)] {
            precondition(StudioSample.peak(enabled:true,current:now,maximum:cap)==expected)
            precondition(StudioSample.peak(enabled:false,current:now,maximum:cap)==1)
        }
        print("PASS D15 stale and duplicate timestamps, invalid samples, 95% coverage, rate bounds and EDR clamps")
        guard let device=MTLCreateSystemDefaultDevice(),let steps=StudioSteps(device),
              let queue=device.makeCommandQueue() else{throw PreviewError.metal}
        let descriptor=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:StudioSteps.width,height:StudioSteps.height,mipmapped:false)
        descriptor.storageMode = .shared
        guard let surface=device.makeTexture(descriptor:descriptor) else{throw PreviewError.texture}
        for top in [1.0,1.25,1.75,2.0,1.0] {
            let cmd=queue.makeCommandBuffer()!
            precondition(steps.encode(cmd,target:surface,peak:top))
            cmd.commit();cmd.waitUntilCompleted()
            precondition(cmd.status == .completed)
            var pixels=[SIMD4<Float16>](repeating:.zero,count:surface.width*surface.height)
            pixels.withUnsafeMutableBytes { raw in
                surface.getBytes(raw.baseAddress!,bytesPerRow:surface.width*8,
                                 from:MTLRegionMake2D(0,0,surface.width,surface.height),mipmapLevel:0)
            }
            for (index,pixel) in pixels.enumerated() {
                let x=index%264
                let value:Float16=(x%44==43 && x<263) ? 0 :
                    Float16([0.04,0.18,0.5,1.0,min(1.5,top),top][x/44])
                precondition(pixel==SIMD4<Float16>(value,value,value,1))
            }
        }
        print("PASS D15 36960 RGBA16Float calibration pixels including 1x, 1.25x, 1.75x, 2x and fallback")
    }

    @MainActor static func spin(_ seconds:Double){
        let end=Date().addingTimeInterval(seconds)
        repeat {
            if let event=NSApp.nextEvent(matching:.any,until:end,inMode:.default,dequeue:true){NSApp.sendEvent(event)}
            NSApp.updateWindows()
        } while Date()<end
    }
    // Explicit, local opt-in. The panel draws only generated signals and
    // captures only its own view. It never requests keyboard focus.
    @MainActor static func galleryTest() throws {
        let w=NSWindow(contentRect:NSRect(origin:.zero,size:DisplayStudioView.viewSize),
                       styleMask:.borderless,backing:.buffered,defer:false)
        let v=DisplayStudioView(profile:.clean)
        w.contentView=v
        v.toggleMonitors()
        for model in StudioMonitor.allCases {
            v.monitors.testChoose(model.rawValue);wait(v)
            precondition(v.draft==model.applying(to:.clean) && v.monitors.hasImages)
        }
        for (i,n) in [0.61,1.12,-0.52,49.0].enumerated(){v.monitors.testSlider(i,n)}
        wait(v)
        precondition(v.draft.optics==CRTOptics(curvature:0.61,red:1.12,blue:-0.52,halfLifeMS:49))
        v.monitors.testPage()
        for (i,n) in [0.61,0.24,0.73,0.42].enumerated(){v.monitors.testSlider(i,n)}
        wait(v)
        precondition(v.draft.optics==CRTOptics(curvature:0.61,red:1.12,blue:-0.52,halfLifeMS:49,halo:0.61,glass:0.24,beamShape:0.73,maskSoftness:0.42))
        try snapshot(v,"Display-Studio-D17-Surface")
        v.monitors.testPage()
        precondition(v.draft.optics?.halo==0.61)
        let mask=v.draft.mask
        v.monitors.testClear();wait(v)
        precondition(v.draft.optics==nil && v.draft.mask==mask)
        v.testRevert();wait(v);precondition(v.draft == .clean)
        v.monitors.testChoose(StudioMonitor.arcade.rawValue);wait(v)
        let icon=MonicaHD.logo
        precondition(icon.size==NSSize(width:24,height:24) && !icon.isTemplate)
        for scale in [1,2] {
            let dimension=24*scale
            let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:dimension,pixelsHigh:dimension,
                bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
                bytesPerRow:0,bitsPerPixel:0)!
            bitmap.size=icon.size
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
            icon.draw(in:NSRect(origin:.zero,size:icon.size))
            NSGraphicsContext.restoreGraphicsState()
            var brightest:CGFloat=0, filled=0
            for y in 0..<dimension { for x in 0..<dimension {
                if let c=bitmap.colorAt(x:x,y:y),c.alphaComponent>0.8 {
                    filled+=1;brightest=max(brightest,c.greenComponent)
                }
            }}
            precondition(brightest>0.9 && filled>340*scale*scale && filled<540*scale*scale)
        }
        print("PASS Monica HD Engine native logo at 1x and 2x")
        let labels=v.subviews.compactMap{$0 as? NSTextField}
        precondition(MonicaHD.name=="Monica HD Engine" && MonicaHD.revision=="D18")
        for text in [MonicaHD.name,MonicaHD.caption] {
            let fields=labels.filter{$0.stringValue==text}
            precondition(fields.count==1 && fields[0].fittingSize.width<=fields[0].frame.width)
        }
        print("PASS Monica HD Engine identity, studio caption and title bounds")
        try snapshot(v,"Display-Studio-D16-Gallery")
        v.monitors.testChoose(StudioMonitor.longGlow.rawValue)
        v.monitors.testMotion();wait(v)
        precondition(!v.timerActive)
        let movie=ProcessInfo.processInfo.environment["STUDIO_MOVIE_DIR"]
        for i in 0..<(movie == nil ? 12:180) {
            v.testFrame(Double(i)/30);wait(v)
            if let folder=movie {
                try autoreleasepool {
                    v.layoutSubtreeIfNeeded();v.displayIfNeeded()
                    guard let rep=v.bitmapImageRepForCachingDisplay(in:v.bounds) else{throw PreviewError.mismatch}
                    v.cacheDisplay(in:v.bounds,to:rep)
                    guard let data=rep.representation(using:.png,properties:[:]) else{throw PreviewError.mismatch}
                    let name=String(format:"%04d.png",i)
                    try data.write(to:URL(fileURLWithPath:folder).appendingPathComponent(name))
                }
            }
        }
        try snapshot(v,"Display-Studio-D16-Motion")
        var count=0
        v.onApply={p in precondition(p==StudioMonitor.longGlow.applying(to:.clean));count+=1;return true}
        v.testApply();v.testApply()
        precondition(count==1 && !v.timerActive)
        print("PASS D16 six gallery actions, optical controls, clear, revert, hidden motion playback and one-shot commit")
    }
    @MainActor static func live() throws {
        NSApp.finishLaunching()
        let w=NSPanel(contentRect:NSRect(origin:.zero,size:DisplayStudioView.viewSize),
                      styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        w.isReleasedWhenClosed=false;w.hidesOnDeactivate=false;w.ignoresMouseEvents=true
        let v=DisplayStudioView(profile:.clean)
        v.selectLook(.grille)
        let saved=v.draft
        w.contentView=v
        w.center()
        w.orderFrontRegardless()
        defer{v.invalidate();w.orderOut(nil)}
        wait(v);spin(0.35)
        let test=v.displayCheck
        v.toggleMonitors();v.monitors.testMotion();wait(v)
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            spin(0.55);precondition(v.timerActive && v.testTime>0)
            v.testPause()
            let frozen=v.testTime
            spin(0.18);precondition(!v.timerActive && v.testTime==frozen)
            print("PASS D16 visible motion clock and pause")
        } else {
            precondition(!v.timerActive)
            print("PASS D16 Reduce Motion starts paused")
        }
        v.monitors.testMotion();wait(v);v.toggleMonitors()
        precondition(!v.timerActive && v.draft==saved)
        v.toggleDisplayCheck();spin(0.4)
        print("LIVE panel visible",w.isVisible,"occlusion",w.occlusionState.rawValue,"check hidden",test.isHiddenOrHasHiddenAncestor,"attached",test.window != nil,"screen",w.screen != nil)
        fflush(stdout)
        guard test.testHasLayer else{print("LIVE unavailable: the test strip is not visible");exit(2)}
        let id=StudioScreenID.read(w.screen!)
        print("LIVE screen",id.maximumHz,"Hz max, scale",id.scale,"EDR available",id.supportsEDR)
        for (index,extended,name) in [(1,false,"60"),(2,false,"Max"),(2,true,"EDR")] {
            if extended && !id.supportsEDR {continue}
            test.testRate(index);test.testEDR(extended)
            spin(extended ? 1.5:0.35)
            test.testStart()
            guard test.running else{print("LIVE unavailable: test could not start");exit(2)}
            let deadline=Date().addingTimeInterval(8)
            while test.running && Date()<deadline {spin(0.03)}
            let s=test.sample
            print(String(format:"LIVE %@ reliable=%@ callbacks=%d submitted=%d valid=%d link_Hz=%.2f presentation_Hz=%.2f p95_ms=%.3f coverage=%.4f peak=%.3f",
                         name,String(s.reliable),s.callbacks.count,s.submitted,s.sortedTimes.count,
                         StudioSample.rate(s.callbacks) ?? 0,StudioSample.rate(s.sortedTimes) ?? 0,s.p95 ?? 0,s.coverage,test.peak))
            fflush(stdout)
            try snapshot(v,"Display-Studio-D16-"+name)
            guard !test.running && !s.callbacks.isEmpty && saved==v.draft else{print("LIVE incomplete:",test.testStatus);exit(2)}
        }
        test.testStart();spin(0.18)
        let old=test.sample.generation
        test.testTransition(StudioScreenID(number:-777,scale:1,maximumHz:60,supportsEDR:false))
        precondition(!test.running && test.sample.callbacks.isEmpty && !test.testRequestedEDR && test.peak==1)
        precondition(test.sample.generation != old && saved==v.draft)
        test.screenChanged()
        precondition(!test.testRequestedEDR && !test.running)
        print("PASS D15 simulated display transition, stale sample reset, EDR off and draft retained")
        test.testStart();spin(0.18)
        w.orderOut(nil);spin(0.45)
        precondition(!test.running && !test.testHasLayer && test.sample.callbacks.isEmpty)
        v.toggleDisplayCheck();precondition(v.draft==saved && !test.active)
        print("PASS D15 hidden window invalidation, strip teardown and unchanged draft")
    }
    @MainActor static func main() throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
        if ProcessInfo.processInfo.environment["STUDIO_LIVE_CHECK"]=="1" { try live();return }
        try checkOptics()
        try galleryTest()
        try checkSamples()
        try checkMasks()
        try checkMetal()
        let panel=NSWindow(contentRect:NSRect(origin:.zero,size:DisplayStudioView.viewSize),
                           styleMask:.borderless,backing:.buffered,defer:false)
        let view=DisplayStudioView(profile:.clean)
        panel.contentView=view
        var approvals=0,closes=0
        view.onApply={ p in
            precondition(p==StudioLook.slot.applying(to:.clean))
            approvals+=1;return approvals==2
        }
        view.onClose={closes+=1}
        view.testBar()
        view.toggleDisplayCheck();precondition(view.displayCheck.active && !view.displayCheck.testHasLayer)
        view.toggleDisplayCheck();precondition(!view.displayCheck.active && view.draft == .clean)
        view.testActions()
        view.selectLook(.slot)
        wait(view)
        let frame=view.comparison,oldDraft=view.draft
        let image=frame.pair!.0,split=frame.split
        for zoom in [2,4] {
            frame.zoom=zoom
            frame.pan(dx:-9000,dy:-9000)
            let first=frame.currentCrop!
            precondition(first.origin == .zero && first.width==CGFloat(image.width/zoom) && first.height==CGFloat(image.height/zoom))
            frame.pan(dx:9000,dy:9000)
            let last=frame.currentCrop!
            precondition(last.maxX==CGFloat(image.width) && last.maxY==CGFloat(image.height))
            frame.pan(dx:-23.55,dy:-89.24)
            precondition(frame.currentCrop==frame.currentCrop!.integral && frame.pair!.0===image && frame.split==split)
        }
        try snapshot(view,"Display-Studio-D16-Zoom")
        frame.zoom=1
        precondition(frame.currentCrop==CGRect(x:0,y:0,width:image.width,height:image.height))
        precondition(view.draft==oldDraft && view.ready)
        print("PASS D15 panning to both corners at 2x and 4x, integer crops, same texture, unchanged divider and profile")
        try snapshot(view,"Display-Studio-D16")
        if let device=MTLCreateSystemDefaultDevice(),MTLFXSpatialScalerDescriptor.supportsDevice(device) {
            view.testSignal(.chart,fx:true);wait(view)
            view.testApply();precondition(approvals==0)
            try snapshot(view,"Display-Studio-D16-MetalFX")
        }
        view.testSignal(.horizon,fx:false);wait(view)
        view.testApply();precondition(approvals==1 && closes==0)
        view.testApply();view.testApply();precondition(approvals==2 && closes==1)
        let canceled=DisplayStudioView(profile:.clean)
        canceled.onApply={_ in preconditionFailure("cancel committed")}
        canceled.onClose={closes+=1}
        canceled.selectLook(.dots);canceled.testCancel();canceled.testCancel()
        RunLoop.main.run(until:Date().addingTimeInterval(0.1))
        precondition(closes==2 && !canceled.ready && canceled.comparison.pair==nil)
        print("PASS D14 draft, revert, latest edit, zoom, divider, rejected commit, one-shot apply and cancellation")
    }
}
