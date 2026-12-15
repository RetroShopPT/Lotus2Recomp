import Foundation

/// A host option ID, scoped by catalog kind. Never a guest register or shader.
public struct InterfaceVisualChoice: Hashable, Codable {
    public let kind: InterfaceVisualKind
    public let optionID: String
    public init(kind: InterfaceVisualKind, optionID: String) {
        self.kind=kind; self.optionID=optionID
    }
    fileprivate var valid: Bool { InterfaceVisualCatalog.validOptionID(optionID) }
}
public struct InterfaceVisualProfile: Identifiable, Equatable, Codable {
    public let id: UUID
    public let name: String
    public let choices: [InterfaceVisualChoice]
    fileprivate init(id: UUID = UUID(), name: String, choices: [InterfaceVisualChoice]) {
        self.id=id; self.name=name; self.choices=choices
    }
    fileprivate static func cleanName(_ name: String) -> String? {
        let n=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !n.isEmpty, n.utf8.count<=128,
              n.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { return nil }
        return n
    }
    fileprivate static func nameKey(_ name: String) -> String {
        name.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX"))
    }
    fileprivate var valid: Bool {
        Self.cleanName(name)==name && (1...InterfaceVisualKind.allCases.count).contains(choices.count) &&
        Set(choices.map(\.kind)).count==choices.count && choices.allSatisfy(\.valid)
    }
}

/// Pure, bounded, versioned data for a host-owned visual preference store.
/// No automatic persistence, global UserDefaults, rendering, or guest state.
/// Scope the encoded value to the consuming application's intended user/game.
public struct InterfaceVisualLibrary: Equatable, Codable {
    public enum Failure: Error, Equatable {
        case invalidData, invalidName, duplicateName, invalidCatalog, missingProfile, capacity
    }
    public static let maxFavorites=768, maxProfiles=32, maxEncodedBytes=512*1024
    public private(set) var favorites: [InterfaceVisualChoice]=[]
    public private(set) var profiles: [InterfaceVisualProfile]=[]
    public init() {}

    private enum CodingKeys: String, CodingKey { case version, favorites, profiles }
    public init(from decoder: Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        guard try c.decode(Int.self,forKey:.version)==1 else { throw Failure.invalidData }
        favorites=try c.decode([InterfaceVisualChoice].self,forKey:.favorites)
        profiles=try c.decode([InterfaceVisualProfile].self,forKey:.profiles)
        guard favorites.count<=Self.maxFavorites, Set(favorites).count==favorites.count,
              favorites.allSatisfy(\.valid), profiles.count<=Self.maxProfiles,
              profiles.allSatisfy(\.valid), Set(profiles.map(\.id)).count==profiles.count,
              Set(profiles.map { InterfaceVisualProfile.nameKey($0.name) }).count==profiles.count else {
            throw Failure.invalidData
        }
    }
    public func encode(to encoder: Encoder) throws {
        var c=encoder.container(keyedBy:CodingKeys.self)
        try c.encode(1,forKey:.version); try c.encode(favorites,forKey:.favorites)
        try c.encode(profiles,forKey:.profiles)
    }
    public func data() throws -> Data {
        let e=JSONEncoder(); e.outputFormatting=[.sortedKeys]
        let bytes=try e.encode(self)
        guard bytes.count<=Self.maxEncodedBytes else { throw Failure.capacity }
        return bytes
    }
    public static func decode(_ data: Data) throws -> Self {
        guard data.count<=maxEncodedBytes else { throw Failure.invalidData }
        return try JSONDecoder().decode(Self.self,from:data)
    }
    public func isFavorite(kind: InterfaceVisualKind, id: String) -> Bool {
        favorites.contains(.init(kind:kind,optionID:id))
    }
    /// Adding requires current host support; removing a retained unavailable
    /// favorite is allowed. Old IDs remain stored when a catalog is incomplete.
    @discardableResult public mutating func setFavorite(_ enabled: Bool, id: String,
                                                        catalog: InterfaceVisualCatalog) -> Bool {
        let key=InterfaceVisualChoice(kind:catalog.kind,optionID:id)
        guard key.valid else { return false }
        if !enabled { favorites.removeAll { $0==key }; return true }
        guard catalog.option(id)?.available==true else { return false }
        if favorites.contains(key) { return true }
        guard favorites.count<Self.maxFavorites else { return false }
        favorites.append(key)
        return true
    }
    public func matching(_ catalog: InterfaceVisualCatalog, query: String,
                         favoritesOnly: Bool, locale: Locale = .current) -> [InterfaceVisualOption] {
        let options=catalog.matching(query,locale:locale)
        return favoritesOnly ? options.filter { isFavorite(kind:catalog.kind,id:$0.id) } : options
    }
    private func checkedName(_ proposed: String, excluding id: UUID? = nil) throws -> String {
        guard let name=InterfaceVisualProfile.cleanName(proposed) else { throw Failure.invalidName }
        guard !profiles.contains(where: { $0.id != id && InterfaceVisualProfile.nameKey($0.name)==InterfaceVisualProfile.nameKey(name) })
        else { throw Failure.duplicateName }
        return name
    }
    /// Shared availability for the desktop and controller capture buttons.
    public func canCapture(catalogs: [InterfaceVisualCatalog]) -> Bool {
        profiles.count < Self.maxProfiles && !catalogs.isEmpty &&
        Self.catalogMap(catalogs) != nil &&
        catalogs.allSatisfy { $0.option($0.selectedID)?.available == true }
    }
    /// Capture authoritative selections only. The caller must not substitute
    /// optimistic draft state or claim these IDs capture every display parameter.
    @discardableResult public mutating func capture(name: String,
        catalogs: [InterfaceVisualCatalog], replacing id: UUID? = nil) throws -> UUID {
        let name=try checkedName(name,excluding:id)
        guard let map=Self.catalogMap(catalogs), !map.isEmpty,
              catalogs.allSatisfy({ $0.option($0.selectedID)?.available==true }) else { throw Failure.invalidCatalog }
        let choices=InterfaceVisualKind.allCases.compactMap { kind in
            map[kind].map { InterfaceVisualChoice(kind:kind,optionID:$0.selectedID) }
        }
        if let id=id {
            guard let index=profiles.firstIndex(where:{ $0.id==id }) else { throw Failure.missingProfile }
            profiles[index] = .init(id:id,name:name,choices:choices)
            return id
        }
        guard profiles.count<Self.maxProfiles else { throw Failure.capacity }
        let p=InterfaceVisualProfile(name:name,choices:choices); profiles.append(p); return p.id
    }
    public mutating func rename(_ id: UUID, to proposed: String) throws {
        guard let index=profiles.firstIndex(where:{ $0.id==id }) else { throw Failure.missingProfile }
        let name=try checkedName(proposed,excluding:id)
        profiles[index] = .init(id:id,name:name,choices:profiles[index].choices)
    }
    @discardableResult public mutating func remove(_ id: UUID) -> Bool {
        guard let index=profiles.firstIndex(where:{ $0.id==id }) else { return false }
        profiles.remove(at:index); return true
    }
    public func profile(_ id: UUID) -> InterfaceVisualProfile? { profiles.first { $0.id==id } }
    fileprivate static func catalogMap(_ catalogs: [InterfaceVisualCatalog]) -> [InterfaceVisualKind:InterfaceVisualCatalog]? {
        guard catalogs.count<=InterfaceVisualKind.allCases.count,
              Set(catalogs.map(\.kind)).count==catalogs.count else { return nil }
        return Dictionary(uniqueKeysWithValues:catalogs.map { ($0.kind,$0) })
    }
    /// No partial plan: every stored selection must be present and available.
    /// Empty changes mean the profile is already active. Nil means unsupported.
    public func changes(for id: UUID, catalogs: [InterfaceVisualCatalog]) -> [InterfaceVisualChoice]? {
        guard let p=profile(id), let map=Self.catalogMap(catalogs),
              p.choices.allSatisfy({ map[$0.kind]?.option($0.optionID)?.available==true }) else { return nil }
        return p.choices.filter { map[$0.kind]?.selectedID != $0.optionID }
    }
}

/// Read-only A/B model. Compare current and draft options using static
/// Display Engine previews; no request to switch the actual renderer.
public struct InterfaceVisualComparison: Equatable {
    public let current, proposed: InterfaceVisualOption
    public init?(draft: InterfaceVisualDraft) {
        guard draft.dirty, let a=draft.catalog.option(draft.catalog.selectedID),
              let b=draft.catalog.option(draft.selectedID), b.available else { return nil }
        current=a; proposed=b
    }
}

public struct InterfaceVisualProfileIntent: Equatable {
    public let profileID: UUID
    public let ticket: InterfaceActionTicket
    public let changes: [InterfaceVisualChoice]
    fileprivate let nonce: UUID
}

/// Profile recall is an explicit host transaction, not a series of independent
/// UI writes. Serialize with Quick Settings and the single-catalog studio.
/// The host owns validation, application/rollback and authoritative readback.
public struct InterfaceVisualProfileCoordinator {
    public private(set) var pending: InterfaceVisualProfileIntent?
    private var expected: [InterfaceVisualKind:InterfaceVisualCatalog]?
    private var profile: InterfaceVisualProfile?
    public init() {}
    public mutating func prepare(id: UUID, library: InterfaceVisualLibrary,
        catalogs: [InterfaceVisualCatalog], host: InterfaceHostSession,
        studio: InterfaceVisualStudio) -> InterfaceVisualProfileIntent? {
        guard pending==nil, host.draft==nil, host.pending==nil, studio.draft==nil, studio.pending==nil,
              let snapshot=InterfaceVisualLibrary.catalogMap(catalogs), let p=library.profile(id),
              let changes=library.changes(for:id,catalogs:catalogs), !changes.isEmpty,
              let ticket=host.actionTicket(for:.display,actionID:"display.visual.profile.apply") else { return nil }
        let intent=InterfaceVisualProfileIntent(profileID:id,ticket:ticket,changes:changes,nonce:UUID())
        expected=snapshot; profile=p; pending=intent; return intent
    }
    public func isCurrent(_ intent: InterfaceVisualProfileIntent, library: InterfaceVisualLibrary,
        catalogs: [InterfaceVisualCatalog], host: InterfaceHostSession, studio: InterfaceVisualStudio) -> Bool {
        pending==intent && profile==library.profile(intent.profileID) &&
        expected==InterfaceVisualLibrary.catalogMap(catalogs) &&
        host.draft==nil && host.pending==nil && studio.draft==nil && studio.pending==nil &&
        host.canOpen(intent.ticket,feature:.display,actionID:"display.visual.profile.apply") &&
        library.changes(for:intent.profileID,catalogs:catalogs)==intent.changes
    }
    @discardableResult public mutating func finish(_ intent: InterfaceVisualProfileIntent) -> Bool {
        guard pending==intent else { return false }
        self=Self(); return true
    }
    /// Invalidate only after reconciling any side effects that have begun.
    public mutating func invalidate() { self=Self() }
}
