import Foundation

// Game adapter. Deliberately excludes ROMs, ADFs, guest RAM, media, security
// bookmarks, updater preferences, tokens and arbitrary UserDefaults keys.
struct LotusSettingsBackup: Codable, Equatable {
    static let gameID="ultimate-lotus-2"
    let schema:Int
    var configuration:AmigaGameConfiguration
    var controllers:AmigaControllerProfiles
    var theme:InterfaceTheme
    var saga:Data
    var controllerNavigation:Bool
    static var folder:URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Ultimate Lotus 2 Recomp/Backups/Qualification-IE11-Visual",isDirectory:true)
    }
    static func capture(configuration:AmigaGameConfiguration,controllers:AmigaControllerProfiles,defaults:UserDefaults)throws->Self {
        var c=configuration;c.normalize();var p=controllers;p.normalize()
        return .init(schema:1,configuration:c,controllers:p,theme:InterfaceTheme.load(defaults,fallback:.motorsport),saga:try SagaProfileArchive.load(from:defaults).encodeArchive(),controllerNavigation:defaults.bool(forKey:"InterfaceEngine.ControllerNavigation.v1"))
    }
    static func load(_ data:Data)throws->Self {
        var b=try BackupEngine.decode(Self.self,data:data,game:gameID)
        guard b.schema==1 else{throw BackupEngine.Failure.incompatible}
        b.configuration.normalize();b.controllers.normalize();b.saga=try SagaProfileArchive.decodeArchive(b.saga).encodeArchive()
        return b
    }
    func archive(build:String)throws->Data {try BackupEngine.encode(self,game:Self.gameID,build:build)}
    // Validation/encoding completes before mutating preferences. Caller must
    // write a verified pre-restore backup first; CPU/timing changes need relaunch.
    func restore(to defaults:UserDefaults)throws {
        let b=try Self.load(archive(build:"restore-validation"))
        let configData=try JSONEncoder().encode(b.configuration),profileData=try JSONEncoder().encode(b.controllers)
        guard configData.count<=BackupEngine.maxPayload,profileData.count<2_000_000 else{throw BackupEngine.Failure.size}
        defaults.set(configData,forKey:"AmigaGameConfiguration.v1")
        defaults.set(profileData,forKey:"AmigaControllerProfiles.v2")
        b.theme.save(defaults);defaults.set(b.saga,forKey:SagaProfileArchive.defaultsKey)
        defaults.set(b.controllerNavigation,forKey:"InterfaceEngine.ControllerNavigation.v1")
    }
    static func selfTest()throws {
        let fm=FileManager.default,dir=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        let suite="LotusBackupTest."+UUID().uuidString,d=UserDefaults(suiteName:suite)!
        defer{try? fm.removeItem(at:dir);d.removePersistentDomain(forName:suite)}
        d.set("unrelated",forKey:"UnrelatedSecret");d.set(false,forKey:"CheckSourceUpdates")
        InterfaceTheme.classic.save(d);d.set(true,forKey:"InterfaceEngine.ControllerNavigation.v1")
        var c=AmigaGameConfiguration();c.volume=0.73;c.swapPorts=true;c.selectVideo(.enhanced)
        var p=AmigaControllerProfiles();p.models["Test device"]=AmigaControllerProfile()
        let original=try capture(configuration:c,controllers:p,defaults:d)
        let data=try original.archive(build:"test"),other=try original.archive(build:"test")
        let decoded=try load(data);precondition(decoded==original)
        let first=try BackupEngine.save(data,game:gameID,folder:dir),second=try BackupEngine.save(other,game:gameID,folder:dir)
        precondition(first != second);let read=try BackupEngine.read(first);precondition(read==data)
        let hash=try BackupEngine.inspect(data,game:gameID).sha256;precondition(BackupEngine.latestDigest(folder:dir,game:gameID)==hash)
        func reject(_ action:()throws->Void){do{try action();preconditionFailure("bad backup accepted")}catch{}}
        reject{_ = try BackupEngine.inspect(data,game:"different-game")}
        reject{_ = try load(Data(data.prefix(12)))}
        reject{_ = try load(Data(repeating:0,count:BackupEngine.maxFile+1))}
        var json=try JSONSerialization.jsonObject(with:data) as! [String:Any];json["sha256"] = String(repeating:"0",count:64)
        let damaged=try JSONSerialization.data(withJSONObject:json);reject{_ = try load(damaged)}
        json["format"]=2;let future=try JSONSerialization.data(withJSONObject:json);reject{_ = try load(future)}
        var bad=original;bad.saga=Data([255]);let badData=try bad.archive(build:"test");reject{_ = try load(badData)}
        let link=dir.appendingPathComponent("link.lotusbackup");try fm.createSymbolicLink(at:link,withDestinationURL:first);reject{_ = try BackupEngine.read(link)}
        reject{_ = try BackupEngine.read(dir)}
        AmigaGameConfiguration().save(d);AmigaControllerProfiles().save(d);InterfaceTheme.motorsport.save(d)
        try decoded.restore(to:d)
        precondition(AmigaGameConfiguration.load(d)==original.configuration && AmigaControllerProfiles.load(d)==original.controllers && InterfaceTheme.load(d) == .classic)
        precondition(d.string(forKey:"UnrelatedSecret")=="unrelated" && !d.bool(forKey:"CheckSourceUpdates"))
        precondition(d.bool(forKey:"InterfaceEngine.ControllerNavigation.v1"))
        print("PASS: Save Studio settings envelope, round-trip, integrity, bounds, independent filenames, incompatible schema, symlink rejection and unrelated preferences preserved")
    }
}
