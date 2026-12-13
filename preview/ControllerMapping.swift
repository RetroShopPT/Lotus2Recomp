import Foundation

// Original portable mapping engine. Physical codes 1...64 = buttons,
// 65...68 = left/right/up/down. Code 0 = any button (legacy HID).
// No hardware polling or game-specific policy belongs in this module.
enum AmigaInputAction:Int,CaseIterable {
    case left,right,up,down,fire
    var mask:UInt32 {1 << UInt32(rawValue)}
    var title:String {["Left","Right","Up","Down","Fire"][rawValue]}
}
enum AmigaButtonMode:String,Codable,CaseIterable {
    case normal,hold,toggle
    var title:String {rawValue.capitalized}
}
struct AmigaControllerSample:Equatable {
    let model:String, connection:String, name:String
    let buttons:UInt64, directions:UInt32
    let gameController:Bool
    var active:Set<Int> {
        var result=Set<Int>()
        var b=buttons
        while b != 0 {let i=b.trailingZeroBitCount;result.insert(i+1);b &= b-1}
        for i in 0..<4 where directions & (1<<UInt32(i)) != 0 {result.insert(65+i)}
        return result
    }
    func pressed(_ code:Int)->Bool {
        if code==0{return buttons != 0}
        if (1...64).contains(code){return buttons & (UInt64(1)<<UInt64(code-1)) != 0}
        if (65...68).contains(code){return directions & (UInt32(1)<<UInt32(code-65)) != 0}
        return false
    }
    func label(_ code:Int)->String {
        if code==0{return "Any button"}
        if (65...68).contains(code){return ["Left","Right","Up","Down"][code-65]}
        if gameController && (1...12).contains(code) {
            return ["A","B","X","Y","L1","R1","L2","R2","L3","R3","Menu","Options"][code-1]
        }
        return "Button "+String(code)
    }
}
struct AmigaInputBinding:Codable,Equatable {
    var sources:[Int]=[]
    var mode:AmigaButtonMode = .normal
    var autoFireHz:Int=0
    var holdMs:Int=250
    mutating func normalize(){
        sources=Array(Set(sources.filter{(0...68).contains($0)})).sorted()
        autoFireHz=min(25,max(0,autoFireHz))
        holdMs=min(5000,max(20,holdMs))
    }
}
struct AmigaControllerProfile:Codable,Equatable {
    // Primary and alternate bindings, independently configurable.
    var bindings=[AmigaInputBinding](repeating:AmigaInputBinding(),count:10)
    static func defaults(for sample:AmigaControllerSample,hidFire:Int)->Self {
        var p=Self()
        for i in 0..<4 {p.bindings[i].sources=[65+i]}
        p.bindings[4].sources=sample.gameController ? [1,3,8]:[min(64,max(0,hidFire))]
        return p
    }
    mutating func normalize(){
        bindings=Array(bindings.prefix(10))
        while bindings.count<10{bindings.append(AmigaInputBinding())}
        for i in bindings.indices{bindings[i].normalize()}
    }
}
struct AmigaControllerProfiles:Codable,Equatable {
    var models:[String:AmigaControllerProfile]=[:]
    static func load(_ defaults:UserDefaults)->Self {
        guard let data=defaults.data(forKey:"AmigaControllerProfiles.v1"),data.count<2_000_000,
            var p=try? JSONDecoder().decode(Self.self,from:data) else{return Self()}
        p.normalize();return p
    }
    mutating func normalize(){
        models=Dictionary(uniqueKeysWithValues:models.keys.sorted().prefix(128).compactMap{key in
            guard !key.isEmpty,key.count<=512,var p=models[key] else{return nil}
            p.normalize();return (key,p)
        })
    }
    func save(_ defaults:UserDefaults){
        var p=self;p.normalize()
        if let data=try? JSONEncoder().encode(p){defaults.set(data,forKey:"AmigaControllerProfiles.v1")}
    }
}
struct AmigaInputCapture {
    var waitingForNeutral=true
    mutating func next(_ active:Set<Int>)->Int? {
        if waitingForNeutral {
            if active.isEmpty{waitingForNeutral=false}
            return nil
        }
        if active.count==1 {waitingForNeutral=true;return active.first}
        if active.count>1 {waitingForNeutral=true}
        return nil
    }
}
struct AmigaControllerRuntime {
    private struct BindingState {
        var pressed=false,toggled=false,active=false
        var holdUntil:UInt64=0,phaseStart:UInt64=0
    }
    private var states=[BindingState](repeating:BindingState(),count:10)
    private var connection:String?,profile:AmigaControllerProfile?
    private var lastFrame:UInt64=0,armed=false
    mutating func reset(){self=Self()}
    static func neutralize(_ flags:UInt32)->UInt32{
        var v=flags&31
        if v&3==3{v &= ~UInt32(3)}
        if v&12==12{v &= ~UInt32(12)}
        return v
    }
    mutating func output(_ sample:AmigaControllerSample?,profile incoming:AmigaControllerProfile?,frame:UInt64)->UInt32{
        guard let sample=sample,let incoming=incoming else{reset();return 0}
        if connection != sample.connection || profile != incoming || frame<lastFrame {
            reset();connection=sample.connection;profile=incoming
        }
        lastFrame=frame
        // Never activate a latch on reconnect, configuration close or resume.
        if !armed {
            if sample.active.isEmpty{armed=true}
            return 0
        }
        var flags:UInt32=0
        for i in 0..<min(10,incoming.bindings.count) {
            let b=incoming.bindings[i]
            var s=states[i]
            let down=b.sources.contains{sample.pressed($0)}
            let rising=down && !s.pressed
            if rising {
                if b.mode == .toggle{s.toggled.toggle()}
                if b.mode == .hold{s.holdUntil=frame &+ UInt64((max(20,min(5000,b.holdMs))+19)/20)}
            }
            let active:Bool
            switch b.mode{
            case .normal:active=down
            case .hold:active=down || frame<s.holdUntil
            case .toggle:active=s.toggled
            }
            if active && !s.active{s.phaseStart=frame}
            let hz=max(0,min(25,b.autoFireHz))
            // The game advances at nominal 50 Hz PAL. Phase uses emulated
            // frames, not host poll frequency. Pulse starts high, <=25 Hz.
            let on=active && (hz==0 || (((frame &- s.phaseStart)%50)*UInt64(hz))%50<25)
            if on{flags |= 1<<UInt32(i%5)}
            s.pressed=down;s.active=active;states[i]=s
        }
        return Self.neutralize(flags)
    }
    static func selfTest(){
        let sample=AmigaControllerSample(model:"HID:1234:5678",connection:"1",name:"Synthetic",buttons:0,directions:0,gameController:false)
        func with(_ mask:UInt64,_ dirs:UInt32=0,_ connection:String="1")->AmigaControllerSample{
            AmigaControllerSample(model:sample.model,connection:connection,name:sample.name,buttons:mask,directions:dirs,gameController:false)
        }
        var p=AmigaControllerProfile.defaults(for:sample,hidFire:1),r=Self()
        precondition(r.output(with(0),profile:p,frame:0)==0)
        precondition(r.output(with(1,1),profile:p,frame:1)==17)
        precondition(r.output(with(0,3),profile:p,frame:2)==0)
        p.bindings[4].mode = .toggle
        p.bindings[9].sources=[2]
        precondition(r.output(with(1),profile:p,frame:3)==0) // remap while pressed
        precondition(r.output(with(0),profile:p,frame:4)==0)
        precondition(r.output(with(1),profile:p,frame:5)==16)
        precondition(r.output(with(1),profile:p,frame:6)==16)
        precondition(r.output(with(0),profile:p,frame:7)==16)
        precondition(r.output(with(1),profile:p,frame:8)==0)
        precondition(r.output(with(2),profile:p,frame:9)==16)
        p.bindings[4].mode = .hold;p.bindings[4].holdMs=100
        _=r.output(with(0),profile:p,frame:10)
        precondition(r.output(with(1),profile:p,frame:11)==16)
        for f in 12...15 {precondition(r.output(with(0),profile:p,frame:UInt64(f))==16)}
        precondition(r.output(with(0),profile:p,frame:16)==0)
        p.bindings[4].mode = .normal;p.bindings[4].autoFireHz=10
        _=r.output(with(0),profile:p,frame:20)
        let pulses=(21...30).map{r.output(with(1),profile:p,frame:UInt64($0)) != 0}
        precondition(pulses == [true,true,true,false,false,true,true,true,false,false])
        precondition(r.output(nil,profile:nil,frame:31)==0)
        precondition(r.output(with(1,0,"2"),profile:p,frame:32)==0)
        _=r.output(with(0,0,"2"),profile:p,frame:33)
        precondition(r.output(with(1,0,"2"),profile:p,frame:34)==16)
        p.bindings[4].mode = .toggle;p.bindings[4].autoFireHz=25
        var p1=Self(),p2=Self()
        _=p1.output(with(0),profile:p,frame:40);_=p2.output(with(0,0,"2"),profile:p,frame:40)
        precondition(p1.output(with(1),profile:p,frame:41)==16)
        precondition(p2.output(with(0,0,"2"),profile:p,frame:41)==0)
        precondition(p1.output(with(0),profile:p,frame:42)==0)
        precondition(p1.output(with(0),profile:p,frame:43)==16)
        precondition(p1.output(with(2),profile:p,frame:44)==16) // alternate normal overrides pulse
        p1.reset()
        precondition(p1.output(with(1),profile:p,frame:45)==0)
        _=p1.output(with(0),profile:p,frame:46)
        precondition(p1.output(with(0),profile:p,frame:47)==0)
        var capture=AmigaInputCapture()
        precondition(capture.next([1])==nil && capture.next([])==nil)
        precondition(capture.next([1,2])==nil && capture.next([1])==nil)
        precondition(capture.next([])==nil && capture.next([64])==64)
        let suite="AmigaControllerTest."+UUID().uuidString,d=UserDefaults(suiteName:suite)!
        defer{d.removePersistentDomain(forName:suite)}
        var store=AmigaControllerProfiles();store.models[sample.model]=p
        store.save(d);precondition(AmigaControllerProfiles.load(d)==store)
        store.models[sample.model]?.bindings[4].autoFireHz=999
        store.models[sample.model]?.bindings[4].sources=[-1,1,1,69]
        store.save(d);let repaired=AmigaControllerProfiles.load(d).models[sample.model]!
        precondition(repaired.bindings[4].autoFireHz==25 && repaired.bindings[4].sources==[1])
        d.set(Data([0xff]),forKey:"AmigaControllerProfiles.v1");precondition(AmigaControllerProfiles.load(d)==AmigaControllerProfiles())
        print("PASS: controller profiles, assignment release guard, primary/alternate, normal/hold/toggle, PAL autofire, neutralization, reconnect and invalid persistence")
    }
}
