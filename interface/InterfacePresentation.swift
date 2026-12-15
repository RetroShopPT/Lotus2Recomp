import Foundation

/// Host UI preference, not guest video mode or OS window state.
public enum InterfacePresentationMode: String, CaseIterable, Codable {
    case standard, bigPicture
}

public struct InterfacePresentation: Equatable {
    public let mode: InterfacePresentationMode
    public let animations: Bool
    public init(mode: InterfacePresentationMode = .standard, animations: Bool = false) {
        self.mode=mode; self.animations=animations
    }
    public var padding: Double { mode == .bigPicture ? 24 : 12 }
    public var spacing: Double { mode == .bigPicture ? 18 : 12 }
    public var minimumTileWidth: Double { mode == .bigPicture ? 300 : 210 }
    public var minimumTileHeight: Double { mode == .bigPicture ? 132 : 84 }
    public var previewHeight: Double { mode == .bigPicture ? 108 : 64 }
    public var focusWidth: Double { mode == .bigPicture ? 3 : 2 }
    public var motionDuration: Double { 0.16 }
    public func allowsMotion(reduceMotion: Bool) -> Bool { animations && !reduceMotion }
    public func columns(contentWidth: Double, largeText: Bool = false) -> Int {
        guard contentWidth.isFinite, contentWidth>0 else { return 1 }
        let minimum=largeText ? max(340,minimumTileWidth*1.35) : minimumTileWidth
        let capacity=min(Double(InterfaceMenuLayout.maxColumns),max(1,floor((contentWidth+spacing)/(minimum+spacing))))
        return Int(capacity)
    }
}
