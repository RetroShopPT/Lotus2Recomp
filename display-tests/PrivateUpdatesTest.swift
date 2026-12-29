import Foundation
import Sparkle

@main
struct PrivateUpdatesTest {
    static func main() throws {
        if CommandLine.arguments.count > 1 {
            var failed = false
            for path in CommandLine.arguments.dropFirst() {
                if let issue = PrivateFeedCheck.issue(in: URL(fileURLWithPath: path, isDirectory: true)) {
                    print("FAIL: \(issue.rawValue)")
                    failed = true
                } else {
                    print("PASS: local catalogue and primary package metadata. Signatures not authenticated.")
                }
            }
            exit(failed ? 1 : 0)
        }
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
        precondition(PrivateFeedCheck.issue(in: folder) == .invalid)
        let signature = Data(repeating: 1, count: 64).base64EncodedString()
        let nameFixture = "Ultimate-Lotus2-Example.zip"
        let archive = folder.appendingPathComponent(nameFixture)
        func writeFeed(_ file: String, key: String = signature) throws {
            let xml = """
            <rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0">
            <channel><item><sparkle:version>42</sparkle:version>
            <enclosure url="\(file)" length="4" sparkle:edSignature="\(key)"/>
            </item></channel></rss>
            """
            try Data(xml.utf8).write(to: feed)
        }
        try writeFeed("https://example.invalid/fixture.zip")
        precondition(PrivateFeedCheck.issue(in: folder) == .wrongArchive)
        try writeFeed(nameFixture, key: "missing")
        precondition(PrivateFeedCheck.issue(in: folder) == .wrongArchive)
        try writeFeed(nameFixture)
        precondition(PrivateFeedCheck.issue(in: folder) == .incomplete)
        try Data(repeating: 0, count: 2).write(to: archive)
        precondition(PrivateFeedCheck.issue(in: folder) == .incomplete)
        try Data(repeating: 0, count: 4).write(to: archive)
        precondition(PrivateFeedCheck.issue(in: folder) == nil)
        try fm.moveItem(at: archive, to: data)
        try fm.createSymbolicLink(at: archive, withDestinationURL: data)
        precondition(PrivateFeedCheck.issue(in: folder) == .incomplete)
        settings.set(folder.path, forKey: "LotusUpdatesFolder")
        precondition(nextLaunch.selectedFolder()?.path == folder.path)
        let other = folder.appendingPathComponent("invalid", isDirectory: true)
        var finished = false
        updater.chooseFolder(other) { issue in
            precondition(Thread.isMainThread && issue == .unavailable)
            precondition(nextLaunch.selectedFolder()?.path == folder.path)
            finished = true
        }
        let deadline = Date().addingTimeInterval(3)
        while !finished && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        precondition(finished && !updater.checkingFolder)
        print("PASS: private beta opt-in, folder preflight, archive metadata, retained selection and asynchronous retry")
    }
}
