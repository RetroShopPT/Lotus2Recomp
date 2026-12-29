#if LOTUS_SPARKLE
import Cocoa
import Network
import Sparkle

// Sparkle only accepts HTTP(S) archive URLs. A random loopback route exposes
// signed update assets from the user's selected, locally synced private folder.
// No file listing, arbitrary paths, upload, external binding or public shares.
final class PrivateUpdateServer {
    private let folder:URL,listener:NWListener,token=UUID().uuidString.lowercased()
    private let queue=DispatchQueue(label:"lotus.private-update-feed")
    private var connections=[UUID:NWConnection]()
    private var onReady:((URL?)->Void)?
    init(folder:URL,ready:@escaping(URL?)->Void) throws {
        self.folder=folder.resolvingSymlinksInPath();onReady=ready
        let p=NWParameters.tcp
        p.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:.any)
        listener=try NWListener(using:p)
        listener.stateUpdateHandler={[weak self] state in
            guard let self=self else{return}
            switch state{
            case .ready:
                guard let port=self.listener.port else{return}
                let cb=self.onReady;self.onReady=nil
                let url=URL(string:"http://127.0.0.1:\(port.rawValue)/\(self.token)/appcast.xml")
                DispatchQueue.main.async{cb?(url)}
            case .failed:
                let cb=self.onReady;self.onReady=nil
                DispatchQueue.main.async{cb?(nil)}
                self.listener.cancel()
            default:break
            }
        }
        listener.newConnectionHandler={[weak self] c in
            guard let self=self,self.connections.count<8 else{c.cancel();return}
            let id=UUID();self.connections[id]=c
            c.stateUpdateHandler={[weak self] state in
                switch state{case .failed,.cancelled:self?.connections[id]=nil;default:break}
            }
            c.start(queue:self.queue)
            self.receive(c,Data())
            self.queue.asyncAfter(deadline:.now()+60){[weak self] in self?.connections[id]?.cancel()}
        }
        listener.start(queue:queue)
    }
    deinit{listener.cancel()}
    private func receive(_ c:NWConnection,_ accumulated:Data){
        c.receive(minimumIncompleteLength:1,maximumLength:8192){[weak self] chunk,_,finished,error in
            guard let self=self,error==nil else{c.cancel();return}
            var data=accumulated;data.append(chunk ?? Data())
            guard data.count<=8192 else{self.respond(c,400,Data(),false);return}
            if let end=data.range(of:Data("\r\n\r\n".utf8)){
                guard let request=String(data:data[..<end.lowerBound],encoding:.utf8),
                      let line=request.components(separatedBy:"\r\n").first else{self.respond(c,400,Data(),false);return}
                let words=line.split(separator:" ")
                guard words.count==3,words[0]=="GET"||words[0]=="HEAD",
                      words[2]=="HTTP/1.1"||words[2]=="HTTP/1.0" else{self.respond(c,400,Data(),false);return}
                let head=words[0]=="HEAD"
                // URLSession sends an origin-form request path.
                let prefix="/"+self.token+"/"
                let target=String(words[1])
                guard target.hasPrefix(prefix) else{self.respond(c,404,Data(),head);return}
                let file=String(target.dropFirst(prefix.count))
                guard Self.allowed(file) else{self.respond(c,404,Data(),head);return}
                let url=self.folder.appendingPathComponent(file)
                guard let values=try? url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]),
                      values.isRegularFile==true,values.isSymbolicLink != true,
                      let size=values.fileSize,size>0,size<=128*1024*1024,
                      let body=try? Data(contentsOf:url),body.count==size else{self.respond(c,404,Data(),head);return}
                self.respond(c,200,body,head,xml:file=="appcast.xml")
            }else if finished{c.cancel()}else{self.receive(c,data)}
        }
    }
    static func allowed(_ name:String)->Bool {
        if name=="appcast.xml"{return true}
        guard name.count<=100,name.hasPrefix("Ultimate-Lotus2-"),name.hasSuffix(".zip")||name.hasSuffix(".delta") else{return false}
        return name.utf8.allSatisfy{(48...57).contains($0)||(65...90).contains($0)||(97...122).contains($0)||$0==45||$0==46}
    }
    private func respond(_ c:NWConnection,_ status:Int,_ body:Data,_ head:Bool,xml:Bool=false){
        let reason=status==200 ? "OK":status==404 ? "Not Found":"Bad Request"
        let type=xml ? "application/xml":"application/octet-stream"
        var response=Data("HTTP/1.1 \(status) \(reason)\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".utf8)
        if !head{response.append(body)}
        c.send(content:response,completion:.contentProcessed{_ in c.cancel()})
    }
}
// Manual folder selection only. Read the small feed off the UI thread, then
// inspect archive metadata without downloading or unpacking the game.
enum PrivateFeedIssue: String, Error {
    case unavailable = "Choose the folder containing appcast.xml. Make that file available offline and try again."
    case invalid = "The catalogue could not be read as a Lotus update feed. Wait for synchronization or select the original folder."
    case wrongArchive = "The catalogue must reference a local Ultimate Lotus 2 update with a signature and file size. Select the complete Lotus updates folder."
    case incomplete = "An update package is missing or still syncing. Make the whole folder available offline, wait for synchronization and retry."
    case connection = "The local updater could not start. Wait a moment and select the folder again."
}

enum PrivateFeedCheck {
    static func issue(in folder: URL) -> PrivateFeedIssue? {
        let file = folder.appendingPathComponent("appcast.xml")
        guard UltimateSparkleUpdates.hasFeed(in: folder),
              let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return .unavailable }
        guard let text = String(data: data, encoding: .utf8), !text.contains("<!DOCTYPE"),
              let doc = try? XMLDocument(data: data, options: .nodeLoadExternalEntitiesNever),
              let rss = doc.rootElement(), rss.name == "rss",
              let channel = rss.elements(forName: "channel").first else { return .invalid }
        let items = channel.elements(forName: "item")
        guard !items.isEmpty else { return .invalid }
        for item in items {
            guard let archive = item.elements(forName: "enclosure").first,
                  let name = archive.attribute(forName: "url")?.stringValue,
                  name != "appcast.xml", PrivateUpdateServer.allowed(name),
                  let length = archive.attribute(forName: "length")?.stringValue,
                  let bytes = Int(length), bytes > 0, bytes <= 128 * 1024 * 1024,
                  let signature = archive.attribute(forLocalName: "edSignature",
                      uri: "http://www.andymatuschak.org/xml-namespaces/sparkle")?.stringValue,
                  Data(base64Encoded: signature)?.count == 64 else { return .wrongArchive }
            let url = folder.appendingPathComponent(name)
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                  values.isRegularFile == true, values.isSymbolicLink != true,
                  values.fileSize == bytes else { return .incomplete }
        }
        // Sparkle itself must authenticate the feed and payload.
        return nil
    }
}

final class UltimateSparkleUpdates:NSObject,SPUUpdaterDelegate,SPUStandardUserDriverDelegate {
    private let settings:UserDefaults
    private var server:PrivateUpdateServer?
    private var url:URL?
    private var controller:SPUStandardUpdaterController?
    private var probe=false,installTest=false
    var deferred=false
    var notice:((String?)->Void)?
    var supportsGentleScheduledUpdateReminders:Bool{true}
    var active:Bool {controller != nil}
    var canCheck:Bool {controller?.updater.canCheckForUpdates ?? false}
    var automatic:Bool {controller?.updater.automaticallyChecksForUpdates ?? (settings.object(forKey:"CheckSourceUpdates") as? Bool ?? true)}
    var downloads:Bool {controller?.updater.automaticallyDownloadsUpdates ?? true}
    // A dormant legacy setting must never silently enroll someone.
    private static let betaKey = "LotusPrivateBetaOptIn"
    var betaEnabled: Bool { settings.bool(forKey: Self.betaKey) }
    var selectedChannels: Set<String> { betaEnabled ? ["beta"] : [] }
    init(settings:UserDefaults){self.settings=settings}
    static func defaultFolder()->URL?{
        let fm=FileManager.default
        let root=fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/CloudStorage",isDirectory:true)
        let relative="O meu disco/Jogos e Recomps/Arquivo/Recomps/Compilações/Ultimate Lotus 2 — investigação Amiga ARM64/Updates-Progressive"
        return (try? fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil))?
            .filter{$0.lastPathComponent.hasPrefix("GoogleDrive-")}
            .map{$0.appendingPathComponent(relative,isDirectory:true)}
            .first { hasFeed(in: $0) }
    }
    static func hasFeed(in folder: URL) -> Bool {
        let file = folder.appendingPathComponent("appcast.xml")
        guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              values.isRegularFile == true, values.isSymbolicLink != true,
              let count = values.fileSize else { return false }
        return count > 0 && count <= 128 * 1024 * 1024
    }
    func selectedFolder()->URL?{
        if let path=settings.string(forKey:"LotusUpdatesFolder"){
            let folder=URL(fileURLWithPath:path,isDirectory:true)
            if Self.hasFeed(in: folder){return folder}
        }
        return Self.defaultFolder()
    }
    private(set) var checkingFolder = false
    func chooseFolder(_ folder: URL, ready: @escaping (PrivateFeedIssue?) -> Void) {
        guard !checkingFolder, server == nil || active else { ready(.connection); return }
        checkingFolder = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let issue = PrivateFeedCheck.issue(in: folder)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if let issue = issue {
                    self.checkingFolder = false
                    ready(issue)
                    return
                }
                let finish: (Bool) -> Void = { [weak self] ok in
                    guard let self = self else { return }
                    self.checkingFolder = false
                    if ok { self.settings.set(folder.path, forKey: "LotusUpdatesFolder") }
                    ready(ok ? nil : .connection)
                }
                // Do not change the feed beneath a running Sparkle session.
                if self.active { finish(true) }
                else { self.start(folder: folder, ready: finish) }
            }
        }
    }
    func start(folder:URL?,probe:Bool=false,installTest:Bool=false,ready:@escaping(Bool)->Void){
        guard controller==nil,server==nil else{ready(active);return}
        self.probe=probe;self.installTest=installTest
        guard let folder=folder,Self.hasFeed(in: folder) else{ready(false);return}
        do{
            server=try PrivateUpdateServer(folder:folder){[weak self] url in
                guard let self = self else { ready(false); return }
                guard let url = url else {
                    // Release the failed listener so a manual retry can start.
                    self.server = nil
                    ready(false)
                    return
                }
                self.url=url
                let c=SPUStandardUpdaterController(startingUpdater:false,updaterDelegate:self,userDriverDelegate:self)
                self.controller=c
                c.startUpdater()
                if probe{c.updater.checkForUpdateInformation()}
                else if installTest{
                    c.updater.automaticallyChecksForUpdates=true
                    c.updater.automaticallyDownloadsUpdates=true
                    c.updater.checkForUpdatesInBackground()
                }
                ready(true)
            }
        }catch{ready(false)}
    }
    func check(){if canCheck{controller?.checkForUpdates(nil)}}
    func toggleAutomatic(){if let u=controller?.updater{u.automaticallyChecksForUpdates = !u.automaticallyChecksForUpdates}}
    func toggleDownloads(){if let u=controller?.updater{u.automaticallyDownloadsUpdates = !u.automaticallyDownloadsUpdates}}
    func toggleBeta() {
        settings.set(!betaEnabled, forKey: Self.betaKey)
        controller?.updater.resetUpdateCycleAfterShortDelay()
    }
    func resumeChecks(){if !deferred{controller?.updater.resetUpdateCycleAfterShortDelay()}}
    func feedURLString(for updater:SPUUpdater)->String? {url?.absoluteString}
    func allowedChannels(for updater: SPUUpdater) -> Set<String> { selectedChannels }
    // Background checks and downloads can proceed while playing; only
    // presentation of a scheduled update is deferred in fullscreen.
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update:SUAppcastItem,andInImmediateFocus immediateFocus:Bool)->Bool{!deferred}
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate:Bool,forUpdate update:SUAppcastItem,state:SPUUserUpdateState){
        if !handleShowingUpdate{notice?(update.displayVersionString)}
    }
    func standardUserDriverWillFinishUpdateSession(){notice?(nil)}
    func standardUserDriverDidReceiveUserAttention(forUpdate update:SUAppcastItem){notice?(nil)}
    func updater(_ updater:SPUUpdater,didFindValidUpdate item:SUAppcastItem){
        if probe{print("SPARKLE_FOUND \(item.versionString)");fflush(stdout);exit(0)}
    }
    func updaterDidNotFindUpdate(_ updater:SPUUpdater,error:Error){
        if probe{print("SPARKLE_NO_UPDATE \(error.localizedDescription)");fflush(stdout);exit(0)}
        if installTest{print("SPARKLE_INSTALL_TEST_NO_UPDATE");fflush(stdout);exit(9)}
    }
    func updater(_ updater:SPUUpdater,didAbortWithError error:Error){
        if probe || installTest{print("SPARKLE_ERROR \(error)");fflush(stdout);exit(9)}
    }
    func updater(_ updater:SPUUpdater,willInstallUpdateOnQuit item:SUAppcastItem,immediateInstallationBlock: @escaping ()->Void)->Bool{
        // Keep verified downloads pending until normal quit; never stop a race.
        notice?(item.displayVersionString)
        if installTest{print("SPARKLE_INSTALL_ON_QUIT \(item.versionString)");fflush(stdout);DispatchQueue.main.async{NSApp.terminate(nil)}}
        return true
    }
    static func selfTest(){
        precondition(PrivateUpdateServer.allowed("appcast.xml"))
        precondition(PrivateUpdateServer.allowed("Ultimate-Lotus2-0.23.zip"))
        for bad in ["reference.adf","../appcast.xml","Ultimate-Lotus2-../a.zip","Ultimate-Lotus2-%2f.zip","secret.zip","appcast.xml?x"]{
            precondition(!PrivateUpdateServer.allowed(bad))
        }
        print("PASS: private update HTTP path allowlist")
    }
}
#endif
