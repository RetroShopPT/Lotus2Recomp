import AppKit

let app = NSApplication.shared
let resourceRoot = Bundle.main.resourceURL!.appendingPathComponent("Manuals", isDirectory: true)
let library = ManualLibrary(root: resourceRoot)
let worker = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/lotus2-worker")
let arguments = CommandLine.arguments
if arguments.contains("--self-test") {
    app.setActivationPolicy(.accessory)
    do {
        try selfTest(library)
        liveControlSelfTest()
        guard let index = arguments.firstIndex(of: "--fixture"), arguments.indices.contains(index + 1) else {
            throw CollectionError.protocolError("Synthetic fixture executable required for collection self-test.")
        }
        try MainActor.assumeIsolated {
            try collectionSelfTest(library: library, fixture: URL(fileURLWithPath: arguments[index + 1]), bundledWorker: worker)
        }
        print("PASS MG-03D / D12 / IE16 collection and seven offline manuals")
        exit(0)
    } catch {
        fputs("FAIL \(error.localizedDescription)\n", stderr)
        exit(1)
    }
}
app.setActivationPolicy(.regular)
let delegate = CollectionApp(library: library, worker: worker)
app.delegate = delegate
withExtendedLifetime(delegate) { app.run() }
