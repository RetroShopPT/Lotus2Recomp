import Foundation

/// Portable, transactional host UI. No IO, device polling, persistence or guest state.
public enum InterfaceQuickValue: Equatable {
    case toggle(Bool)
    case choice([String], Int)
    case percent(Double)

    fileprivate var valid: Bool {
        switch self {
        case .toggle: return true
        case let .choice(options, index):
            return (1...32).contains(options.count) && options.indices.contains(index) &&
                options.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.utf8.count <= 256 }
        case let .percent(value): return value.isFinite && (0...1).contains(value)
        }
    }
    public var title: String {
        switch self {
        case let .toggle(value): return value ? "On" : "Off"
        case let .choice(options, index): return options.indices.contains(index) ? options[index] : "—"
        case let .percent(value): return value.isFinite ? String(format: "%.0f%%", value*100) : "—"
        }
    }
    fileprivate func adjusted(_ command: InterfaceCommand) -> Self {
        switch (self, command) {
        case (.toggle, .left): return .toggle(false)
        case (.toggle, .right): return .toggle(true)
        case let (.toggle(value), .confirm): return .toggle(!value)
        case let (.choice(options,index), .left): return .choice(options,max(0,index-1))
        case let (.choice(options,index), .right): return .choice(options,min(options.count-1,index+1))
        case let (.choice(options,index), .confirm): return .choice(options,(index+1)%options.count)
        case let (.percent(value), .left): return .percent(max(0,(value-0.05).roundedForMenu))
        case let (.percent(value), .right): return .percent(min(1,(value+0.05).roundedForMenu))
        default: return self
        }
    }
}
private extension Double {
    // Remove binary roundoff from repeated steps without quantizing the initial value.
    var roundedForMenu: Double { (self*1_000_000_000).rounded()/1_000_000_000 }
}
public struct InterfaceQuickRow: Equatable {
    public let id, title: String
    public fileprivate(set) var value: InterfaceQuickValue
    public init(_ id: String, _ title: String, _ value: InterfaceQuickValue) {
        self.id=id; self.title=title; self.value=value
    }
}
public struct InterfaceQuickMenu: Equatable {
    public enum Result: Equatable { case none, changed, apply, cancel }
    public let initialRows: [InterfaceQuickRow]
    public private(set) var rows: [InterfaceQuickRow]
    public private(set) var focus=0
    public var applyIndex: Int { rows.count }
    public var cancelIndex: Int { rows.count+1 }
    public var dirty: Bool { rows != initialRows }
    public var changedRows: [InterfaceQuickRow] {
        zip(rows,initialRows).compactMap { $0 == $1 ? nil : $0 }
    }
    public init?(_ rows: [InterfaceQuickRow]) {
        func valid(_ text: String) -> Bool {
            !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && text.utf8.count <= 256
        }
        guard (1...16).contains(rows.count), Set(rows.map(\.id)).count == rows.count,
            rows.allSatisfy({ valid($0.id) && valid($0.title) && $0.value.valid }) else { return nil }
        self.initialRows=rows; self.rows=rows
    }
    @discardableResult public mutating func select(_ index: Int) -> Bool {
        guard (0...cancelIndex).contains(index) else { return false }
        focus=index; return true
    }
    public mutating func move(_ offset: Int) {
        let count=rows.count+2
        focus=(focus+offset%count+count)%count
    }
    public mutating func handle(_ command: InterfaceCommand) -> Result {
        switch command {
        case .up: move(-1); return .none
        case .down: move(1); return .none
        case .back: return .cancel
        case .confirm where focus == applyIndex: return .apply
        case .confirm where focus == cancelIndex: return .cancel
        default:
            guard rows.indices.contains(focus) else { return .none }
            let next=rows[focus].value.adjusted(command)
            guard next != rows[focus].value else { return .none }
            rows[focus].value=next; return .changed
        }
    }
}

/// The host is responsible for pausing on open. Closing resumes only if this
/// session acquired the pause, and only if the host still permits resume.
public struct InterfaceOverlaySession {
    public let shouldPause: Bool
    private var finished=false
    public init(alreadyPaused: Bool) { shouldPause = !alreadyPaused }
    public mutating func finish(allowResume: Bool) -> Bool {
        guard !finished else { return false }
        finished=true; return shouldPause && allowResume
    }
}
