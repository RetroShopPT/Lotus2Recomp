import AppKit

struct Preset: Decodable {
  let label, symbol: String
  let args: [String]
}

struct Game: Decodable {
  let key, name, tab, bundle, app, support: String
  let profiles: [Preset]
  var accent: Int {
    ["sws": 0x60f9b9, "lotus": 0xff8a66, "cave": 0x65dfff, "offroad": 0xffc056][key]!
  }
  var setting: String { "selected." + key }
  var location: String { "bundle." + key }
  func accepts(_ url: URL) -> Bool {
    guard url.isFileURL, url.pathExtension.lowercased() == "app",
      let candidate = Bundle(url: url), candidate.bundleIdentifier == bundle,
      let file = candidate.executableURL
    else { return false }
    return FileManager.default.isExecutableFile(atPath: file.path)
  }
  func resolve(
    home: URL = FileManager.default.homeDirectoryForCurrentUser,
    lookup: Bool = true, settings: UserDefaults = .standard
  ) -> URL? {
    var urls: [URL] = []
    if lookup, let saved = settings.string(forKey: location) {
      urls.append(URL(fileURLWithPath: saved))
    }
    urls.append(home.appendingPathComponent("Applications/" + app))
    if lookup { urls.append(URL(fileURLWithPath: "/Applications/" + app)) }
    if key == "sws" { urls.append(home.appendingPathComponent("Developer/Ultimate-SWS/" + app)) }
    if key == "cave" {
      let base = home.appendingPathComponent("Library/CodexBuilds/DonPachi-v0.19.2")
      let marker = base.appendingPathComponent("scroller-output.txt")
      if let raw = try? String(contentsOf: marker, encoding: .utf8).split(separator: "\n").first,
        raw.hasPrefix("/")
      {
        let folder = URL(fileURLWithPath: String(raw)).resolvingSymlinksInPath()
        if folder.path.hasPrefix(base.resolvingSymlinksInPath().path + "/") {
          urls.append(folder.appendingPathComponent(app))
        }
      }
    }
    if let match = urls.first(where: accepts) { return match }
    if lookup, let match = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle),
      accepts(match), !match.path.contains("/.Trash/")
    {
      return match
    }
    return nil
  }
  func saveFolder(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
    let base = home.appendingPathComponent("Library/Application Support")
    let path = base.appendingPathComponent(support)
    for url in [path, path.deletingLastPathComponent()] where url != base && url.path != base.path {
      var isDirectory: ObjCBool = false
      if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
        isDirectory.boolValue
      {
        return url
      }
    }
    return nil
  }
  func arguments(_ index: Int, edition: Int = 0) -> [String] {
    var args = profiles[index].args
    if key == "offroad", (0...6).contains(edition) { args[1] = String(edition) }
    return args
  }
}

func readGames() throws -> [Game] {
  guard let file = Bundle.main.url(forResource: "games", withExtension: "json") else {
    throw CocoaError(.fileNoSuchFile)
  }
  let games = try JSONDecoder().decode([Game].self, from: Data(contentsOf: file))
  guard games.map(\.key) == ["sws", "lotus", "cave", "offroad"],
    games.allSatisfy({ $0.profiles.count == 3 }),
    games[3].profiles.allSatisfy({ $0.args.count == 3 && $0.args[0] == "--edition-index" })
  else { throw CocoaError(.fileReadCorruptFile) }
  return games
}

// LaunchServices receives separate arguments, never a shell command.
func openGame(
  _ url: URL, arguments: [String], completion: @escaping (NSRunningApplication?, Error?) -> Void
) {
  let config = NSWorkspace.OpenConfiguration()
  config.arguments = arguments
  config.createsNewApplicationInstance = false
  NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: completion)
}

// Local development builds can offer their owner's existing archive to the game's
// first-run importer. Never force a reimport over already initialized game data.
extension Game {
  func launchArguments(
    _ index: Int, edition: Int, destination: URL, original: Bool,
    home: URL = FileManager.default.homeDirectoryForCurrentUser
  ) -> [String] {
    guard !original else { return [] }
    let args = arguments(index, edition: edition)
    guard key == "cave" else { return args }
    let base = home.appendingPathComponent("Library/CodexBuilds/DonPachi-v0.19.2")
      .resolvingSymlinksInPath()
    guard destination.resolvingSymlinksInPath().path.hasPrefix(base.path + "/") else { return args }
    let fm = FileManager.default
    let data = home.appendingPathComponent("Library/Application Support/" + support)
    let zip = base.appendingPathComponent("source/rom/donpachi.zip")
    guard zip.resolvingSymlinksInPath().path == zip.path,
      (try? zip.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
      fm.isReadableFile(atPath: zip.path),
      !["donpachi_usa.dat", "donpachi_jpn.dat"].contains(where: {
        fm.fileExists(atPath: data.appendingPathComponent($0).path)
      })
    else { return args }
    return args + ["--rom", zip.path]
  }
}
