import Foundation
import CryptoKit

// Versioned private backup envelope. Integrity detects accidental corruption;
// it is not authentication or encryption. Payloads are never game snapshots.
enum BackupEngine {
    enum Failure: LocalizedError {
        case size, format, checksum, incompatible, unsafeFile, invalidSettings
        var errorDescription: String? {
            switch self {
            case .size:return "Backup exceeds its size limit."
            case .format:return "Invalid backup format."
            case .checksum:return "Backup integrity check failed."
            case .incompatible:return "Backup belongs to a different game or schema."
            case .unsafeFile:return "Backup is not a regular file."
            case .invalidSettings:return "Invalid saved settings; no changes were applied."
            }
        }
    }
    static let maxPayload=4*1024*1024, maxFile=6*1024*1024
    struct Envelope: Codable {
        let format: Int
        let game: String
        let kind: String
        let created: Date
        let build: String
        let payload: Data
        let sha256: String
    }
    static func digest(_ data:Data)->String {SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()}
    static func encode<T:Encodable>(_ payload:T,game:String,build:String,now:Date=Date())throws->Data {
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        let body=try encoder.encode(payload)
        guard !body.isEmpty,body.count<=maxPayload else{throw Failure.size}
        let e=Envelope(format:1,game:game,kind:"settings",created:now,build:build,payload:body,sha256:digest(body))
        let out=try encoder.encode(e);guard out.count<=maxFile else{throw Failure.size};return out
    }
    static func inspect(_ data:Data,game:String)throws->Envelope {
        guard !data.isEmpty,data.count<=maxFile else{throw Failure.size}
        let e:Envelope
        do{e=try JSONDecoder().decode(Envelope.self,from:data)}catch{throw Failure.format}
        guard e.format==1,e.game==game,e.kind=="settings" else{throw Failure.incompatible}
        guard !e.payload.isEmpty,e.payload.count<=maxPayload,e.build.utf8.count<=256,e.created.timeIntervalSinceReferenceDate.isFinite else{throw Failure.format}
        guard digest(e.payload)==e.sha256 else{throw Failure.checksum}
        return e
    }
    static func decode<T:Decodable>(_ type:T.Type,data:Data,game:String)throws->T {
        let e=try inspect(data,game:game)
        do{return try JSONDecoder().decode(type,from:e.payload)}catch{throw Failure.invalidSettings}
    }
    static func read(_ url:URL)throws->Data {
        guard url.isFileURL else{throw Failure.unsafeFile}
        let r=try url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard r.isRegularFile==true,r.isSymbolicLink != true else{throw Failure.unsafeFile}
        guard let n=r.fileSize,n>0,n<=maxFile else{throw Failure.size}
        // Bounded read even if another process enlarges the file.
        let h=try FileHandle(forReadingFrom:url);defer{try? h.close()}
        let data=try h.read(upToCount:maxFile+1) ?? Data()
        guard !data.isEmpty,data.count<=maxFile else{throw Failure.size};return data
    }
    static func save(_ data:Data,game:String,folder:URL)throws->URL {
        _=try inspect(data,game:game)
        let fm=FileManager.default
        try fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let r=try folder.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey]);guard r.isDirectory==true,r.isSymbolicLink != true else{throw Failure.unsafeFile}
        let stamp=ISO8601DateFormatter().string(from:Date()).replacingOccurrences(of:":",with:"-")
        let dest=folder.appendingPathComponent("Settings-"+stamp+"-"+UUID().uuidString+".lotusbackup")
        // A unique name ensures no existing backup is overwritten.
        try data.write(to:dest,options:[.atomic]);try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:dest.path)
        guard try read(dest)==data else{throw Failure.checksum};return dest
    }
    // Only compare against bounded recent files. Never delete or overwrite a backup.
    static func latestDigest(folder:URL,game:String)->String? {
        let fm=FileManager.default
        let files=(try? fm.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.contentModificationDateKey,.isRegularFileKey,.isSymbolicLinkKey],options:[.skipsHiddenFiles])) ?? []
        let candidates=files.filter{$0.pathExtension=="lotusbackup"}.compactMap{url -> (URL,Date)? in
            guard let r=try? url.resourceValues(forKeys:[.contentModificationDateKey,.isRegularFileKey,.isSymbolicLinkKey]),r.isRegularFile==true,r.isSymbolicLink != true else{return nil}
            return (url,r.contentModificationDate ?? .distantPast)
        }.sorted{$0.1>$1.1}.prefix(8)
        for (u,_) in candidates{if let data=try? read(u),let e=try? inspect(data,game:game){return e.sha256}}
        return nil
    }
}
