// AmigaRecompKit / Controller Engine Dev 6 — explicit two-player mixed session.
import Foundation

/// A session is an explicitly confirmed selection of physical controllers. It
/// never infers shared physical identity from names, VID/PID or GC categories.
/// Both slots must represent distinct physical devices, confirmed by the user.
/// No automatic backend fallback: profiles belong to one backend/session.
struct AmigaMixedGameSession {
    struct Slot: Equatable {
        let connection:String
        let scope:AmigaRuntimeProfileScope
        let gameController:Bool
        let profile:AmigaControllerProfile
        static func make(_ sample:AmigaControllerSample, identity:AmigaBlissBoxIdentity?, profile:AmigaControllerProfile)->Self? {
            let endpoint=AmigaInputEndpoint(sample:sample,physicalToken:nil)
            guard let scope=AmigaRuntimeProfileScope.make(endpoint,identity:identity) else{return nil}
            var p=profile;p.normalize()
            return Self(connection:sample.connection,scope:scope,gameController:sample.gameController,profile:p)
        }
        func matches(_ s:AmigaControllerSample)->Bool {
            s.connection==connection && s.model==scope.diagnostic.device.model && s.gameController==gameController
        }
    }
    struct FrameInput {let sample:AmigaControllerSample;let profile:AmigaControllerProfile}
    private(set) var slots:[Slot?]
    init?(_ slots:[Slot?], confirmedDistinct:Bool) {
        guard slots.count==2,slots.contains(where:{$0 != nil}),confirmedDistinct else{return nil}
        let connections=slots.compactMap{$0?.connection}
        guard Set(connections).count==connections.count else{return nil}
        self.slots=slots
    }
    /// A loss or conflicting enumeration invalidates a slot until explicitly
    /// reconfigured. P2 never slides into P1. No feature I/O in the frame path.
    mutating func resolve(_ samples:[AmigaControllerSample])->[FrameInput?] {
        var outputs=[FrameInput?](repeating:nil,count:2)
        for i in slots.indices {
            guard let slot=slots[i] else{continue}
            var match: AmigaControllerSample?
            for input in samples where input.connection == slot.connection {
                if match != nil || !slot.matches(input) { match = nil; break }
                match = input
            }
            guard let s = match else { slots[i] = nil; continue }
            outputs[i]=FrameInput(sample:s,profile:slot.profile)
        }
        return outputs
    }
    /// Call on a fresh paused identity observation. A missing, changed or
    /// searching GPA report invalidates that player without touching the other.
    mutating func verifyIdentity(connection:String,identity:AmigaBlissBoxIdentity?) {
        for i in slots.indices {
            guard let s=slots[i],s.connection==connection,let type=s.scope.diagnostic.device.controllerType else{continue}
            let key=s.scope.diagnostic
            guard let id=identity,id.usable,id.type==type,id.major==key.device.firmwareMajor,id.minor==key.device.firmwareMinor,(id.flags&0x90)==key.modeFlags,
                  let pid=key.device.model.split(separator:":").dropFirst(2).first.flatMap({Int($0,radix:16)}),Int(id.port)==pid-0x0d03 else{slots[i]=nil;continue}
        }
    }
}

/// Stable monotonic tokens for live GameController object identities. The Apple
/// host retains the currently observed objects, so addresses cannot be reused
/// during the next enumeration. Tokens are never persisted or claimed as serials.
struct AmigaConnectionTokens<Key:Hashable> {
    private var current:[Key:UInt64]=[:]
    private var next:UInt64=0
    mutating func reconcile(_ keys:[Key])->[Key:UInt64] {
        var result:[Key:UInt64]=[:]
        for key in keys where result[key]==nil {
            if let token=current[key]{result[key]=token}
            else if next<UInt64.max{next+=1;result[key]=next}
        }
        current=result;return result
    }
}

/// Profile recommendation, not automatic assignment. GPA only uses a fresh,
/// usable type/firmware status. A type-specific shared profile is a suggestion
/// to review; legacy shared keys lack mode flags and may need relearning.
struct AmigaSmartProfileSuggestion {
    enum Source:String {case shared="Saved type-specific profile",local="Saved game profile",defaults="Standard digital mapping (review required)"}
    let profile:AmigaControllerProfile
    let source:Source
    static func make(sample:AmigaControllerSample,identity:AmigaBlissBoxIdentity?,local:AmigaControllerProfile?,shared:AmigaControllerProfile?,hidFire:Int)->Self? {
        guard AmigaRuntimeProfileScope.make(AmigaInputEndpoint(sample:sample,physicalToken:nil),identity:identity) != nil else{return nil}
        let selected:AmigaControllerProfile,source:Source
        if sample.blissBoxPort != nil,let shared=shared {selected=shared;source = .shared}
        else if sample.blissBoxPort == nil,let local=local {selected=local;source = .local}
        else{selected = .defaults(for:sample,hidFire:hidFire);source = .defaults}
        var p=selected;p.normalize();return Self(profile:p,source:source)
    }
}
