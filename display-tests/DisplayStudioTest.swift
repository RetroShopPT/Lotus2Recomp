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
        print("PASS D14 two signals at both backing scales, six looks, four masks across three pitches and zero bypass")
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
    @MainActor static func main() throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.accessory)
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
        view.testActions()
        view.selectLook(.slot)
        wait(view)
        try snapshot(view,"Display-Studio-D14")
        if let device=MTLCreateSystemDefaultDevice(),MTLFXSpatialScalerDescriptor.supportsDevice(device) {
            view.testSignal(.chart,fx:true);wait(view)
            view.testApply();precondition(approvals==0)
            try snapshot(view,"Display-Studio-D14-MetalFX")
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
