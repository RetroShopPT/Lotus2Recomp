import Foundation
import CryptoKit

// Game data is user-supplied, never a public update asset.
enum PrivateGameData {
    static let digest="82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06"
    static var folder:URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Ultimate Lotus 2 Recomp",isDirectory:true)
    }
    static func valid(_ data:Data)->Bool {
        data.count==901120 && SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()==digest
    }
    static func valid(_ url:URL)->Bool {
        guard let size=try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize,size==901120,
              let data=try? Data(contentsOf:url) else{return false}
        return valid(data)
    }
    static func stored(in folder:URL)->URL {folder.appendingPathComponent("reference.adf")}
    static func resolve(bundled:URL?,folder:URL=folder,persist:Bool=true)->URL? {
        let local=stored(in:folder)
        if valid(local){return local}
        guard let bundled=bundled,valid(bundled) else{return nil}
        if persist {
            // Never replace an unrelated file. The validated bundled copy remains usable.
            do {
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
                if !FileManager.default.fileExists(atPath:local.path){
                    let data=try Data(contentsOf:bundled)
                    guard valid(data) else{return nil}
                    let temporary=folder.appendingPathComponent(UUID().uuidString)
                    defer{try? FileManager.default.removeItem(at:temporary)}
                    try data.write(to:temporary,options:.withoutOverwriting)
                    try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:temporary.path)
                    try FileManager.default.moveItem(at:temporary,to:local)
                }
                if valid(local){return local}
            }catch{}
        }
        return bundled
    }
    static func selfTest(){
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer{try? FileManager.default.removeItem(at:folder)}
        precondition(resolve(bundled:nil,folder:folder)==nil)
        precondition(!valid(Data(repeating:0,count:901120)))
        precondition(!valid(Data()))
        print("PASS: missing/invalid private game data rejected")
    }
}
