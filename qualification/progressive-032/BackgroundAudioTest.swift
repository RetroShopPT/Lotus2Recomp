import AppKit

// Run the candidate's muted audio checks behind the desktop.
// Limit the launcher to a direct child in this local checkout.
let options = Array(CommandLine.arguments.dropFirst())
let modes = options.filter { ["--studio-audio-smoke-test","--spatial-audio-smoke-test","--audio-smoke-test"].contains($0) }
guard modes.count == 1, !options.contains("--fullscreen"), !options.contains("--paula-studio-private") else { exit(64) }
let app = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
    .appendingPathComponent("build/Release032/Ultimate Lotus 2.app")
guard Bundle(url: app)?.bundleIdentifier == "com.retroshoppt.ultimatelotus2.progressive",
      Bundle(url: app)?.object(forInfoDictionaryKey:"CFBundleVersion") as? String == "32" else { exit(65) }
let p = Process()
p.executableURL = app.appendingPathComponent("Contents/MacOS/InteractivePreview")
p.arguments = options + ["--windowed"]
p.standardOutput = FileHandle.standardOutput
p.standardError = FileHandle.standardError
try p.run()
var didHide = false
for _ in 0..<120 {
    guard p.isRunning else {break}
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.025))
    if let child = NSRunningApplication(processIdentifier: p.processIdentifier),
       child.bundleIdentifier == "com.retroshoppt.ultimatelotus2.progressive", child.isFinishedLaunching {
        if child.isHidden { didHide = true; break }
        _ = child.hide()
    }
}
p.waitUntilExit()
print("TEST_WINDOW background=\(didHide) status=\(p.terminationStatus)")
exit(p.terminationStatus)
