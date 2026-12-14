import Foundation

/// Shared, game-independent identifiers. An adapter, not the kit version, declares support.
public enum InterfaceFeature: String, CaseIterable, Hashable {
    case display, audio, controllers, saveBackup, saveStates, trainers, gameLibrary, help, performance

    public var title: String {
        switch self {
        case .display: return "Display"
        case .audio: return "Audio"
        case .controllers: return "Controllers"
        case .saveBackup: return "Save & Backup"
        case .saveStates: return "Game save states"
        case .trainers: return "Trainers"
        case .gameLibrary: return "Game Library"
        case .help: return "User Manual"
        case .performance: return "Performance"
        }
    }
}

/// This describes a host adapter's exposed capability, never hardware qualification.
public enum InterfaceFeatureAccess: String, Equatable {
    case unavailable = "Unavailable"
    case readOnly = "Read only"
    case experimental = "Experimental"
    case available = "Available"
    public var canInteract: Bool { self == .available || self == .experimental }
}

public struct InterfaceFeatureStatus: Equatable {
    public let access: InterfaceFeatureAccess
    public let detail: String
    public init(_ access: InterfaceFeatureAccess, detail: String = "") {
        self.access = access; self.detail = detail
    }
}

public struct InterfaceHostSetting: Equatable {
    public let feature: InterfaceFeature
    public let row: InterfaceQuickRow
    public init(_ feature: InterfaceFeature, _ row: InterfaceQuickRow) {
        self.feature = feature; self.row = row
    }
}

/// Complete authoritative configuration supplied on the owning host thread.
public struct InterfaceHostConfiguration: Equatable {
    public enum ValidationError: Error, Equatable { case invalidDetail, unavailableSetting, invalidSettings }
    public let features: [InterfaceFeature: InterfaceFeatureStatus]
    public let settings: [InterfaceHostSetting]

    public init(features: [InterfaceFeature: InterfaceFeatureStatus] = [:],
                settings: [InterfaceHostSetting] = []) throws {
        guard features.values.allSatisfy({ $0.detail.utf8.count <= 1024 }) else {
            throw ValidationError.invalidDetail
        }
        guard settings.allSatisfy({ features[$0.feature]?.access.canInteract == true }) else {
            throw ValidationError.unavailableSetting
        }
        guard settings.isEmpty || InterfaceQuickMenu(settings.map(\.row)) != nil else {
            throw ValidationError.invalidSettings
        }
        self.features = features; self.settings = settings
    }

    public func status(_ feature: InterfaceFeature) -> InterfaceFeatureStatus {
        features[feature] ?? .init(.unavailable, detail: "Not exposed by this game adapter.")
    }
}

public struct InterfaceSessionToken: Equatable, Hashable {
    fileprivate let identity: UUID
}

/// One submission per draft. Host must validate this immediately before applying,
/// serialize its own side effects and acknowledge only after actual completion.
public struct InterfaceActionTicket: Equatable {
    public let feature: InterfaceFeature
    public let actionID: String
    public let session: InterfaceSessionToken
    public let configurationRevision: UUID
}

public struct InterfaceSettingsIntent: Equatable {
    fileprivate let identity: UUID
    public let session: InterfaceSessionToken
    public let configurationRevision: UUID
    public let changes: [InterfaceQuickRow]
}

/// The producer supplies bounded, nonnegative observations in its own monotonic clock domain.
public struct InterfaceMetric: Equatable {
    public let feature: InterfaceFeature
    public let label, unit: String
    public let value: Double
    public init(_ feature: InterfaceFeature, _ label: String, _ value: Double, unit: String) {
        self.feature = feature; self.label = label; self.value = value; self.unit = unit
    }
}

public struct InterfaceTelemetryFrame: Equatable {
    public let session: InterfaceSessionToken
    public let configurationRevision: UUID
    public let sequence: UInt64
    public let sampledAt: Double
    public let metrics: [InterfaceMetric]
    public init(session: InterfaceSessionToken, configurationRevision: UUID, sequence: UInt64, sampledAt: Double,
                metrics: [InterfaceMetric]) {
        self.session = session; self.configurationRevision = configurationRevision
        self.sequence = sequence; self.sampledAt = sampledAt
        self.metrics = metrics
    }
}

public struct InterfaceFeatureRow: Equatable, Identifiable {
    public let feature: InterfaceFeature
    public let status: InterfaceFeatureStatus
    public let readings: [InterfaceReading]
    public var id: InterfaceFeature { feature }
}

/// Pure session/transaction coordinator. No IO, timers, persistence, engine calls or guest
/// timing changes. Use on one serialized host thread. Token checks do not replace draining
/// asynchronous GPU/audio workers and suspending input in the consuming application.
public struct InterfaceHostSession {
    public enum SessionError: Error, Equatable { case invalidGameID }
    public private(set) var token: InterfaceSessionToken?
    public private(set) var gameID: String?
    public private(set) var configuration: InterfaceHostConfiguration?
    public private(set) var revision: UUID?
    public private(set) var draft: InterfaceQuickMenu?
    public private(set) var draftID: UUID?
    public private(set) var pending: InterfaceSettingsIntent?
    private var telemetry: InterfaceTelemetryFrame?
    private var lastSequence: UInt64 = 0
    private var lastTimestamp: Double?

    public init() {}

    /// Call after successful resource preflight and host lifecycle transition.
    /// Opening a new session invalidates all UI intents and observations from the previous one.
    @discardableResult
    public mutating func open(gameID: String, configuration: InterfaceHostConfiguration) throws -> InterfaceSessionToken {
        guard !gameID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              gameID.utf8.count <= 256 else { throw SessionError.invalidGameID }
        let next = InterfaceSessionToken(identity: UUID())
        token = next; self.gameID = gameID; revision = UUID()
        self.configuration = configuration; draft = nil; draftID = nil; pending = nil; telemetry = nil
        lastSequence = 0; lastTimestamp = nil
        return next
    }

    @discardableResult
    public mutating func close(_ session: InterfaceSessionToken) -> Bool {
        guard token == session else { return false }
        self = Self()
        return true
    }

    /// External settings or capability changes invalidate outstanding work. The host must
    /// reconcile any side effects that have already started before publishing this snapshot.
    @discardableResult
    public mutating func refresh(_ configuration: InterfaceHostConfiguration,
                                 session: InterfaceSessionToken) -> Bool {
        guard token == session else { return false }
        guard self.configuration != configuration else { return true }
        install(configuration)
        return true
    }

    private mutating func install(_ configuration: InterfaceHostConfiguration) {
        self.configuration = configuration; revision = UUID()
        draft = nil; draftID = nil; pending = nil; telemetry = nil
        // Retain sequence/time watermarks for this session; stale deliveries cannot reenter.
    }

    /// Revalidate a rendered dashboard action just before dispatching it to the host.
    /// Ticket for a native dashboard action. It is not permission to perform an operation
    /// after a session or capability change; validate it on the owning host thread.
    public func actionTicket(for feature: InterfaceFeature, actionID: String? = nil) -> InterfaceActionTicket? {
        let actionID = actionID ?? feature.rawValue
        guard Self.validActionID(actionID), let session = token, let configurationRevision = revision,
              canOpen(feature, session: session, configurationRevision: configurationRevision) else { return nil }
        return InterfaceActionTicket(feature: feature, actionID: actionID, session: session,
                                     configurationRevision: configurationRevision)
    }

    private static func validActionID(_ value: String) -> Bool {
        (1...128).contains(value.utf8.count) &&
            value.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) ||
                                   (97...122).contains($0) || $0 == 45 || $0 == 46 || $0 == 95 }
    }

    /// The caller must pass the actual destination, not merely its broad feature group.
    public func canOpen(_ ticket: InterfaceActionTicket, feature: InterfaceFeature, actionID: String) -> Bool {
        ticket.feature == feature && ticket.actionID == actionID && canOpen(ticket)
    }

    public func canOpen(_ ticket: InterfaceActionTicket) -> Bool {
        Self.validActionID(ticket.actionID) &&
            canOpen(ticket.feature, session: ticket.session, configurationRevision: ticket.configurationRevision)
    }

    public func canOpen(_ feature: InterfaceFeature, session: InterfaceSessionToken,
                        configurationRevision: UUID) -> Bool {
        token == session && revision == configurationRevision &&
            configuration?.status(feature).access.canInteract == true
    }

    @discardableResult
    public mutating func beginDraft(session: InterfaceSessionToken) -> Bool {
        guard token == session, pending == nil, draft == nil,
              let settings = configuration?.settings,
              let menu = InterfaceQuickMenu(settings.map(\.row)) else { return false }
        draft = menu; draftID = UUID()
        return true
    }

    @discardableResult
    public mutating func selectDraftRow(_ index: Int, session: InterfaceSessionToken) -> Bool {
        guard token == session else { return false }
        return draft?.select(index) ?? false
    }

    public mutating func handle(_ command: InterfaceCommand,
                                session: InterfaceSessionToken) -> InterfaceQuickMenu.Result {
        guard token == session, let result = draft?.handle(command) else { return .none }
        if result == .cancel { draft = nil; draftID = nil }
        return result
    }

    @discardableResult
    public mutating func cancelDraft(session: InterfaceSessionToken) -> Bool {
        guard token == session, draft != nil else { return false }
        draft = nil; draftID = nil
        return true
    }

    /// Produces an intent without writing preferences or changing the authoritative values.
    /// Unchanged drafts close without creating work.
    public mutating func prepareApply(session: InterfaceSessionToken) -> InterfaceSettingsIntent? {
        guard token == session, pending == nil, let menu = draft, let revision = revision else { return nil }
        draft = nil; draftID = nil
        guard menu.dirty else { return nil }
        let intent = InterfaceSettingsIntent(identity: UUID(), session: session,
                                             configurationRevision: revision, changes: menu.changedRows)
        pending = intent
        return intent
    }

    /// Bridge for an existing overlay that owns its local draft. Validate its identity,
    /// original rows, session and configuration revision before adopting the edited menu.
    /// A delayed callback from a cancelled overlay must never submit a new draft.
    public mutating func prepareApply(edited: InterfaceQuickMenu, session: InterfaceSessionToken,
                                     configurationRevision: UUID, draftID: UUID) -> InterfaceSettingsIntent? {
        guard token == session, revision == configurationRevision, self.draftID == draftID,
              pending == nil, let current = draft, edited.initialRows == current.initialRows else { return nil }
        draft = edited
        return prepareApply(session: session)
    }

    /// Scoped cancellation for externally rendered drafts; rejects obsolete callbacks.
    @discardableResult
    public mutating func cancelDraft(session: InterfaceSessionToken, draftID: UUID) -> Bool {
        guard self.draftID == draftID else { return false }
        return cancelDraft(session: session)
    }

    public func isCurrent(_ intent: InterfaceSettingsIntent) -> Bool {
        token == intent.session && revision == intent.configurationRevision && pending == intent
    }

    /// The returned configuration must be the host's actual readback (including clamping,
    /// partial failure recovery or capability changes), not a copy of the proposed values.
    /// A nil readback is a rejection with no committed change; reconcile partial side effects
    /// through a fresh authoritative snapshot instead. Replays and old sessions are ignored.
    @discardableResult
    public mutating func acknowledge(_ intent: InterfaceSettingsIntent,
                                     readback: InterfaceHostConfiguration?) -> Bool {
        guard isCurrent(intent) else { return false }
        if let readback = readback { install(readback) } else { pending = nil }
        return true
    }

    @discardableResult
    public mutating func ingest(_ frame: InterfaceTelemetryFrame) -> Bool {
        guard token == frame.session, revision == frame.configurationRevision, let config = configuration,
              frame.sequence > lastSequence, frame.sampledAt.isFinite, frame.sampledAt >= 0,
              lastTimestamp.map({ frame.sampledAt >= $0 }) ?? true,
              frame.metrics.count <= 32 else { return false }
        var keys: [InterfaceFeature: Set<String>] = [:]
        for metric in frame.metrics {
            let label = metric.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard config.status(metric.feature).access != .unavailable,
                  !label.isEmpty, metric.label.utf8.count <= 128,
                  !metric.unit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  metric.unit.utf8.count <= 32, metric.value.isFinite, metric.value >= 0,
                  (keys[metric.feature]?.count ?? 0) < 8,
                  keys[metric.feature, default: []].insert(label).inserted else { return false }
        }
        telemetry = frame; lastSequence = frame.sequence; lastTimestamp = frame.sampledAt
        return true
    }

    /// No inferred readings: absent, stale or future observations are explicitly unmeasured.
    public func featureRows(now: Double, maximumAge: Double = 3) -> [InterfaceFeatureRow] {
        guard let config = configuration else { return [] }
        return InterfaceFeature.allCases.map { feature in
            let readings = (telemetry?.metrics ?? []).filter { $0.feature == feature }.map {
                InterfaceReading.rate($0.label, $0.value, unit: $0.unit,
                                      sampledAt: telemetry?.sampledAt, now: now, maximumAge: maximumAge)
            }
            return InterfaceFeatureRow(feature: feature, status: config.status(feature), readings: readings)
        }
    }
}
