import Foundation
import Metal

@main struct DisplayD9Test {
    static func main()throws {
        var g=DisplayD9AdaptiveBloom()
        let req=DisplayD7Settings(bloom:0.6,reuseScratch:true,adaptiveBloom:true)
        func prepare(_ r:DisplayD7Settings=req,_ width:Int=1920,_ fps:Int=120,_ live:Bool=true)->DisplayD7Settings{
            g.prepare(r,width:width,height:1200,fps:fps,edr:true,live:live)
        }
        func feed(_ windows:Int,_ seconds:Double){
            for _ in 0..<(windows*DisplayD9AdaptiveBloom.windowSize){
                g.completed(gpuSeconds:seconds,ok:true,token:g.generation)
            }
        }
        precondition(prepare()==req && g.active && g.tier == .full)
        let old=g.generation
        feed(1,0.008);precondition(g.tier == .full)
        feed(1,0.008);precondition(g.tier == .half && g.downgraded==1)
        precondition(prepare().halfBloom && prepare().bloom==req.bloom)
        for _ in 0..<450{g.completed(gpuSeconds:0.02,ok:true,token:old)}
        precondition(g.tier == .half && g.downgraded==1)
        feed(2,0.008);precondition(g.tier == .off && prepare().bloom==0)
        feed(7,0.002);precondition(g.tier == .off)
        feed(1,0.002);precondition(g.tier == .half && g.recovered==1)
        feed(8,0.002);precondition(g.tier == .full && g.recovered==2)
        // Bad timestamps reset evidence without selecting a tier.
        feed(1,0.008)
        for v:Double? in [nil,0,-1,.nan,.infinity,11] {
            g.completed(gpuSeconds:v,ok:true,token:g.generation)
        }
        feed(1,0.008);precondition(g.tier == .full)
        feed(1,0.0045);feed(1,0.008);precondition(g.tier == .full)
        g.completed(gpuSeconds:0.008,ok:false,token:g.generation)
        feed(1,0.008);precondition(g.tier == .full)
        g.scratchFailed(token:g.generation);precondition(g.tier == .half)
        g.scratchFailed(token:g.generation);precondition(g.tier == .off && g.scratchFailures==2)
        let snapshot=g.generation
        precondition(prepare(req,800,60,false)==req && g.generation==snapshot && g.tier == .off)
        _=prepare(req,800,60);precondition(g.tier == .full && g.generation != snapshot && g.windows==0)
        // Maximum requested tier is a hard ceiling, not a recommendation.
        var half=req;half.halfBloom=true
        _=prepare(half);precondition(g.tier == .half)
        feed(40,0.001);precondition(g.tier == .half && g.recovered==0)
        var disabled=req;disabled.adaptiveBloom=false
        precondition(prepare(disabled)==disabled && !g.active)
        var zero=req;zero.bloom=0
        precondition(prepare(zero)==zero && !g.active)
        // Exercise all supported target rates with proportional budgets.
        var rateCases=0
        for fps in [24,30,50,60,90,120,144,240]{
            let r=prepare(req,1280,fps)
            precondition(r==req)
            feed(2,0.9/Double(fps));precondition(g.tier == .half)
            feed(8,0.4/Double(fps));precondition(g.tier == .full)
            rateCases+=1
        }
        print("PASS: D9 bloom governor overload/recovery, stale completions, invalid samples, scratch degradation, geometry reset, requested ceiling and \(rateCases) target rates")
        var gate=DisplayD9SessionGate()
        let first=gate.generation
        precondition(gate.permits(first) && !gate.reopen(inFlight:0))
        gate.quiesce();let closing=gate.generation
        gate.quiesce();precondition(gate.generation==closing && !gate.permits(first))
        precondition(!gate.reopen(inFlight:1) && !gate.reopen(inFlight:-1))
        precondition(gate.reopen(inFlight:0) && !gate.permits(first) && !gate.permits(closing) && gate.permits(gate.generation))
        print("PASS: D9 display session generation, idempotent quiesce, drain and stale-token rejection")
        guard let d=MTLCreateSystemDefaultDevice() else{throw DisplayD7Error.pipeline}
        let k=DisplayD8ScratchKey(width:32,height:32,bloom:false,half:false)
        let pool=DisplayD8ScratchPool(budget:k.bytes*2)
        func make()->DisplayD8Scratch?{
            let t=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:32,height:32,mipmapped:false)
            t.usage=[.shaderRead,.renderTarget];t.storageMode = .private
            guard let s=d.makeTexture(descriptor:t) else{return nil}
            return DisplayD8Scratch(source:s,temporary:nil,bright:nil)
        }
        let a=try pool.take(key:k,reuse:true,make:make)
        let b=try pool.take(key:k,reuse:true,make:make)
        a.finish();pool.purgeIdle()
        precondition(pool.summary.contains("active 1 idle 0"))
        b.finish();precondition(pool.summary.contains("active 0 idle 0 bytes 0"))
        let c=try pool.take(key:k,reuse:true,make:make)
        precondition(c.scratch.source !== a.scratch.source && c.scratch.source !== b.scratch.source)
        c.finish();pool.purgeIdle();precondition(pool.summary.contains("active 0 idle 0 bytes 0"))
        print("PASS: D9 scratch generation purges idle and retires late active returns")
    }
}
