import Foundation

// Non-persistent, bounded state for optional in-process route diagnostics.
// No output-device IDs/names, PCM, paths, or OSLog private fields are stored.
struct AudioRouteDiagnostics {
    enum Event: String { case graphStarted, configurationChanged, graphShutdown }
    struct Snapshot: Equatable {
        let event: Event
        let generation: UInt64
        let sequence: UInt64
        let pendingFrames: Int
        let running: Bool
        let paused: Bool
    }
    private(set) var generation: UInt64 = 0
    private(set) var sequence: UInt64 = 0
    private(set) var events: [Snapshot] = []
    let capacity: Int
    init(capacity: Int = 16) { precondition(capacity > 0); self.capacity = capacity }
    mutating func record(_ event: Event, pending: Int, running: Bool, paused: Bool) {
        precondition(pending >= 0)
        if event == .graphStarted { generation &+= 1 }
        sequence &+= 1
        events.append(Snapshot(event: event, generation: generation, sequence: sequence,
                               pendingFrames: pending, running: running, paused: paused))
        if events.count > capacity { events.removeFirst(events.count - capacity) }
    }
    // Snapshot intentionally contains no device identity or wall-clock time.
    func compactReport() -> String {
        events.map { "event=\($0.event.rawValue) generation=\($0.generation) sequence=\($0.sequence) pending=\($0.pendingFrames) running=\($0.running ? 1 : 0) paused=\($0.paused ? 1 : 0)" }
            .joined(separator: "\n")
    }
}
