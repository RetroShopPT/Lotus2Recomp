import Cocoa
import QuartzCore

// Launch as a small .app in the logged-in graphical session. Reports callbacks
// and actual NSView draw calls, not physical scanout or game performance.
final class DemoProbe:NSObject,NSApplicationDelegate{
    private var window:NSWindow!,view:InterfaceDemoReelView!,timer:Timer?
    // Run a selected mode first so each short probe is independently valid.
    private let modes:[InterfaceDemoRate]={
        if CommandLine.arguments.count>2,let n=Int(CommandLine.arguments[2]),let mode=InterfaceDemoRate(rawValue:n){return [mode]}
        return [.hz120,.hz60,.automatic]
    }()
    private var modeIndex=0,stage=0,startTime:Double=0,startPhase:Double=0
    private var startCallbacks:UInt64=0,startDraws:UInt64=0,startSamples=0
    private var lines:[String]=[]
    private var path:URL{URL(fileURLWithPath:CommandLine.arguments.count>1 ? CommandLine.arguments[1]:"/tmp/lotus-demo-motion-probe.txt")}
    private func log(_ line:String){
        lines.append(line);try? (lines.joined(separator:"\n")+"\n").write(to:path,atomically:true,encoding:.utf8)
    }
    func applicationDidFinishLaunching(_ notification:Notification){
        view=InterfaceDemoReelView(frame:CGRect(x:0,y:0,width:980,height:84))
        view.theme = .demoscene;view.measureDrawTime=true;view.refreshMode=modes[0]
        window=NSWindow(contentRect:view.bounds,styleMask:[.titled,.closable],backing:.buffered,defer:false)
        window.title="Lotus II — Demoscene refresh qualification"
        window.contentView=view;window.center();window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        log("PROBE_START maxHz=\(window.screen?.maximumFramesPerSecond ?? 0)")
        startTime=CACurrentMediaTime()
        timer=Timer.scheduledTimer(withTimeInterval:0.1,repeats:true){[weak self] _ in self?.advance()}
    }
    private func advance(){
        let now=CACurrentMediaTime()
        if stage==0{
            // Allow activation and screen binding before taking measurements.
            guard now-startTime>0.6 else{return}
            view.sync()
            guard view.animating else{
                if now-startTime>4{log("PROBE_BLOCKED active=\(NSApp.isActive) key=\(window.isKeyWindow) visible=\(window.occlusionState.contains(.visible)) reduced=\(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)");finish()}
                return
            }
            startTime=now;startPhase=view.phase;startCallbacks=view.callbackCount;startDraws=view.drawCount;startSamples=view.drawTimes.count;stage=1;return
        }
        // A foreground-only sample is not valid if focus was lost.
        guard window.isKeyWindow,NSApp.isActive,view.animating else{
            log("PROBE_BLOCKED during measurement");finish();return
        }
        let seconds=now-startTime
        guard seconds>=2.2 else{return}
        let callbacks=Double(view.callbackCount-startCallbacks)/seconds
        let draws=Double(view.drawCount-startDraws)/seconds
        let times=Array(view.drawTimes.dropFirst(startSamples)).sorted()
        let p90=times.isEmpty ? 0:times[min(times.count-1,Int(Double(times.count-1)*0.9))]*1000
        log(String(format:"MODE %@ target=%d callbackHz=%.2f drawHz=%.2f drawP90ms=%.3f phaseDelta=%.3f key=%@ active=%@",modes[modeIndex].title,view.requestedRate,callbacks,draws,p90,view.phase-startPhase,window.isKeyWindow ? "true":"false",NSApp.isActive ? "true":"false"))
        modeIndex+=1
        if modeIndex==modes.count{
            view.enabled=false
            log("STOP_POLICY=\(!view.animating)")
            finish()
        }else{
            view.refreshMode=modes[modeIndex];stage=0;startTime=now
        }
    }
    private func finish(){timer?.invalidate();view.stop();window.orderOut(nil);NSApp.terminate(nil)}
}
@main struct MotionProbe{
    static func main(){
        let app=NSApplication.shared,delegate=DemoProbe()
        app.setActivationPolicy(.regular);app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}
