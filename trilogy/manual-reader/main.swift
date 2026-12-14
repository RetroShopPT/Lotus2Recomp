import AppKit

let app = NSApplication.shared
let resourceRoot = Bundle.main.resourceURL!.appendingPathComponent("Manuals", isDirectory: true)
let library = ManualLibrary(root: resourceRoot)
if CommandLine.arguments.contains("--self-test") {
    app.setActivationPolicy(.accessory)
    do {
        try selfTest(library)
        print("PASS offline manual reader: all seven editions")
        exit(0)
    } catch {
        fputs("FAIL \(error.localizedDescription)\n", stderr)
        exit(1)
    }
}
app.setActivationPolicy(.regular)
let delegate = ManualApp(library: library)
app.delegate = delegate
withExtendedLifetime(delegate) { app.run() }
