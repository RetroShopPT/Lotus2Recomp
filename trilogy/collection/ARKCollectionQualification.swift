import AppKit
import CryptoKit

@main struct ARKCollectionQualification {
    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 5 else { throw CollectionError.invalidResource }
        _ = NSApplication.shared
        NSApplication.shared.setActivationPolicy(.accessory)
        let library = ManualLibrary(root: URL(fileURLWithPath: args[1]))
        let fixture = URL(fileURLWithPath: args[2])
        let worker = URL(fileURLWithPath: args[3])
        let reference = URL(fileURLWithPath: args[4])
        try selfTest(library)
        liveControlSelfTest()
        try collectionSelfTest(library: library, fixture: fixture, bundledWorker: worker)
        let title = CatalogGame.entries.first(where: {$0.id == "lotus2"})!
        var timing = "pal"
        let supervisor = CollectionSupervisor(mediaFactory:{try ARKOriginalMedia()}) {
            try PipeGuestWorker(executable: worker, resource: $0, timing: timing, timeout: 15)
        }
        defer { try? supervisor.stop() }
        var traces = [String:String]()
        var previous: UInt64?
        var priorExpected:(Int,Int)?
        var completedVideo=0, renderedPCM=0, paddingPCM=0
        func verifyRetirement(_ expected:(Int,Int)) {
            guard let m=supervisor.retiredMediaStatistics else { fatalError("Missing real media retirement") }
            precondition(m.submitted==expected.0 && m.completed==expected.0 && m.pending==0 && m.peakPending<=3)
            precondition(m.acceptedPCM==expected.1 && m.renderedPCM==expected.1 && m.maximumPCMError==0 && m.paddingPCM<512)
            completedVideo += m.completed;renderedPCM += m.renderedPCM;paddingPCM += m.paddingPCM
            print("PASS retired actual media: GPU \(m.completed)/\(m.submitted), peak \(m.peakPending), PCM \(m.renderedPCM)/\(m.acceptedPCM), padding \(m.paddingPCM), error \(m.maximumPCMError)")
        }
        for mode in ["pal","ntsc","pal","ntsc"] {
            timing = mode
            let generation = try supervisor.launch(game: title, source: reference)
            if let priorExpected=priorExpected { verifyRetirement(priorExpected) }
            if let previous = previous { precondition(!supervisor.accepts(previous)) }
            previous = generation
            var digest = SHA256()
            var fields: UInt64 = 0
            var frames = 0, video = 0
            var latest = Data()
            for i in 0..<160 {
                let p1 = (50..<53).contains(i) ? 16 : (90..<93).contains(i) ? 1 : 0
                let p2 = (82..<85).contains(i) ? 16 : (110..<113).contains(i) ? 2 : 0
                let f = try supervisor.step(port1:p1,port2:p2,fields:8,generation:generation)
                fields = f.field
                digest.update(data:Data("\(f.result)/\(f.field)/\(f.steps)/\(f.cycles)/\(f.rgba.count)/\(f.pcm.count)\n".utf8))
                digest.update(data:f.rgba); digest.update(data:f.pcm)
                if !f.rgba.isEmpty { latest=f.rgba;video += 1 }
                frames += f.pcm.count / 4
            }
            precondition(fields == 1280 && video > 0 && frames > 0)
            let gpu = try supervisor.mediaSnapshot(generation:generation)
            precondition(gpu==latest && CollectionWindow.image(gpu) != nil)
            priorExpected=(video,frames)
            let hash = digest.finalize().map { String(format:"%02x",$0) }.joined()
            if let old = traces[mode] { precondition(old == hash) } else { traces[mode] = hash }
            print("PASS actual collection owner \(mode) generation=\(generation) fields=\(fields) video=\(video) PCM=\(frames)")
        }
        try supervisor.stop()
        verifyRetirement(priorExpected!)
        precondition(supervisor.phase == .idle)
        print("PASS real-worker media totals GPU=\(completedVideo) PCM=\(renderedPCM) offline_padding=\(paddingPCM)")
        print("PASS native shared Session Engine in AppKit collection host, four real sessions and clean stop")
        let window = CollectionWindow(library: library, worker: worker)
        try window.testLiveReference(reference)
    }
}
