import AppKit
import Metal
import MetalKit

// Reuses the exact qualified OCS Presenter in preview/, with the worker's
// original RGBA bytes. No guest clock or PCM playback changes. Main queue only.
final class CollectionDisplayView:NSView,MTKViewDelegate {
    private let fallback=NSImageView()
    private var presenter:Presenter?
    #if TRILOGY_QUALIFICATION
    var probe: LivePresentationProbe? {
        didSet {
            guard let probe = probe else { presenter?.inspectSubmission = nil; return }
            presenter?.inspectSubmission = { drawable, token, field, synthetic in
                guard let record = probe.submit(field, generation: token, synthetic: synthetic) else { return }
                drawable.addPresentedHandler { value in
                    let time = value.presentedTime
                    DispatchQueue.main.async { record(time) }
                }
            }
        }
    }
    #endif
    private var metal:MTKView?
    private var last:Data?
    private(set) var field:UInt64?
    private(set) var hasFrame=false,completed=0,errors=0
    private var fallbackGate=DisplayD9SessionGate()
    private var draining=false
    var generation:UInt64{presenter?.displaySessionGeneration ?? fallbackGate.generation}
    var metalActive:Bool{presenter != nil}
    var drained:Bool{presenter?.displaySessionDrained ?? !fallbackGate.accepting}
    override init(frame:NSRect){
        super.init(frame:frame)
        wantsLayer=true;layer?.backgroundColor=NSColor.black.cgColor
        if let p=try? Presenter(){
            presenter=p
            p.mode = .pixel;p.shadowMask = .off;p.displayOptions.scaleFilter = .nearest
            p.displayOptions.exactTextureReuse=true;p.displayOptions.texturePool=true
            p.presentationFPS=60;p.d7Settings.pacing=true
            let v=MTKView(frame:bounds,device:p.device)
            v.colorPixelFormat = .bgra8Unorm;v.clearColor=MTLClearColorMake(0,0,0,1)
            v.preferredFramesPerSecond=60;v.isPaused=true;v.enableSetNeedsDisplay=true
            v.delegate=self;v.autoresizingMask=[.width,.height]
            metal=v;addSubview(v)
        }else{
            fallback.frame=bounds;fallback.autoresizingMask=[.width,.height]
            fallback.imageScaling = .scaleProportionallyUpOrDown
            addSubview(fallback)
        }
        // No producer can publish until the supervisor opens its session.
        presenter?.quiesceDisplaySession();fallbackGate.quiesce()
    }
    convenience init(){self.init(frame:.zero)}
    required init?(coder:NSCoder){fatalError("Use init(frame:)")}
    /// Only the main owner may change these settings, after all GPU work drained.
    var visualSelection:CollectionVisualSelection? {
        guard let p=presenter else{return nil}
        return .init(mask:p.shadowMask,picture:p.mode,filter:p.displayOptions.scaleFilter)
    }
    @discardableResult func applyVisual(_ value:CollectionVisualSelection)->Bool{
        dispatchPrecondition(condition:.onQueue(.main))
        guard !draining,drained,let p=presenter else{return false}
        p.shadowMask=value.mask;p.mode=value.picture
        var options=p.displayOptions;options.scaleFilter=value.filter;p.displayOptions=options
        return visualSelection==value
    }
    @discardableResult func beginSession(restoreLast:Bool=false)->Bool{
        dispatchPrecondition(condition:.onQueue(.main))
        guard !draining,drained else{return false}
        let saved=restoreLast ? last:nil,savedField=field
        if let p=presenter{
            guard p.reopenDisplaySession() else{return false}
        }else{guard fallbackGate.reopen(inFlight:0) else{return false}}
        hasFrame=false;last=nil;field=nil;completed=0;errors=0
        metal?.isHidden=false;fallback.isHidden=false
        if let data=saved{_ = offer(data,field:savedField ?? 0,generation:generation)}
        else{metal?.draw()}
        return true
    }
    @discardableResult func offer(_ data:Data,field:UInt64,generation token:UInt64)->Bool{
        dispatchPrecondition(condition:.onQueue(.main))
        guard !draining,token==generation,data.count==256000 else{return false}
        if let p=presenter{
            guard p.uploadSessionFrame(data,sequence:field,generation:token) else{return false}
            #if TRILOGY_QUALIFICATION
            probe?.offer(field, generation: token)
            #endif
        }else{
            guard fallbackGate.permits(token),let image=CollectionWindow.image(data) else{return false}
            fallback.image=image
        }
        last=data;self.field=field;hasFrame=true
        // Coalesced dirty redraw rather than a synchronous worker wait.
        metal?.setNeedsDisplay(metal?.bounds ?? .zero)
        return true
    }
    func clearFrame(){
        hasFrame=false;last=nil;field=nil;fallback.image=nil
        metal?.isHidden=true
    }
    func drain(completion:@escaping(Bool)->Void){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !draining else{completion(false);return}
        draining=true
        presenter?.quiesceDisplaySession();fallbackGate.quiesce()
        metal?.isHidden=true
        fallback.isHidden=true
        let deadline=ProcessInfo.processInfo.systemUptime+3
        pollDrain(deadline:deadline,completion:completion)
    }
    private func pollDrain(deadline:Double,completion:@escaping(Bool)->Void){
        if drained{
            draining=false;completion(true);return
        }
        if ProcessInfo.processInfo.systemUptime>=deadline{
            draining=false;completion(false);return
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.01){[weak self] in
            guard let self=self else{completion(false);return}
            self.pollDrain(deadline:deadline,completion:completion)
        }
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        guard let p=presenter,!draining,p.d9AcceptingFrames else{return}
        guard p.canSubmit else{
            // Retry the latest accepted raster only, never queue old frames.
            DispatchQueue.main.asyncAfter(deadline:.now()+0.01){[weak self] in
                guard let self=self,!self.draining,self.presenter?.d9AcceptingFrames==true else{return}
                self.metal?.setNeedsDisplay(self.metal?.bounds ?? .zero)
            }
            return
        }
        guard let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable else{return}
        do{
            try p.encode(pass,width:drawable.texture.width,height:drawable.texture.height,present:drawable){[weak self] ok in
                if ok{self?.completed+=1}else{self?.errors+=1}
            }
        }catch{errors+=1}
    }
}
