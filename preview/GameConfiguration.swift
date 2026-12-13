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
enum ConfigurationError:Error {case conflictingEngines,unknownEngine,unavailableEngine}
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
    var softEnabled:Bool {softPicture ?? false}
    var motionEnabled:Bool {smoothMotion ?? false}
    mutating func normalize() {
        displayMode=min(3,max(0,displayMode))
        intensity=intensity.isFinite ? min(1,max(0,intensity)):1
        volume=volume.isFinite ? min(1,max(0,volume)):0.35
        fireButton=min(4,max(0,fireButton))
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
        var p=Self();p.engine = .musashi;p.intensity=2;p.volume = -1;p.fireButton=22;p.displayMode=99;p.swapPorts=true;p.softPicture=true;p.smoothMotion=true
        p.save(d);let q=load(d)
        precondition(q.engine == .musashi && q.intensity==1 && q.volume==0 && q.fireButton==4 && q.displayMode==3 && q.swapPorts && q.softEnabled && q.motionEnabled)
        var old=try JSONSerialization.jsonObject(with:d.data(forKey:"AmigaGameConfiguration.v1")!) as! [String:Any]
        old.removeValue(forKey:"softPicture");old.removeValue(forKey:"smoothMotion")
        d.set(try JSONSerialization.data(withJSONObject:old),forKey:"AmigaGameConfiguration.v1")
        let migrated=load(d)
        precondition(migrated.swapPorts && migrated.engine == .musashi && !migrated.softEnabled && !migrated.motionEnabled)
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
        print("PASS: game settings persistence, defaults, range normalization, invalid data and CPU launch policy")
    }
}
