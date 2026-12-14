import Foundation
@main struct InterfaceInteractionTest {
    static func main(){
        var checks=0
        func check(_ condition:@autoclosure ()->Bool,_ line:UInt=#line){precondition(condition(),"line \(line)");checks+=1}
        let commands=InterfaceCommand.allCases
        for dirs in UInt32(0)...31 {
            for buttons in UInt64(0)...255 {
                let m=InterfaceCommand.normalizedMask(directions:dirs,buttons:buttons)
                let expected=UInt8(dirs&15)|UInt8((buttons&3)<<4)|((buttons>3 || dirs>15) ? 64:0)
                check(m==expected)
            }
        }
        for raw in UInt8.min...UInt8.max {
            for next in UInt8.min...UInt8.max {
                var r=InterfaceInputRouter()
                check(r.poll(device:"one",mask:raw,now:0,active:true)==nil)
                check(r.poll(device:"one",mask:0,now:1,active:true)==nil)
                check(r.poll(device:"one",mask:raw,now:2,active:true)==InterfaceCommand(rawValue:raw))
                // Different held input must never emit a command; a repeated valid direction is allowed.
                let result=r.poll(device:"one",mask:next,now:3,active:true)
                let expected=(raw==0 || raw==next && InterfaceCommand(rawValue:raw)?.repeats==true) ? InterfaceCommand(rawValue:next):nil
                check(result==expected)
                check(r.poll(device:"two",mask:next,now:4,active:true)==nil)
                check(r.poll(device:"two",mask:next,now:5,active:false)==nil)
                check(r.poll(device:"two",mask:next,now:6,active:true)==nil)
            }
        }
        for command in commands {
            var r=InterfaceInputRouter();let m=command.rawValue
            check(r.poll(device:"a",mask:0,now:0,active:true)==nil)
            check(r.poll(device:"a",mask:m,now:1,active:true)==command)
            check(r.poll(device:"a",mask:m,now:1.37,active:true)==nil)
            check(r.poll(device:"a",mask:m,now:1.39,active:true)==(command.repeats ? command:nil))
            check(r.poll(device:"a",mask:m,now:1.45,active:true)==nil)
            check(r.poll(device:"a",mask:m,now:1.52,active:true)==(command.repeats ? command:nil))
            check(r.poll(device:"a",mask:m,now:100,active:true)==(command.repeats ? command:nil))
            check(r.poll(device:"a",mask:m,now:0,active:true)==nil)
            check(r.poll(device:"a",mask:m,now:.nan,active:true)==nil)
            check(r.poll(device:"a",mask:m,now:.infinity,active:true)==nil)
            check(r.poll(device:nil,mask:m,now:0,active:true)==nil)
        }
        for sequence in 0..<4096 {
            var gate=InterfaceReturnGate();gate.begin();var neutral=false
            for i in 0..<12 {
                let allNeutral=(sequence&(1<<i)) != 0
                neutral = neutral || allNeutral
                check(gate.allowsGameplay(allNeutral:allNeutral)==neutral)
                check(gate.waiting == !neutral)
            }
        }
        check(InterfaceAttractPlaylist([])==nil)
        check(InterfaceAttractPlaylist([.init("x",seconds:.nan)])==nil)
        check(InterfaceAttractPlaylist([.init("x",seconds:0)])==nil)
        check(InterfaceAttractPlaylist([.init("x",seconds:1),.init("x",seconds:2)])==nil)
        for frames in -2...98 {
            let count=min(96,max(0,frames)), plan=LotusAttractPlan(frameCount:frames),p=plan.playlist
            check(p.duration==48+Double(count)*0.125)
            check(p.position(0).id=="intro" && p.position(24).id=="press")
            check(p.position(48).id==(count>0 ? "replay":"intro"))
            check(p.position(p.duration).id=="intro")
            check(p.position(.infinity).id=="intro" && p.position(-1).id=="intro")
            for i in 0..<4 { check(plan.next(Double(i)*6)==Double(i+1)*6) }
            for i in 0..<12 { check(plan.next(24+Double(i)*2)==(i==11 && count==0 ? 0:24+Double(i+1)*2)) }
            for i in 0..<count { check(plan.next(48+Double(i)*0.125)==(i==count-1 ? 0:48+Double(i+1)*0.125)) }
            for step in 0..<1200 {
                let t=Double(step)*0.125;let pos=p.position(t)
                check(pos.elapsed>=0 && pos.elapsed < p.segments.first{$0.id==pos.id}!.seconds)
                let n=plan.next(t);check(n>=0 && n<p.duration)
            }
        }
        print("PASS: Interface Engine input normalization, command/reconnect/focus routing, release gate and complete attract playlist — \(checks) assertions")
    }
}
