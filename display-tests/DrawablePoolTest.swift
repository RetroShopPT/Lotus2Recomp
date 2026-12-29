import Metal
import QuartzCore
import Foundation

@main struct DrawablePoolTest {
    static func main() {
        let layer=CAMetalLayer()
        guard let device=MTLCreateSystemDefaultDevice() else{fatalError("Metal unavailable")}
        layer.device=device
        layer.maximumDrawableCount=2
        var n=0
        for enabled in [false,true] { for sync in [false,true] {
            for idle in [false,true] { for low in [false,true] {
                for screen in [0,60,89,90,120,144] { for rate in [0,50,60,89,90,120] {
                    layer.displaySyncEnabled=sync
                    let current=layer.maximumDrawableCount
                    let change=LotusDrawablePool.change(enabled:enabled,idle:idle,synchronized:layer.displaySyncEnabled,
                        screenHz:screen,requestedHz:rate,lowLatency:low,current:current)
                    let target=(screen>=90 && rate>=90 && sync && !low) ? 3:2
                    if !enabled || !idle || rate==0 || screen==0 || current==target {precondition(change==nil)}
                    else {precondition(change==target);layer.maximumDrawableCount=target;precondition(layer.maximumDrawableCount==target)}
                    n+=1
                }}
            }}
        }}
        print("PASS \(device.name) \(n) Metal layer policy cases")
        // A missing rate must keep either pool size, even if a resize would
        // normally be requested for the other (valid) rate.
        for current in [2,3] {
            for invalid in [Int.min,-1,0] {
                for (screen,rate) in [(invalid,120),(120,invalid)] {
                    precondition(LotusDrawablePool.change(enabled:true,idle:true,synchronized:true,
                        screenHz:screen,requestedHz:rate,lowLatency:false,current:current)==nil)
                }
            }
        }
        print("PASS 12 invalid-rate cases, both pool sizes retained")
        var pacing=DisplayD7Pacing(),host=DisplayD10Timing()
        pacing.reset(fps:120)
        var now=1.0,history=[Double]()
        pacing.record(time:now,token:pacing.generation)
        for i in 0..<1200 {
            let seconds=i==0 ? 0.398:Double(1+((i*37)%57))/1000
            let last=now;now+=seconds;history.append(now-last)
            pacing.record(time:now,token:pacing.generation)
            host.record(seconds)
            if i%31==0 {
                let sorted=history.suffix(240).sorted()
                for p in [0.0,0.5,0.95,0.99,1.0] {
                    let ref=sorted[Int((Double(sorted.count-1)*p).rounded(.up))]*1000
                    precondition(pacing.percentile(p)==ref)
                }
            }
        }
        precondition(pacing.summary.contains("max since reset 398.00 ms"))
        precondition(pacing.percentile(1)!<60 && pacing.percentile(.nan)==nil)
        precondition(host.count==120 && host.summary.contains("max 398.00 ms"))
        let old=pacing.generation
        pacing.reset(fps:50);host.reset()
        pacing.record(time:now+1,token:old)
        precondition(pacing.maximumMS==nil && pacing.percentile(0.99)==nil && host.summary=="--")
        print("PASS 1200 intervals, rank parity, 398 ms stall retained, stale callback rejected, clean reset")
    }
}
