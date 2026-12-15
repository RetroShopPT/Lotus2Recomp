import Foundation

/// Host menu identifiers, never guest MMIO, timing or video-mode values.
public struct InterfaceMenuItem: Equatable, Identifiable {
    public let id, title, detail: String
    public let enabled: Bool
    public init(id: String, title: String, detail: String = "", enabled: Bool = true) {
        self.id=id; self.title=title; self.detail=detail; self.enabled=enabled
    }
    fileprivate var valid: Bool {
        (1...128).contains(id.utf8.count) && id.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0==45 || $0==46 || $0==95
        } && !title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
            title.utf8.count<=256 && detail.utf8.count<=1280
    }
}

/// A distinct page instance and the host revision to which its routes belong.
/// The host generates a new page ID when opening a page. An item ID must not
/// be reused for a different action within the same page instance.
public struct InterfaceMenuScope: Equatable {
    public let pageID: UUID
    public let session: InterfaceSessionToken
    public let revision: UUID
    public init(pageID: UUID = UUID(), session: InterfaceSessionToken, revision: UUID) {
        self.pageID=pageID; self.session=session; self.revision=revision
    }
    public func isCurrent(host: InterfaceHostSession) -> Bool {
        host.token==session && host.revision==revision
    }
}

public struct InterfaceMenuSnapshot: Equatable {
    public enum Failure: Error { case invalidItems }
    public let scope: InterfaceMenuScope
    public let items: [InterfaceMenuItem]
    public init(scope: InterfaceMenuScope, items: [InterfaceMenuItem]) throws {
        guard items.count<=512, items.allSatisfy(\.valid),
              Set(items.map(\.id)).count==items.count else { throw Failure.invalidItems }
        self.scope=scope; self.items=items
    }
    public func item(_ id: String) -> InterfaceMenuItem? { items.first { $0.id==id } }
}

/// Adaptive policy used by the panel AND the directional focus graph.
/// Values describe host points only, not guest pixels or aspect ratios.
public enum InterfaceMenuLayout {
    public static let maxColumns=4
    public static func columns(contentWidth: Double, largeText: Bool = false) -> Int {
        guard contentWidth.isFinite, contentWidth>0 else { return 1 }
        let minimum = largeText ? 340.0 : 210.0
        let spacing = 12.0
        // Bound before Int conversion (including hostile or absurd host widths).
        return Int(min(Double(maxColumns),max(1,floor((contentWidth+spacing)/(minimum+spacing)))))
    }
}

public enum InterfaceMenuCommand: Equatable {
    case left, right, up, down, next, previous, confirm, back
    public init(_ command: InterfaceCommand) {
        switch command {
        case .left: self = .left
        case .right: self = .right
        case .up: self = .up
        case .down: self = .down
        case .confirm: self = .confirm
        case .back: self = .back
        }
    }
    public var repeats: Bool {
        switch self { case .confirm,.back: return false; default: return true }
    }
}

/// Route evidence, not authorization for a host side effect. A complete
/// snapshot is captured so a callback from obsolete content is rejected.
public struct InterfaceMenuRequest: Equatable {
    public enum Route: Equatable { case activate(String), back }
    public let route: Route
    public var scope: InterfaceMenuScope { captured.scope }
    private let captured: InterfaceMenuSnapshot
    fileprivate init(route: Route, snapshot: InterfaceMenuSnapshot) {
        self.route=route; captured=snapshot
    }
    public func isCurrent(snapshot: InterfaceMenuSnapshot, host: InterfaceHostSession) -> Bool {
        guard captured==snapshot, scope.isCurrent(host:host) else { return false }
        switch route {
        case .activate(let id): return snapshot.item(id)?.enabled==true
        case .back: return true
        }
    }
}

public enum InterfaceMenuResult: Equatable {
    case none, moved(String), request(InterfaceMenuRequest)
}

/// Pure focus graph. Controller and keyboard use exactly the same geometry.
/// The host owns focus/neutral gating, input capture and dispatch. No timers,
/// polling, guest input, pause, persistence or engine operations occur here.
public struct InterfaceMenuNavigator: Equatable {
    public private(set) var snapshot: InterfaceMenuSnapshot
    public private(set) var columns: Int
    public private(set) var focusedID: String?
    public init(snapshot: InterfaceMenuSnapshot, columns: Int = 1, preferredID: String? = nil) {
        self.snapshot=snapshot; self.columns=Self.bound(columns)
        focusedID=Self.initial(snapshot,preferredID)
    }
    private static func bound(_ columns: Int) -> Int { max(1,min(InterfaceMenuLayout.maxColumns,columns)) }
    private static func initial(_ snapshot: InterfaceMenuSnapshot, _ preferred: String?) -> String? {
        if let preferred=preferred, snapshot.item(preferred)?.enabled==true { return preferred }
        return snapshot.items.first(where: { $0.enabled })?.id
    }
    /// Preserve focus by stable ID during reflow or filtering, never by row
    /// index. Switching page or host revision never inherits stale focus.
    public mutating func update(_ next: InterfaceMenuSnapshot, columns: Int, preferredID: String? = nil) {
        let old=snapshot.scope==next.scope ? focusedID : nil
        snapshot=next; self.columns=Self.bound(columns)
        focusedID=Self.initial(next,old.flatMap { next.item($0)?.enabled==true ? $0 : nil } ?? preferredID)
    }
    public mutating func resize(columns: Int) { self.columns=Self.bound(columns) }
    @discardableResult public mutating func focus(_ id: String) -> Bool {
        guard snapshot.item(id)?.enabled==true else { return false }
        focusedID=id; return true
    }
    /// Mouse/touch activation carries the same scope as controller activation.
    public func request(for id: String) -> InterfaceMenuRequest? {
        guard snapshot.item(id)?.enabled==true else { return nil }
        return .init(route:.activate(id),snapshot:snapshot)
    }
    public mutating func handle(_ command: InterfaceMenuCommand) -> InterfaceMenuResult {
        if command == .back { return .request(.init(route:.back,snapshot:snapshot)) }
        guard let id=focusedID, let index=snapshot.items.firstIndex(where:{$0.id==id && $0.enabled}) else { return .none }
        if command == .confirm { return request(for:id).map { .request($0) } ?? .none }
        let items=snapshot.items
        guard let target=InterfaceGridFocus.move(from:index,enabled:items.map(\.enabled),columns:columns,command:command) else { return .none }
        focusedID=items[target].id
        return .moved(items[target].id)
    }
}

/// Shared directional geometry; no dependency on a menu's ID type.
enum InterfaceGridFocus {
    static func move(from index: Int, enabled: [Bool], columns requested: Int,
                     command: InterfaceMenuCommand, maximumColumns: Int = InterfaceMenuLayout.maxColumns) -> Int? {
        guard enabled.indices.contains(index), enabled[index] else { return nil }
        let columns=max(1,min(max(1,min(12,maximumColumns)),requested))
        let row=index/columns, column=index%columns
        var target: Int?
        switch command {
        case .next,.previous:
            let candidates=enabled.indices.filter { enabled[$0] }
            if let i=candidates.firstIndex(of:index), candidates.count>1 {
                target=candidates[(i+(command == .next ? 1 : candidates.count-1))%candidates.count]
            }
        case .left,.right:
            let first=row*columns, last=min(enabled.count,(row+1)*columns)
            if command == .left {
                target=(first..<index).reversed().first { enabled[$0] }
            } else {
                target=((index+1)..<last).first { enabled[$0] }
            }
        case .up,.down:
            let rowCount=(enabled.count+columns-1)/columns
            let step=command == .up ? -1 : 1
            var candidate=row+step
            while candidate>=0 && candidate<rowCount {
                let first=candidate*columns, last=min(enabled.count,first+columns)
                // Closest enabled column, leftmost for a tie; skip empty rows.
                target=(first..<last).filter { enabled[$0] }.min {
                    let a=abs($0%columns-column), b=abs($1%columns-column)
                    return a==b ? $0<$1 : a<b
                }
                if target != nil { break }
                candidate += step
            }
        case .confirm,.back: break
        }
        guard let target=target, target != index else { return nil }
        return target
    }
}

/// Normalized keyboard events. The consuming platform adapter must reject
/// editing, composing, modified shortcuts, key-up and background-window events.
public enum InterfaceMenuKey {
    case left, right, up, down, tab, returnKey, space, escape
    public func command(shift: Bool = false, shortcutModifier: Bool = false,
                        textEditing: Bool = false, isRepeat: Bool = false) -> InterfaceMenuCommand? {
        guard !textEditing, !shortcutModifier, !shift || self == .tab else { return nil }
        let result: InterfaceMenuCommand
        switch self {
        case .left: result = .left
        case .right: result = .right
        case .up: result = .up
        case .down: result = .down
        case .tab: result = shift ? .previous : .next
        case .returnKey,.space: result = .confirm
        case .escape: result = .back
        }
        return isRepeat && !result.repeats ? nil : result
    }
}
