import Foundation

/// Portable UI model for AmigaRecompKit. No game, renderer or CPU dependencies.
public enum InterfaceEngine {
    public static let name = "Interface Engine"
    public static let version = "0.2.0"
}

public struct InterfacePalette: Equatable {
    public let background, sidebar, accent, selected, ink, muted: UInt32
    public init(background: UInt32, sidebar: UInt32, accent: UInt32, selected: UInt32,
                ink: UInt32 = 0xE5E9ED, muted: UInt32 = 0xB6C2CC) {
        self.background = background & 0xFFFFFF; self.sidebar = sidebar & 0xFFFFFF
        self.accent = accent & 0xFFFFFF; self.selected = selected & 0xFFFFFF
        self.ink = ink & 0xFFFFFF; self.muted = muted & 0xFFFFFF
    }
}

public enum InterfaceTheme: String, CaseIterable, Codable {
    // Preserve the existing Studio persistence identifiers.
    case motorsport, demoscene, classic
    public var defaultTitle: String {
        switch self {
        case .motorsport: return "Motorsport"
        case .demoscene: return "Amiga Demoscene"
        case .classic: return "Classic"
        }
    }
    public var palette: InterfacePalette {
        switch self {
        case .motorsport: return .init(background:0x080D12, sidebar:0x10201C, accent:0xF3D429, selected:0x264634)
        case .demoscene: return .init(background:0x0B0B20, sidebar:0x171831, accent:0x00D9F5, selected:0x34304F)
        case .classic: return .init(background:0x20232A, sidebar:0x30353D, accent:0xE9A64A, selected:0x47423C)
        }
    }
    public static let preferenceKey = "InterfaceStudio.Theme.v1"
    public static func load(_ defaults: UserDefaults, fallback: Self = .demoscene) -> Self {
        defaults.string(forKey: preferenceKey).flatMap(Self.init(rawValue:)) ?? fallback
    }
    public func save(_ defaults: UserDefaults) { defaults.set(rawValue, forKey: Self.preferenceKey) }
}

public struct InterfacePage: Equatable {
    public let id: Int
    public let title, detail: String
    public init(_ id: Int, _ title: String, _ detail: String) {
        self.id = id; self.title = title; self.detail = detail
    }
}

/// These states describe what a build exposes in source, not a hardware test.
public enum InterfaceModuleState: String, Equatable {
    case candidate = "Source candidate"
    case experimental = "Experimental"
    case compatibility = "Compatibility path"
    case notIntegrated = "Not integrated"
}
public struct InterfaceModule: Equatable {
    public let id, title, detail: String
    public let state: InterfaceModuleState
    public init(_ id: String, _ title: String, _ detail: String, _ state: InterfaceModuleState) {
        self.id = id; self.title = title; self.detail = detail; self.state = state
    }
}

/// Games supply metadata; the engine owns ordering, shortcuts, palette and selection.
public struct InterfaceProfile: Equatable {
    public enum ValidationError: Error, Equatable { case emptyTitle, invalidPageCount, invalidPage, duplicatePage, invalidInitialPage, invalidModule, duplicateModule }
    public let gameTitle, studioTitle: String
    public let pages: [InterfacePage]
    public let initialPageID: Int
    public let initialTheme: InterfaceTheme
    public let themeTitles: [InterfaceTheme:String]
    public let modules: [InterfaceModule]
    public init(gameTitle: String, studioTitle: String = "Interface Studio", pages: [InterfacePage], initialPageID: Int,
                initialTheme: InterfaceTheme = .demoscene, themeTitles: [InterfaceTheme:String] = [:], modules: [InterfaceModule] = []) throws {
        func valid(_ text: String) -> Bool { !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
        guard valid(gameTitle), valid(studioTitle) else { throw ValidationError.emptyTitle }
        // Current desktop sidebar has ten single-digit Control shortcuts.
        guard (1...10).contains(pages.count) else { throw ValidationError.invalidPageCount }
        guard pages.allSatisfy({ $0.id >= 0 && valid($0.title) }) else { throw ValidationError.invalidPage }
        guard Set(pages.map(\.id)).count == pages.count else { throw ValidationError.duplicatePage }
        guard pages.contains(where: { $0.id == initialPageID }) else { throw ValidationError.invalidInitialPage }
        guard modules.allSatisfy({ valid($0.id) && valid($0.title) }) else { throw ValidationError.invalidModule }
        guard Set(modules.map(\.id)).count == modules.count else { throw ValidationError.duplicateModule }
        self.gameTitle = gameTitle; self.studioTitle = studioTitle; self.pages = pages
        self.initialPageID = initialPageID; self.initialTheme = initialTheme; self.themeTitles = themeTitles; self.modules = modules
    }
    public func title(for theme: InterfaceTheme) -> String {
        guard let title = themeTitles[theme], !title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return theme.defaultTitle }
        return title
    }
    public func shortcut(for pageID: Int) -> String? {
        pages.firstIndex(where: { $0.id == pageID }).map { String(($0 + 1) % 10) }
    }
    public func pageID(for shortcut: String) -> Int? {
        guard shortcut.utf8.count == 1, let digit = Int(shortcut), (0...9).contains(digit) else { return nil }
        let index = digit == 0 ? 9 : digit - 1
        return pages.indices.contains(index) ? pages[index].id : nil
    }
}

public struct InterfaceNavigation: Equatable {
    public let profile: InterfaceProfile
    public private(set) var selectedID: Int
    public init(_ profile: InterfaceProfile) { self.profile = profile; selectedID = profile.initialPageID }
    public var selectedPage: InterfacePage { profile.pages.first(where: { $0.id == selectedID }) ?? profile.pages[0] }
    @discardableResult public mutating func select(_ id: Int) -> Bool {
        guard profile.pages.contains(where: { $0.id == id }) else { return false }
        selectedID = id; return true
    }
    @discardableResult public mutating func select(shortcut: String) -> Bool {
        guard let id = profile.pageID(for: shortcut) else { return false }
        return select(id)
    }
    /// A future controller UI may use this pure state transition. No device input is polled here.
    public mutating func move(_ offset: Int) {
        guard let index = profile.pages.firstIndex(where: { $0.id == selectedID }) else { return }
        let count = profile.pages.count
        selectedID = profile.pages[(index + offset % count + count) % count].id
    }
}
