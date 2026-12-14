import Foundation

public enum InterfaceVisualBrowseMode: String, CaseIterable, Hashable {
    case all, favorites, compare
}

/// Typed identities keep renderer keys distinct from UI actions, even when
/// a catalog uses the full 128-byte ID allowance.
public enum InterfaceVisualControl: Hashable {
    case browse(InterfaceVisualBrowseMode)
    case search, clearSearch
    case option(String), favorite(String)
    case apply, cancel
}

public struct InterfaceVisualControlItem: Equatable, Identifiable {
    public let id: InterfaceVisualControl
    public let enabled: Bool
    fileprivate init(_ id: InterfaceVisualControl, _ enabled: Bool = true) {
        self.id=id; self.enabled=enabled
    }
}

/// A complete immutable UI snapshot. Host owns actual display/persistence.
public struct InterfaceVisualRemoteSnapshot: Equatable {
    public let draft: InterfaceVisualDraft
    public let library: InterfaceVisualLibrary?
    public let mode: InterfaceVisualBrowseMode
    public let query: String
    public let language: InterfaceLanguage
    public let favoriteEditing: Bool
    public let controls: [InterfaceVisualControlItem]

    public init(draft: InterfaceVisualDraft, library: InterfaceVisualLibrary? = nil,
                mode: InterfaceVisualBrowseMode = .all, query: String = "",
                language: InterfaceLanguage = .english, favoriteEditing: Bool = false) {
        self.draft=draft; self.library=library; self.language=language
        self.favoriteEditing=favoriteEditing && library != nil
        var bounded=""
        for character in query.prefix(256) {
            let next=String(character)
            guard next.utf8.count<=1024-bounded.utf8.count else { break }
            bounded.append(character)
        }
        self.query=bounded
        if (mode == .compare && InterfaceVisualComparison(draft:draft)==nil) ||
           (mode == .favorites && library==nil) { self.mode = .all }
        else { self.mode=mode }
        var rows:[InterfaceVisualControlItem]=[.init(.browse(.all))]
        if library != nil { rows.append(.init(.browse(.favorites))) }
        rows.append(.init(.browse(.compare),InterfaceVisualComparison(draft:draft) != nil))
        if self.mode != .compare {
            rows.append(.init(.search))
            rows.append(.init(.clearSearch,!self.query.isEmpty))
            let options=library?.matching(draft.catalog,query:bounded,
                favoritesOnly:self.mode == .favorites,locale:language.locale)
                ?? draft.catalog.matching(bounded,locale:language.locale)
            for option in options {
                rows.append(.init(.option(option.id),option.available))
                if self.favoriteEditing {
                    let favorite=library?.isFavorite(kind:draft.catalog.kind,id:option.id)==true
                    rows.append(.init(.favorite(option.id),option.available || favorite))
                }
            }
        }
        rows.append(.init(.apply,draft.dirty && draft.catalog.option(draft.selectedID)?.available==true))
        rows.append(.init(.cancel))
        controls=rows
    }
    public func control(_ id: InterfaceVisualControl) -> InterfaceVisualControlItem? {
        controls.first { $0.id==id }
    }
    public var comparison: InterfaceVisualComparison? {
        mode == .compare ? InterfaceVisualComparison(draft:draft) : nil
    }
    /// Validate against the same authoritative draft and library before dispatch.
    public func isCurrent(studio: InterfaceVisualStudio, library current: InterfaceVisualLibrary?,
                          host: InterfaceHostSession) -> Bool {
        studio.pending==nil && studio.draft==draft && library==current &&
        host.draft==nil && host.pending==nil &&
        host.canOpen(draft.ticket,feature:.display,actionID:draft.catalog.kind.actionID)
    }
}

public enum InterfaceVisualRemoteAction: Equatable {
    case editSearch
    case select(String)
    case setFavorite(String,Bool)
    case apply, cancel
}

/// Favorite requests carry the desired value, not a delayed toggle.
public struct InterfaceVisualRemoteRequest: Equatable {
    public let action: InterfaceVisualRemoteAction
    public var draftID: UUID { captured.draft.id }
    private let captured: InterfaceVisualRemoteSnapshot
    fileprivate init(_ action: InterfaceVisualRemoteAction,snapshot: InterfaceVisualRemoteSnapshot) {
        self.action=action; captured=snapshot
    }
    public func isCurrent(snapshot: InterfaceVisualRemoteSnapshot,
                          studio: InterfaceVisualStudio, library: InterfaceVisualLibrary?,
                          host: InterfaceHostSession) -> Bool {
        captured==snapshot && snapshot.isCurrent(studio:studio,library:library,host:host)
    }
}

public enum InterfaceVisualRemoteResult: Equatable {
    case none, moved(InterfaceVisualControl), changed, request(InterfaceVisualRemoteRequest)
}

/// Controlled grid for mouse, touch and normalized controller/keyboard input.
/// Local browsing is independent from host selection, persistence or renderer.
public struct InterfaceVisualRemoteNavigator: Equatable {
    public private(set) var snapshot: InterfaceVisualRemoteSnapshot
    public private(set) var columns: Int
    public private(set) var focused: InterfaceVisualControl?
    public init(snapshot: InterfaceVisualRemoteSnapshot, columns: Int = 1) {
        self.snapshot=snapshot; self.columns=Self.bound(columns)
        focused=Self.initial(snapshot,preferred:.option(snapshot.draft.selectedID))
    }
    private static func bound(_ value:Int) -> Int { max(1,min(InterfaceMenuLayout.maxColumns,value)) }
    private static func initial(_ snapshot: InterfaceVisualRemoteSnapshot, preferred: InterfaceVisualControl?) -> InterfaceVisualControl? {
        if let preferred=preferred, snapshot.control(preferred)?.enabled==true { return preferred }
        if snapshot.control(.option(snapshot.draft.selectedID))?.enabled==true { return .option(snapshot.draft.selectedID) }
        return snapshot.controls.first(where: { $0.enabled })?.id
    }
    public mutating func resize(columns:Int) { self.columns=Self.bound(columns) }

    /// Same draft preserves browse mode/query/focus; new draft starts in All.
    public mutating func refresh(draft: InterfaceVisualDraft, library: InterfaceVisualLibrary?,
                                 language: InterfaceLanguage, favoriteEditing: Bool) {
        let same=snapshot.draft.id==draft.id && snapshot.draft.ticket==draft.ticket
        let old=same ? focused : nil
        snapshot = .init(draft:draft,library:library,mode:same ? snapshot.mode : .all,
            query:same ? snapshot.query : "",language:language,favoriteEditing:favoriteEditing)
        focused=Self.initial(snapshot,preferred:old)
    }
    /// Host must revalidate the captured search request after text entry.
    @discardableResult private mutating func setQuery(_ value:String, draftID:UUID) -> Bool {
        guard draftID==snapshot.draft.id, snapshot.mode != .compare else { return false }
        let old=focused
        snapshot = .init(draft:snapshot.draft,library:snapshot.library,mode:snapshot.mode,
            query:value,language:snapshot.language,favoriteEditing:snapshot.favoriteEditing)
        focused=Self.initial(snapshot,preferred:old)
        return true
    }
    @discardableResult public mutating func completeSearch(_ value:String, request:InterfaceVisualRemoteRequest,
        studio:InterfaceVisualStudio, library:InterfaceVisualLibrary?, host:InterfaceHostSession) -> Bool {
        guard request.action == .editSearch,
              request.isCurrent(snapshot:snapshot,studio:studio,library:library,host:host) else { return false }
        return setQuery(value,draftID:request.draftID)
    }
    @discardableResult public mutating func focus(_ id:InterfaceVisualControl) -> Bool {
        guard snapshot.control(id)?.enabled==true else { return false }
        focused=id; return true
    }
    public mutating func activate(_ id:InterfaceVisualControl) -> InterfaceVisualRemoteResult {
        guard focus(id) else { return .none }
        let action:InterfaceVisualRemoteAction
        switch id {
        case .browse(let mode):
            let old=snapshot
            snapshot = .init(draft:old.draft,library:old.library,mode:mode,
                query:old.query,language:old.language,favoriteEditing:old.favoriteEditing)
            focused=Self.initial(snapshot,preferred:id)
            return .changed
        case .clearSearch:
            return setQuery("",draftID:snapshot.draft.id) ? .changed : .none
        case .search: action = .editSearch
        case .option(let key): action = .select(key)
        case .favorite(let key):
            action = .setFavorite(key,!(snapshot.library?.isFavorite(kind:snapshot.draft.catalog.kind,id:key) ?? false))
        case .apply: action = .apply
        case .cancel: action = .cancel
        }
        return .request(.init(action,snapshot:snapshot))
    }
    public mutating func handle(_ command:InterfaceMenuCommand) -> InterfaceVisualRemoteResult {
        if command == .back { return activate(.cancel) }
        guard let id=focused, let index=snapshot.controls.firstIndex(where: { $0.id==id && $0.enabled }) else { return .none }
        if command == .confirm { return activate(id) }
        guard let next=InterfaceGridFocus.move(from:index,enabled:snapshot.controls.map(\.enabled),
                                               columns:columns,command:command) else { return .none }
        let nextID=snapshot.controls[next].id
        focused=nextID; return .moved(nextID)
    }
}
