import AppKit

@main struct PauseOverlayTest {
    static func main() {
        _ = NSApplication.shared
        var state=InterfacePauseState()
        precondition(state.phase == .hidden && !state.mayResume(generation:1,inFlight:false))
        state.request(generation:7,inFlight:true)
        precondition(state.phase == .settling && !state.mayResume(generation:7,inFlight:false))
        state.settle(generation:6);precondition(state.phase == .settling)
        state.settle(generation:7)
        precondition(state.phase == .paused && state.mayResume(generation:7,inFlight:false))
        precondition(!state.mayResume(generation:8,inFlight:false) && !state.mayResume(generation:7,inFlight:true))
        let overlay=InterfacePauseOverlay(frame:.zero)
        var renders=0
        for size in [NSSize(width:1280,height:720),NSSize(width:390,height:200)] {
            overlay.frame=NSRect(origin:.zero,size:size)
            for language in InterfaceLanguage.allCases {
                for pending in [true,false] {
                    state.request(generation:7,inFlight:pending)
                    overlay.update(state,language:language,gameTitle:"Ultimate Lotus Trilogy")
                    precondition(!overlay.isHidden && overlay.hitTest(NSPoint(x:20,y:20)) == nil)
                    guard let rep=overlay.bitmapImageRepForCachingDisplay(in:overlay.bounds) else { fatalError("bitmap") }
                    overlay.cacheDisplay(in:overlay.bounds,to:rep)
                    precondition(rep.pixelsWide>=Int(size.width) && rep.pixelsHigh>=Int(size.height))
                    guard let a=rep.colorAt(x:4,y:4)?.usingColorSpace(.deviceRGB),
                          let c=rep.colorAt(x:rep.pixelsWide/2,y:rep.pixelsHigh/2)?.usingColorSpace(.deviceRGB)
                    else { fatalError("colors") }
                    precondition(a.alphaComponent>0.3 && c.alphaComponent>0.8)
                    renders+=1
                }
            }
        }
        state.clear();overlay.update(state,language:.portuguese,gameTitle:"Lotus II")
        precondition(overlay.isHidden && !state.mayResume(generation:7,inFlight:false))
        print("PASS pause overlay: \(renders) native bitmap renders, seven locales, passive input, generation/settling/resume guards")
    }
}
