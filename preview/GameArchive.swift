import Foundation

// Private, user-supplied scans. Never shipped in the public source or app.
enum LotusArchiveItem: Int, CaseIterable {
    case manual, front, back
    var title: String {
        switch self { case .manual:return "Original manual"; case .front:return "Front cover"; case .back:return "Back cover" }
    }
    var stem: String {
        switch self { case .manual:return "manual"; case .front:return "front-cover"; case .back:return "back-cover" }
    }
    var source: URL {
        switch self {
        case .manual:return URL(string:"https://openretro.org/amiga/lotus-turbo-challenge-2/docs")!
        case .front:return URL(string:"https://www.mobygames.com/game/11715/lotus-turbo-challenge-2/cover/group-23068/cover-58911/")!
        case .back:return URL(string:"https://www.mobygames.com/game/11715/lotus-turbo-challenge-2/cover/group-23068/cover-58912/")!
        }
    }
    var extensions:[String] { self == .manual ? ["pdf"]:["png","jpg"] }
    var maxBytes:Int { self == .manual ? 64*1024*1024:16*1024*1024 }
    // Reject extension spoofing. Image decode / PDF parser checks follow in UI.
    func format(_ data:Data)->String? {
        guard !data.isEmpty,data.count<=maxBytes else{return nil}
        if self == .manual {return data.starts(with:[0x25,0x50,0x44,0x46,0x2d]) ? "pdf":nil}
        if data.starts(with:[0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a]) {return "png"}
        if data.starts(with:[0xff,0xd8,0xff]) {return "jpg"}
        return nil
    }
}
struct LotusGameArchive {
    let folder:URL
    static var privateFolder:URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Ultimate Lotus 2 Recomp/Game Archive",isDirectory:true)
    }
    init(folder:URL=Self.privateFolder){self.folder=folder}
    func local(_ item:LotusArchiveItem)->URL? {
        let fm=FileManager.default
        return item.extensions.compactMap{ext -> (URL,Date)? in
            let u=folder.appendingPathComponent(item.stem).appendingPathExtension(ext)
            guard let v=try? u.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey,.contentModificationDateKey]),
                  v.isRegularFile==true,v.isSymbolicLink != true,let n=v.fileSize,n>0,n<=item.maxBytes,fm.isReadableFile(atPath:u.path) else{return nil}
            return (u,v.contentModificationDate ?? .distantPast)
        }.sorted{$0.1>$1.1}.first?.0
    }
    enum ArchiveError:Error {case unsupportedFile,tooLarge,notRegularFile}
    func read(_ source:URL,item:LotusArchiveItem)throws->Data {
        let v=try source.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey])
        guard v.isRegularFile==true else{throw ArchiveError.notRegularFile}
        guard let n=v.fileSize,n>0,n<=item.maxBytes else{throw ArchiveError.tooLarge}
        let data=try Data(contentsOf:source)
        guard item.format(data) != nil else{throw ArchiveError.unsupportedFile}
        return data
    }
    @discardableResult func store(_ data:Data,item:LotusArchiveItem)throws->URL {
        guard let ext=item.format(data) else{throw ArchiveError.unsupportedFile}
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let dest=folder.appendingPathComponent(item.stem).appendingPathExtension(ext)
        try data.write(to:dest,options:.atomic)
        return dest
    }
    static func selfTest()throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        defer{try? FileManager.default.removeItem(at:dir)}
        let a=Self(folder:dir),pdf=Data("%PDF-1.7\nfixture".utf8),png=Data([0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a]),jpg=Data([0xff,0xd8,0xff,0xe0])
        precondition(LotusArchiveItem.allCases.allSatisfy{a.local($0)==nil && $0.source.scheme=="https"})
        precondition(LotusArchiveItem.manual.format(pdf)=="pdf" && LotusArchiveItem.front.format(pdf)==nil)
        precondition(LotusArchiveItem.back.format(jpg)=="jpg" && LotusArchiveItem.front.format(png)=="png")
        precondition(LotusArchiveItem.manual.format(png)==nil && LotusArchiveItem.back.format(Data())==nil)
        do {try a.store(pdf,item:.front);preconditionFailure("accepted wrong content")}catch ArchiveError.unsupportedFile{}
        for (item,data) in [(LotusArchiveItem.manual,pdf),(.front,png),(.back,jpg)] {
            let dest=try a.store(data,item:item)
            precondition(a.local(item)==dest)
            let copied=try a.read(dest,item:item);precondition(copied==data)
        }
        precondition(LotusArchiveItem.front.format(Data(repeating:0,count:LotusArchiveItem.front.maxBytes+1))==nil)
        print("PASS: Game Archive private storage, missing files, format/size guards, exact bytes and separate cover/manual slots")
    }
}
