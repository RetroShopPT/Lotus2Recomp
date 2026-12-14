import Cocoa
import Metal
import MetalKit

// Same presenter and window dimensions for each process. No game data.
final class D12Probe:NSObject,MTKViewDelegate {
    let presenter:Presenter,mode:String
    var started=ProcessInfo.processInfo.systemUptime
    var frames=0,errors=0,pressure=0,unavailable=0
    var measuring=false
    init(_ p:Presenter,mode:String){presenter=p;self.mode=mode}
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        let now=ProcessInfo.processInfo.systemUptime
        if !measuring && now-started>=0.75{
            measuring=true;presenter.d7Settings.pacing=true
        }
        guard presenter.canSubmit else{pressure+=1;return}
        guard let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable else{unavailable+=1;return}
        do{
            try presenter.encode(pass,width:drawable.texture.width,height:drawable.texture.height,present:drawable){[weak self] ok in
                if ok{self?.frames+=1}else{self?.errors+=1}
            }
        }catch{errors+=1}
    }
}
@main struct DisplayD12Probe {
    static func main()throws{
        let mode=CommandLine.arguments.dropFirst().first ?? "sdr"
        guard ["sdr","edr-reference","edr-direct"].contains(mode) else{throw PreviewError.formatForProbe}
        let app=NSApplication.shared;app.setActivationPolicy(.accessory)
        guard let screen=NSScreen.main else{print("NOT RUN: no screen");return}
        guard screen.maximumFramesPerSecond>=120 else{print("NOT RUN: no advertised 120 Hz");return}
        let useEDR=mode != "sdr"
        guard !useEDR || screen.maximumPotentialExtendedDynamicRangeColorComponentValue>1 else{print("NOT RUN: no EDR");return}
        let p=try Presenter()
        p.mode = .pixel;p.shadowMask = .off;p.displayOptions.scaleFilter = .nearest
        p.displayOptions.queueDepth=2;p.presentationFPS=120
        p.d7Settings=DisplayD7Settings(edrRequested:useEDR,reuseScratch:true,directEDR:mode=="edr-direct")
        p.d7Headroom=DisplayD7Settings.headroom(requested:useEDR,available:Double(screen.maximumExtendedDynamicRangeColorComponentValue))
        var data=Data(count:256000)
        for i in data.indices{let v=(i/4*13+i%4*47)%256;data[i]=UInt8(i%4==3 ? 255:v)}
        guard p.upload(data,sequence:1) else{throw PreviewError.texture}
        let view=MTKView(frame:NSRect(x:0,y:0,width:480,height:300),device:p.device)
        view.preferredFramesPerSecond=120
        view.colorPixelFormat=useEDR ? .rgba16Float:.bgra8Unorm
        view.clearColor=MTLClearColorMake(0,0,0,1)
        if let layer=view.layer as? CAMetalLayer{
            layer.colorspace=CGColorSpace(name:useEDR ? CGColorSpace.extendedLinearSRGB:CGColorSpace.sRGB)
            layer.wantsExtendedDynamicRangeContent=useEDR
        }
        let probe=D12Probe(p,mode:mode);view.delegate=probe
        let area=screen.visibleFrame
        let panel=NSPanel(contentRect:NSRect(x:area.maxX-500,y:area.minY+30,width:480,height:300),styleMask:[.titled,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title="D12 presentation probe — "+mode;panel.contentView=view
        panel.hidesOnDeactivate=false;panel.orderFrontRegardless()
        view.isPaused=false
        Timer.scheduledTimer(withTimeInterval:4,repeats:false){_ in
            view.isPaused=true
            Timer.scheduledTimer(withTimeInterval:0.35,repeats:false){_ in
                print("D12_PRESENT mode=\(mode) \(p.d7PacingSummary) | frames \(probe.frames) pressure \(probe.pressure) unavailable \(probe.unavailable) errors \(probe.errors) direct \(p.d12DirectFrames)")
                panel.orderOut(nil);fflush(stdout);exit(probe.errors==0 ? 0:1)
            }
        }
        app.run()
    }
}
private extension PreviewError {
    static var formatForProbe:Self{.mismatch}
}
