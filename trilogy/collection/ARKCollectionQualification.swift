import AppKit
import CryptoKit

@main struct ARKCollectionQualification {
    @MainActor static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 5 else { throw CollectionError.invalidResource }
        _ = NSApplication.shared
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.finishLaunching()
        let library = ManualLibrary(root: URL(fileURLWithPath: args[1]))
        let fixture = URL(fileURLWithPath: args[2])
        let worker = URL(fileURLWithPath: args[3])
        let reference = URL(fileURLWithPath: args[4])
        try selfTest(library)
        liveControlSelfTest()
        try collectionSelfTest(library: library, fixture: fixture, bundledWorker: worker)
        let title = CatalogGame.entries.first(where: {$0.id == "lotus2"})!
        var timing = "pal"
        let supervisor = CollectionSupervisor {
            try PipeGuestWorker(executable: worker, resource: $0, timing: timing, timeout: 15)
        }
        defer { try? supervisor.stop() }
        var traces = [String:String]()
        var previous: UInt64?
        for mode in ["pal","ntsc","pal","ntsc"] {
            timing = mode
            let generation = try supervisor.launch(game: title, source: reference)
            if let previous = previous { precondition(!supervisor.accepts(previous)) }
            previous = generation
            var digest = SHA256()
            var fields: UInt64 = 0
            var frames = 0, video = 0
            for i in 0..<160 {
                let p1 = (50..<53).contains(i) ? 16 : (90..<93).contains(i) ? 1 : 0
                let p2 = (82..<85).contains(i) ? 16 : (110..<113).contains(i) ? 2 : 0
                let f = try supervisor.step(port1:p1,port2:p2,fields:8,generation:generation)
                fields = f.field
                digest.update(data:Data("\(f.result)/\(f.field)/\(f.steps)/\(f.cycles)/\(f.rgba.count)/\(f.pcm.count)\n".utf8))
                digest.update(data:f.rgba); digest.update(data:f.pcm)
                if !f.rgba.isEmpty { precondition(CollectionWindow.image(f.rgba) != nil); video += 1 }
                frames += f.pcm.count / 4
            }
            precondition(fields == 1280 && video > 0 && frames > 0)
            let hash = digest.finalize().map { String(format:"%02x",$0) }.joined()
            if let old = traces[mode] { precondition(old == hash) } else { traces[mode] = hash }
            print("PASS actual collection owner \(mode) generation=\(generation) fields=\(fields) video=\(video) PCM=\(frames)")
        }
        try supervisor.stop()
        precondition(supervisor.phase == .idle)
        print("PASS native shared Session Engine in AppKit collection host, four real sessions and clean stop")
        let audit = StereoAudit()
        let output = LiveStereo(readRoute: { .init(id: 1, rate: 48000) }, audit: audit.verify)
        // Exercise the alternate pause presentation without changing the player's preferences.
        let suite = "Trilogy.PauseTest." + UUID().uuidString
        guard let defaults = UserDefaults(suiteName: suite) else { throw CollectionError.invalidResource }
        defer { defaults.removePersistentDomain(forName: suite) }
        let large = ProcessInfo.processInfo.environment["TRILOGY_BIG_PICTURE"] == "1"
        let mode: InterfacePresentationMode = large ? .bigPicture : .standard
        defaults.set(mode.rawValue, forKey: "InterfaceEngine.Presentation.v1")
        defaults.set(InterfaceLanguage.portuguese.rawValue, forKey: "InterfaceEngine.Language.v1")
        print("Testing Portuguese pause overlay in " + mode.rawValue)
        let window = CollectionWindow(library: library, worker: worker, defaults: defaults, stereo: output)
        try window.testLiveReference(reference, audit: audit)
    }
}
