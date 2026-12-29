import AppKit

struct Preset: Decodable {
  let label, symbol, detail: String
  let args: [String]
}

struct Game: Decodable {
  let key, name, bundle, app, support: String
  let profiles: [Preset]
  var accent: Int { 0xff8a66 }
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
    return profiles[index].args
  }
}

func readGame() throws -> Game {
  guard let file = Bundle.main.url(forResource: "game", withExtension: "json") else {
    throw CocoaError(.fileNoSuchFile)
  }
  let game = try JSONDecoder().decode(Game.self, from: Data(contentsOf: file))
  guard game.bundle == "com.retroshoppt.ultimatelotus2.progressive", game.key == "lotus",
    game.profiles.count == 3
  else { throw CocoaError(.fileReadCorruptFile) }
  return game
}

// LaunchServices receives separate arguments, never a shell command.
func openGame(
  _ url: URL, arguments: [String], activate: Bool = true,
  completion: @escaping (NSRunningApplication?, Error?) -> Void
) {
  let config = NSWorkspace.OpenConfiguration()
  config.arguments = arguments
  config.activates = activate
  config.createsNewApplicationInstance = false
  NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: completion)
}

extension Game {
  func launchArguments(
    _ index: Int, edition: Int, destination: URL, original: Bool,
    home: URL = FileManager.default.homeDirectoryForCurrentUser
  ) -> [String] {
    guard !original else { return [] }
    return arguments(index, edition: edition)
  }
}
