import Foundation

// Game adapter: retain the INT-02 page IDs and shortcuts exactly.
enum LotusInterfaceProfile {
    static let dashboardDestinations = ["cpu":0,"controller":4,"display":1,"audio":3,"chipset":1,"interface":5]
    static let pages: [InterfacePage] = [
        .init(5, "Play", "Race setup and quick access"),
        .init(1, "Display", "Timing, presentation and picture"),
        .init(2, "CRT Studio", "Live phosphor and shadow mask gallery"),
        .init(3, "Audio", "Paula HD, output and recording"),
        .init(4, "Controllers", "Input backend and joystick mapping"),
        .init(0, "CPU Engine", "Select a CPU for the next launch and view diagnostics"),
        .init(6, "Enhancements", "Optional host-side picture and motion processing"),
        .init(7, "Updates", "Existing source and private update channels"),
        .init(9, "Game Archive", "Demoscene showcase, 1991 press and original scans"),
        .init(8, "Engine Dashboard", "AmigaRecompKit engines, entry snapshot and credits")
    ]
    static func make(hybridAvailable: Bool) -> InterfaceProfile {
        // These are static build capabilities. Actual backend is shown separately.
        #if LOTUS_ARK_AUDIO_QUALIFICATION
        let audioDetail = "Paula HD Engine RC6. Original stereo, Digital HD EQ, experimental headphone Spatial 3D, buffer profiles and FLAC capture."
        #else
        let audioDetail = "Original Paula PCM and host audio output. Paula HD 0.9 shared bridge remains a separate qualification path."
        #endif
        let modules: [InterfaceModule] = [
            .init("cpu", "CPU Engine", hybridAvailable ? "68K → ARM64 hybrid with Musashi fallback. Turbo and 68010 research are not integrated in this candidate." : "NEO68K 68000 Timing T3 is the default when linked. Classic RC1, Musashi 68000 and experimental Musashi 68010/68020 are available in the progressive build. Physical timing remains unverified.", hybridAvailable ? .experimental : .compatibility),
            .init("controller", "Controller Engine", "GameController, USB HID, assign, AutoFire and explicit paused GamerPro diagnostics. Rumble requires physical validation.", .experimental),
            .init("display", "Display Engine", "Metal, Display Engine D12, optional EDR, coordinated realtime protection, adaptive bloom and spatial quality, bounded scratch reuse and session boundaries, CRT profiles, 14 mask modes, optional texture pool/NEON comparison, ProMotion presentation and Smooth Motion. No claim of additional game simulation FPS.", .candidate),
            .init("audio", "Audio Engine", audioDetail, .candidate),
            .init("chipset", "Chipset Engine", "Existing Copper, Blitter, CIA and DMA research path. SAGA R4 research settings and RTG test path are available; OCS remains the effective guest renderer.", .experimental),
            .init("interface", InterfaceEngine.name, "IE17 shares CPU selection, Setup Wizard and Max Performance with the optional Paula HD editor. Studio also hosts themes, Quick Settings, controller navigation and Game Archive.", .candidate)
        ]
        // Fixed source literals are covered by the portable profile test.
        return try! InterfaceProfile(gameTitle:"Ultimate Lotus 2",pages:pages,initialPageID:5,
                     initialTheme:.motorsport,themeTitles:[.motorsport:"Lotus Motorsport",.classic:"Classic 1991"],modules:modules)
    }
}
