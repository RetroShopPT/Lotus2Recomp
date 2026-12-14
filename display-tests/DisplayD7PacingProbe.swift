import Cocoa
import Metal
import MetalKit

// Small visible, non-activating synthetic window. No game data or input.
final class PacingProbe:NSObject,MTKViewDelegate {
    let queue:MTLCommandQueue
    var clock=DisplayD7Pacing()
    var start=ProcessInfo.processInfo.systemUptime
    var frames=0
    var inFlight=0
    init(_ queue:MTLCommandQueue){self.queue=queue;clock.reset(fps:120)}
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        guard inFlight<3,let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable,
              let cmd=queue.makeCommandBuffer() else{return}
        frames+=1
        pass.colorAttachments[0].clearColor=MTLClearColorMake(Double(frames%32)/64,0.12,0.2,1)
        guard let e=cmd.makeRenderCommandEncoder(descriptor:pass) else{return};e.endEncoding()
        let token=clock.generation
        let measuring=ProcessInfo.processInfo.systemUptime-start>=0.75
        if measuring{
            drawable.addPresentedHandler{[weak self] value in
                let t=value.presentedTime
                DispatchQueue.main.async{self?.clock.record(time:t,token:token)}
            }
        }
        inFlight+=1
        cmd.addCompletedHandler{[weak self] _ in DispatchQueue.main.async{self?.inFlight-=1}}
        cmd.present(drawable);cmd.commit()
    }
}
@main struct DisplayD7PacingProbe {
    static func main(){
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        guard let screen=NSScreen.main,let dev=MTLCreateSystemDefaultDevice(),let q=dev.makeCommandQueue() else{
            print("NOT RUN: no WindowServer screen or Metal device");return
        }
        let maxFPS=screen.maximumFramesPerSecond
        print("D7_SCREEN maximum_refresh=\(maxFPS) potential_EDR=\(screen.maximumPotentialExtendedDynamicRangeColorComponentValue) available_EDR=\(screen.maximumExtendedDynamicRangeColorComponentValue)")
        guard maxFPS>=120 else{print("NOT QUALIFIED: active screen does not advertise 120 Hz");return}
        let view=MTKView(frame:NSRect(x:0,y:0,width:320,height:180),device:dev)
        view.preferredFramesPerSecond=120
        view.colorPixelFormat = .bgra8Unorm;view.isPaused=false
        let probe=PacingProbe(q);view.delegate=probe
        let area=screen.visibleFrame
        let panel=NSPanel(contentRect:NSRect(x:area.maxX-340,y:area.minY+30,width:320,height:180),styleMask:[.titled,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title="Display D7 — 120 Hz test";panel.contentView=view
        panel.hidesOnDeactivate=false;panel.orderFrontRegardless()
        Timer.scheduledTimer(withTimeInterval:4,repeats:false){_ in
            view.isPaused=true
            Timer.scheduledTimer(withTimeInterval:0.25,repeats:false){_ in
                print("D7_DRAWABLE \(probe.clock.summary)")
                if let p50=probe.clock.percentile(0.5),let p95=probe.clock.percentile(0.95),
                   probe.clock.intervalCount>=150,abs(p50-1000/120)<1,p95<12.5 {
                    print("PASS: synthetic drawable pacing at requested 120 Hz, not gameplay or input-to-photon")
                }else{print("NOT QUALIFIED: requested 120 Hz, observed timestamps do not meet synthetic pacing criteria")}
                panel.orderOut(nil);fflush(stdout);exit(0)
            }
        }
        app.run()
    }
}

