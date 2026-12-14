import Foundation

// Host presentation clock for a PAL-accurate engine. It neither steps
// the game nor modifies the audio queue. Bounded history permits
// interpolation on a 60/120 Hz display even when audio-paced fields
// arrive in bursts. No extrapolation across a missed field or scene gap.
struct AmigaPresentationTimeline {
    struct Selection:Equatable {
        let older:UInt64,newer:UInt64
        let phase:Double
    }
    private var anchorFrame:UInt64?,anchorTime:Double=0
    private(set) var fields=[UInt64]()
    let interval:Double
    let historyLimit=6
    init(interval:Double=141648.0/7093790.0){self.interval=interval.isFinite && interval>0 ? interval:141648.0/7093790.0}
    mutating func reset(){anchorFrame=nil;fields.removeAll(keepingCapacity:true)}
    mutating func push(_ frame:UInt64,now:Double){
        guard now.isFinite else{reset();return}
        if let latest=fields.last {
            if frame==latest{return}
            if latest==UInt64.max || frame != latest+1{reset()}
        }
        if anchorFrame==nil{anchorFrame=frame;anchorTime=now}
        fields.append(frame)
        if fields.count>historyLimit{fields.removeFirst()}
    }
    mutating func select(now:Double)->Selection?{
        guard let first=fields.first,let last=fields.last,let anchor=anchorFrame,now.isFinite else{return nil}
        if first==last{return Selection(older:first,newer:first,phase:1)}
        // Track the source time, with one field of presentation delay.
        // Rebase after stalls or bursts which exceed bounded history.
        let relative=now-anchorTime
        // Work in the small coordinate space of the bounded history. A
        // Double absolute frame counter loses integer precision past 2^53,
        // and converting a rounded UInt64.max back to UInt64 can trap.
        let anchorOffset=anchor>=first ? Double(anchor-first):-Double(first-anchor)
        let span=Double(last-first)
        var position=anchorOffset+relative/interval-1
        if !position.isFinite || relative<0 || position>span+1 || position < -0.25 {
            anchorFrame=last;anchorTime=now;position=span-1
        }
        position=max(0,min(span,position))
        let offset=UInt64(position.rounded(.down))
        let lo=first+offset
        let hi=lo<last ? lo+1:lo
        return Selection(older:lo,newer:hi,phase:lo==hi ? 1:position-Double(offset))
    }
    static func selfTest(){
        var t=Self(interval:0.020)
        for f in 0...5{t.push(UInt64(f),now:Double(f)*0.020)}
        let s=t.select(now:0.110)!
        precondition(s.older==4 && s.newer==5 && abs(s.phase-0.5)<1e-8)
        // 5 PAL source intervals mapped to six 60 Hz render intervals.
        t.reset();var positions=[Double]()
        for i in 0...6{
            let time=Double(i)/60
            let newest=UInt64((time/0.020).rounded(.down))
            let start=(t.fields.last.map{$0+1} ?? 0)
            if start<=newest{for n in start...newest{t.push(n,now:Double(n)*0.020)}}
            let sample=t.select(now:time)!
            positions.append(Double(sample.older)+(sample.older==sample.newer ? 0:sample.phase))
        }
        for i in 3..<positions.count{precondition(abs((positions[i]-positions[i-1])-5.0/6)<1e-7)}
        t.push(20,now:1)
        precondition(t.fields==[20] && t.select(now:1.1)?.older==20)
        t.push(21,now:1.02);t.push(21,now:1.03)
        precondition(t.fields==[20,21])
        for f in 22...40{t.push(UInt64(f),now:1+Double(f-20)*0.02)}
        precondition(t.fields.count==6 && t.fields.first==35)
        let late=t.select(now:20)!
        precondition(late.older==39 && late.newer==40 && late.phase==0)
        t.reset();precondition(t.select(now:21)==nil)
        print("PASS: fixed-clock PAL-to-60 resampling, fractional phase, bounded history, stalls, gaps and reset")
    }
}
