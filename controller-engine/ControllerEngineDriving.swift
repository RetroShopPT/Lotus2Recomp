// AmigaRecompKit / Controller Engine Dev 7 — explicit calibrated analog actions.
import Foundation

/// All axis values use the host's normalized [-1,1] range, not raw HID units.
/// Endpoint and orientation are chosen explicitly; no generic Z/Rx pedal guesses.
struct AmigaSteeringAxis: Codable, Equatable {
    let index:Int
    let minimum:Double,center:Double,maximum:Double
    let deadZone:Double,exponent:Double
    let inverted:Bool
    var valid:Bool {
        (0..<6).contains(index) && [minimum,center,maximum,deadZone,exponent].allSatisfy{$0.isFinite} &&
        minimum >= -1 && maximum <= 1 && center-minimum >= 0.2 && maximum-center >= 0.2 &&
        (0...0.5).contains(deadZone) && (0.5...3).contains(exponent)
    }
    func value(_ raw:Double)->Double? {
        guard valid,raw.isFinite,(-1...1).contains(raw) else{return nil}
        let delta=raw-center
        let normalized=max(-1,min(1,delta/(delta<0 ? center-minimum:maximum-center)))
        let m=abs(normalized)
        guard m>deadZone else{return 0}
        let shaped=pow((m-deadZone)/(1-deadZone),exponent)
        return shaped*(normalized<0 ? -1:1)*(inverted ? -1:1)
    }
}

struct AmigaPedalAxis: Codable, Equatable {
    let index:Int
    let rest:Double,full:Double
    let deadZone:Double,exponent:Double
    var valid:Bool {
        (0..<6).contains(index) && [rest,full,deadZone,exponent].allSatisfy{$0.isFinite} &&
        (-1...1).contains(rest) && (-1...1).contains(full) && abs(full-rest)>=0.3 &&
        (0...0.5).contains(deadZone) && (0.5...3).contains(exponent)
    }
    func value(_ raw:Double)->Double? {
        guard valid,raw.isFinite,(-1...1).contains(raw) else{return nil}
        let normalized=max(0,min(1,(raw-rest)/(full-rest)))
        guard normalized>deadZone else{return 0}
        return pow((normalized-deadZone)/(1-deadZone),exponent)
    }
}

/// A game can consume analog actions only if it has an actual analog control
/// path. Do not silently PWM these values into JOYDAT or change game timing.
struct AmigaDrivingProfile: Codable, Equatable {
    let steering:AmigaSteeringAxis
    let throttle:AmigaPedalAxis?
    let brake:AmigaPedalAxis?
    var valid:Bool {
        let ids=[steering.index]+[throttle?.index,brake?.index].compactMap{$0}
        return steering.valid && (throttle?.valid ?? true) && (brake?.valid ?? true) &&
            Set(ids).count==ids.count
    }
    struct Actions:Equatable {
        let steering:Double
        let throttle:Double?,brake:Double?
        var neutral:Bool {steering==0 && (throttle ?? 0)==0 && (brake ?? 0)==0}
    }
    func actions(_ sample:AmigaAnalogSample)->Actions? {
        guard valid,let x=sample.axes[steering.index],let steer=steering.value(x) else{return nil}
        var gas:Double?,stop:Double?
        if let pedal=throttle {
            guard let raw=sample.axes[pedal.index],let v=pedal.value(raw) else{return nil};gas=v
        }
        if let pedal=brake {
            guard let raw=sample.axes[pedal.index],let v=pedal.value(raw) else{return nil};stop=v
        }
        // Both pedals remain independent; brake priority belongs to the game.
        return Actions(steering:steer,throttle:gas,brake:stop)
    }
}

/// Per-player analog action gate. The host supplies a *freshly captured*
/// snapshot timestamp (monotonic seconds), not the last hardware event time.
/// Same original-pad swaps behind a passive adapter are not detectable here.
/// Call verifyIdentity after explicit GPA status reads and suspend on focus loss,
/// menus, save-state restore or timeline changes. No device I/O in this type.
struct AmigaDrivingSession {
    enum Status:Equatable {case unconfigured, waitingForNeutral, active, invalidated}
    struct Output:Equatable {
        let status:Status
        let actions:AmigaDrivingProfile.Actions?
        // Missing actions must be delivered to an analog consumer as neutral.
    }
    private var slot:AmigaMixedGameSession.Slot?
    private var profile:AmigaDrivingProfile?
    private var neutralCount=0
    private var lastCapture:Double?
    private(set) var status:Status = .unconfigured
    var connection:String? {slot?.connection}

    @discardableResult mutating func configure(slot:AmigaMixedGameSession.Slot, profile:AmigaDrivingProfile)->Bool {
        guard profile.valid else{return false}
        self.slot=slot;self.profile=profile;status = .waitingForNeutral
        neutralCount=0;lastCapture=nil;return true
    }
    mutating func clear(){self=Self()}
    mutating func invalidate(){
        guard slot != nil else{return}
        status = .invalidated;neutralCount=0;lastCapture=nil
    }
    mutating func suspend(){
        guard status == .active || status == .waitingForNeutral else{return}
        status = .waitingForNeutral;neutralCount=0;lastCapture=nil
    }
    mutating func verifyIdentity(_ identity:AmigaBlissBoxIdentity?){
        guard let slot=slot,slot.scope.diagnostic.device.controllerType != nil,status != .invalidated else{return}
        guard let id=identity,id.usable,id.type==slot.scope.diagnostic.device.controllerType,
              id.major==slot.scope.diagnostic.device.firmwareMajor,id.minor==slot.scope.diagnostic.device.firmwareMinor,
              id.flags&0x90==slot.scope.diagnostic.modeFlags,
              let pid=slot.scope.diagnostic.device.model.split(separator:":").dropFirst(2).first.flatMap({Int($0,radix:16)}),
              Int(id.port)==pid-0x0d03 else{invalidate();return}
    }
    mutating func output(sample:AmigaControllerSample?,analog:AmigaAnalogSample?,capturedAt:Double,now:Double,focused:Bool)->Output {
        guard let slot=slot,let profile=profile,status != .invalidated else{return Output(status:status,actions:nil)}
        guard focused else{suspend();return Output(status:status,actions:nil)}
        // Loss or change of the explicitly selected endpoint is sticky.
        guard let s=sample,slot.matches(s),let raw=analog,raw.connection==slot.connection else{
            invalidate();return Output(status:status,actions:nil)
        }
        guard capturedAt.isFinite,now.isFinite,capturedAt>=0,now>=capturedAt,now-capturedAt<=0.25,
              lastCapture.map({capturedAt>$0 && capturedAt-$0<=0.25}) ?? true,
              let actions=profile.actions(raw) else{
            suspend();return Output(status:status,actions:nil)
        }
        lastCapture=capturedAt
        if status != .active {
            // Do not arm when a stick or pedal or any digital control is held.
            neutralCount=actions.neutral && s.active.isEmpty ? min(2,neutralCount+1):0
            if neutralCount==2{status = .active}
            return Output(status:status,actions:nil)
        }
        return Output(status:status,actions:actions)
    }
}

/// Keep two independent slots. No automatic transfer or duplicate endpoint.
struct AmigaDrivingPlayers {
    private(set) var players=[AmigaDrivingSession(),AmigaDrivingSession()]
    @discardableResult mutating func configure(player:Int,slot:AmigaMixedGameSession.Slot,profile:AmigaDrivingProfile)->Bool{
        guard players.indices.contains(player),players[1-player].connection != slot.connection else{return false}
        return players[player].configure(slot:slot,profile:profile)
    }
    mutating func clear(player:Int){if players.indices.contains(player){players[player].clear()}}
    mutating func suspend(){for i in players.indices{players[i].suspend()}}
    mutating func verifyIdentity(player:Int,identity:AmigaBlissBoxIdentity?){
        if players.indices.contains(player){players[player].verifyIdentity(identity)}
    }
    mutating func output(player:Int,sample:AmigaControllerSample?,analog:AmigaAnalogSample?,capturedAt:Double,now:Double,focused:Bool)->AmigaDrivingSession.Output{
        guard players.indices.contains(player) else{return .init(status:.unconfigured,actions:nil)}
        return players[player].output(sample:sample,analog:analog,capturedAt:capturedAt,now:now,focused:focused)
    }
}
