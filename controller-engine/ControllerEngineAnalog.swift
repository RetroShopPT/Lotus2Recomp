// AmigaRecompKit / Controller Engine — portable diagnostic calibration.
import Foundation

struct AmigaAxisPair: Equatable {
    let x:Double,y:Double
    init?(_ x:Double,_ y:Double){guard x.isFinite,y.isFinite,abs(x)<=1,abs(y)<=1 else{return nil};self.x=x;self.y=y}
    var radius:Double{hypot(x,y)}
}

/// Raw normalized HID/GC samples, no invented values for absent axes.
struct AmigaAnalogSample: Equatable {
    let connection:String
    let axes:[Double?]
    init(connection:String,axes:[Double?]) {
        self.connection=connection
        self.axes=(0..<6).map{i in
            guard axes.indices.contains(i),let v=axes[i],v.isFinite,abs(v)<=1 else{return nil};return v
        }
    }
    func pair(_ index:Int)->AmigaAxisPair? {
        guard index>=0,index<3,let x=axes[index*2],let y=axes[index*2+1] else{return nil}
        return AmigaAxisPair(x,y)
    }
}

/// Explicit centered capture followed by a sweep. All results are observations
/// at the editor sample rate, not electrical or mechanical certification.
struct AmigaAnalogCalibration {
    enum Phase:String {case idle,center,sweep}
    private(set) var phase:Phase = .idle
    private(set) var connection:String?
    private(set) var pairIndex=0
    private(set) var center:AmigaAxisPair?
    private(set) var centerSamples=0
    private(set) var observedDrift:Double=0
    private(set) var minimum:AmigaAxisPair?,maximum:AmigaAxisPair?
    private(set) var sectorPeaks:[Double]=Array(repeating:0,count:8)
    private var centerValues:[AmigaAxisPair]=[]
    private var started:Double?,lastTime:Double?
    private(set) var failure:String?
    var deadZone:Double=0.15

    mutating func begin(connection:String,pair:Int){
        self=Self();guard !connection.isEmpty,(0..<3).contains(pair) else{return}
        self.connection=connection;pairIndex=pair;phase = .center
    }
    mutating func cancel(){self=Self()}
    mutating func observe(_ sample:AmigaAnalogSample?,at time:Double){
        guard phase != .idle else{return}
        guard let s=sample,s.connection==connection,let p=s.pair(pairIndex),time.isFinite,time>=0 else{cancel();failure="Axis unavailable / disconnected";return}
        if let last=lastTime,time<last || time-last>0.25{cancel();failure="Sampling interrupted — restart test";return}
        // Identical timestamps do not manufacture observations.
        if lastTime==time{return};lastTime=time
        if phase == .center {
            if started==nil{started=time}
            guard let started=started else{return}
            // Bounded center history. At 30 Hz this normally holds ~16–17 samples.
            if centerValues.count<128{centerValues.append(p)}
            centerSamples=centerValues.count
            guard time-started>=0.5 else{return}
            guard centerValues.count>=8 else{cancel();failure="Too few center samples — restart test";return}
            let n=Double(centerValues.count)
            let x=centerValues.reduce(0){$0+$1.x}/n,y=centerValues.reduce(0){$0+$1.y}/n
            guard let c=AmigaAxisPair(x,y) else{cancel();failure="Invalid center";return}
            let spread=centerValues.map{hypot($0.x-x,$0.y-y)}.max() ?? 0
            // Do not turn a held/deflected or actively moving stick into its center.
            guard c.radius<=0.35,spread<=0.20 else{cancel();failure="Release stick and restart center capture";return}
            center=c;observedDrift=spread;minimum=p;maximum=p;phase = .sweep
            centerValues.removeAll(keepingCapacity:false);return
        }
        guard let c=center else{return}
        minimum=AmigaAxisPair(min(minimum?.x ?? p.x,p.x),min(minimum?.y ?? p.y,p.y))
        maximum=AmigaAxisPair(max(maximum?.x ?? p.x,p.x),max(maximum?.y ?? p.y,p.y))
        let x=p.x-c.x,y=p.y-c.y,r=hypot(x,y)
        guard r>=0.30 else{return}
        // Eight octants, nearest sector center. Coverage needs a meaningful sweep.
        let angle=atan2(y,x),sector=(Int((angle/(Double.pi/4)).rounded())+8)%8
        sectorPeaks[sector]=max(sectorPeaks[sector],r)
    }
    var coveredSectors:Int {sectorPeaks.filter{$0>=0.60}.count}
    var sectorSpread:Double? {guard coveredSectors==8,let low=sectorPeaks.min(),let high=sectorPeaks.max() else{return nil};return high-low}
    /// Preview only; does not change original digital JOYDAT gameplay.
    func adjusted(_ p:AmigaAxisPair)->AmigaAxisPair? {
        guard let c=center,deadZone.isFinite,deadZone>=0,deadZone<=0.75 else{return nil}
        let x=p.x-c.x,y=p.y-c.y,r=hypot(x,y)
        if r<=deadZone{return AmigaAxisPair(0,0)}
        let magnitude=min(1,(r-deadZone)/(1-deadZone))
        return AmigaAxisPair(max(-1,min(1,x/r*magnitude)),max(-1,min(1,y/r*magnitude)))
    }
    var label:String {
        if let failure=failure{return failure}
        switch phase {
        case .idle:return "Start with a centered stick"
        case .center:return "Center capture • \(centerSamples) samples • release the stick"
        case .sweep:
            let spread=sectorSpread.map{String(format:"%.3f",$0)} ?? "—"
            return String(format:"Center %+.3f / %+.3f • observed drift %.3f • sectors %d/8 • peak spread %@",center?.x ?? 0,center?.y ?? 0,observedDrift,coveredSectors,spread)
        }
    }
}
