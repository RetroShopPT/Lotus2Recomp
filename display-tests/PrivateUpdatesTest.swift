import Foundation
import Sparkle

@main
struct PrivateUpdatesTest {
    static func main() throws {
        UltimateSparkleUpdates.selfTest()
        let name = "LotusUpdateTests." + UUID().uuidString
        let settings = UserDefaults(suiteName: name)!
        defer { settings.removePersistentDomain(forName: name) }
        settings.set(true, forKey: "ExperimentalUpdates")
        let updater = UltimateSparkleUpdates(settings: settings)
        precondition(updater.responds(to: #selector(SPUUpdaterDelegate.allowedChannels(for:))))
        precondition(updater.selectedChannels.isEmpty)
        updater.toggleBeta()
        let nextLaunch = UltimateSparkleUpdates(settings: settings)
        precondition(nextLaunch.selectedChannels == ["beta"])
        nextLaunch.toggleBeta()
        precondition(updater.selectedChannels.isEmpty)

        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let feed = folder.appendingPathComponent("appcast.xml")
        precondition(!UltimateSparkleUpdates.hasFeed(in: folder))
        try Data().write(to: feed)
        precondition(!UltimateSparkleUpdates.hasFeed(in: folder))
        try fm.removeItem(at: feed)
        try fm.createDirectory(at: feed, withIntermediateDirectories: false)
        precondition(!UltimateSparkleUpdates.hasFeed(in: folder))
        try fm.removeItem(at: feed)
        let data = folder.appendingPathComponent("fixture.xml")
        try Data("<rss/>".utf8).write(to: data)
        try fm.createSymbolicLink(at: feed, withDestinationURL: data)
        precondition(!UltimateSparkleUpdates.hasFeed(in: folder))
        try fm.removeItem(at: feed)
        try fm.moveItem(at: data, to: feed)
        precondition(UltimateSparkleUpdates.hasFeed(in: folder))
        updater.rememberFolder(folder)
        precondition(nextLaunch.selectedFolder()?.path == folder.path)
        print("PASS: private beta opt-in, persisted selection and feed eligibility")
    }
}
