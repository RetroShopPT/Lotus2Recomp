import Foundation

@main struct DisplayD10Test {
    static func main(){
        var g=DisplayD10Governor()
        g.configure(enabled:true,requestedFPS:120,nominalFields:50)
        var t=0.0,f:UInt64=0
        precondition(!g.observe(time:t,fields:f))
        func step(_ count:UInt64,_ changed:Bool=false){
            t+=1;f+=count;precondition(g.observe(time:t,fields:f)==changed)
        }
        step(40);step(40,true)
        precondition(g.tier == .efficient && g.effectiveFPS==60 && g.down==1)
        precondition(!g.tier.allowCompensation && g.tier.allowBlend && g.tier.allowEDR)
        step(35);step(35,true)
        precondition(g.tier == .protect && g.down==2)
        precondition(!g.tier.allowBlend && !g.tier.allowEDR)
        for _ in 0..<11{step(50)}
        step(50,true);precondition(g.tier == .efficient && g.up==1)
        for _ in 0..<12{step(46)}
        precondition(g.tier == .efficient)
        for _ in 0..<11{step(50)}
        step(50,true);precondition(g.tier == .requested && g.effectiveFPS==120 && g.up==2)
        step(35);g.reanchor()
        precondition(!g.observe(time:t,fields:f));step(35)
        precondition(g.tier == .requested)
        step(35,true)
        let old=g.tier;let oldDown=g.down
        g.configure(enabled:true,requestedFPS:120,nominalFields:50)
        precondition(g.tier==old && g.down==oldDown)
        precondition(!g.observe(time:.nan,fields:f))
        precondition(!g.observe(time:t-1,fields:f))
        precondition(!g.observe(time:t+20,fields:f))
        g.configure(enabled:false,requestedFPS:120,nominalFields:50)
        precondition(g.tier == .requested && g.effectiveFPS==120 && !g.observe(time:1,fields:1))
        for fps in [24,30,50,60,90,120,144,240]{
            g.configure(enabled:true,requestedFPS:fps,nominalFields:60)
            precondition(!g.observe(time:0,fields:0))
            precondition(!g.observe(time:0.5,fields:10))
            precondition(!g.observe(time:1,fields:30))
            precondition(g.observe(time:2,fields:60))
            precondition(g.effectiveFPS==min(fps,60))
        }
        // Original flow gate stays strict. Reduced tiers require actual
        // completed reduced work and zero effective-policy violations.
        precondition(DisplayD10SmokeGate.motionQualified(compensatedPairs:21,tier:nil,downgrades:0,reducedDraws:0,policyViolations:0))
        precondition(!DisplayD10SmokeGate.motionQualified(compensatedPairs:20,tier:nil,downgrades:0,reducedDraws:0,policyViolations:0))
        precondition(DisplayD10SmokeGate.motionQualified(compensatedPairs:0,tier:.efficient,downgrades:1,reducedDraws:21,policyViolations:0))
        precondition(DisplayD10SmokeGate.motionQualified(compensatedPairs:0,tier:.protect,downgrades:2,reducedDraws:21,policyViolations:0))
        precondition(!DisplayD10SmokeGate.motionQualified(compensatedPairs:0,tier:.requested,downgrades:2,reducedDraws:200,policyViolations:0))
        precondition(!DisplayD10SmokeGate.motionQualified(compensatedPairs:0,tier:.efficient,downgrades:0,reducedDraws:200,policyViolations:0))
        precondition(!DisplayD10SmokeGate.motionQualified(compensatedPairs:0,tier:.efficient,downgrades:1,reducedDraws:20,policyViolations:0))
        precondition(!DisplayD10SmokeGate.motionQualified(compensatedPairs:200,tier:.efficient,downgrades:1,reducedDraws:200,policyViolations:1))
        print("PASS: strict flow or observed reduced-tier rendering gate; no acceptance on tier label alone")
        var timing=DisplayD10Timing()
        precondition(timing.p90==nil)
        for x in [Double.nan,.infinity,-1,11]{timing.record(x)}
        precondition(timing.count==0)
        for i in 1...150{timing.record(Double(i)/1000)}
        precondition(timing.count==120 && abs(timing.p90!-138)<0.00001)
        timing.reset();precondition(timing.count==0 && timing.p90==nil)
        print("PASS: D10 guest-rate hysteresis, requested FPS ceiling, 8 refresh rates, pause/reset, invalid clocks and bounded p90 diagnostics")
    }
}
