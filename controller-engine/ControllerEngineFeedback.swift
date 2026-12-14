// AmigaRecompKit / Controller Engine Dev 8 — bounded feedback intent, no device I/O.
import Foundation

/// A host verifies actual actuator capability and obtains explicit consent.
/// Capability cannot be inferred from a controller's name, firmware or HID ID.
struct AmigaFeedbackCapabilities: Equatable {
    let rumble:Bool, wheelTorque:Bool
}

struct AmigaWheelFeedbackProfile: Codable, Equatable {
    let spring:Double, damping:Double, limit:Double, slewPerSecond:Double
    var valid:Bool {
        [spring,damping,limit,slewPerSecond].allSatisfy{$0.isFinite} &&
        (0...1).contains(spring) && (0...1).contains(damping) &&
        (0...0.2).contains(limit) && (0.1...2).contains(slewPerSecond)
    }
    /// Normalized signed torque intent: positive is right. Not an HID report.
    func target(position:Double,velocity:Double)->Double? {
        guard valid,position.isFinite,velocity.isFinite,abs(position)<=1,abs(velocity)<=20 else{return nil}
        return max(-limit,min(limit,-spring*position-damping*velocity))
    }
}

struct AmigaFeedbackProfile: Codable, Equatable {
    let enabled:Bool
    let roadGain:Double,impactGain:Double,rumbleLimit:Double
    let wheel:AmigaWheelFeedbackProfile?
    static let off=Self(enabled:false,roadGain:0,impactGain:0,rumbleLimit:0,wheel:nil)
    static let gamepad=Self(enabled:true,roadGain:0.35,impactGain:0.65,rumbleLimit:0.7,wheel:nil)
    static let wheelPreview=Self(enabled:true,roadGain:0.2,impactGain:0.5,rumbleLimit:0.6,
                                wheel:.init(spring:0.15,damping:0.035,limit:0.15,slewPerSecond:1))
    var valid:Bool {
        [roadGain,impactGain,rumbleLimit].allSatisfy{$0.isFinite} &&
        (0...1).contains(roadGain) && (0...1).contains(impactGain) &&
        (0...0.8).contains(rumbleLimit) && (wheel?.valid ?? true)
    }
}

/// Host supplies actual game events, not inferred pixels or scripted collisions.
/// Event IDs increase within the configured session. All times are monotonic seconds.
struct AmigaFeedbackTelemetry {
    struct Impact {let id:UInt64;let strength:Double;let occurredAt:Double}
    let speed:Double,roughness:Double
    let steering:Double?,steeringVelocity:Double?
    let impact:Impact?
    var valid:Bool {
        speed.isFinite && roughness.isFinite && (0...1).contains(speed) && (0...1).contains(roughness) &&
        (impact.map{$0.id>0 && $0.strength.isFinite && (0...1).contains($0.strength) && $0.occurredAt.isFinite && $0.occurredAt>=0} ?? true)
    }
}

struct AmigaFeedbackIntent: Equatable {
    let lease:UUID,connection:String
    let issuedAt:Double,expiresAt:Double
    let low:Double,high:Double
    let torque:Double? // nil means no torque capability/configuration, not "hold"
}

/// Serialized owner, per confirmed physical player. A consumer must stop all
/// actuators on nil/expiry/suspend and independently enforce a hardware watchdog.
/// This is a calculation and routing contract only. No driver sends this intent.
struct AmigaFeedbackSession {
    private var slot:AmigaMixedGameSession.Slot?
    private var profile=AmigaFeedbackProfile.off
    private var capabilities=AmigaFeedbackCapabilities(rumble:false,wheelTorque:false)
    private var lease:UUID?
    private var latest:AmigaFeedbackIntent?
    private var lastCapture:Double?,lastNow:Double?,armedCapture:Double?
    private var lastID:UInt64=0
    private var impactStart:Double?,impactStrength=0.0,lastAcceptedImpact:Double?
    private var neutralCount=0,torque=0.0
    private(set) var invalidated=false
    var connection:String?{slot?.connection}

    @discardableResult mutating func configure(slot:AmigaMixedGameSession.Slot,profile:AmigaFeedbackProfile,
                                               capabilities:AmigaFeedbackCapabilities,confirmed:Bool)->Bool {
        guard confirmed,profile.enabled,profile.valid,
              (profile.wheel==nil || capabilities.wheelTorque),
              (profile.rumbleLimit==0 || capabilities.rumble),
              profile.rumbleLimit>0 || profile.wheel != nil else{return false}
        self=Self();self.slot=slot;self.profile=profile;self.capabilities=capabilities
        return true
    }
    mutating func suspend(){
        latest=nil;lease=nil;armedCapture=nil;neutralCount=0;torque=0
        impactStart=nil;impactStrength=0
        // Preserve capture and impact high-water marks: no replay after menu/focus.
    }
    mutating func invalidate(){suspend();invalidated=true}
    mutating func clear(){self=Self()}
    mutating func verifyIdentity(_ identity:AmigaBlissBoxIdentity?){
        guard let slot=slot,!invalidated,slot.scope.diagnostic.device.controllerType != nil else{return}
        // Reuse the same identity validation as the digital mixed-session gate.
        var session=AmigaMixedGameSession([slot,nil],confirmedDistinct:true)!
        session.verifyIdentity(connection:slot.connection,identity:identity)
        if session.slots[0]==nil{invalidate()}
    }
    mutating func tick(sample:AmigaControllerSample?,analogNeutral:Bool,telemetry:AmigaFeedbackTelemetry?,
                       capturedAt:Double,now:Double,active:Bool)->AmigaFeedbackIntent? {
        guard let slot=slot,!invalidated else{return nil}
        // Endpoint loss remains sticky even while unfocused.
        guard let sample=sample,slot.matches(sample) else{invalidate();return nil}
        guard active,let t=telemetry,t.valid,capturedAt.isFinite,now.isFinite,capturedAt>=0,
              now>=capturedAt,now-capturedAt<=0.15,now<=1e12,
              (lastCapture.map({capturedAt>$0}) ?? true),(lastNow.map({now>=$0}) ?? true) else{suspend();return nil}
        let dt=lastCapture.map{capturedAt-$0} ?? 0
        lastCapture=capturedAt;lastNow=now
        if dt>0.15{suspend()}
        var targetTorque:Double?
        if let wheel=profile.wheel {
            guard let x=t.steering,let v=t.steeringVelocity,
                  let target=wheel.target(position:x,velocity:v) else{suspend();return nil}
            targetTorque=target
        }
        // Consume event IDs even while neutral-rearming, to prevent replay.
        if let event=t.impact,event.id>lastID {
            lastID=event.id
            if let armedAt=armedCapture,event.occurredAt>armedAt,event.occurredAt<=capturedAt,capturedAt-event.occurredAt<=0.10,
               lastAcceptedImpact.map({capturedAt-$0>=0.08}) ?? true {
                impactStart=event.occurredAt;impactStrength=event.strength;lastAcceptedImpact=capturedAt
            }
        }
        guard let token=lease else{
            let wheelNeutral=profile.wheel==nil || (abs(t.steering ?? 1)<=0.05 && abs(t.steeringVelocity ?? 20)<=0.05)
            neutralCount=sample.active.isEmpty && analogNeutral && wheelNeutral ? min(2,neutralCount+1):0
            if neutralCount==2{lease=UUID();armedCapture=capturedAt}
            return nil
        }
        // Finite impact envelope; no accumulated queue, no repeated-ID extension.
        let impact=impactStart.map{impactStrength*max(0,1-(capturedAt-$0)/0.20)} ?? 0
        let road=profile.roadGain*t.speed*t.roughness
        let hit=profile.impactGain*impact
        let low=capabilities.rumble ? min(profile.rumbleLimit,road*0.65+hit):0
        let high=capabilities.rumble ? min(profile.rumbleLimit,road+hit*0.45):0
        if let target=targetTorque,let wheel=profile.wheel {
            let step=wheel.slewPerSecond*min(dt,0.05)
            torque=max(-wheel.limit,min(wheel.limit,torque+max(-step,min(step,target-torque))))
        }
        let intent=AmigaFeedbackIntent(lease:token,connection:slot.connection,issuedAt:now,expiresAt:now+0.075,
                                       low:low,high:high,torque:targetTorque==nil ? nil:torque)
        latest=intent;return intent
    }
    /// Check immediately before dispatch. A superseded or paused lease is invalid.
    func isCurrent(_ intent:AmigaFeedbackIntent,now:Double)->Bool {
        !invalidated && lease==intent.lease && latest==intent && now.isFinite &&
        now>=intent.issuedAt && now<intent.expiresAt
    }
}

struct AmigaFeedbackPlayers {
    private(set) var players=[AmigaFeedbackSession(),AmigaFeedbackSession()]
    @discardableResult mutating func configure(player:Int,slot:AmigaMixedGameSession.Slot,profile:AmigaFeedbackProfile,
                                               capabilities:AmigaFeedbackCapabilities,confirmedDistinct:Bool)->Bool{
        guard players.indices.contains(player),players[1-player].connection != slot.connection else{return false}
        return players[player].configure(slot:slot,profile:profile,capabilities:capabilities,confirmed:confirmedDistinct)
    }
    mutating func tick(player:Int,sample:AmigaControllerSample?,analogNeutral:Bool,telemetry:AmigaFeedbackTelemetry?,
                       capturedAt:Double,now:Double,active:Bool)->AmigaFeedbackIntent? {
        guard players.indices.contains(player) else{return nil}
        return players[player].tick(sample:sample,analogNeutral:analogNeutral,telemetry:telemetry,
                                    capturedAt:capturedAt,now:now,active:active)
    }
    mutating func suspend(){for i in players.indices{players[i].suspend()}}
    mutating func clear(player:Int){if players.indices.contains(player){players[player].clear()}}
    mutating func verifyIdentity(player:Int,identity:AmigaBlissBoxIdentity?){
        if players.indices.contains(player){players[player].verifyIdentity(identity)}
    }
}
