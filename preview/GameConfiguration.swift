import Foundation

// Original, game-independent preference model. Adapters apply runtime-safe
// settings immediately and choose the CPU engine before opening the game.
enum AmigaCPUEngine: String, Codable, CaseIterable {
    case hybrid, musashi
    var title: String {
        switch self {
        case .hybrid: return "AmigaRecompKit (Hybrid)"
        case .musashi: return "Musashi (Compatibility)"
        }
    }
    static func resolve(_ arguments: [String], preferred: Self, hybridAvailable: Bool, automated: Bool) throws -> Self {
        let options=arguments.filter { $0.hasPrefix("--cpu-") }
        guard options.count<=1 else {throw ConfigurationError.conflictingEngines}
        let result:Self
        if let arg=options.first {
            guard let e=Self(rawValue:String(arg.dropFirst(6))) else {throw ConfigurationError.unknownEngine}
            result=e
        } else {result=automated ? (hybridAvailable ? .hybrid:.musashi):preferred}
        if result == .hybrid && !hybridAvailable {
            if !options.isEmpty {throw ConfigurationError.unavailableEngine}
            return .musashi
        }
        return result
    }
}
enum AmigaVideoStandard:String,Codable,CaseIterable {
    case pal,ntsc,enhanced
    var title:String {
        switch self{case .pal:return "PAL — Original";case .ntsc:return "NTSC Force — Experimental";case .enhanced:return "NTSC Enhanced — PAL-accurate 60 Hz"}
    }
    var shortName:String {self == .ntsc ? "NTSC EXP":self == .enhanced ? "PAL CORE / 60":"PAL"}
    var nominalHz:Int {self == .ntsc ? 60:50}
    var cpuHz:Double {self == .ntsc ? 7159090:7093790}
    var frameCycles:Double {self == .ntsc ? 119210:141648}
    var interval:Double {frameCycles/cpuHz}
}
enum ConfigurationError:Error {case conflictingEngines,unknownEngine,unavailableEngine,conflictingTiming,invalidFPS}
// Measured successful rendering and emulated field rates, not a claimed
// display scanout rate or a count of unique animation frames.
struct AmigaFPSMeter {
    private var start:Double?
    private var draws=0,fields:UInt64=0
    mutating func reset(){start=nil}
    mutating func sample(now:Double,draws:Int,fields:UInt64)->(Double,Double)?{
        guard let time=start,now>=time,draws>=self.draws,fields>=self.fields else{
            start=now;self.draws=draws;self.fields=fields;return nil
        }
        let elapsed=now-time
        guard elapsed>=1 else{return nil}
        let result=(Double(draws-self.draws)/elapsed,Double(fields-self.fields)/elapsed)
        start=now;self.draws=draws;self.fields=fields
        return result
    }
    static func selfTest(){
        var m=Self()
        precondition(m.sample(now:1,draws:0,fields:0)==nil)
        precondition(m.sample(now:1.5,draws:30,fields:25)==nil)
        let s=m.sample(now:2,draws:60,fields:50)!
        precondition(s.0==60 && s.1==50)
        m.reset();precondition(m.sample(now:20,draws:60,fields:50)==nil)
        let n=m.sample(now:22,draws:300,fields:170)!
        precondition(n.0==120 && n.1==60)
        print("PASS: measured FPS/field rates, reset and pause")
    }
}
struct AmigaGameConfiguration: Codable, Equatable {
    var engine:AmigaCPUEngine = .hybrid
    var displayMode:Int = 3
    var intensity:Double = 1
    var aspect43=false
    var volume:Double = 0.35
    var muted=false
    var classicHID=false
    var swapPorts=false
    var fireButton:Int=0
    var showDiagnostics=true
    // Optional persisted values preserve all pre-0.23 settings.
    var softPicture:Bool?
    var smoothMotion:Bool?
    var videoStandard:AmigaVideoStandard?
    var enhancedNTSC:Bool?
    var presentationFPS:Int?
    var showFPS:Bool?
    static let frameRates=[0,50,60,90,120]
    static let frameRateTitles=["Auto — Display Refresh","50 FPS","60 FPS","90 FPS","120 FPS"]
    var video:AmigaVideoStandard {enhancedNTSC==true ? .enhanced:(videoStandard ?? .pal)}
    mutating func selectVideo(_ mode:AmigaVideoStandard){
        videoStandard=mode == .ntsc ? .ntsc:.pal
        enhancedNTSC=mode == .enhanced ? true:nil
    }
    var fpsLimit:Int {Self.frameRates.contains(presentationFPS ?? 0) ? (presentationFPS ?? 0):0}
    var fpsVisible:Bool {showFPS ?? false}
    func preferredFPS(screenMaximum:Int,activeVideo:AmigaVideoStandard?=nil)->Int {
        let maximum=screenMaximum>0 ? screenMaximum:60
        return fpsLimit==0 ? min(maximum,(activeVideo ?? video) == .enhanced ? 60:maximum):min(maximum,fpsLimit)
    }
    var softEnabled:Bool {softPicture ?? false}
    var motionEnabled:Bool {motionEnabled(for:video)}
    func motionEnabled(for standard:AmigaVideoStandard)->Bool {smoothMotion ?? (standard == .enhanced)}
    mutating func normalize() {
        displayMode=min(3,max(0,displayMode))
        intensity=intensity.isFinite ? min(1,max(0,intensity)):1
        volume=volume.isFinite ? min(1,max(0,volume)):0.35
        fireButton=min(4,max(0,fireButton))
        if let n=presentationFPS,!Self.frameRates.contains(n){presentationFPS=nil}
    }
    static func load(_ defaults:UserDefaults)->Self {
        guard let data=defaults.data(forKey:"AmigaGameConfiguration.v1"),
              var value=try? JSONDecoder().decode(Self.self,from:data) else{return Self()}
        value.normalize();return value
    }
    func save(_ defaults:UserDefaults) {
        var value=self;value.normalize()
        if let data=try? JSONEncoder().encode(value) {defaults.set(data,forKey:"AmigaGameConfiguration.v1")}
    }
    static func selfTest() throws {
        let key="AmigaConfigurationTest."+UUID().uuidString
        let d=UserDefaults(suiteName:key)!
        defer {d.removePersistentDomain(forName:key)}
        precondition(load(d)==Self())
        var p=Self();p.engine = .musashi;p.intensity=2;p.volume = -1;p.fireButton=22;p.displayMode=99;p.swapPorts=true;p.softPicture=true;p.smoothMotion=true;p.videoStandard = .ntsc;p.presentationFPS=90;p.showFPS=true
        p.save(d);let q=load(d)
        precondition(q.engine == .musashi && q.intensity==1 && q.volume==0 && q.fireButton==4 && q.displayMode==3 && q.swapPorts && q.softEnabled && q.motionEnabled && q.video == .ntsc && q.fpsLimit==90 && q.fpsVisible)
        var old=try JSONSerialization.jsonObject(with:d.data(forKey:"AmigaGameConfiguration.v1")!) as! [String:Any]
        old.removeValue(forKey:"softPicture");old.removeValue(forKey:"smoothMotion");old.removeValue(forKey:"videoStandard");old.removeValue(forKey:"presentationFPS");old.removeValue(forKey:"showFPS")
        d.set(try JSONSerialization.data(withJSONObject:old),forKey:"AmigaGameConfiguration.v1")
        let migrated=load(d)
        precondition(migrated.swapPorts && migrated.engine == .musashi && !migrated.softEnabled && !migrated.motionEnabled && migrated.video == .pal && migrated.fpsLimit==0 && !migrated.fpsVisible)
        d.set(Data([0xff]),forKey:"AmigaGameConfiguration.v1")
        precondition(load(d)==Self())
        let preferred=try AmigaCPUEngine.resolve([],preferred:.musashi,hybridAvailable:true,automated:false)
        let testDefault=try AmigaCPUEngine.resolve([],preferred:.musashi,hybridAvailable:true,automated:true)
        let explicit=try AmigaCPUEngine.resolve(["--cpu-musashi"],preferred:.hybrid,hybridAvailable:true,automated:true)
        let legacy=try AmigaCPUEngine.resolve([],preferred:.hybrid,hybridAvailable:false,automated:false)
        precondition(preferred == .musashi && testDefault == .hybrid && explicit == .musashi && legacy == .musashi)
        for args in [["--cpu-hybrid","--cpu-musashi"],["--cpu-native"],["--cpu-hybrid"]] {
            do {
                _=try AmigaCPUEngine.resolve(args,preferred:.hybrid,hybridAvailable:false,automated:false)
                preconditionFailure("invalid engine accepted")
            }catch{}
        }
        precondition(Self().preferredFPS(screenMaximum:120)==120 && Self().preferredFPS(screenMaximum:0)==60)
        precondition(q.preferredFPS(screenMaximum:60)==60 && q.preferredFPS(screenMaximum:120)==90)
        var invalid=Self();invalid.presentationFPS=77;invalid.normalize();precondition(invalid.fpsLimit==0)
        var enhanced=Self();enhanced.selectVideo(.enhanced)
        precondition(enhanced.video == .enhanced && enhanced.videoStandard == .pal)
        precondition(enhanced.video.cpuHz==AmigaVideoStandard.pal.cpuHz && enhanced.video.frameCycles==AmigaVideoStandard.pal.frameCycles && enhanced.video.nominalHz==50)
        precondition(enhanced.motionEnabled && enhanced.preferredFPS(screenMaximum:120)==60)
        enhanced.save(d);let recovered=load(d)
        precondition(recovered.video == .enhanced && recovered.motionEnabled)
        enhanced.smoothMotion=false;precondition(!enhanced.motionEnabled)
        enhanced.presentationFPS=120;precondition(enhanced.preferredFPS(screenMaximum:120)==120)
        enhanced.selectVideo(.ntsc);precondition(enhanced.video == .ntsc && enhanced.enhancedNTSC==nil)
        AmigaPresentationTimeline.selfTest()
        AmigaFPSMeter.selfTest()
        print("PASS: game settings persistence, defaults, range normalization, invalid data and CPU launch policy")
    }
}
