import Foundation

// Host policy only. These names do not describe an implemented Apollo register map.
enum SagaChipset: String, Codable, CaseIterable {
    case ocs, ecs, aga, saga
    var title: String { switch self { case .ocs: return "OCS Classic"; case .ecs: return "ECS"; case .aga: return "AGA Enhanced"; case .saga: return "SAGA Enhanced" } }
}
enum SagaBackend: String, Codable, CaseIterable {
    case original, scalar, neon, metal, hybrid, auto
    var title: String { switch self { case .original:return "Original renderer"; case .scalar:return "CPU reference"; case .neon:return "ARM64 NEON"; case .metal:return "Metal GPU"; case .hybrid:return "Metal + NEON"; case .auto:return "Adaptive Auto" } }
}
enum SagaFeature: String, Codable, CaseIterable, Hashable {
    case superBlitter, superCopper, fastChipRAM, chunkyGraphics, trueColor, enhancedSprites, pip, parallax, interpolation, realFPS, hdr, dynamicLighting, weather, widescreen
    var title: String {
        switch self {
        case .superBlitter:return "Super Blitter"
        case .superCopper:return "Super Copper"
        case .fastChipRAM:return "Fast Chip RAM"
        case .chunkyGraphics:return "Chunky Graphics"
        case .trueColor:return "True Color"
        case .enhancedSprites:return "Enhanced Sprites"
        case .pip:return "Picture-in-Picture"
        case .parallax:return "Enhanced Parallax"
        case .interpolation:return "Frame Interpolation"
        case .realFPS:return "Enhanced Game FPS"
        case .hdr:return "HDR"
        case .dynamicLighting:return "Dynamic Lighting"
        case .weather:return "Dynamic Weather"
        case .widescreen:return "Widescreen"
        }
    }
    var group: Int {
        switch self { case .superBlitter,.superCopper,.fastChipRAM,.chunkyGraphics,.trueColor,.enhancedSprites,.pip:return 0
        case .interpolation,.realFPS,.hdr,.widescreen:return 1
        default:return 2 }
    }
    // True Color in this research implementation requires the separate chunky surface.
    // Do not infer guest dependencies from Apollo hardware names.
    var prerequisite: SagaFeature? { self == .trueColor ? .chunkyGraphics : nil }
    var changesGuestOrArt: Bool {
        switch self { case .interpolation,.hdr,.widescreen:return false; default:return true }
    }
}
enum SagaRefresh: String, Codable, CaseIterable {
    case original, auto, hz50, hz60, hz90, hz120, hz144, hz165, hz240
    var hz: Int? { Int(rawValue.dropFirst(2)) }
    var title: String { hz.map { "\($0) Hz" } ?? (self == .original ? "Original timing" : "Auto (display)") }
}
struct SagaOptions: Codable, Equatable {
    var chipset: SagaChipset = .ocs
    var backend: SagaBackend = .original
    var features: Set<SagaFeature> = []
    var refresh: SagaRefresh = .original
    static let classic = Self()
    enum CodingKeys: String,CodingKey { case chipset,backend,features,refresh }
    init() {}
    init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        chipset=(try? c.decode(SagaChipset.self,forKey:.chipset)) ?? .ocs
        backend=(try? c.decode(SagaBackend.self,forKey:.backend)) ?? .original
        refresh=(try? c.decode(SagaRefresh.self,forKey:.refresh)) ?? .original
        let names=(try? c.decode([String].self,forKey:.features)) ?? []
        features=Set(names.compactMap(SagaFeature.init(rawValue:)))
    }
    func encode(to encoder: Encoder) throws {
        var c=encoder.container(keyedBy:CodingKeys.self)
        try c.encode(chipset,forKey:.chipset);try c.encode(backend,forKey:.backend)
        try c.encode(features.map(\.rawValue).sorted(),forKey:.features);try c.encode(refresh,forKey:.refresh)
    }
    mutating func set(_ feature:SagaFeature,_ on:Bool){if on{features.insert(feature)}else{features.remove(feature)}}
}

// Supplied by runtime, never persisted or inferred from requested settings.
// A capability may be added ONLY after actual integration and qualification.
struct SagaCapabilities {
    var chipsets: Set<SagaChipset> = [.ocs]
    var features: Set<SagaFeature> = []
    var displayRates: Set<Int> = [] // supported and qualified on current screen
    var autoDisplayRate = false
    var hostSurfaces = false // detached snapshots, not the existing OCS texture
    var neonOperations: Set<SagaOperation> = []
    var metalOperations: Set<SagaOperation> = []
    static let currentLotus = Self() // no integrated R3 features yet
}
struct SagaEffective {
    let chipset: SagaChipset
    let backend: SagaBackend
    let refresh: SagaRefresh
    let features: Set<SagaFeature>
    let chipsetReason: String?
    let backendReason: String?
    let refreshReason: String?
    let featureReasons: [SagaFeature:String]
}
extension SagaOptions {
    func resolve(_ caps:SagaCapabilities) -> SagaEffective {
        let c=caps.chipsets.contains(chipset) ? chipset : .ocs
        let cReason=c == chipset ? nil : "Requested chipset not qualified; OCS retained."
        let b:SagaBackend
        let bReason:String?
        switch backend {
        case .original: b = .original; bReason=nil
        case _ where !caps.hostSurfaces: b = .original; bReason="No qualified detached graphics route; original renderer retained."
        case .neon where caps.neonOperations.isEmpty: b = .scalar; bReason="NEON not qualified; CPU reference fallback."
        case .metal where caps.metalOperations.isEmpty: b = .scalar; bReason="Metal not qualified; CPU reference fallback."
        case .hybrid: b=backend; bReason="Qualified NEON plus measured GPU crossover."
        case .auto: b=backend; bReason="Measured CPU/NEON/GPU crossover; reference fallback until calibrated."
        default: b=backend; bReason=nil
        }
        let r:SagaRefresh
        switch refresh {
        case .original:r = .original
        case .auto:r = caps.autoDisplayRate ? .auto : .original
        default:r = caps.displayRates.contains(refresh.hz ?? 0) ? refresh : .original
        }
        var active=Set<SagaFeature>();var reasons=[SagaFeature:String]()
        // Evaluate prerequisites before dependants. Unsupported requests remain stored.
        for f in SagaFeature.allCases where features.contains(f) {
            if !caps.features.contains(f) { reasons[f]="Not implemented or qualified in this game.";continue }
            if c != chipset && f.changesGuestOrArt { reasons[f]="Requested chipset unavailable.";continue }
            if let p=f.prerequisite,!active.contains(p) { reasons[f]="Requires active \(p.title).";continue }
            active.insert(f)
        }
        return SagaEffective(chipset:c,backend:b,refresh:r,features:active,chipsetReason:cReason,backendReason:bReason,refreshReason:r == refresh ? nil : "Display rate not qualified; original timing retained.",featureReasons:reasons)
    }
}

enum SagaOperation: String, CaseIterable, Hashable { case decode,pip,minterm }
enum SagaExecution: String { case original,scalar,neon,metal }
// Device-specific, qualification-session-only thresholds; never accept persisted claims.
// A threshold represents a crossover measured for this operation, format, destination
// residency and device, including transfers/allocations/dispatch. Caller must reset
// after device/format/path changes. No thresholds means no automatic GPU selection.
struct SagaCalibration {
    var gpuMinimumBytes: [SagaOperation:Int] = [:]
    var neonMinimumBytes: [SagaOperation:Int] = [:]
}
struct SagaWork {
    let operation:SagaOperation
    let bytes:Int
    let detached:Bool
    let gpuResidentDestination:Bool
    let gpuInputsReady:Bool
    let neonFormatSupported:Bool
}
struct SagaDecision: Equatable { let execution:SagaExecution;let reason:String }
extension SagaEffective {
    func choose(_ work:SagaWork, caps:SagaCapabilities, calibration:SagaCalibration = .init()) -> SagaDecision {
        func d(_ e:SagaExecution,_ reason:String)->SagaDecision{.init(execution:e,reason:reason)}
        guard backend != .original,caps.hostSurfaces,work.detached else{return d(.original,"Preserve original OCS route.")}
        guard work.bytes>0 else{return d(.scalar,"Empty or invalid workload; no GPU dispatch.")}
        let n=caps.neonOperations.contains(work.operation)&&work.neonFormatSupported
        // Prevent GPU readback in the runtime path. An upload may be counted in a
        // qualified calibration, but this policy conservatively requires ready inputs.
        let m=caps.metalOperations.contains(work.operation)&&work.gpuResidentDestination&&work.gpuInputsReady
        switch backend {
        case .original:return d(.original,"Original renderer.")
        case .scalar:return d(.scalar,"Explicit CPU reference.")
        case .neon:return n ? d(.neon,"Explicit qualified NEON.") : d(.scalar,"NEON unavailable for this operation/format.")
        case .metal:return m ? d(.metal,"Explicit qualified Metal.") : d(.scalar,"Metal unavailable or requires readback/transfer.")
        case .auto,.hybrid:
            if m,let limit=calibration.gpuMinimumBytes[work.operation],limit>0,work.bytes>=limit {return d(.metal,"Measured GPU crossover reached.")}
            if n,backend == .hybrid {return d(.neon,"Hybrid: qualified NEON below GPU crossover.")}
            if n,let limit=calibration.neonMinimumBytes[work.operation],limit>0,work.bytes>=limit {return d(.neon,"Auto: measured NEON crossover reached.")}
            return d(.scalar,"No qualified accelerated route.")
        }
    }
}

struct SagaProfile: Codable, Equatable, Identifiable {
    let name:String
    let options:SagaOptions
    var id:String{name}
}
struct SagaProfileArchive: Codable, Equatable {
    var schema=1
    var active=SagaOptions.classic
    private(set) var profiles:[SagaProfile]=[]
    enum Failure:Error {case invalidName,tooManyProfiles,invalidArchive,unsupportedVersion}
    static let maxBytes=65536
    static func name(_ s:String)->String? {
        let n=s.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !n.isEmpty,n.utf8.count<=96,!n.unicodeScalars.contains(where:{CharacterSet.controlCharacters.contains($0)}) else{return nil}
        return n
    }
    mutating func save(_ raw:String, options:SagaOptions) throws {
        guard let n=Self.name(raw) else {throw Failure.invalidName}
        if let i=profiles.firstIndex(where:{$0.name==n}) {profiles[i] = .init(name:n,options:options)}
        else {guard profiles.count<32 else {throw Failure.tooManyProfiles};profiles.append(.init(name:n,options:options))}
    }
    mutating func load(_ name:String){if let p=profiles.first(where:{$0.name==name}){active=p.options}}
    mutating func remove(_ name:String){profiles.removeAll{$0.name==name}}
    mutating func restoreClassic(){active = .classic}
    func encodeArchive() throws -> Data {
        let enc=JSONEncoder();enc.outputFormatting=[.sortedKeys];let data=try enc.encode(self)
        guard data.count<=Self.maxBytes else {throw Failure.invalidArchive};return data
    }
    static func decodeArchive(_ data:Data)throws->Self {
        guard data.count<=maxBytes else{throw Failure.invalidArchive}
        let a=try JSONDecoder().decode(Self.self,from:data)
        guard a.schema==1 else{throw Failure.unsupportedVersion}
        guard a.profiles.count<=32,Set(a.profiles.map(\.name)).count==a.profiles.count,a.profiles.allSatisfy({Self.name($0.name)==$0.name}) else{throw Failure.invalidArchive}
        return a
    }
    static let defaultsKey="AmigaRecompKit.SAGA.Options.v1"
    static func load(from defaults:UserDefaults)throws->Self {
        guard let raw=defaults.object(forKey:defaultsKey) else{return .init()}
        guard let d=raw as? Data else{throw Failure.invalidArchive};return try decodeArchive(d)
    }
    func save(to defaults:UserDefaults)throws { defaults.set(try encodeArchive(),forKey:Self.defaultsKey) }
}
