import Foundation

/// Main-thread adapter between the native Lotus host and the shared IE17 coordinator.
/// The actual preview remains responsible for pausing, applying settings and input safety.
enum LotusStudioAction: String, CaseIterable {
    case displaySettings, audioSettings, controllerSettings
    case createBackup, restoreBackup, backupFolder, userManual

    case cpuSettings, setupWizard, maxPerformance

    var studioRoute: InterfaceStudioRoute? {
        switch self {
        case .cpuSettings: return .cpuEngine
        case .maxPerformance: return .maxPerformance
        case .setupWizard: return .setupWizard
        #if PAULA_HD_RC2
        case .audioSettings: return .paulaHD
        #endif
        default: return nil
        }
    }

    var feature: InterfaceFeature {
        switch self {
        case .displaySettings, .maxPerformance, .setupWizard: return .display
        case .cpuSettings: return .performance
        case .audioSettings: return .audio
        case .controllerSettings: return .controllers
        case .createBackup, .restoreBackup, .backupFolder: return .saveBackup
        case .userManual: return .help
        }
    }

    /// The existing Studio page IDs are stable; modal actions have no page.
    var pageID: Int? {
        switch self {
        case .cpuSettings: return 0
        case .displaySettings: return 1
        case .audioSettings: return 3
        case .controllerSettings: return 4
        default: return nil
        }
    }

    func title(in language: InterfaceLanguage) -> String {
        switch self {
        case .cpuSettings: return InterfaceStudioText.cpu.text(language)
        case .setupWizard: return InterfaceStudioText.setup.text(language) + "…"
        case .maxPerformance: return InterfaceStudioText.maximum.text(language) + "…"
        case .displaySettings: return "Open Display Settings"
        case .audioSettings: return studioRoute == .paulaHD ? "Paula HD" : InterfaceText.audio.text(language)
        case .controllerSettings: return "Open Controller Settings"
        case .createBackup: return "Create Settings Backup"
        case .restoreBackup: return "Restore Settings Backup…"
        case .backupFolder: return "Show Backup Folder…"
        case .userManual: return "Open User Manual…"
        }
    }
}

struct LotusInterfaceSession {
    struct Overlay {
        let session: InterfaceSessionToken
        let revision: UUID
        let draftID: UUID
        let settings: LotusQuickSettings
    }
    struct Submission {
        let intent: InterfaceSettingsIntent
        let configuration: AmigaGameConfiguration
    }
    private var host = InterfaceHostSession()
    private var sequence: UInt64 = 0
    private var manualAvailable = false
    private var backupAvailable = false

    static func configuration(_ settings: LotusQuickSettings, manualAvailable: Bool = false, backupAvailable: Bool = false) throws -> InterfaceHostConfiguration {
        #if LOTUS_ARK_AUDIO_QUALIFICATION
        let audioDetail = "Shared Original PCM and optional Paula HD Engine RC7; experimental enhanced profiles and physical playback require qualification."
        #else
        let audioDetail = "Original Paula PCM and master volume/mute. Shared Paula HD 0.9 is an optional qualification path, not enabled in this app."
        #endif
        let features: [InterfaceFeature: InterfaceFeatureStatus] = [
            .display: .init(.available, detail: "Monica HD Engine · Display Studio D18. Open from View with ⇧⌘D. Advanced timing settings apply at next launch."),
            .audio: .init(.available, detail: audioDetail),
            .controllers: .init(.experimental, detail: "Existing USB HID/GameController mapping and opt-in OSD navigation. Dev 10 feedback review is available; analog driving and dynamic feedback are not wired to this guest."),
            .saveBackup: .init(backupAvailable ? .available : .unavailable, detail: backupAvailable ? "Settings backups and validated restore; no race progress. Use the private qualification folder." : "Settings backup actions are unavailable in this session."),
            .saveStates: .init(.unavailable, detail: "Complete game state capture and restore are not implemented."),
            .trainers: .init(.unavailable, detail: "No qualified game-specific trainer patches."),
            .gameLibrary: .init(.unavailable, detail: "Single-title host; Trilogy is a separate candidate."),
            .help: .init(manualAvailable ? .available : .unavailable, detail: manualAvailable ? "Validated offline manual catalogue; select an included language." : "No valid offline manual catalogue in this build."),
            .performance: .init(.available, detail: "CPU selection takes effect at next launch. Metrics are read-only snapshots from Studio entry.")
        ]
        let rows = settings.menu.initialRows.map { row in
            InterfaceHostSetting(row.id == "volume" || row.id == "mute" ? .audio : .display, row)
        }
        return try .init(features: features, settings: rows)
    }

    mutating func start(configuration: AmigaGameConfiguration, video: AmigaVideoStandard,
                        pictureNames: [String], manualAvailable: Bool = false, backupAvailable: Bool = false) {
        self.manualAvailable = manualAvailable; self.backupAvailable = backupAvailable
        let settings = LotusQuickSettings(configuration: configuration, activeVideo: video, pictureNames: pictureNames)
        guard let config = try? Self.configuration(settings, manualAvailable: manualAvailable, backupAvailable: backupAvailable) else { close(); return }
        _ = try? host.open(gameID: "ultimate-lotus-2", configuration: config)
        sequence = 0
    }

    mutating func close() {
        if let token = host.token { _ = host.close(token) }
        sequence = 0
    }

    private mutating func synchronize(_ settings: LotusQuickSettings) -> Bool {
        guard let token = host.token, let config = try? Self.configuration(settings, manualAvailable: manualAvailable, backupAvailable: backupAvailable) else { return false }
        return host.refresh(config, session: token)
    }

    /// Reconcile resource availability and preferences before rendering or dispatching a Studio action.
    mutating func synchronize(configuration: AmigaGameConfiguration, video: AmigaVideoStandard,
                              pictureNames: [String], manualAvailable: Bool, backupAvailable: Bool) -> Bool {
        self.manualAvailable = manualAvailable; self.backupAvailable = backupAvailable
        return synchronize(LotusQuickSettings(configuration: configuration, activeVideo: video, pictureNames: pictureNames))
    }

    private static let offered = Set(LotusStudioAction.allCases.compactMap { $0.studioRoute })

    func actionTicket(for action: LotusStudioAction) -> InterfaceActionTicket? {
        if let route = action.studioRoute { return route.ticket(in: host, offered: Self.offered) }
        return host.actionTicket(for: action.feature, actionID: action.rawValue)
    }

    func canOpen(_ action: LotusStudioAction, ticket: InterfaceActionTicket) -> Bool {
        if let route = action.studioRoute { return route.accepts(ticket, in: host, offered: Self.offered) }
        return host.canOpen(ticket, feature: action.feature, actionID: action.rawValue)
    }

    mutating func begin(configuration: AmigaGameConfiguration, video: AmigaVideoStandard,
                        pictureNames: [String]) -> Overlay? {
        let settings = LotusQuickSettings(configuration: configuration, activeVideo: video, pictureNames: pictureNames)
        guard synchronize(settings), let session = host.token, let revision = host.revision,
              host.beginDraft(session: session), let draftID = host.draftID else { return nil }
        return Overlay(session: session, revision: revision, draftID: draftID, settings: settings)
    }

    mutating func cancel(_ overlay: Overlay) {
        _ = host.cancelDraft(session: overlay.session, draftID: overlay.draftID)
    }

    mutating func prepare(_ overlay: Overlay, edited: InterfaceQuickMenu,
                          current: AmigaGameConfiguration) -> Submission? {
        // The entire game configuration must match, even restart-only fields outside the OSD.
        guard let next = overlay.settings.applying(edited, to: current) else {
            cancel(overlay)
            return nil
        }
        guard let intent = host.prepareApply(edited: edited, session: overlay.session,
                                            configurationRevision: overlay.revision, draftID: overlay.draftID),
              host.isCurrent(intent) else { return nil }
        return Submission(intent: intent, configuration: next)
    }

    func isCurrent(_ submission: Submission) -> Bool { host.isCurrent(submission.intent) }

    @discardableResult
    mutating func acknowledge(_ submission: Submission, actual: AmigaGameConfiguration,
                              video: AmigaVideoStandard, pictureNames: [String]) -> Bool {
        let settings = LotusQuickSettings(configuration: actual, activeVideo: video, pictureNames: pictureNames)
        guard let readback = try? Self.configuration(settings, manualAvailable: manualAvailable, backupAvailable: backupAvailable) else {
            close()
            return false
        }
        return host.acknowledge(submission.intent, readback: readback)
    }

    /// The caller provides observations already available on its owning thread.
    /// No new guest calls, device polling or Metal instrumentation.
    mutating func dashboard(configuration: AmigaGameConfiguration, video: AmigaVideoStandard,
                            pictureNames: [String], metrics: [InterfaceMetric],
                            now: Double) -> [InterfaceFeatureRow] {
        let settings = LotusQuickSettings(configuration: configuration, activeVideo: video, pictureNames: pictureNames)
        guard synchronize(settings), let session = host.token, let revision = host.revision,
              sequence < UInt64.max else { return [] }
        sequence += 1
        let frame = InterfaceTelemetryFrame(session: session, configurationRevision: revision,
                                            sequence: sequence, sampledAt: now, metrics: metrics)
        guard host.ingest(frame) else { return [] }
        return host.featureRows(now: now)
    }

    static func selfTest() {
        let names = ["Pixel Perfect", "NeoGeo Scanlines", "Classic Monitor", "NeoGeo CRT"]
        var current = AmigaGameConfiguration()
        current.classicHID = true; current.swapPorts = true; current.fireButton = 4
        current.selectVideo(.ntsc); current.displayEngine = .standard
        var host = Self()
        precondition(host.begin(configuration: current, video: .pal, pictureNames: names) == nil)
        host.start(configuration: current, video: .pal, pictureNames: names)
        let old = host.begin(configuration: current, video: .pal, pictureNames: names)!
        var edited = old.settings.menu
        precondition(edited.select(8) && edited.handle(.right) == .changed)
        host.cancel(old)
        let fresh = host.begin(configuration: current, video: .pal, pictureNames: names)!
        precondition(host.prepare(old, edited: edited, current: current) == nil)
        host.cancel(old)
        let proposal = host.prepare(fresh, edited: edited, current: current)!
        precondition(host.isCurrent(proposal))
        var expected = current; expected.volume = 0.4
        precondition(proposal.configuration == expected)
        // Simulate clamping/readback from the actual host, not the requested value.
        current = proposal.configuration; current.volume = 0.39
        precondition(host.acknowledge(proposal, actual: current, video: .pal, pictureNames: names))
        precondition(!host.isCurrent(proposal))
        precondition(!host.acknowledge(proposal, actual: expected, video: .pal, pictureNames: names))
        let verified = host.begin(configuration: current, video: .pal, pictureNames: names)!
        precondition(verified.settings.menu.rows[8].value == .percent(0.39))
        var next = verified.settings.menu; precondition(next.select(8) && next.handle(.right) == .changed)
        current.showDiagnostics.toggle()
        precondition(host.prepare(verified, edited: next, current: current) == nil)
        let noOp = host.begin(configuration: current, video: .pal, pictureNames: names)!
        precondition(host.prepare(noOp, edited: noOp.settings.menu, current: current) == nil)
        let rows = host.dashboard(configuration: current, video: .pal, pictureNames: names,
                                  metrics: [.init(.performance, "Render errors", 0, unit: "count")], now: 1)
        precondition(rows.count == 9)
        precondition(rows.first { $0.feature == .saveStates }?.status.access == .unavailable)
        precondition(rows.first { $0.feature == .saveBackup }?.status.access == .unavailable)
        precondition(rows.first { $0.feature == .help }?.status.access == .unavailable)
        precondition(rows.first { $0.feature == .performance }?.readings.first?.origin == .snapshot)
        precondition(host.actionTicket(for: .createBackup) == nil && host.actionTicket(for: .userManual) == nil)
        precondition(host.synchronize(configuration:current,video:.pal,pictureNames:names,manualAvailable:true,backupAvailable:true))
        let availableRows=host.dashboard(configuration:current,video:.pal,pictureNames:names,metrics:[],now:2)
        precondition(availableRows.first { $0.feature == .saveBackup }?.status.access == .available)
        precondition(availableRows.first { $0.feature == .help }?.status.access == .available)

        let backup=host.actionTicket(for:.createBackup)!
        let help=host.actionTicket(for:.userManual)!
        precondition(host.canOpen(.createBackup,ticket:backup) && host.canOpen(.userManual,ticket:help))
        precondition(!host.canOpen(.restoreBackup,ticket:backup) && !host.canOpen(.backupFolder,ticket:backup))
        let restore=host.actionTicket(for:.restoreBackup)!
        precondition(host.canOpen(.restoreBackup,ticket:restore) && !host.canOpen(.createBackup,ticket:restore))
        for action in [LotusStudioAction.displaySettings, .audioSettings, .controllerSettings, .cpuSettings] {
            let ticket=host.actionTicket(for:action)!
            precondition(host.canOpen(action,ticket:ticket) && action.pageID != nil)
        }
        let maxTicket = host.actionTicket(for:.maxPerformance)!
        precondition(host.canOpen(.maxPerformance,ticket:maxTicket))
        precondition(!host.canOpen(.setupWizard,ticket:maxTicket) && !host.canOpen(.displaySettings,ticket:maxTicket))
        precondition(LotusStudioAction.cpuSettings.pageID == 0 && LotusStudioAction.audioSettings.pageID == 3)
        precondition(!host.canOpen(.userManual,ticket:backup))
        precondition(host.synchronize(configuration:current,video:.pal,pictureNames:names,manualAvailable:false,backupAvailable:true))
        precondition(!host.canOpen(.userManual,ticket:help) && !host.canOpen(.createBackup,ticket:backup))
        precondition(!host.canOpen(.maxPerformance,ticket:maxTicket))
        let newBackup=host.actionTicket(for:.createBackup)!
        precondition(host.canOpen(.createBackup,ticket:newBackup) && host.actionTicket(for:.userManual)==nil)
        let stale = host.begin(configuration: current, video: .pal, pictureNames: names)!
        host.close()
        host.start(configuration: current, video: .pal, pictureNames: names)
        precondition(host.prepare(stale, edited: stale.settings.menu, current: current) == nil)
        print("PASS: real Lotus IE17 adapter — scoped F1 draft, stale callbacks, readback, preserved guest/input/D9 preferences and capability snapshot and exact Studio action routing")
    }
}
