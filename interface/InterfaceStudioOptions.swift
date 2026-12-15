import Foundation

/// A host opts into destinations individually. A display-only adapter must
/// never gain CPU access just because it can show performance telemetry.
public enum InterfaceStudioRoute: String, CaseIterable {
    case paulaHD, setupWizard, maxPerformance, cpuEngine
    public var feature: InterfaceFeature {
        switch self {
        case .paulaHD: return .audio
        case .setupWizard, .maxPerformance: return .display
        case .cpuEngine: return .performance
        }
    }
    public var actionID: String { "studio." + rawValue }

    public func ticket(in host: InterfaceHostSession, offered: Set<Self>) -> InterfaceActionTicket? {
        guard offered.contains(self), host.draftID == nil, host.pending == nil else { return nil }
        return host.actionTicket(for: feature, actionID: actionID)
    }

    public func accepts(_ ticket: InterfaceActionTicket, in host: InterfaceHostSession,
                        offered: Set<Self>) -> Bool {
        self.ticket(in: host, offered: offered) == ticket
    }
}

/// Stable wire IDs. A host supplies the exact linked set, independent of
/// chipset, frame rate or other CPU families present in the source tree.
public enum InterfaceCPUChoice: String, CaseIterable, Codable {
    case hybrid, musashi, rc1, t3
    case m68010 = "68010", m68020 = "68020"
    public var experimental: Bool { self == .t3 || self == .m68010 || self == .m68020 }
    public var title: String {
        switch self {
        case .hybrid: return "AmigaRecompKit (Hybrid)"
        case .musashi: return "Musashi 68000 (Compatibility)"
        case .rc1: return "NEO68K Classic 1.0 RC1"
        case .t3: return "NEO68K 68000 Timing T3 (Experimental)"
        case .m68010: return "Musashi 68010 (Experimental)"
        case .m68020: return "Musashi 68020 (Experimental)"
        }
    }
}

public struct InterfaceCPUOptions: Equatable {
    public let supported: Set<InterfaceCPUChoice>
    public let active, nextLaunch: InterfaceCPUChoice
    public init?(supported: Set<InterfaceCPUChoice>, active: InterfaceCPUChoice, nextLaunch: InterfaceCPUChoice) {
        guard supported.contains(active), supported.contains(nextLaunch) else { return nil }
        self.supported = supported
        self.active = active
        self.nextLaunch = nextLaunch
    }
    public var restartRequired: Bool { active != nextLaunch }
    public func selecting(_ id: String) -> Self? {
        guard let choice = InterfaceCPUChoice(rawValue: id) else { return nil }
        return Self(supported: supported, active: active, nextLaunch: choice)
    }
}

public struct InterfaceSetupHost: Equatable {
    public let metalDevice: String
    public let maximumFPS: Int
    public let neon: Bool
    public init(metalDevice: String, maximumFPS: Int, neon: Bool) {
        self.metalDevice = metalDevice
        self.maximumFPS = maximumFPS
        self.neon = neon
    }
    public var cap: Int { (1...1000).contains(maximumFPS) ? maximumFPS : 60 }
    public static let fallback = Self(metalDevice: "Metal", maximumFPS: 60, neon: false)
}

/// A proposed picture change. No CPU, guest timing, sound, controller,
/// storage or game state can be modified through this value.
public enum InterfaceSetupPreset: Int, CaseIterable {
    case performance, balanced, authenticCRT, enhancedCRT, maxPerformance
    public func plan(host: InterfaceSetupHost, interpolate: Bool = false) -> InterfaceDisplayPlan {
        InterfaceDisplayPlan(self, host: host, interpolate: interpolate)
    }
}

public struct InterfaceDisplayPlan: Equatable {
    public enum Filter { case nearest, bilinear, bicubic }
    public enum Mask { case off, fine, fineSlot }
    public let preset: InterfaceSetupPreset
    public let host: InterfaceSetupHost
    public let filter: Filter
    public let mask: Mask
    public let intensity, maskStrength, glow, bloom: Double
    public let integerScaling, smoothMotion, adaptiveQueue, neonCompare: Bool
    public let texturePool = true, exactTextureReuse = true, realtimeProtection = true
    public var automaticRefresh: Bool { preset == .maxPerformance || preset == .enhancedCRT }
    public var requestedFPS: Int { automaticRefresh ? host.cap : min(60, host.cap) }

    fileprivate init(_ preset: InterfaceSetupPreset, host: InterfaceSetupHost, interpolate: Bool) {
        self.preset = preset
        self.host = host
        integerScaling = preset == .authenticCRT
        adaptiveQueue = preset == .maxPerformance
        neonCompare = adaptiveQueue && host.neon
        smoothMotion = preset == .enhancedCRT || (adaptiveQueue && host.cap > 60 && interpolate)
        switch preset {
        case .performance, .maxPerformance:
            filter = .nearest; mask = .off
            intensity = 0; maskStrength = 0; glow = 0; bloom = 0
        case .balanced:
            filter = .bilinear; mask = .fine
            intensity = 0.45; maskStrength = 0.25; glow = 0; bloom = 0
        case .authenticCRT:
            filter = .bilinear; mask = .fineSlot
            intensity = 0.7; maskStrength = 0.45; glow = 0.10; bloom = 0
        case .enhancedCRT:
            filter = .bicubic; mask = .fineSlot
            intensity = 0.7; maskStrength = 0.4; glow = 0.15; bloom = 0.18
        }
    }
}

/// Shared audio actions are requests. The live host must still validate its
/// session, pause, route and current recording before touching the graph.
public enum InterfacePaulaAction: String, CaseIterable {
    case original, spatial, eq, refresh, output, capture, discard, master, voices, monitor
    public func allowed(in state: InterfacePaulaState) -> Bool {
        guard state.supported.contains(self), state.paused, !state.exporting else { return false }
        switch self {
        case .original, .spatial, .refresh: return !state.recording
        case .output: return !state.recording && state.routeValid
        case .eq: return !state.recording && state.eqValid
        case .capture: return state.recording || !state.canExport
        case .discard, .master: return !state.recording && state.canExport
        case .voices: return !state.recording && state.canExport && state.canExportVoices
        case .monitor: return true
        }
    }
}

public struct InterfacePaulaState: Equatable {
    public let supported: Set<InterfacePaulaAction>
    public let paused, recording, exporting, canExport, canExportVoices, eqValid, routeValid: Bool
    public init(supported: Set<InterfacePaulaAction>, paused: Bool, recording: Bool,
                exporting: Bool, canExport: Bool, canExportVoices: Bool, eqValid: Bool, routeValid: Bool) {
        self.supported = supported; self.paused = paused; self.recording = recording
        self.exporting = exporting; self.canExport = canExport; self.canExportVoices = canExportVoices
        self.eqValid = eqValid; self.routeValid = routeValid
    }
}
