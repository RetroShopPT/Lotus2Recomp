import Foundation

// Only the AppKit owner touches this object. ARK owns the render callback.
// A live request captures both the worker generation and the graph lifetime.
final class LiveStereo {
    struct Route: Equatable {
        let id: UInt32
        let rate: Double

        static func current() -> Route? {
            guard let id = PaulaAudioRoutes.defaultOutputID(),
                  let device = PaulaAudioRoutes.device(id), device.channels >= 2,
                  let rate = device.rate, rate.isFinite, rate > 0 else { return nil }
            return Route(id: id, rate: rate)
        }
    }

    struct Ticket: Equatable {
        let generation: UInt64
        let graphID = UUID()
    }

    struct Totals {
        var accepted: UInt64 = 0
        var pulled: UInt64 = 0
        var padding: UInt64 = 0
        var discarded: UInt64 = 0
        var retired = 0
    }

    // Only the qualification harness supplies this offline consumer.
    typealias Audit = (ARKRealtimeStereo, Data) throws -> Void
    private let audit: Audit?
    private let readRoute: () -> Route?
    private let policy = PaulaAdaptiveBuffer(profile: .classic, ntsc: false)
    private var selected: Route?
    private var graph: ARKRealtimeStereo?
    private var nextCheck = 0.0
    private let routeWorker = DispatchQueue(label: "trilogy.audio.output-check", qos: .utility)
    private var checking: Ticket?
    private var activity: NSObjectProtocol?
    private(set) var ticket: Ticket?
    private(set) var totals = Totals()
    private(set) var problem: String?
    var isOffline: Bool { audit != nil }
    var armed: Bool { selected != nil }
    var retired: Bool { graph == nil }
    var blocked: Bool { graph != nil && ticket == nil }
    var pending: Int { graph?.pending ?? 0 }
    var livePadding: UInt64 { graph?.statistics.missing ?? 0 }
    var label: String {
        if blocked { return "Retry Stop Session" }
        if let message = problem { return message }
        guard armed else { return "Muted" }
        guard let output = graph else { return "Ready" }
        if output.started && livePadding > 0 { return "Gaps · \(livePadding) frames" }
        return output.started ? "Stereo · \(pending) queued" : "Filling · \(pending)/\(policy.prefillFrames)"
    }

    init(readRoute: @escaping () -> Route? = Route.current, audit: Audit? = nil) {
        self.readRoute = readRoute
        self.audit = audit
        precondition(PaulaAdaptiveBuffer.limit == Int(ARK_STEREO_LIMIT))
    }

    func arm() {
        guard retired else { return }
        selected = readRoute()
        problem = armed ? nil : "No stereo output"
    }

    func reset() {
        if close() {
            selected = nil
            problem = nil
            totals = Totals()
        }
    }

    // Retire the graph synchronously before allowing a new worker or graph.
    // Pulled data can still be in the OS or device buffer.
    @discardableResult func close(disarm: Bool = false) -> Bool {
        ticket = nil
        checking = nil
        if let activity = activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        if disarm { selected = nil }
        guard let output = graph else { return true }
        guard output.stop(), output.closed else {
            selected = nil
            problem = "Retry Stop Session"
            return false
        }
        let s = output.statistics
        totals.accepted += s.accepted
        totals.pulled += s.rendered
        totals.padding += s.missing
        totals.discarded += UInt64(s.pending)
        totals.retired += 1
        graph = nil
        return true
    }

    private func fail(_ message: String) {
        problem = message
        close(disarm: true)
    }

    func begin(generation: UInt64) {
        guard retired, let route = selected else { return }
        guard readRoute() == route else { fail("Output changed"); return }
        do {
            graph = try ARKRealtimeStereo(mode: audit == nil ? .physicalDefault : .offlineQualification)
            ticket = Ticket(generation: generation)
            if !isOffline {
                activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                    reason: "Live stereo rendering")
            }
            nextCheck = ProcessInfo.processInfo.systemUptime + 0.25
            if isOffline { nextCheck = 0 }
        } catch { fail("Audio unavailable") }
    }

    func checkRoute(now: Double) {
        guard let owner = ticket, checking == nil, now >= nextCheck else { return }
        nextCheck = now + 0.25
        if isOffline {
            if readRoute() != selected { fail("Output changed") }
            return
        }
        // Reading device properties can block the caller for several fields.
        // Never let an old query affect an owner that resumed in the meantime.
        checking = owner
        let query = readRoute
        routeWorker.async { [weak self] in
            let current = query()
            DispatchQueue.main.async { [weak self] in self?.finishRoute(current, for: owner) }
        }
    }

    func finishRoute(_ route: Route?, for owner: Ticket) {
        guard owner == ticket, checking == owner else { return }
        checking = nil
        if route != selected { fail("Output changed") }
    }

    deinit {
        if let activity = activity { ProcessInfo.processInfo.endActivity(activity) }
    }

    // The correction affects only the next host wake-up. Never issue a
    // catch-up STEP or change guest PCM to follow the output clock.
    static func trim(pending: Int, target: Int) -> Double {
        max(-0.00025, min(0.00025, (Double(pending) - Double(target)) / 4_800_000))
    }

    @discardableResult func receive(_ data: Data, ticket request: Ticket?) -> Double {
        guard let request = request, request == ticket, let output = graph, !data.isEmpty else { return 0 }
        guard data.count % 4 == 0, data.count / 4 <= PaulaAdaptiveBuffer.limit - output.pending else {
            fail("Audio queue full")
            return 0
        }
        do {
            try output.enqueue(data)
            if !output.started && output.pending >= policy.prefillFrames {
                guard readRoute() == selected else { fail("Output changed"); return 0 }
                try output.start(prefill: policy.prefillFrames)
            }
            if let audit = audit {
                try audit(output, data)
            } else if output.started {
                return Self.trim(pending: output.pending, target: policy.targetFrames)
            }
        } catch { fail("Audio unavailable") }
        return 0
    }
}
