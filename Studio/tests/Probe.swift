import AppKit

// This one disposable binary acts as both test driver and harmless child app.
// The child only echoes argv to a file in its own temporary parent directory.
@main
struct Probe {
  static func main() throws {
    if Bundle.main.bundleIdentifier?.hasPrefix("pt.retroshoppt.collection.probe.") == true {
      let item = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent(
        "received.json")
      try JSONEncoder().encode(Array(CommandLine.arguments.dropFirst())).write(
        to: item, options: .atomic)
      let child = NSApplication.shared
      child.setActivationPolicy(.accessory)
      child.finishLaunching()
      RunLoop.current.run(until: Date().addingTimeInterval(0.35))
      return
    }
    let url = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
    let config = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
    let games = try JSONDecoder().decode([Game].self, from: config)
    let received = url.deletingLastPathComponent().appendingPathComponent("received.json")
    guard let id = Bundle(url: url)?.bundleIdentifier,
      id.hasPrefix("pt.retroshoppt.collection.probe.")
    else { exit(2) }
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    var cases = games.prefix(3).flatMap { game in (0...2).map { game.arguments($0) } }
    for i in 0...6 {
      for j in 0...2 { cases.append(games[3].arguments(j, edition: i)) }
    }
    cases.append([])
    cases.append(["--probe", "Caminho com espaços / 2×"])
    for (number, args) in cases.enumerated() {
      if FileManager.default.fileExists(atPath: received.path) {
        try FileManager.default.removeItem(at: received)
      }
      var completed = false
      openGame(url, arguments: args) { child, error in
        DispatchQueue.main.async {
          guard child?.bundleIdentifier == id, error == nil else {
            print(
              "Launch failed", number, child?.bundleIdentifier ?? "nil",
              child?.processIdentifier ?? 0, error?.localizedDescription ?? "wrong target")
            exit(3)
          }
          completed = true
        }
      }
      let deadline = Date().addingTimeInterval(6)
      while !completed || !FileManager.default.fileExists(atPath: received.path)
        || NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
          !$0.isTerminated
        })
      {
        if Date() > deadline {
          print("Timeout", number)
          exit(4)
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
      }
      let actual = try JSONDecoder().decode([String].self, from: Data(contentsOf: received))
      if actual != args {
        print("Argument mismatch", number, args, actual)
        exit(5)
      }
    }
    print("PASS", cases.count, "LaunchServices handoffs to isolated probe")
  }
}
