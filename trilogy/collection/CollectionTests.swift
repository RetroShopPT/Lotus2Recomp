import AppKit
import CryptoKit

@MainActor func collectionSelfTest(library: ManualLibrary, fixture: URL, bundledWorker: URL) throws {
    try liveStereoSelfTest()
    if #available(macOS 12.0, *) { try liveGamepadSelfTest() }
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

    let (split, splitSpec) = try resource(6)
    _ = try supervisor.launch(game: game("fragments", splitSpec), source: split)
    let samples = Data((0..<65536).map { UInt8(truncatingIfNeeded: $0 ^ 0xa5) })
    for index in 1...4 {
        let frame = try supervisor.step(fields: 1)
        let pixels = index == 2 ? Data() : Data((0..<256000).map { UInt8(truncatingIfNeeded: $0 + index) })
        try require(frame.rgba == pixels && frame.pcm == (index == 3 ? Data() : samples), "Fragmented response")
    }
    try supervisor.stop()
    print("PASS fragmented header, exact RGBA and PCM bytes, empty and maximum payloads")

    for mode: UInt8 in [1, 2, 5, 8] {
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

    let suite="TrilogyIE13Test."+UUID().uuidString,d=UserDefaults(suiteName:suite)!
    defer{d.removePersistentDomain(forName:suite)}
    let visual=InterfaceGameVisualStore(defaults:d)
    let gameIDs=CatalogGame.entries.compactMap(CollectionVisualTools.gameID)
    try require(gameIDs==["ultimate-lotus-1","ultimate-lotus-2","ultimate-lotus-3"],"Canonical title IDs")
    let original=try visual.load(gameID:gameIDs[1])
    var preferences=InterfaceVisualLibrary()
    let catalog=try InterfaceVisualCatalog(kind:.shadowMask,options:[.init(id:"rgb",title:"RGB")],selectedID:"rgb")
    try require(preferences.setFavorite(true,id:"rgb",catalog:catalog),"Favorite")
    _=try preferences.capture(name:"Personal display",catalogs:[catalog])
    let archive=try InterfaceGameVisualArchive(gameID:gameIDs[1],library:preferences)
    let visualFile=folder.appendingPathComponent("visual.arkvisual")
    try CollectionVisualTools.export(archive,to:visualFile)
    let roundtrip=try CollectionVisualTools.readArchive(visualFile,gameID:gameIDs[1])
    try require(roundtrip==archive,"Archive roundtrip")
    try expectFailure("No silent export overwrite"){try CollectionVisualTools.export(archive,to:visualFile)}
    try expectFailure("Wrong title import"){_ = try CollectionVisualTools.readArchive(visualFile,gameID:gameIDs[0])}
    struct SettingsFixture:Codable {let schema:Int;let visualLibrary:Data?;let unrelated:String}
    let backup=folder.appendingPathComponent("settings.lotusbackup")
    let payload=SettingsFixture(schema:2,visualLibrary:try preferences.data(),unrelated:"ignored")
    try BackupEngine.encode(payload,game:gameIDs[1],build:"fixture").write(to:backup)
    let fromBackup=try CollectionVisualTools.readArchive(backup,gameID:gameIDs[1])
    try require(fromBackup==archive,"Lotus II schema 2 visual-only import")
    try expectFailure("Settings backup cannot cross titles"){_ = try CollectionVisualTools.readArchive(backup,gameID:gameIDs[2])}
    let oldBackup=folder.appendingPathComponent("old.lotusbackup")
    try BackupEngine.encode(SettingsFixture(schema:1,visualLibrary:nil,unrelated:"old"),game:gameIDs[1],build:"fixture").write(to:oldBackup)
    try expectFailure("No visual data in schema 1"){_ = try CollectionVisualTools.readArchive(oldBackup,gameID:gameIDs[1])}
    let malformed=folder.appendingPathComponent("malformed.lotusbackup")
    try BackupEngine.encode(SettingsFixture(schema:2,visualLibrary:Data([255]),unrelated:"bad"),game:gameIDs[1],build:"fixture").write(to:malformed)
    try expectFailure("Invalid embedded library rejected"){_ = try CollectionVisualTools.readArchive(malformed,gameID:gameIDs[1])}
    let saved=try visual.replace(fromBackup,expected:original)
    try require(saved.archive==archive,"Selected title write")
    let firstLibrary=try visual.load(gameID:gameIDs[0]),thirdLibrary=try visual.load(gameID:gameIDs[2])
    try require(firstLibrary.archive.library==InterfaceVisualLibrary() && thirdLibrary.archive.library==InterfaceVisualLibrary(),"No cross-title changes")
    try expectFailure("Stale import"){_ = try visual.replace(archive,expected:original)}
    let key=try InterfaceGameVisualStore.key(for:gameIDs[1]);d.set(Data([0xff]),forKey:key)
    try expectFailure("Corrupt store cannot be replaced"){_ = try visual.replace(archive,expected:saved)}
    try require(d.data(forKey:key)==Data([0xff]),"Corrupt bytes preserved")
    print("PASS IE13 visual archive roundtrip, Lotus II schema 2 extraction, no overwrite, title isolation and stale/corrupt guards")
    if #available(macOS 12.0,*) {
        try collectionIE16Tests()
        var selected="lotus2",routed=0
        for language in InterfaceLanguage.allCases {
            let model=CollectionMenuModel(selected:selected,language:language,read:{selected})!
            try require(model.navigator.snapshot.items.count==3,"All three catalog cards")
            let request=model.navigator.request(for:"lotus1")!
            model.submit(request){routed+=1};model.submit(request){routed+=1}
            try require(model.finish()=="lotus1" && model.finish()==nil,"One selection; no launch")
        }
        try require(routed==7,"Seven languages and exact route count")
        let stale=CollectionMenuModel(selected:selected,language:.portuguese,read:{selected})!
        let request=stale.navigator.request(for:"lotus3")!
        selected="lotus1";stale.submit(request){routed+=1}
        try require(stale.finish()==nil && routed==7,"Stale catalog request")
        print("PASS IE13 adaptive collection routes in seven languages; selection is not launch authorization")
    }
    let window = CollectionWindow(library: library, worker: bundledWorker,defaults:d)
    try require(window.testInitialState(), "Collection window initial controls")
    guard let host = window.window, let root = host.contentView else { throw CollectionError.invalidResource }
    let initialSize = host.frame.size
    for width: CGFloat in [850, 1000, 1280] {
        host.appearance = NSAppearance(named:width == 1280 ? .darkAqua : .aqua)
        host.setContentSize(NSSize(width: width, height: width == 850 ? 680 : 760))
        root.layoutSubtreeIfNeeded()
        if let dir = ProcessInfo.processInfo.environment["TRILOGY_STUDIO_CAPTURE"],
           let bitmap = root.bitmapImageRepForCachingDisplay(in: root.bounds) {
            root.cacheDisplay(in: root.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])?.write(
                to: URL(fileURLWithPath: dir).appendingPathComponent("Lotus-\(Int(width)).png"))
        }
        guard let stack = root.subviews.compactMap({$0 as? NSStackView}).first,
              let banner = stack.arrangedSubviews.first as? InterfaceStudioBanner,
              host.appearance?.name == (width == 1280 ? .darkAqua : .aqua), banner.bounds.width >= width-53,
              stack.arrangedSubviews.allSatisfy({ $0.isHidden || stack.bounds.insetBy(dx:-1,dy:-1).contains($0.alignmentRect(forFrame: $0.frame)) })
        else { throw CollectionError.protocolError("Design Studio layout failed at width \(width)") }
        print("PASS Design Studio layout at \(Int(width)) points")
    }
    host.appearance = nil
    try require(window.testStudioCards(), "Studio game card selection")
    host.setFrame(NSRect(origin:host.frame.origin,size:initialSize),display:false)
    try require(CatalogGame.entries.count == 3 && CatalogGame.entries.filter({ $0.spec != nil }).count == 1,
                "Catalog qualification")
    try require(FileManager.default.isExecutableFile(atPath: bundledWorker.path), "Bundled reference worker")
    print("PASS native collection window and bundled reference executable")
}
