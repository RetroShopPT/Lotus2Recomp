// AmigaRecompKit / Controller Engine — portable profile interchange, identity and timing.
import Foundation

/// Validated normalized report 17, not a proof of the connected physical shell.
struct AmigaBlissBoxIdentity: Codable, Equatable {
    let type: UInt8, flags: UInt8, major: UInt8, port: UInt8, minor: UInt8
    static func decode(_ bytes: [UInt8], sample: AmigaControllerSample) -> Self? {
        guard bytes.count == 5, let port = sample.blissBoxPort,
              bytes[3] == UInt8(port + 3), (2...4).contains(bytes[2]) else { return nil }
        return Self(type: bytes[0], flags: bytes[1], major: bytes[2], port: UInt8(port), minor: bytes[4])
    }
    var searching: Bool { flags & 1 != 0 }
    // Unknown codes remain raw identities. No LLAPI lookup is implied.
    var usable: Bool { !searching && type != 0 && type != 255 }
    var label: String {
        let family = major == 4 ? "GPA / 4-Play Advanced class" : "Bliss-Box legacy"
        let state = searching ? "Searching" : String(format:"Type 0x%02X",type)
        let options=[(UInt8(8),"hot swap off"),(16,"UDLR"),(64,"auto-pause off"),(128,"D-pad only")].filter{flags & $0.0 != 0}.map{$0.1}
        return "\(family) • FW \(major).\(String(format:"%02d",minor)) • Port \(port) • \(state) • Flags \(String(format:"%02X",flags))" + (options.isEmpty ? "":" • "+options.joined(separator:" • "))
    }
}

/// Shared profiles are explicitly imported/exported. An adapter PID alone is
/// insufficient to identify an original controller; GPA keys need a fresh report.
struct AmigaSharedProfileKey: Codable, Equatable {
    let model: String
    let controllerType: UInt8?, firmwareMajor: UInt8?, firmwareMinor: UInt8?
    static func make(_ sample: AmigaControllerSample, identity: AmigaBlissBoxIdentity?) -> Self? {
        guard !sample.model.isEmpty, sample.model.utf8.count <= 512 else { return nil }
        if let port = sample.blissBoxPort {
            guard let id = identity, id.usable, Int(id.port) == port else { return nil }
            return Self(model:sample.model,controllerType:id.type,firmwareMajor:id.major,firmwareMinor:id.minor)
        }
        return Self(model:sample.model,controllerType:nil,firmwareMajor:nil,firmwareMinor:nil)
    }
    /// A deterministic filename only; never used as an identity. Full key checked on read/write.
    var filename: String {
        let raw = model + "\u{0}" + [controllerType,firmwareMajor,firmwareMinor].map{ $0.map(String.init) ?? "-" }.joined(separator:":")
        var hash: UInt64 = 14695981039346656037
        for b in raw.utf8 { hash = (hash ^ UInt64(b)) &* 1099511628211 }
        return String(format:"%016llx.json",hash)
    }
}

/// Each record is independent, so exporting one controller never replaces another.
/// Atomic replacement; simultaneous writes to the same exact key are last-writer-wins.
struct AmigaSharedProfiles {
    struct Record: Codable, Equatable { let schema: Int; let key: AmigaSharedProfileKey; let profile: AmigaControllerProfile }
    enum Failure: Error { case invalidRecord, keyMismatch }
    let directory: URL
    var legacyDirectory: URL? = nil
    static func defaultStore() throws -> Self {
        let base = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
        return Self(directory:base.appendingPathComponent("AmigaRecompKit/ControllerEngine/Profiles-v1",isDirectory:true),legacyDirectory:base.appendingPathComponent("Ultimate Controller Studio/Profiles-v1",isDirectory:true))
    }
    func load(_ key: AmigaSharedProfileKey) throws -> AmigaControllerProfile? {
        let primary = directory.appendingPathComponent(key.filename)
        let url:URL
        if FileManager.default.fileExists(atPath:primary.path){url=primary}
        else if let old=legacyDirectory?.appendingPathComponent(key.filename),FileManager.default.fileExists(atPath:old.path){url=old}
        else{return nil}
        let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
        guard size > 0, size <= 64_000 else { throw Failure.invalidRecord }
        let record = try JSONDecoder().decode(Record.self,from:Data(contentsOf:url))
        guard record.schema == 1 else { throw Failure.invalidRecord }
        guard record.key == key else { throw Failure.keyMismatch }
        var p = record.profile; p.normalize(); return p
    }
    func save(_ profile: AmigaControllerProfile, key: AmigaSharedProfileKey) throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        // Never overwrite a foreign, corrupt or incompatible existing record.
        _ = try load(key)
        var p=profile; p.normalize()
        let encoder=JSONEncoder(); encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        let data=try encoder.encode(Record(schema:1,key:key,profile:p))
        guard data.count <= 64_000 else { throw Failure.invalidRecord }
        try data.write(to:directory.appendingPathComponent(key.filename),options:.atomic)
    }
}

/// Evidence from observed HID/GC state changes in the editor, NOT USB poll rate.
struct AmigaObservedInputTiming {
    private var connection: String?
    private var lastTime: Double?, lastChange: Double?
    private var lastButtons: UInt64=0, lastDirections: UInt32=0
    private var intervals: [Double]=[]
    private(set) var changes: UInt64=0
    mutating func reset(){self=Self()}
    mutating func observe(_ sample: AmigaControllerSample?, at time: Double){
        guard let s=sample,time.isFinite,time>=0 else{reset();return}
        if connection != s.connection || (lastTime.map{time<$0} ?? false){
            reset();connection=s.connection;lastButtons=s.buttons;lastDirections=s.directions;lastTime=time;return
        }
        lastTime=time
        guard lastButtons != s.buttons || lastDirections != s.directions else{return}
        lastButtons=s.buttons;lastDirections=s.directions
        if changes<UInt64.max{changes+=1}
        if let previous=lastChange,time>previous,time-previous<=10 {
            intervals.append((time-previous)*1000)
            if intervals.count>32{intervals.removeFirst()}
        }else if lastChange != nil{intervals.removeAll(keepingCapacity:true)}
        lastChange=time
    }
    var stats: (count:Int,min:Double,mean:Double,max:Double,spread:Double)? {
        guard let lo=intervals.min(),let hi=intervals.max() else{return nil}
        return (intervals.count,lo,intervals.reduce(0,+)/Double(intervals.count),hi,hi-lo)
    }
    var label:String {
        guard let s=stats else{return "Observed changes: \(changes) • waiting for intervals"}
        return String(format:"Changes %llu • %d intervals • min %.1f / avg %.1f / max %.1f ms • spread %.1f ms",changes,s.count,s.min,s.mean,s.max,s.spread)
    }
}

/// A live artwork mapping is learned from a selected physical input, never from
/// an LLAPI canonical ID. Session-only until the user deliberately relearns it.
struct AmigaArtworkLearning {
    private(set) var connection:String?
    private(set) var artID:Int?
    private(set) var bindings:[Int:Int]=[:] // zone slot -> actual sample code
    private(set) var pending:Int?
    private var neutral=0, candidate:Int?, matches=0
    mutating func reset(){self=Self()}
    mutating func select(connection:String,artID:Int){
        if self.connection != connection || self.artID != artID {reset();self.connection=connection;self.artID=artID}
    }
    mutating func cancel(){pending=nil;neutral=0;candidate=nil;matches=0}
    mutating func begin(zone:Int,art:AmigaControllerAtlas.Art)->Bool {
        cancel()
        guard artID==art.art_id,(0..<24).contains(zone),art.canonical_controls[zone] != 32,
              art.indexed_texels.contains(UInt8(8+zone)) else{return false}
        pending=zone;return true
    }
    mutating func observe(_ sample:AmigaControllerSample?)->Bool {
        guard let s=sample,s.connection==connection else{reset();return false}
        guard let zone=pending else{return false}
        let active=s.active
        if active.isEmpty{neutral=min(2,neutral+1);candidate=nil;matches=0;return false}
        guard neutral==2,active.count==1,let code=active.first,(1...68).contains(code) else{
            neutral=0;candidate=nil;matches=0;return false
        }
        if candidate==code{matches+=1}else{candidate=code;matches=1}
        guard matches>=2 else{return false}
        bindings[zone]=code;cancel();return true
    }
    mutating func restore(_ saved:AmigaSavedArtwork,art:AmigaControllerAtlas.Art,connection:String)->Bool {
        guard saved.matches(art),!connection.isEmpty else{return false}
        reset();self.connection=connection;artID=art.art_id;bindings=saved.bindings;return true
    }
    func lit(_ sample:AmigaControllerSample?) -> Set<Int> {
        guard let s=sample,s.connection==connection else{return []}
        return Set(bindings.compactMap{zone,code in s.pressed(code) ? zone:nil})
    }
}
