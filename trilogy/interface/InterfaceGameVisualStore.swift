import Foundation

/// A portable visual-preference archive for exactly one game. No renderer
/// state, ROMs, gameplay, or hardware timing is captured. This structural
/// format is neither authenticated nor encrypted.
public struct InterfaceGameVisualArchive: Equatable {
    public enum Failure: Error, Equatable {
        case invalidGameID, invalidArchive, wrongGame, staleStore, corruptStore
    }
    public static let maxBytes=1024*1024
    public let gameID:String
    public let library:InterfaceVisualLibrary
    private struct Wire:Codable {let version:Int;let gameID:String;let library:Data}
    public static func validGameID(_ id:String)->Bool {
        (1...96).contains(id.utf8.count) &&
        id.utf8.allSatisfy{(97...122).contains($0)||(48...57).contains($0)||$0==45} &&
        id.first != "-" && id.last != "-"
    }
    public init(gameID:String,library:InterfaceVisualLibrary)throws {
        guard Self.validGameID(gameID) else{throw Failure.invalidGameID}
        self.gameID=gameID;self.library=library
    }
    public func data()throws->Data {
        let e=JSONEncoder();e.outputFormatting=[.sortedKeys]
        let bytes=try e.encode(Wire(version:1,gameID:gameID,library:library.data()))
        guard bytes.count<=Self.maxBytes else{throw Failure.invalidArchive}
        return bytes
    }
    public static func decode(_ data:Data,expectedGameID:String)throws->Self {
        guard validGameID(expectedGameID) else{throw Failure.invalidGameID}
        guard !data.isEmpty,data.count<=maxBytes,
              let wire=try? JSONDecoder().decode(Wire.self,from:data),
              wire.version==1,validGameID(wire.gameID) else{throw Failure.invalidArchive}
        guard wire.gameID==expectedGameID else{throw Failure.wrongGame}
        guard let library=try? InterfaceVisualLibrary.decode(wire.library) else{throw Failure.invalidArchive}
        return try Self(gameID:wire.gameID,library:library)
    }
}

/// Host-owned, per-title preferences. Call on the serialized UI owner only.
/// Exact snapshots reject stale saves, cross-game writes and corrupted data.
/// UserDefaults is not a filesystem transaction or a multi-process lock.
public final class InterfaceGameVisualStore {
    public struct Snapshot {
        public let archive:InterfaceGameVisualArchive
        fileprivate let owner:UUID
        fileprivate let stored:Data?
    }
    private let owner=UUID()
    private let defaults:UserDefaults
    public init(defaults:UserDefaults){self.defaults=defaults}
    public static func key(for gameID:String)throws->String {
        guard InterfaceGameVisualArchive.validGameID(gameID) else{throw InterfaceGameVisualArchive.Failure.invalidGameID}
        return "InterfaceEngine.VisualLibrary.Game.v1."+gameID
    }
    public func load(gameID:String)throws->Snapshot {
        let key=try Self.key(for:gameID)
        guard let raw=defaults.object(forKey:key) else{
            return Snapshot(archive:try .init(gameID:gameID,library:.init()),owner:owner,stored:nil)
        }
        guard let data=raw as? Data,
              let archive=try? InterfaceGameVisualArchive.decode(data,expectedGameID:gameID)
        else{throw InterfaceGameVisualArchive.Failure.corruptStore}
        return Snapshot(archive:archive,owner:owner,stored:data)
    }
    @discardableResult public func replace(_ archive:InterfaceGameVisualArchive,expected:Snapshot)throws->Snapshot {
        guard expected.owner==owner,archive.gameID==expected.archive.gameID else{
            throw InterfaceGameVisualArchive.Failure.staleStore
        }
        let current=try load(gameID:archive.gameID)
        guard current.stored==expected.stored else{throw InterfaceGameVisualArchive.Failure.staleStore}
        let data=try archive.data()
        defaults.set(data,forKey:try Self.key(for:archive.gameID))
        let verified=try load(gameID:archive.gameID)
        guard verified.stored==data,verified.archive==archive else{throw InterfaceGameVisualArchive.Failure.corruptStore}
        return verified
    }
}
