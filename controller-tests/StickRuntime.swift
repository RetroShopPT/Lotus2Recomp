// Exercise calibration through the production smart router and mapping runtime.
// All sources are synthetic. No USB, controller output or guest session is opened.
import Foundation

@main enum StickRuntimeTests {
    typealias Pad = AmigaControllerSample
    static func sample(_ id:String,_ dir:UInt32=0,_ press:UInt64=0) -> Pad {
        .init(model:"HID:1234:5678",connection:id,name:"Twin",buttons:press,directions:dir,gameController:false)
    }
    static func correction(_ s:Pad,center:Double,hz:Int) -> AmigaStickCorrection {
        var t = AmigaStickTrial(), time = 0.0
        t.begin(s)
        func feed(_ x:Double,_ y:Double) {
            t.observe(s,axes:AmigaAxisPair(center+x,y),at:time)
            time += 1/Double(hz)
        }
        for _ in 0..<hz { feed(0,0) }
        for i in 0..<8 {
            let a = Double(i)*Double.pi/4
            feed(0.75*cos(a),0.90*sin(a))
        }
        for _ in 0..<hz { feed(0,0) }
        return t.result!
    }
    static func run(_ rate:Int) {
        let a = sample("A"), b = sample("B")
        let p1 = AmigaMixedGameSession.Slot.make(a,identity:nil,profile:.defaults(for:a,hidFire:64))!
        let p2 = AmigaMixedGameSession.Slot.make(b,identity:nil,profile:.defaults(for:b,hidFire:1))!
        var routing = AmigaSmartRouting(), calibration = AmigaStickSession()
        routing.set(AmigaMixedGameSession([p1,p2],confirmedDistinct:true)!)
        let ca = AmigaAxisPair(0.12,0)!, cb = AmigaAxisPair(-0.12,0)!
        let left = AmigaAxisPair(-0.30,0)!, right = AmigaAxisPair(0.30,0)!
        precondition(calibration.apply(correction(a,center:ca.x,hz:rate),player:0,sample:a,axes:ca,verifiedSlot:p1))
        precondition(calibration.apply(correction(b,center:cb.x,hz:rate),player:1,sample:b,axes:cb,verifiedSlot:p2))
        var clocks:UInt64 = 0, runtime = [AmigaControllerRuntime(),AmigaControllerRuntime()]
        func tick(_ pads:[Pad],_ x:AmigaAxisPair?,_ y:AmigaAxisPair?,_ discrete:[UInt32]=[0,0]) -> [UInt32] {
            clocks += 1
            let inputs = routing.frame(pads) { _ in preconditionFailure("Unexpected automatic fallback") }
            return (0..<2).map { i in
                let s = calibration.filter(i,inputs[i]?.sample,axes:i==0 ? x:y,discrete:discrete[i])
                return runtime[i].output(s,profile:inputs[i]?.profile,frame:clocks,frameRate:rate)
            }
        }
        // Raw X is below 0.4. Corrected X is above the threshold on both sticks.
        precondition(tick([b,a],left,right) == [0,0])
        precondition(tick([a,b],left,right) == [0,0])
        precondition(tick([a,b],ca,cb) == [0,0])
        precondition(tick([b,a],left,right) == [1,2])
        precondition(tick([sample("B",8,1),sample("A",4,1<<63)],left,right,[4,8]) == [21,26])
        // Opposed directions cancel in the real host mapping.
        precondition(tick([sample("A",2),sample("B",1)],left,right,[2,1]) == [0,0])
        // The uncorrected 0.41 inputs should fall below threshold after calibration.
        precondition(tick([sample("B",1),sample("A",2)],AmigaAxisPair(0.41,0),AmigaAxisPair(-0.41,0)) == [0,0])
        precondition(tick([b],nil,right) == [0,2])
        precondition(calibration.profiles[0] == nil && calibration.profiles[1] != nil)
        precondition(tick([a,b],left,right) == [0,2])
        precondition(tick([a,sample("B",4)],left,nil) == [0,4])
        precondition(calibration.profiles == [nil,nil])
        precondition(tick([b,a],left,right) == [0,0])
        print("PASS: Dev13 \(rate) Hz, paired calibration to mapped directions, neutral startup, Fire, D-pad conflicts, removal and raw fallback")
    }
    static func main() { run(50); run(60) }
}
