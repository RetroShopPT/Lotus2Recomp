import Foundation

/// A host reports an outcome; this model never infers an engine operation
/// succeeded. The severity only affects visual presentation and queue policy.
public enum InterfaceNoticeSeverity:Int,CaseIterable,Comparable {
    case information, success, warning, error
    public static func <(lhs:Self,rhs:Self)->Bool { lhs.rawValue<rhs.rawValue }
    public func title(_ language:InterfaceLanguage)->String {
        switch self {
        case .information: return InterfaceText.noticeInfo.text(language)
        case .success: return InterfaceText.noticeSuccess.text(language)
        case .warning: return InterfaceText.noticeWarning.text(language)
        case .error: return InterfaceText.noticeError.text(language)
        }
    }
}

public struct InterfaceNoticeEvent:Equatable {
    public let session:InterfaceSessionToken
    public let sequence:UInt64
    public let severity:InterfaceNoticeSeverity
    public let title,detail:String
    public let duration:Double
    public init(session:InterfaceSessionToken,sequence:UInt64,severity:InterfaceNoticeSeverity,
                title:String,detail:String="",duration:Double=4) {
        self.session=session; self.sequence=sequence; self.severity=severity
        self.title=title; self.detail=detail; self.duration=duration
    }
    fileprivate var valid:Bool {
        sequence>0 && !title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        title.utf8.count<=256 && detail.utf8.count<=1024 &&
        duration.isFinite && (1...15).contains(duration) &&
        (title+detail).unicodeScalars.allSatisfy{!CharacterSet.controlCharacters.contains($0)}
    }
}
public struct InterfaceNotice:Equatable,Identifiable {
    public let id:UUID
    public let event:InterfaceNoticeEvent
    public let expiresAt:Double
    fileprivate init(event:InterfaceNoticeEvent,expiresAt:Double) {
        id=UUID(); self.event=event; self.expiresAt=expiresAt
    }
}

/// A session-owned, bounded OSD. Call on the serialized host UI owner with
/// monotonic time. No timers, polling, sound, persistence or guest state.
/// One host-assigned sequence stream per session; replayed events are ignored.
/// Higher severity is retained under overflow; the oldest lowest-priority notice is evicted.
/// Notifications are informational, not the only place to report critical errors.
public struct InterfaceNoticeCenter {
    public static let capacity=8
    public private(set) var notices:[InterfaceNotice]=[]
    public private(set) var session:InterfaceSessionToken?
    private var lastSequence:UInt64=0
    private var lastTime:Double?
    public init() {}

    /// Sync to authoritative session. Configuration revisions do not clear
    /// notifications: the UI may report a completed settings change afterward.
    @discardableResult public mutating func update(host:InterfaceHostSession,now:Double)->Bool {
        if session != host.token {
            self=Self(); session=host.token
        }
        guard session != nil,now.isFinite,now>=0,
              lastTime.map({ now >= $0 }) ?? true else { return false }
        lastTime=now
        notices.removeAll{ $0.expiresAt<=now }
        return true
    }

    /// Returns true only if the event was admitted. A valid newer sequence
    /// is consumed even if a full queue drops the lower-priority event.
    @discardableResult public mutating func post(_ event:InterfaceNoticeEvent,
        host:InterfaceHostSession,now:Double)->Bool {
        guard update(host:host,now:now),event.session==session,event.valid,
              event.sequence>lastSequence else { return false }
        let expires=now+event.duration
        guard expires.isFinite,expires>now else { return false }
        lastSequence=event.sequence
        if notices.count==Self.capacity {
            guard let lowest=notices.map({$0.event.severity}).min(),
                  event.severity>=lowest,
                  let victim=notices.firstIndex(where:{$0.event.severity==lowest}) else { return false }
            notices.remove(at:victim)
        }
        notices.append(.init(event:event,expiresAt:expires))
        return true
    }
    /// Visible notices ordered by priority then newest first.
    public var visible:[InterfaceNotice] {
        notices.sorted {
            $0.event.severity==$1.event.severity ?
                $0.event.sequence>$1.event.sequence : $0.event.severity>$1.event.severity
        }
    }
    @discardableResult public mutating func dismiss(id:UUID,session token:InterfaceSessionToken,
        host:InterfaceHostSession,now:Double)->Bool {
        guard update(host:host,now:now),token==session,
              let index=notices.firstIndex(where:{$0.id==id}) else { return false }
        notices.remove(at:index); return true
    }
}
