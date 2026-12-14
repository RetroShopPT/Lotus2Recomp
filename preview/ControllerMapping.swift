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
    // Serialized value retained for v0.20 compatibility.
    case classicHold = "llapiHold"
    var title:String {
        switch self{case .hold:return "Timed Hold";case .classicHold:return "Hold";default:return rawValue.capitalized}
    }
}
// Protocol ID reference: Bliss-Box DeviceBuddy (13 Dec 2026).
// Shared IDs may represent a controller family, not an exact model.
enum BlissBoxNativeInfo {
    static func name(_ id:UInt8)->String {
        switch id {
        case 0:return "DB9 / Atari-compatible"
        case 1:return "ColecoVision"
        case 2:return "GX4000"
        case 3:return "Saturn digital"
        case 4:return "Atari 7800"
        case 5:return "Vectrex"
        case 6:return "Atari 5200"
        case 8:return "Saturn analog"
        case 9:return "GameCube"
        case 10:return "Pippin"
        case 11:return "Jaguar"
        case 13:return "Wii Nunchuk"
        case 14:return "Intellivision"
        case 15,16:return "Dreamcast"
        case 17:return "NES"
        case 19:return "Nintendo 64"
        case 20:return "Mega Drive 3-button"
        case 21:return "Mega Drive 6-button"
        case 22:return "Master System"
        case 23:return "TurboGrafx-16"
        case 24:return "Amiga CD32"
        case 25:return "3DO"
        case 26:return "PC-FX"
        case 27:return "SNES"
        case 29:return "Virtual Boy"
        case 49:return "Neo Geo"
        case 54:return "PC Engine"
        case 65,83,115,119:return "PlayStation family"
        case 121:return "PlayStation pressure-capable"
        default:return "Unknown type"
        }
    }
    static let pressureLabels=["R","L","U","D","Triangle","Circle","Cross","Square","L1","R1","L2","R2"]
    static func pressureText(_ bytes:[UInt8])->String {
        guard bytes.count==12 else{return "Pressure unavailable"}
        return zip(pressureLabels,bytes).map{"\($0.0):\($0.1)"}.joined(separator:" ")
    }
}
struct AmigaControllerSample:Equatable {
    let model:String, connection:String, name:String
    let buttons:UInt64, directions:UInt32
    let gameController:Bool
    var blissBoxPort:Int? {
        let parts=model.split(separator:":")
        guard !gameController,parts.count>=3,parts[0]=="HID",Int(parts[1],radix:16)==0x16d0,
              let pid=Int(parts[2],radix:16),(0x0d04...0x0d07).contains(pid) else{return nil}
        return pid-0x0d03
    }
    var adapterTitle:String {
        guard let port=blissBoxPort else{return name}
        return "Bliss-Box / GPA • USB port "+String(port)
    }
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
        if blissBoxPort != nil && code==5{return "Select (5)"}
        if blissBoxPort != nil && code==6{return "Start (6)"}
        return "Button "+String(code)
    }
}
struct AmigaInputBinding:Codable,Equatable {
    var sources:[Int]=[]
    var mode:AmigaButtonMode = .normal
    var autoFireHz:Int=0
    var holdMs:Int=250
    // Optional keys preserve decoding of all v0.19 profiles.
    var classicCadence:Bool?
    private enum CodingKeys:String,CodingKey {
        case sources,mode,autoFireHz,holdMs
        case classicCadence = "llapiCadence"
    }
    mutating func normalize(){
        sources=Array(Set(sources.filter{(0...68).contains($0)})).sorted()
        autoFireHz=min(25,max(0,autoFireHz))
        if classicCadence==true{autoFireHz=0}
        holdMs=min(5000,max(20,holdMs))
    }
}
struct AmigaControllerProfile:Codable,Equatable {
    // Primary and alternate bindings, independently configurable.
    var bindings=[AmigaInputBinding](repeating:AmigaInputBinding(),count:10)
    var adapterManagedTurbo:Bool?
    static func defaults(for sample:AmigaControllerSample,hidFire:Int)->Self {
        var p=Self()
        for i in 0..<4 {p.bindings[i].sources=[65+i]}
        p.bindings[4].sources=sample.gameController ? [1,3,8]:(sample.blissBoxPort != nil && hidFire==0 ? [1,2,3,4]:[min(64,max(0,hidFire))])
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
        for key in ["AmigaControllerProfiles.v2","AmigaControllerProfiles.v1"]{
            if let data=defaults.data(forKey:key),data.count<2_000_000,
               var p=try? JSONDecoder().decode(Self.self,from:data){p.normalize();return p}
        }
        return Self()
    }
    mutating func normalize(){
        models=Dictionary(uniqueKeysWithValues:models.keys.sorted().prefix(128).compactMap{key in
            guard !key.isEmpty,key.count<=512,var p=models[key] else{return nil}
            p.normalize();return (key,p)
        })
    }
    func save(_ defaults:UserDefaults){
        var p=self;p.normalize()
        if let data=try? JSONEncoder().encode(p){defaults.set(data,forKey:"AmigaControllerProfiles.v2")}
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
    mutating func output(_ sample:AmigaControllerSample?,profile incoming:AmigaControllerProfile?,frame:UInt64,frameRate:Int=50)->UInt32{
        let rate=frameRate==60 ? 60:50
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
        // Explicit adapter-owned mode forwards raw assignments, without
        // host latches, timed hold or pulses. It cannot change firmware.
        if incoming.adapterManagedTurbo==true && sample.blissBoxPort != nil{
            for i in 0..<min(10,incoming.bindings.count) where incoming.bindings[i].sources.contains(where:{sample.pressed($0)}){flags |= 1<<UInt32(i%5)}
            return Self.neutralize(flags)
        }
        for i in 0..<min(10,incoming.bindings.count) {
            let b=incoming.bindings[i]
            var s=states[i]
            let down=b.sources.contains{sample.pressed($0)}
            let rising=down && !s.pressed
            if rising {
                if b.mode == .toggle{s.toggled.toggle()}
                if b.mode == .hold{s.holdUntil=frame &+ UInt64((max(20,min(5000,b.holdMs))*rate+999)/1000)}
            }
            let active:Bool
            switch b.mode{
            case .normal,.classicHold:active=down
            case .hold:active=down || frame<s.holdUntil
            case .toggle:active=s.toggled
            }
            if active && !s.active{s.phaseStart=frame}
            let hz=max(0,min(25,b.autoFireHz))
            // Use nominal 50 Hz PAL or 60 Hz NTSC. Phase uses emulated
            // frames, not host poll frequency. Pulse starts high, <=25 Hz.
            // Behavioral adaptation of the LLAPI three-on/three-off frame cadence.
            // Independent bindings OR together, preserving separate manual fire.
            let elapsed=frame &- s.phaseStart
            let on=active && (b.classicCadence==true ? elapsed%6<3 : (hz==0 || ((elapsed%UInt64(rate))*UInt64(hz))%UInt64(rate)<UInt64(rate/2)))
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
        var ntscRuntime=AmigaControllerRuntime()
        _=ntscRuntime.output(with(0),profile:p,frame:0,frameRate:60)
        let ntscPulses=(1...12).map{ntscRuntime.output(with(1),profile:p,frame:UInt64($0),frameRate:60) != 0}
        precondition(ntscPulses == [true,true,true,false,false,false,true,true,true,false,false,false])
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
        // LLAPI behavior: 3 frames on / 3 off, release stops, manual
        // fire remains independent, toggle on edge, neutral after reset.
        let gpa=AmigaControllerSample(model:"HID:16D0:0D04",connection:"GPA1",name:"GPA.1",buttons:0,directions:0,gameController:false)
        func gp(_ buttons:UInt64,_ port:Int=1)->AmigaControllerSample{
            AmigaControllerSample(model:"HID:16D0:0D0"+String(port+3),connection:"GPA"+String(port),name:"GPA",buttons:buttons,directions:0,gameController:false)
        }
        precondition(gpa.blissBoxPort==1 && gp(0,4).blissBoxPort==4 && sample.blissBoxPort==nil)
        precondition(AmigaControllerProfile.defaults(for:gpa,hidFire:0).bindings[4].sources==[1,2,3,4])
        var ll=AmigaControllerProfile.defaults(for:gpa,hidFire:1)
        ll.bindings[9].sources=[2];ll.bindings[9].mode = .classicHold;ll.bindings[9].classicCadence=true
        var a=Self(),b=Self()
        _=a.output(gp(0),profile:ll,frame:0);_=b.output(gp(0,2),profile:ll,frame:0)
        let sequence=(1...12).map{a.output(gp(2),profile:ll,frame:UInt64($0)) != 0}
        precondition(sequence == [true,true,true,false,false,false,true,true,true,false,false,false])
        precondition(b.output(gp(0,2),profile:ll,frame:12)==0)
        precondition(a.output(gp(0),profile:ll,frame:13)==0)
        precondition(a.output(gp(2),profile:ll,frame:14)==16)
        precondition(a.output(gp(3),profile:ll,frame:17)==16)
        ll.bindings[9].mode = .toggle
        _=a.output(gp(0),profile:ll,frame:18)
        precondition(a.output(gp(2),profile:ll,frame:19)==16)
        precondition(a.output(gp(0),profile:ll,frame:22)==0)
        precondition(a.output(gp(0),profile:ll,frame:25)==16)
        precondition(a.output(gp(2),profile:ll,frame:26)==0)
        a.reset();precondition(a.output(gp(2),profile:ll,frame:27)==0)
        ll.adapterManagedTurbo=true
        _=a.output(gp(0),profile:ll,frame:28)
        precondition(a.output(gp(2),profile:ll,frame:29)==16)
        precondition(a.output(gp(0),profile:ll,frame:30)==0)
        // Explicitly check old JSON without any new optional keys.
        let legacy=try! JSONDecoder().decode(AmigaInputBinding.self,from:Data("{\"sources\":[2],\"mode\":\"hold\",\"autoFireHz\":10,\"holdMs\":100}".utf8))
        precondition(legacy.mode == .hold && legacy.classicCadence==nil)
        let from020=try! JSONDecoder().decode(AmigaInputBinding.self,from:Data(#"{"sources":[2],"mode":"llapiHold","autoFireHz":0,"holdMs":250,"llapiCadence":true}"#.utf8))
        precondition(from020.mode == .classicHold && from020.classicCadence==true)
        let encoded=try! JSONEncoder().encode(from020)
        let oldKeys=try! JSONSerialization.jsonObject(with:encoded) as! [String:Any]
        precondition(oldKeys["mode"] as? String=="llapiHold" && oldKeys["llapiCadence"] as? Bool==true)
        precondition(AmigaButtonMode.classicHold.title=="Hold")
        print("PASS: Classic AutoFire naming, v0.20 serialized keys preserved")
        print("PASS: LLAPI 3/3 cadence, manual override, independent ports, toggle reset, GPA USB IDs and adapter-owned turbo")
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
        d.set(Data([0xff]),forKey:"AmigaControllerProfiles.v2");precondition(AmigaControllerProfiles.load(d)==AmigaControllerProfiles())
        let oldData=try! JSONEncoder().encode(store)
        d.set(oldData,forKey:"AmigaControllerProfiles.v1")
        precondition(AmigaControllerProfiles.load(d).models[sample.model] != nil)
        var newStore=AmigaControllerProfiles();newStore.models[gpa.model]=ll
        newStore.save(d);precondition(AmigaControllerProfiles.load(d)==newStore && d.data(forKey:"AmigaControllerProfiles.v1")==oldData)
        print("PASS: v1 profile migration, separate v2 persistence and older-version rollback")
        print("PASS: controller profiles, assignment release guard, primary/alternate, normal/hold/toggle, PAL autofire, neutralization, reconnect and invalid persistence")
    }
}
