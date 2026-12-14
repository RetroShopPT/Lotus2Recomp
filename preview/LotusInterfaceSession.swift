import Foundation

/// Main-thread adapter between the native Lotus host and the shared IE06 coordinator.
/// The actual preview remains responsible for pausing, applying settings and input safety.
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

    static func configuration(_ settings: LotusQuickSettings) throws -> InterfaceHostConfiguration {
        let features: [InterfaceFeature: InterfaceFeatureStatus] = [
            .display: .init(.available, detail: "Existing Metal D9 renderer and host picture settings; advanced D7–D9 options apply at next launch."),
            .audio: .init(.available, detail: "Original Paula PCM through the selected backend, with master volume/mute. Enhanced Paula HD profiles are not enabled."),
            .controllers: .init(.experimental, detail: "Existing USB HID/GameController mapping and opt-in OSD navigation. Dev 7 analog driving is not wired to this guest."),
            .saveBackup: .init(.available, detail: "Settings backups, validated restore and local recovery history; race save states are separate."),
            .saveStates: .init(.unavailable, detail: "Complete game state capture and restore are not implemented."),
            .trainers: .init(.unavailable, detail: "No qualified game-specific trainer patches."),
            .gameLibrary: .init(.unavailable, detail: "Single-title host; Trilogy is a separate candidate."),
            .help: .init(.available, detail: "Built-in offline manual reader with language selection, index, search and zoom."),
            .performance: .init(.readOnly, detail: "Entry snapshot from host counters, not a physical latency measurement.")
        ]
        let rows = settings.menu.initialRows.map { row in
            InterfaceHostSetting(row.id == "volume" || row.id == "mute" ? .audio : .display, row)
        }
        return try .init(features: features, settings: rows)
    }

    mutating func start(configuration: AmigaGameConfiguration, video: AmigaVideoStandard,
                        pictureNames: [String]) {
        let settings = LotusQuickSettings(configuration: configuration, activeVideo: video, pictureNames: pictureNames)
        guard let config = try? Self.configuration(settings) else { close(); return }
        _ = try? host.open(gameID: "ultimate-lotus-2", configuration: config)
        sequence = 0
    }

    mutating func close() {
        if let token = host.token { _ = host.close(token) }
        sequence = 0
    }

    private mutating func synchronize(_ settings: LotusQuickSettings) -> Bool {
        guard let token = host.token, let config = try? Self.configuration(settings) else { return false }
        return host.refresh(config, session: token)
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
        guard let readback = try? Self.configuration(settings) else {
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
        precondition(rows.first { $0.feature == .saveBackup }?.status.access == .available)
        precondition(rows.first { $0.feature == .help }?.status.access == .available)
        precondition(rows.first { $0.feature == .performance }?.readings.first?.origin == .snapshot)
        let stale = host.begin(configuration: current, video: .pal, pictureNames: names)!
        host.close()
        host.start(configuration: current, video: .pal, pictureNames: names)
        precondition(host.prepare(stale, edited: stale.settings.menu, current: current) == nil)
        print("PASS: real Lotus IE06 adapter — scoped F1 draft, stale callbacks, readback, preserved guest/input/D9 preferences and capability snapshot")
    }
}
