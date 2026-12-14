// Dev 9: host-owned, capability-gated controller feedback lifecycle.
// No game RAM guesses, USB packets or device enumeration.
import Foundation

struct AmigaFeedbackGameContract: Equatable {
    let roadTelemetry:Bool, impactTelemetry:Bool, proportionalInput:Bool
    static let digitalOnly=Self(roadTelemetry:false,impactTelemetry:false,proportionalInput:false)
    func permits(_ p:AmigaFeedbackProfile)->Bool {
        p.enabled && p.valid && (p.roadGain==0 || roadTelemetry) &&
        (p.impactGain==0 || impactTelemetry) &&
        (p.wheel==nil || proportionalInput) &&
        ((p.rumbleLimit>0 && (p.roadGain>0 || p.impactGain>0)) || p.wheel != nil)
    }
}

/// All values belong to the same committed game snapshot. Unsupported channels
/// are explicitly absent. Do not synthesize speed/collisions from raster/audio.
struct AmigaFeedbackGameSample {
    let speed:Double?,roughness:Double?
    let steering:Double?,steeringVelocity:Double?
    let impact:AmigaFeedbackTelemetry.Impact?
    func telemetry(for profile:AmigaFeedbackProfile,contract:AmigaFeedbackGameContract)->AmigaFeedbackTelemetry? {
        guard contract.permits(profile),
              (profile.roadGain==0 || (speed != nil && roughness != nil)),
              (profile.wheel==nil || (steering != nil && steeringVelocity != nil)),
              (contract.impactTelemetry || impact==nil) else{return nil}
        let result=AmigaFeedbackTelemetry(speed:profile.roadGain==0 ? 0:(speed ?? 0),
                                         roughness:profile.roadGain==0 ? 0:(roughness ?? 0),
                                         steering:steering,steeringVelocity:steeringVelocity,
                                         impact:profile.impactGain==0 ? nil:impact)
        return result.valid ? result:nil
    }
}

struct AmigaFeedbackFrame {
    let generation:UUID
    let sequence:UInt64
    let capturedAt:Double
    let samples:[AmigaControllerSample?]
    let analogNeutral:[Bool]
    let game:[AmigaFeedbackGameSample?]
    let complete:Bool
}

/// Implementations must verify the live endpoint and independently bound the
/// duration of any physical effect. A software watchdog alone is insufficient.
/// This interface is only exercised by recording sinks in Dev 9.
/// Delivery, validation and stop methods are synchronous, on the serialized
/// owner; implementations must not retain validate or re-enter the host.
protocol AmigaFeedbackSink: AnyObject {
    var connection:String {get}
    var capabilities:AmigaFeedbackCapabilities {get}
    func deliver(_ intent:AmigaFeedbackIntent,validate:(AmigaFeedbackIntent,Double)->Bool)->Bool
    /// Clear active effects but keep a healthy, confirmed endpoint available.
    func silence()
    /// Permanently close the binding; stop all effects, no automatic re-open.
    func close()
}

/// All calls are serialized by the host. A generation changes on title/reset,
/// including save-state restore. A watchdog tick is independent of game frames.
/// The host must call suspend synchronously at pause/menu/focus transitions.
/// Neither missing telemetry nor expired frames may authorize hardware output.
final class AmigaFeedbackHost {
    private(set) var generation=UUID()
    private var sessions=[AmigaFeedbackSession(),AmigaFeedbackSession()]
    private var bindings=[(any AmigaFeedbackSink)?](repeating:nil,count:2)
    private var profiles=[AmigaFeedbackProfile.off,AmigaFeedbackProfile.off]
    private var expires=[Double?](repeating:nil,count:2)
    private var sequence:UInt64=0
    private var captured:Double?
    private var nowHigh:Double?
    private var contract=AmigaFeedbackGameContract.digitalOnly
    private var suspended=true
    private var resumeAfter:Double?

    func begin(_ contract:AmigaFeedbackGameContract)->UUID{
        close()
        generation=UUID();sequence=0;captured=nil;nowHigh=nil;self.contract=contract
        suspended=true;resumeAfter=nil
        return generation
    }
    func configure(player:Int,slot:AmigaMixedGameSession.Slot,profile:AmigaFeedbackProfile,
                   sink:any AmigaFeedbackSink,confirmedDistinct:Bool)->Bool{
        guard suspended,sessions.indices.contains(player),confirmedDistinct,contract.permits(profile),
              sink.connection==slot.connection,
              bindings[1-player]?.connection != slot.connection,
              bindings[player].map({$0 !== sink}) ?? true else{return false}
        var session=AmigaFeedbackSession()
        guard session.configure(slot:slot,profile:profile,capabilities:sink.capabilities,confirmed:true) else{return false}
        close(player:player)
        sessions[player]=session;profiles[player]=profile;bindings[player]=sink
        return true
    }
    @discardableResult func resume(now:Double)->Bool{
        guard suspended,now.isFinite,now>=0,nowHigh.map({now >= $0}) ?? true else{return false}
        resumeAfter=now;nowHigh=now;suspended=false;return true
    }
    func suspend(){
        suspended=true
        for i in sessions.indices{silence(i)}
    }
    private func silence(_ i:Int){
        sessions[i].suspend();expires[i]=nil;bindings[i]?.silence()
    }
    func close(player:Int){
        guard sessions.indices.contains(player) else{return}
        sessions[player].clear();expires[player]=nil
        bindings[player]?.close();bindings[player]=nil;profiles[player] = .off
    }
    func close(){suspended=true;for i in sessions.indices{close(player:i)}}
    deinit{close()}
    func verifyIdentity(player:Int,identity:AmigaBlissBoxIdentity?){
        guard sessions.indices.contains(player) else{return}
        sessions[player].verifyIdentity(identity)
        if sessions[player].invalidated{close(player:player)}
    }
    func watchdog(now:Double){
        guard now.isFinite,now>=0,nowHigh.map({now >= $0}) ?? true else{suspend();return}
        nowHigh=now
        for i in sessions.indices{
            if let limit=expires[i],now>=limit{silence(i)}
        }
    }
    func receive(_ frame:AmigaFeedbackFrame,now:Double){
        // An old title's callback must not disturb the current title.
        guard frame.generation==generation else{return}
        watchdog(now:now)
        guard !suspended else{return}
        guard frame.sequence>sequence else{return}
        sequence=frame.sequence
        guard frame.complete,frame.samples.count==2,
              frame.analogNeutral.count==2,frame.game.count==2,
              now.isFinite,frame.capturedAt.isFinite,frame.capturedAt>=0,
              now>=frame.capturedAt,now-frame.capturedAt<=0.10,
              resumeAfter.map({frame.capturedAt>$0}) ?? false,
              captured.map({frame.capturedAt>$0}) ?? true else{
            for i in sessions.indices{silence(i)}
            return
        }
        let ids=frame.samples.compactMap{$0?.connection}
        guard Set(ids).count==ids.count else{for i in sessions.indices{silence(i)};return}
        captured=frame.capturedAt
        for i in sessions.indices{
            guard let sink=bindings[i] else{continue}
            let telemetry=frame.game[i]?.telemetry(for:profiles[i],contract:contract)
            let intent=sessions[i].tick(sample:frame.samples[i],analogNeutral:frame.analogNeutral[i],
                                        telemetry:telemetry,capturedAt:frame.capturedAt,now:now,active:true)
            if sessions[i].invalidated{close(player:i);continue}
            guard let intent=intent else{
                expires[i]=nil;sink.silence();continue
            }
            guard intent.low>0 || intent.high>0 || (intent.torque ?? 0) != 0 else{
                expires[i]=nil;sink.silence();continue
            }
            // Value-copy of the current lease, used synchronously during dispatch.
            let live=sessions[i]
            guard live.isCurrent(intent,now:now),
                  sink.deliver(intent,validate:{live.isCurrent($0,now:$1)}) else{
                close(player:i);continue
            }
            expires[i]=intent.expiresAt
        }
    }
}
