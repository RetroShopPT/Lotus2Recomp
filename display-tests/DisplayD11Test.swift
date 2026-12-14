import Foundation

@main struct DisplayD11Test {
    static func main(){
        var g=DisplayD10Governor()
        g.configure(enabled:true,requestedFPS:120,nominalFields:50)
        var t=0.0,fields:UInt64=0
        precondition(!g.observe(time:t,fields:fields))
        func step(_ count:UInt64,_ changed:Bool=false){
            t+=1;fields+=count
            precondition(g.observe(time:t,fields:fields)==changed)
        }
        step(40);step(40,true)
        precondition(g.tier == .efficient)
        for _ in 0..<11{step(50)}
        step(50,true)
        precondition(g.tier == .requested)
        step(40);step(40,true)
        precondition(g.tier == .efficient && g.recoveryWindows==24 && g.failedRecoveries==1)
        for _ in 0..<23{step(50)}
        step(50,true)
        step(40);step(40,true)
        precondition(g.tier == .efficient && g.recoveryWindows==48 && g.failedRecoveries==2)
        for _ in 0..<47{step(50)}
        step(50,true)
        for _ in 0..<6{step(50)}
        step(40);step(40,true)
        precondition(g.recoveryWindows==48 && g.failedRecoveries==2)
        g.configure(enabled:true,requestedFPS:60,nominalFields:50)
        precondition(g.tier == .requested && g.recoveryWindows==12 && g.failedRecoveries==0)
        var p=DisplayD7Pacing()
        p.reset(fps:120)
        let token=p.generation
        for i in 0..<200{
            p.noteSubmission(token:token)
            if i<190{p.record(time:1+Double(i)/120,token:token)}
            else if i<195{p.record(time:0,token:token)}
        }
        precondition(p.submissions==200 && p.callbacks==195 && p.validTimestamps==190 && p.unobserved==5)
        precondition(p.intervalCount==189 && p.dropped==5 && p.sufficientCoverage)
        precondition(abs(p.timestampCoverage!-0.95)<0.00001)
        for _ in 0..<20{p.noteSubmission(token:token)}
        precondition(!p.sufficientCoverage && p.unobserved==25)
        p.record(time:.nan,token:token)
        p.record(time:1,token:token)
        precondition(p.invalid==2 && p.validTimestamps==190)
        p.reset(fps:60)
        p.noteSubmission(token:token);p.record(time:5,token:token)
        precondition(p.submissions==0 && p.callbacks==0 && p.timestampCoverage==nil && !p.sufficientCoverage)
        print("PASS: D11 failed-recovery backoff, 12/24/48 windows, probation expiry, configuration reset, timestamp coverage, unknown callbacks and stale generations")
    }
}
