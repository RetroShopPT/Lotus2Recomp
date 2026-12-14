// Dev 9: presentation-independent settings draft. No activation or device I/O.
import Foundation

/// Every preset describes an effect, not a controller model or a capability.
/// The consuming interface must show why a choice is unavailable.
enum AmigaFeedbackPreset:String,CaseIterable {
    case original,subtle,gamepad,wheelPreview
    var title:String {
        switch self {
        case .original:return "Original — feedback off"
        case .subtle:return "Subtle rumble"
        case .gamepad:return "Road and impacts"
        case .wheelPreview:return "Racing wheel — experimental model"
        }
    }
    var profile:AmigaFeedbackProfile {
        switch self {
        case .original:return .off
        case .subtle:return .init(enabled:true,roadGain:0.15,impactGain:0.3,rumbleLimit:0.35,wheel:nil)
        case .gamepad:return .gamepad
        case .wheelPreview:return .wheelPreview
        }
    }
}

/// Editing preferences does not enable actuators. On Apply, the host must still
/// verify capability, distinct physical routing and obtain per-session consent.
struct AmigaFeedbackSettingsDraft {
    enum Availability:Equatable {
        case original, invalid, missingGameTelemetry, unknownActuatorCapability,
             unsupportedActuator, readyForReview
        var title:String {
            switch self {
            case .original:return "Original — no additional feedback"
            case .invalid:return "Invalid settings"
            case .missingGameTelemetry:return "Game does not expose the required actions or telemetry"
            case .unknownActuatorCapability:return "Confirm the physical controller's capabilities first"
            case .unsupportedActuator:return "Required actuator not available"
            case .readyForReview:return "Available for explicit session confirmation"
            }
        }
    }
    private(set) var profiles:[AmigaFeedbackProfile]=[.off,.off]
    @discardableResult mutating func set(player:Int,profile:AmigaFeedbackProfile)->Bool {
        guard profiles.indices.contains(player),profile.valid else{return false}
        profiles[player]=profile;return true
    }
    @discardableResult mutating func select(player:Int,preset:AmigaFeedbackPreset)->Bool {
        set(player:player,profile:preset.profile)
    }
    func availability(player:Int,contract:AmigaFeedbackGameContract,capabilities:AmigaFeedbackCapabilities?)->Availability {
        guard profiles.indices.contains(player),profiles[player].valid else{return .invalid}
        let p=profiles[player]
        if !p.enabled{return .original}
        guard contract.permits(p) else{return .missingGameTelemetry}
        guard let c=capabilities else{return .unknownActuatorCapability}
        guard (p.rumbleLimit==0 || c.rumble),(p.wheel==nil || c.wheelTorque) else{return .unsupportedActuator}
        return .readyForReview
    }
    /// A snapshot of preferences, not a hardware authorization or saved session.
    func reviewed(player:Int,contract:AmigaFeedbackGameContract,capabilities:AmigaFeedbackCapabilities?,consent:Bool)->AmigaFeedbackProfile? {
        guard consent,availability(player:player,contract:contract,capabilities:capabilities) == .readyForReview else{return nil}
        return profiles[player]
    }
}
