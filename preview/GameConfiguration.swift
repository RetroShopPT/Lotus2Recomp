import Foundation

// Original, game-independent preference model. Adapters apply runtime-safe
// settings immediately and choose the CPU engine before opening the game.
enum AmigaCPUEngine: String, Codable, CaseIterable {
    case hybrid, musashi, rc1, t3, moira
    case m68010 = "68010", m68020 = "68020"
    var musashiModel:UInt32? {
        switch self{case .m68010:return 68010;case .m68020:return 68020;default:return nil}
    }
    var title: String {
        switch self {
        case .hybrid: return "AmigaRecompKit (Hybrid)"
        case .musashi: return "Musashi (Compatibility)"
        case .m68010: return "Musashi 68010 (Experimental)"
        case .m68020: return "Musashi 68020 (Experimental)"
        case .rc1: return "NEO68K Classic 1.0 RC1"
        case .t3: return "NEO68K 68000 Timing T3 (Experimental)"
        case .moira: return "Moira 68000 (Experimental)"
        }
    }
    static var neoLinked:Bool {
        #if LOTUS_NEO68K_UI
        return true
        #else
        return false
        #endif
    }
    func available(hybrid:Bool,neo:Bool)->Bool {
        switch self{case .hybrid:return hybrid;case .musashi:return true;case .rc1,.t3,.m68010,.m68020:return neo
        case .moira:
            #if LOTUS_MOIRA_UI
            return true
            #else
            return false
            #endif
        }
    }
    func effective(hybrid:Bool,neo:Bool)->Self{available(hybrid:hybrid,neo:neo) ? self:.musashi}
    static func resolve(_ arguments: [String], preferred: Self, hybridAvailable: Bool, automated: Bool,neoAvailable:Bool=false) throws -> Self {
        let options=arguments.filter { $0.hasPrefix("--cpu-") }
        guard options.count<=1 else {throw ConfigurationError.conflictingEngines}
        let result:Self
        if let arg=options.first {
            guard let e=Self(rawValue:String(arg.dropFirst(6))) else {throw ConfigurationError.unknownEngine}
            result=e
        } else {result=automated ? (neoAvailable ? .t3:(hybridAvailable ? .hybrid:.musashi)):preferred}
        if !result.available(hybrid:hybridAvailable,neo:neoAvailable) {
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
enum ConfigurationError:Error {case conflictingEngines,unknownEngine,unavailableEngine,conflictingTiming,invalidFPS,invalidMask}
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
    var engine:AmigaCPUEngine = AmigaCPUEngine.neoLinked ? .t3:.hybrid
    var displayMode:Int = 3
    var intensity:Double = 1
    var aspect43=false
    var volume:Double = 0.35
    var muted=false
    var classicHID=false
    // nil migrates legacy manual HID to manual HID and legacy GC to Automatic.
    var automaticControllerBackend:Bool?
    var controllerBackendIndex:Int { (automaticControllerBackend ?? !classicHID) ? 2 : (classicHID ? 1:0) }
    mutating func selectControllerBackend(_ index:Int){
        guard (0...2).contains(index) else{return}
        automaticControllerBackend=index==2;classicHID=index==1
    }
    var controllerBackendTitle:String { ["GameController","Classic USB HID","Automatic"][controllerBackendIndex] }
    // One backend at a time: native adapters win, otherwise prefer a usable
    // GameController and fall back to HID. Never merge duplicate devices.
    func useClassicHID(hidAvailable:Bool,adapterPresent:Bool,gamepadPresent:Bool)->Bool {
        switch controllerBackendIndex {
        case 0:return false
        case 1:return true
        default:return hidAvailable && (adapterPresent || !gamepadPresent)
        }
    }
    var swapPorts=false
    var fireButton:Int=0
    var showDiagnostics=true
    // Optional persisted values preserve all pre-0.23 settings.
    var softPicture:Bool?
    var smoothMotion:Bool?
    var videoStandard:AmigaVideoStandard?
    var enhancedNTSC:Bool?
    var presentationFPS:Int?
    var promotionEnhanced:Bool?
    var promotionEnabled:Bool {promotionEnhanced ?? false}
    var showFPS:Bool?
    // Optional field preserves saved configurations from earlier versions.
    var displayEngine:DisplayEngineOptions?
    var crtProfiles:CRTProfileLibrary?
    var displayOptions:DisplayEngineOptions {var v=displayEngine ?? .standard;v.normalize();return v}
    var shadowMask:Int?
    var maskStrength:Double?
    var maskPitch:Int?
    var maskCompensation:Bool?
    var selectedMask:CRTMask {CRTMask(rawValue:shadowMask ?? 0) ?? .original}
    var shadowStrength:Double {let v=maskStrength ?? 0.55;return v.isFinite ? min(1,max(0,v)):0.55}
    var shadowPitch:Int {(0...3).contains(maskPitch ?? 0) ? (maskPitch ?? 0):0}
    var shadowCompensation:Bool {maskCompensation ?? true}
    static let frameRates=NEOHighRefresh.rates
    static let frameRateTitles=NEOHighRefresh.titles
    var video:AmigaVideoStandard {enhancedNTSC==true ? .enhanced:(videoStandard ?? .pal)}
    mutating func selectVideo(_ mode:AmigaVideoStandard){
        videoStandard=mode == .ntsc ? .ntsc:.pal
        enhancedNTSC=mode == .enhanced ? true:nil
    }
    var fpsLimit:Int {Self.frameRates.contains(presentationFPS ?? 0) ? (presentationFPS ?? 0):0}
    var fpsVisible:Bool {showFPS ?? false}
    func preferredFPS(screenMaximum:Int,activeVideo:AmigaVideoStandard?=nil)->Int {
        return NEOHighRefresh.target(requested:fpsLimit,maximum:screenMaximum,enhanced:(activeVideo ?? video) == .enhanced,promotion:promotionEnabled)
    }
    var softEnabled:Bool {softPicture ?? false}
    var motionEnabled:Bool {motionEnabled(for:video)}
    func motionEnabled(for standard:AmigaVideoStandard)->Bool {smoothMotion ?? (standard == .enhanced || (promotionEnabled && standard == .pal))}
    mutating func normalize() {
        displayMode=min(3,max(0,displayMode))
        intensity=intensity.isFinite ? min(1,max(0,intensity)):1
        volume=volume.isFinite ? min(1,max(0,volume)):0.35
        fireButton=min(4,max(0,fireButton))
        if let n=presentationFPS,!Self.frameRates.contains(n){presentationFPS=nil}
        if let n=shadowMask,CRTMask(rawValue:n)==nil{shadowMask=nil}
        if maskStrength != nil{maskStrength=shadowStrength}
        if displayEngine != nil{displayEngine=displayOptions}
        if let p=maskPitch,!(0...3).contains(p){maskPitch=nil}
    }
    static func load(_ defaults:UserDefaults)->Self {
        guard let data=defaults.data(forKey:"AmigaGameConfiguration.v1"),
              var value=try? JSONDecoder().decode(Self.self,from:data) else{return Self()}
        value.normalize();return value
    }
    // One-time upgrade policy for the 0.30 progressive tester. Keep the
    // marker outside settings backups so restoring an old backup does not
    // repeat the forced default. Explicit later choices remain authoritative.
    private static let timingDefaultMigrationKey="LotusCPU.TimingT3Default.030"
    static func loadForProgressiveLaunch(_ defaults:UserDefaults,neoAvailable:Bool)->Self {
        var value=load(defaults)
        if neoAvailable && !defaults.bool(forKey:timingDefaultMigrationKey){
            value.engine = .t3
            value.save(defaults)
            defaults.set(true,forKey:timingDefaultMigrationKey)
        }
        return value
    }
    mutating func applyOptimized040(){
        if AmigaCPUEngine.neoLinked {engine = .t3}
        selectControllerBackend(2);selectVideo(.pal);smoothMotion=false;promotionEnhanced=false
        var d=displayOptions;d.exactTextureReuse=true;d.texturePool=true;d.optimizedSampling=true
        d.d7Motion=false;d.d7EDR=false;d.d12DirectEDR=false;d.d7Bloom=0;d.d10RealtimeProtection=true
        d.queueDepth=2;d.adaptiveQueue=false;displayEngine=d
    }
    static func loadOptimized040(_ defaults:UserDefaults,neoAvailable:Bool)->Self {
        var value=loadForProgressiveLaunch(defaults,neoAvailable:neoAvailable)
        let key="Lotus.Optimized.040"
        if !defaults.bool(forKey:key){value.applyOptimized040();value.save(defaults);defaults.set(true,forKey:key)}
        return value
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
        var input=Self()
        precondition(input.controllerBackendIndex==2)
        precondition(input.useClassicHID(hidAvailable:true,adapterPresent:false,gamepadPresent:false))
        precondition(!input.useClassicHID(hidAvailable:true,adapterPresent:false,gamepadPresent:true))
        precondition(input.useClassicHID(hidAvailable:true,adapterPresent:true,gamepadPresent:true))
        precondition(!input.useClassicHID(hidAvailable:false,adapterPresent:true,gamepadPresent:false))
        input.classicHID=true;precondition(input.controllerBackendIndex==1)
        for index in 0...2 {input.selectControllerBackend(index);input.save(d);precondition(load(d).controllerBackendIndex==index)}
        input.selectControllerBackend(0);precondition(!input.useClassicHID(hidAvailable:true,adapterPresent:true,gamepadPresent:false))
        input.selectControllerBackend(1);precondition(input.useClassicHID(hidAvailable:false,adapterPresent:false,gamepadPresent:true))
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
        let rc=try AmigaCPUEngine.resolve(["--cpu-rc1"],preferred:.musashi,hybridAvailable:false,automated:true,neoAvailable:true)
        let saved=try AmigaCPUEngine.resolve([],preferred:.rc1,hybridAvailable:false,automated:false,neoAvailable:true)
        precondition(rc == .rc1 && saved == .rc1 && AmigaCPUEngine.rc1.effective(hybrid:false,neo:false) == .musashi)
        // An already migrated 0.29 install upgrades once, without changing
        // display, audio, input or timing settings.
        let migrationKey="LotusCPU.MigrationTest."+UUID().uuidString
        let md=UserDefaults(suiteName:migrationKey)!
        defer{md.removePersistentDomain(forName:migrationKey)}
        md.set(true,forKey:"LotusCPU.ClassicRC1Default.029")
        var previous=Self();previous.engine = .rc1
        previous.volume=0.73;previous.swapPorts=true;previous.selectVideo(.enhanced)
        previous.save(md)
        precondition(loadForProgressiveLaunch(md,neoAvailable:false)==previous)
        var expected=previous;expected.engine = .t3
        precondition(loadForProgressiveLaunch(md,neoAvailable:true)==expected)
        precondition(load(md)==expected)
        previous.save(md)
        precondition(loadForProgressiveLaunch(md,neoAvailable:true)==previous)
        previous.engine = .musashi
        previous.save(md)
        precondition(loadForProgressiveLaunch(md,neoAvailable:true)==previous)
        let requestedTiming=try AmigaCPUEngine.resolve(["--cpu-t3"],preferred:.musashi,hybridAvailable:false,automated:false,neoAvailable:true)
        let savedTiming=try AmigaCPUEngine.resolve([],preferred:.t3,hybridAvailable:false,automated:false,neoAvailable:true)
        precondition(requestedTiming == .t3 && savedTiming == .t3)
        precondition(!AmigaCPUEngine.t3.available(hybrid:true,neo:false))
        let defaultTiming=try AmigaCPUEngine.resolve([],preferred:.musashi,hybridAvailable:false,automated:true,neoAvailable:true)
        precondition(defaultTiming == .t3)
        #if LOTUS_MOIRA_UI
        let moira=try AmigaCPUEngine.resolve(["--cpu-moira"],preferred:.t3,hybridAvailable:false,automated:true,neoAvailable:true)
        precondition(moira == .moira && moira.available(hybrid:false,neo:false))
        #endif
        for choice in [AmigaCPUEngine.m68010,.m68020]{
            let flag="--cpu-"+choice.rawValue
            let chosen=try AmigaCPUEngine.resolve([flag],preferred:.t3,hybridAvailable:false,automated:true,neoAvailable:true)
            precondition(chosen==choice && choice.musashiModel==UInt32(choice.rawValue))
            precondition(!choice.available(hybrid:true,neo:false))
            previous.engine=choice;previous.save(md)
            precondition(loadForProgressiveLaunch(md,neoAvailable:true)==previous)
        }
        let cleanKey="LotusCPU.CleanInstallTest."+UUID().uuidString
        let clean=UserDefaults(suiteName:cleanKey)!
        defer{clean.removePersistentDomain(forName:cleanKey)}
        precondition(loadForProgressiveLaunch(clean,neoAvailable:true).engine == .t3)
        print("PASS: 68000 Timing T3 default, clean install and 0.29 migration, later RC1 and Musashi choices preserved")

        for args in [["--cpu-hybrid","--cpu-musashi"],["--cpu-native"],["--cpu-hybrid"],["--cpu-rc1"],["--cpu-t3"],["--cpu-t3","--cpu-rc1"],["--cpu-68010"],["--cpu-68020"],["--cpu-68010","--cpu-68020"]] {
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
        enhanced.presentationFPS=0;enhanced.promotionEnhanced=true
        precondition(enhanced.preferredFPS(screenMaximum:120)==120 && enhanced.preferredFPS(screenMaximum:60)==60)
        enhanced.presentationFPS=240;precondition(enhanced.preferredFPS(screenMaximum:165)==165)
        enhanced.save(d);precondition(load(d).promotionEnabled)
        enhanced.selectVideo(.ntsc);precondition(enhanced.video == .ntsc && enhanced.enhancedNTSC==nil)
        var masks=Self();precondition(masks.selectedMask == .original && masks.shadowPitch==0 && masks.shadowStrength==0.55 && masks.shadowCompensation)
        masks.shadowMask=CRTMask.delta.rawValue;masks.maskStrength=0.8;masks.maskPitch=2;masks.maskCompensation=false
        masks.save(d);let maskReload=load(d)
        precondition(maskReload.selectedMask == .delta && maskReload.shadowStrength==0.8 && maskReload.shadowPitch==2 && !maskReload.shadowCompensation)
        masks.shadowMask=999;masks.maskPitch=9;masks.maskStrength = .infinity;masks.normalize()
        precondition(masks.selectedMask == .original && masks.shadowPitch==0 && masks.shadowStrength==0.55)
        CRTMask.selfTest()
        AmigaPresentationTimeline.selfTest()
        AmigaFPSMeter.selfTest()
        print("PASS: game settings persistence, defaults, range normalization, invalid data and CPU launch policy")
    }
}


// Host-only presentation. No guest clock or sound adjustment.
enum NEOHighRefresh {
    static let rates = [0,50,60,90,120,144,165,240]
    static let titles = ["Auto — Display Refresh","50 FPS","60 FPS","90 FPS","120 FPS","144 FPS","165 FPS","240 FPS"]
    // Preserve legacy Enhanced Auto unless explicitly opted in.
    static func target(requested:Int,maximum:Int,enhanced:Bool,promotion:Bool)->Int {
        let cap = maximum > 0 ? maximum : 60
        let limit = rates.contains(requested) ? requested : 0
        return limit == 0 ? min(cap,enhanced && !promotion ? 60 : cap) : min(cap,limit)
    }
}
// Diagnostics count accepted source fields, changed *pixels* (not game
// simulation ticks), and successfully submitted presentation categories.
// A GPU completion is not a guaranteed physical scanout.
struct NEOFrameCounters {
    private(set) var source:UInt64=0,changed:UInt64=0,rendered:UInt64=0,interpolated:UInt64=0,repeated:UInt64=0
    private var lastSequence:UInt64?,lastPixels:Data?,lastPresented:UInt64?
    mutating func resetHistory(){lastSequence=nil;lastPixels=nil;lastPresented=nil}
    mutating func sourceFrame(sequence:UInt64,pixels:Data) {
        guard !pixels.isEmpty else {resetHistory();return}
        if sequence==lastSequence{return}
        if let n=lastSequence,n==UInt64.max || sequence != n+1 {resetHistory()}
        source &+= 1
        if let previous=lastPixels, previous != pixels {changed &+= 1}
        lastSequence=sequence;lastPixels=pixels
    }
    mutating func presented(sequence:UInt64?,interpolated synthetic:Bool) {
        rendered &+= 1
        if synthetic {interpolated &+= 1}
        else if let s=sequence,s==lastPresented {repeated &+= 1}
        lastPresented=sequence
    }
}
struct NEOFrameRateMeter {
    struct Rates {let source,changed,rendered,interpolated,repeated:Double}
    private var start:Double?,previous=NEOFrameCounters()
    mutating func reset(){start=nil}
    mutating func sample(now:Double,counters c:NEOFrameCounters)->Rates? {
        guard now.isFinite else {reset();return nil}
        guard let t=start,now>=t,c.source>=previous.source,c.changed>=previous.changed,c.rendered>=previous.rendered,c.interpolated>=previous.interpolated,c.repeated>=previous.repeated else {start=now;previous=c;return nil}
        let dt=now-t;guard dt>=1 else{return nil}
        let rates=Rates(source:Double(c.source-previous.source)/dt,changed:Double(c.changed-previous.changed)/dt,rendered:Double(c.rendered-previous.rendered)/dt,interpolated:Double(c.interpolated-previous.interpolated)/dt,repeated:Double(c.repeated-previous.repeated)/dt)
        start=now;previous=c;return rates
    }
}

// Application-specific bridge; the reusable profile stores appearance only.
extension CRTProfile {
    static func capture(_ c:AmigaGameConfiguration)->CRTProfile{
        let o=c.displayOptions
        var p=CRTProfile(mode:c.displayMode,intensity:c.intensity,aspect43:c.aspect43,softPicture:c.softEnabled,integerScaling:o.integerScaling,mask:c.selectedMask.rawValue,maskStrength:c.shadowStrength,maskPitch:c.shadowPitch,maskCompensation:c.shadowCompensation,tone:o.tone,vignette:o.vignette,cornerRadius:o.cornerRadius,scaleFilter:o.scaleFilter == .legacy ? nil:o.scaleFilter,phosphorGlow:o.phosphorGlow==0 ? nil:o.phosphorGlow,optics:o.optics)
        p.normalize();return p
    }
    func apply(to c:inout AmigaGameConfiguration){
        var p=self;p.normalize()
        c.displayMode=p.mode;c.intensity=p.intensity;c.aspect43=p.aspect43;c.softPicture=p.softPicture
        c.shadowMask=p.mask;c.maskStrength=p.maskStrength;c.maskPitch=p.maskPitch;c.maskCompensation=p.maskCompensation
        var o=c.displayOptions;o.integerScaling=p.integerScaling;o.tone=p.tone;o.vignette=p.vignette;o.cornerRadius=p.cornerRadius;o.scaleFilter=p.scaleFilter ?? .legacy;o.phosphorGlow=p.phosphorGlow ?? 0;o.optics=p.optics;c.displayEngine=o
    }
}
