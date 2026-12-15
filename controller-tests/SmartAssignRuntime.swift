// Run from the repository root with bash controller-tests/check-smart-assign.sh.
// This tests the real host mapping and vendored session code. No device or guest is opened.
import Foundation

@main enum SmartAssignRuntimeTests {
    typealias Pad = AmigaControllerSample
    static func sample(_ id: String, _ buttons: UInt64 = 0, _ directions: UInt32 = 0) -> Pad {
        Pad(model:"HID:1234:6789", connection:id, name:"Twin", buttons:buttons,
            directions:directions, gameController:false)
    }
    static func run(rate: Int, bit: Int) {
        let p1 = sample("first"), p2 = sample("second")
        let m1 = UInt64(1) << UInt64(bit)
        let m2 = UInt64(1) << UInt64(63-bit)
        let unused = sample("other", UInt64.max, 15)
        var draft = AmigaSmartAssign()
        let identity: AmigaSmartAssign.Identity = { _ in preconditionFailure("Ordinary pads do not need feature reads") }
        let suggest: AmigaSmartAssign.Suggest = { s,_ in .defaults(for: s, hidFire:0) }
        func twice(_ values: [Pad]) {
            for _ in 0..<2 { draft.observe(values, identity:identity, suggest:suggest) }
        }
        draft.listen(1, bindFire:true)
        twice([p2,p1]); twice([p1,sample("second",m2)])
        draft.listen(0, bindFire:true)
        twice([p1,p2]); twice([p2,sample("first",m1)])
        guard let session = draft.review(confirmed:true, sample:{ [p2,p1] }, identity:identity) else {
            preconditionFailure("Failed to review two pads")
        }
        var route = AmigaSmartRouting()
        route.set(session)
        var runtime = [AmigaControllerRuntime(), AmigaControllerRuntime()]
        var frame: UInt64 = 0
        func output(_ samples: [Pad]) -> [UInt32] {
            frame += 1
            let inputs = route.frame(samples) { _ in preconditionFailure("Unrequested automatic mapping") }
            return (0..<2).map { i in
                runtime[i].output(inputs[i]?.sample, profile:inputs[i]?.profile, frame:frame, frameRate:rate)
            }
        }
        // Never leak the identification press. Require neutral for each player.
        precondition(output([sample("second",m2),sample("first",m1)]) == [0,0])
        precondition(output([p2,p1]) == [0,0])
        precondition(output([unused,sample("second",m2,2),sample("first",m1,1)]) == [17,18])
        precondition(output([sample("first",m2),sample("second",m1)]) == [0,0])
        precondition(output([sample("second",m2,4)]) == [0,20])
        precondition(output([p2,p1]) == [0,0])
        precondition(output([sample("first",m1),sample("second",m2,8)]) == [0,24])
        precondition(output([p2,p2,p1]) == [0,0])
        precondition(output([sample("first",m1),sample("second",m2)]) == [0,0])
    }
    static func main() {
        for rate in [50,60] {
            for bit in 0..<64 { run(rate:rate,bit:bit) }
            print("PASS: Dev11 \(rate) Hz, 64 paired Fire bindings, neutral startup, direction masks, reordered twins and sticky loss")
        }
    }
}
