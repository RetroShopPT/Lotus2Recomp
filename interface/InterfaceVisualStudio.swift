import Foundation

/// Host-only visual preferences. These identifiers never describe guest video modes.
public enum InterfaceVisualKind: String, CaseIterable, Hashable, Codable {
    case shadowMask, displayPreset, scaleFilter
    public var actionID: String { "display.visual." + rawValue }
}

public struct InterfaceVisualOption: Equatable, Identifiable {
    public let id, title, detail, group: String
    public let available: Bool
    public init(id: String, title: String, detail: String = "", group: String = "", available: Bool = true) {
        self.id=id; self.title=title; self.detail=detail; self.group=group; self.available=available
    }
}

/// A complete authoritative host snapshot. Stable IDs are supplied by the
/// display adapter; their order or translated labels must never be persisted.
public struct InterfaceVisualCatalog: Equatable {
    public enum ValidationError: Error { case invalidOptions, invalidSelection }
    public let kind: InterfaceVisualKind
    public let options: [InterfaceVisualOption]
    public let selectedID: String
    static func validOptionID(_ value: String) -> Bool {
        (1...128).contains(value.utf8.count) && value.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) ||
            $0==45 || $0==46 || $0==95
        }
    }
    public init(kind: InterfaceVisualKind, options: [InterfaceVisualOption], selectedID: String) throws {
        guard (1...256).contains(options.count), Set(options.map(\.id)).count == options.count,
              options.allSatisfy({ Self.validOptionID($0.id) &&
                !$0.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
                $0.title.utf8.count<=256 && $0.group.utf8.count<=128 && $0.detail.utf8.count<=1024
              }) else { throw ValidationError.invalidOptions }
        guard options.contains(where: { $0.id==selectedID }) else { throw ValidationError.invalidSelection }
        self.kind=kind; self.options=options; self.selectedID=selectedID
    }
    public func option(_ id: String) -> InterfaceVisualOption? { options.first { $0.id==id } }
    /// Preserve adapter order. Search never changes selection or support status.
    public func matching(_ query: String, locale: Locale = .current) -> [InterfaceVisualOption] {
        let q=query.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !q.isEmpty else { return options }
        return options.filter { option in
            [option.title, option.detail, option.group, option.id].contains {
                $0.range(of:q,options:[.caseInsensitive,.diacriticInsensitive],locale:locale) != nil
            }
        }
    }
}

public struct InterfaceVisualDraft: Equatable, Identifiable {
    public let id: UUID
    public let catalog: InterfaceVisualCatalog
    public let ticket: InterfaceActionTicket
    public fileprivate(set) var selectedID: String
    public var dirty: Bool { selectedID != catalog.selectedID }
}
public struct InterfaceVisualIntent: Equatable {
    public let draftID: UUID
    public let ticket: InterfaceActionTicket
    public let optionID: String
    fileprivate let nonce: UUID
}

/// One active Visual Studio transaction. Use on the owning serialized host
/// thread. Nothing here loads a mask, changes a renderer, or writes preferences.
/// Hosts must serialize this with other settings transactions and reconcile
/// any already-started side effects before invalidating the coordinator.
public struct InterfaceVisualStudio {
    public private(set) var draft: InterfaceVisualDraft?
    public private(set) var pending: InterfaceVisualIntent?
    private var submittedCatalog: InterfaceVisualCatalog?
    public init() {}

    @discardableResult public mutating func begin(_ catalog: InterfaceVisualCatalog, host: InterfaceHostSession) -> Bool {
        guard draft==nil, pending==nil, host.draft==nil, host.pending==nil,
              let ticket=host.actionTicket(for:.display,actionID:catalog.kind.actionID) else { return false }
        draft = .init(id:UUID(),catalog:catalog,ticket:ticket,selectedID:catalog.selectedID)
        return true
    }
    @discardableResult public mutating func select(_ optionID: String, draftID: UUID) -> Bool {
        guard pending==nil, var value=draft, value.id==draftID,
              value.catalog.option(optionID)?.available==true else { return false }
        value.selectedID=optionID; draft=value
        return true
    }
    @discardableResult public mutating func cancel(draftID: UUID) -> Bool {
        guard pending==nil, draft?.id==draftID else { return false }
        draft=nil; return true
    }
    public mutating func prepare(draftID: UUID, current: InterfaceVisualCatalog,
                                 host: InterfaceHostSession) -> InterfaceVisualIntent? {
        guard pending==nil, let value=draft, value.id==draftID,
              value.catalog==current, host.draft==nil, host.pending==nil,
              host.canOpen(value.ticket,feature:.display,actionID:current.kind.actionID) else { return nil }
        guard value.dirty else { draft=nil; return nil }
        guard current.option(value.selectedID)?.available==true else { return nil }
        let intent=InterfaceVisualIntent(draftID:value.id,ticket:value.ticket,optionID:value.selectedID,nonce:UUID())
        submittedCatalog=current; pending=intent; draft=nil
        return intent
    }
    public func isCurrent(_ intent: InterfaceVisualIntent, current: InterfaceVisualCatalog,
                          host: InterfaceHostSession) -> Bool {
        pending==intent && submittedCatalog==current && host.draft==nil && host.pending==nil &&
            host.canOpen(intent.ticket,feature:.display,actionID:current.kind.actionID) &&
            current.option(intent.optionID)?.available==true
    }
    /// Consume exactly one completion. Call only after host reconciliation;
    /// no local optimistic commit. Obtain actual readback from Display Engine
    /// and open a fresh catalog for further edits. A stale completion is ignored.
    @discardableResult public mutating func finish(_ intent: InterfaceVisualIntent) -> Bool {
        guard pending==intent else { return false }
        pending=nil; submittedCatalog=nil; return true
    }
    /// Host must reconcile side effects before calling this on session changes.
    public mutating func invalidate() { self=Self() }
}
