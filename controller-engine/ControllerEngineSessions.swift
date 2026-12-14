// AmigaRecompKit / Controller Engine — Dev 5: portable mixed input and session policy.
import Foundation

/// Identity evidence belongs to the host. A physical token must identify the
/// same physical device across backends (or come from explicit user pairing).
/// Never manufacture it from a product name, VID/PID or a guessed serial.
struct AmigaInputEndpoint: Equatable {
    let sample: AmigaControllerSample
    let physicalToken: String?
    var connection: String { sample.connection }
    var valid: Bool {
        !connection.isEmpty && connection.utf8.count<=1024 && !sample.model.isEmpty && sample.model.utf8.count<=512 &&
        (physicalToken.map{!$0.isEmpty && $0.utf8.count<=1024} ?? true)
    }
}

/// Default modes preserve existing backend semantics. Mixed is opt-in. The host
/// must explicitly approve unpaired endpoints as distinct; identical models are
/// NOT deduplicated. A verified physical group may emit only one endpoint.
/// If a chosen backend disappears the other may take over; the connection token
/// changes so the existing runtime neutral-rearms before delivering input.
struct AmigaMixedInputRegistry {
    enum Mode: Equatable {case hidOnly, gameControllerOnly, mixed}
    var mode: Mode = .hidOnly
    private(set) var approvedUnpaired = Set<String>()
    private var preferred:[String:String] = [:]
    mutating func approveDistinct(_ endpoint:AmigaInputEndpoint)->Bool {
        guard endpoint.valid,endpoint.physicalToken==nil,approvedUnpaired.count<64 || approvedUnpaired.contains(endpoint.connection) else{return false}
        approvedUnpaired.insert(endpoint.connection);return true
    }
    mutating func revoke(_ connection:String){approvedUnpaired.remove(connection)}
    mutating func resolve(_ endpoints:[AmigaInputEndpoint])->[AmigaControllerSample] {
        // Reject repeated session tokens rather than picking a conflicting state.
        var counts:[String:Int]=[:]
        for e in endpoints where e.valid{counts[e.connection,default:0]+=1}
        let unique=endpoints.filter{$0.valid && counts[$0.connection]==1}
        approvedUnpaired.formIntersection(Set(unique.map{$0.connection}))
        switch mode {
        case .hidOnly:return unique.filter{!$0.sample.gameController}.map{$0.sample}
        case .gameControllerOnly:return unique.filter{$0.sample.gameController}.map{$0.sample}
        case .mixed:break
        }
        var groups:[String:[AmigaInputEndpoint]]=[:],order:[String]=[],result:[AmigaControllerSample]=[]
        for e in unique {
            if let token=e.physicalToken {
                if groups[token]==nil{order.append(token)}
                groups[token,default:[]].append(e)
            } else if approvedUnpaired.contains(e.connection){result.append(e.sample)}
        }
        var next:[String:String]=[:]
        for token in order {
            guard let group=groups[token] else{continue}
            // Prefer a native Bliss-Box HID endpoint; otherwise retain the
            // current endpoint (avoids switching on enumeration order).
            let native=group.filter{$0.sample.blissBoxPort != nil}
            let candidates=native.isEmpty ? group:native
            guard let e=candidates.first(where:{$0.connection==preferred[token]}) ?? candidates.sorted(by:{$0.connection<$1.connection}).first else{continue}
            next[token]=e.connection;result.append(e.sample)
        }
        preferred=next
        return result
    }
}

/// Scope selection requires explicit identity refresh for GPA. A profile keyed
/// only by the adapter VID/PID is intentionally not accepted in this mode.
/// A verified per-device instance ID is optional. Without one, each connection
/// can still have an independent session override, but no persistent per-unit ID
/// is claimed. Profile keys include mode-affecting flags via diagnostic key.
struct AmigaRuntimeProfileScope: Codable, Equatable {
    let diagnostic: AmigaDiagnosticProfileKey
    let verifiedInstance: String?
    static func make(_ endpoint:AmigaInputEndpoint,identity:AmigaBlissBoxIdentity?,verifiedInstance:String?=nil)->Self? {
        guard endpoint.valid,let d=AmigaDiagnosticProfileKey.make(endpoint.sample,identity:identity),
              verifiedInstance.map({!$0.isEmpty && $0.utf8.count<=512}) ?? true else{return nil}
        return Self(diagnostic:d,verifiedInstance:verifiedInstance)
    }
}

/// Session-scoped confirmed profile. Clear on disconnect, topology or identity
/// change. Unknown GPA identity stays neutral rather than silently selecting a
/// different original controller's map. No feature report I/O in this module.
struct AmigaControllerSessionProfiles {
    private struct Entry {let scope:AmigaRuntimeProfileScope;let profile:AmigaControllerProfile}
    private var entries:[String:Entry]=[:]
    private var observedScopes:[String:AmigaRuntimeProfileScope]=[:]
    mutating func refresh(_ endpoint:AmigaInputEndpoint,identity:AmigaBlissBoxIdentity?,verifiedInstance:String?=nil)->AmigaRuntimeProfileScope? {
        let scope=AmigaRuntimeProfileScope.make(endpoint,identity:identity,verifiedInstance:verifiedInstance)
        let token=endpoint.connection
        if observedScopes[token] != scope{entries.removeValue(forKey:token)}
        observedScopes[token]=scope
        return scope
    }
    mutating func confirm(_ profile:AmigaControllerProfile,connection:String,scope:AmigaRuntimeProfileScope)->Bool {
        guard observedScopes[connection]==scope else{return false}
        var normalized=profile;normalized.normalize()
        entries[connection]=Entry(scope:scope,profile:normalized);return true
    }
    func profile(for connection:String)->AmigaControllerProfile? {
        guard let entry=entries[connection],observedScopes[connection]==entry.scope else{return nil}
        return entry.profile
    }
    mutating func retainOnly(_ liveConnections:Set<String>){
        entries=entries.filter{liveConnections.contains($0.key)}
        observedScopes=observedScopes.filter{liveConnections.contains($0.key)}
    }
    mutating func invalidate(_ connection:String){entries.removeValue(forKey:connection);observedScopes.removeValue(forKey:connection)}
}

/// Persistent per-unit profile sidecar, distinct from Dev 2–4 data. Callers must
/// provide a verified durable unit ID; an ephemeral connection token is invalid
/// as evidence and must not be used by the host. Explicit read/write only.
struct AmigaUnitProfiles {
    struct Record:Codable {let schema:Int;let scope:AmigaRuntimeProfileScope;let profile:AmigaControllerProfile}
    enum Failure:Error {case missingVerifiedInstance,invalidRecord,scopeMismatch}
    let directory:URL
    private func url(_ scope:AmigaRuntimeProfileScope)throws->URL {
        guard let instance=scope.verifiedInstance,!instance.isEmpty,instance.utf8.count<=512 else{throw Failure.missingVerifiedInstance}
        var h:UInt64=14695981039346656037
        for b in instance.utf8{h=(h ^ UInt64(b)) &* 1099511628211}
        return directory.appendingPathComponent(scope.diagnostic.filename.replacingOccurrences(of:".json",with:String(format:"-%016llx.json",h)))
    }
    func load(_ scope:AmigaRuntimeProfileScope)throws->AmigaControllerProfile? {
        let path=try url(scope)
        guard FileManager.default.fileExists(atPath:path.path) else{return nil}
        let size=try path.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
        guard size>0,size<=64_000 else{throw Failure.invalidRecord}
        let rec=try JSONDecoder().decode(Record.self,from:Data(contentsOf:path))
        guard rec.schema==1 else{throw Failure.invalidRecord};guard rec.scope==scope else{throw Failure.scopeMismatch}
        var p=rec.profile;p.normalize();return p
    }
    func save(_ profile:AmigaControllerProfile,scope:AmigaRuntimeProfileScope)throws {
        let path=try url(scope);_ = try load(scope)
        var p=profile;p.normalize()
        let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        let data=try encoder.encode(Record(schema:1,scope:scope,profile:p))
        guard data.count<=64_000 else{throw Failure.invalidRecord}
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        try data.write(to:path,options:.atomic)
    }
}
