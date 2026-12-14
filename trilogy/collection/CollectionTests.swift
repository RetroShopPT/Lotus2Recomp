import AppKit
import CryptoKit

func collectionSelfTest(library: ManualLibrary, fixture: URL, bundledWorker: URL) throws {
    func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        if !condition() { throw NSError(domain: "CollectionTest", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
    }
    func expectFailure(_ message: String, _ operation: () throws -> Void) throws {
        var rejected = false
        do { try operation() } catch { rejected = true }
        try require(rejected, message)
    }
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("trilogy-test-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    func resource(_ byte: UInt8) throws -> (URL, ResourceSpec) {
        let data = Data([byte])
        let url = folder.appendingPathComponent("fixture-\(byte).bin")
        try data.write(to: url)
        return (url, ResourceSpec(size: 1, sha256: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()))
    }
    func game(_ id: String, _ spec: ResourceSpec) -> CatalogGame {
        CatalogGame(id: id, title: "Synthetic " + id, year: 0, note: "test only", spec: spec)
    }
    let (a, specA) = try resource(0)
    let (badSize, _) = try resource(7)
    let (badHash, _) = try resource(9)
    try Data([1, 2]).write(to: badSize)
    let supervisor = CollectionSupervisor { try PipeGuestWorker(executable: fixture, resource: $0, timeout: 0.6) }
    defer { try? supervisor.stop() }
    let one = game("fixture-a", specA)
    let two = game("fixture-b", specA)
    let first = try supervisor.launch(game: one, source: a)
    let initial = try supervisor.step(port1: 16, port2: 31, fields: 8)
    try require(initial.field == 8 && initial.steps == 80 && initial.rgba.count == 256000, "Frame protocol")
    try require(initial.rgba.first == 8 && initial.pcm.count == 16 && initial.pcm.first == 16, "Payload boundaries")
    try require(CollectionWindow.image(initial.rgba) != nil, "AppKit raster conversion")
    try expectFailure("Invalid size rejected") { _ = try supervisor.launch(game: two, source: badSize) }
    try require(supervisor.accepts(first) && supervisor.game?.id == one.id, "Preflight preserves guest")
    try expectFailure("Invalid digest rejected") { _ = try supervisor.launch(game: two, source: badHash) }
    try require(supervisor.accepts(first), "Digest rejection preserves session")
    for g in CatalogGame.entries where g.spec == nil {
        try expectFailure("Unqualified title rejected") { _ = try supervisor.launch(game: g, source: a) }
        try require(supervisor.accepts(first), "Unqualified title preserves session")
    }
    let next = try supervisor.step(fields: 1)
    try require(next.field == 9, "Guest continued after rejected launch")
    let second = try supervisor.launch(game: two, source: a)
    try require(!supervisor.accepts(first) && supervisor.accepts(second), "Stale generation rejected")
    try expectFailure("Stale generation cannot send STEP") { _ = try supervisor.step(fields: 8, generation: first) }
    let restarted = try supervisor.step(fields: 8)
    try require(restarted.field == 8 && restarted.steps == initial.steps && restarted.rgba == initial.rgba,
                "Fresh child state after switching")
    for _ in 0..<12 {
        let prior = supervisor.generation
        _ = try supervisor.launch(game: one, source: a)
        try require(!supervisor.accepts(prior), "Repeated switch invalidates old generation")
    }
    try supervisor.stop()
    try supervisor.stop()
    try require(supervisor.phase == .idle, "Idempotent stop")
    print("PASS catalog, preflight, subprocess switching, payloads, generation, repeated shutdown")

    for mode: UInt8 in [1, 2, 5] {
        let (file, spec) = try resource(mode)
        let token = try supervisor.launch(game: game("fault", spec), source: file)
        try expectFailure("Malformed, truncated or stalled frame rejected") { _ = try supervisor.step() }
        try require(supervisor.phase == .blocked && !supervisor.accepts(token), "Fault blocks stale session")
        try expectFailure("Blocked worker cannot be replaced") { _ = try supervisor.launch(game: one, source: a) }
        try supervisor.stop()
        try require(supervisor.phase == .idle, "Explicit fault recovery")
    }
    for mode: UInt8 in [3, 4] {
        let (file, spec) = try resource(mode)
        try expectFailure("Failed handshake rejected") { _ = try supervisor.launch(game: game("bad-start", spec), source: file) }
        try require(supervisor.phase == .idle, "Failed start closes child")
    }
    let third = try supervisor.launch(game: one, source: a)
    try require(supervisor.accepts(third), "Recover after protocol failure")
    try supervisor.stop()
    print("PASS malformed header, truncated data, frame timeout, startup timeout, handshake rejection, recovery")

    final class BlockingWorker: GuestWorker {
        var mayStop = false
        func start() throws {}
        func step(port1: Int, port2: Int, fields: Int) throws -> GuestFrame {
            GuestFrame(result: 0, field: 0, steps: 0, cycles: 0, rgba: Data(), pcm: Data())
        }
        func shutdown() -> Bool { mayStop }
    }
    let blocking = BlockingWorker()
    var created = 0
    let blocked = CollectionSupervisor { _ in created += 1; return blocking }
    let token = try blocked.launch(game: one, source: a)
    try expectFailure("Unconfirmed shutdown blocks launch") { _ = try blocked.launch(game: two, source: a) }
    try require(blocked.phase == .blocked && created == 1 && !blocked.accepts(token), "Blocked ownership")
    blocking.mayStop = true
    try blocked.stop()
    try require(blocked.phase == .idle, "Blocked retry recovery")
    print("PASS failed shutdown prevents replacement and allows recovery")

    let window = CollectionWindow(library: library, worker: bundledWorker)
    try require(window.testInitialState(), "Collection window initial controls")
    try require(CatalogGame.entries.count == 3 && CatalogGame.entries.filter({ $0.spec != nil }).count == 1,
                "Catalog qualification")
    try require(FileManager.default.isExecutableFile(atPath: bundledWorker.path), "Bundled reference worker")
    print("PASS native collection window and bundled reference executable")
}
