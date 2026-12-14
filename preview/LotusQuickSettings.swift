import Foundation

/// Lotus adapter. Only host presentation/audio preferences are exposed.
/// CPU, video standard, input profiles, storage and update policy are untouched.
struct LotusQuickSettings {
    let original: AmigaGameConfiguration
    let menu: InterfaceQuickMenu
    init(configuration: AmigaGameConfiguration, activeVideo: AmigaVideoStandard, pictureNames: [String]) {
        original=configuration
        var c=configuration; c.normalize()
        let pictures=pictureNames.count == 4 && pictureNames.allSatisfy({!$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && $0.utf8.count<=256}) ? pictureNames : ["Pixel perfect","NeoGeo Scanlines","CRT Monitor (Classic)","NeoGeo CRT"]
        menu=InterfaceQuickMenu([
            .init("picture","Picture preset",.choice(pictures,c.displayMode)),
            .init("intensity","CRT intensity",.percent(c.intensity)),
            .init("mask","Shadow mask",.choice(CRTMask.allCases.map(\.name),c.selectedMask.rawValue)),
            .init("aspect","4:3 aspect ratio",.toggle(c.aspect43)),
            .init("soft","Soft Picture (Legacy)",.toggle(c.softEnabled)),
            .init("motion","Smooth Motion (exp.)",.toggle(c.motionEnabled(for:activeVideo))),
            .init("fps","Presentation target",.choice(AmigaGameConfiguration.frameRateTitles,AmigaGameConfiguration.frameRates.firstIndex(of:c.fpsLimit) ?? 0)),
            .init("counter","FPS counter",.toggle(c.fpsVisible)),
            .init("filter","Spatial filter",.choice(DisplayScaleFilter.allCases.map(\.title),c.displayOptions.scaleFilter.rawValue)),
            .init("integer","Integer scaling",.toggle(c.displayOptions.integerScaling)),
            .init("volume","Master volume",.percent(c.volume)),
            .init("mute","Mute",.toggle(c.muted))
        ])!
    }
    /// Reject a stale draft instead of overwriting changes from another UI.
    /// An untouched optional preference remains nil, including automatic motion policy.
    func applying(_ draft: InterfaceQuickMenu, to current: AmigaGameConfiguration) -> AmigaGameConfiguration? {
        guard current == original, draft.initialRows == menu.initialRows else { return nil }
        var c=current
        for row in draft.changedRows {
            switch (row.id,row.value) {
            case let ("picture",.choice(_,i)): c.displayMode=i
            case let ("intensity",.percent(v)): c.intensity=v
            case let ("mask",.choice(_,i)): c.shadowMask=i
            case let ("aspect",.toggle(v)): c.aspect43=v
            case let ("soft",.toggle(v)): c.softPicture=v
            case let ("motion",.toggle(v)): c.smoothMotion=v
            case let ("fps",.choice(_,i)): c.presentationFPS=AmigaGameConfiguration.frameRates[i]
            case let ("counter",.toggle(v)): c.showFPS=v
            // Only mutate the selected live host field. Preserve launch-only
            // D7 settings, every other display option and stored CRT profiles.
            case let ("filter",.choice(_,i)):
                guard let filter=DisplayScaleFilter(rawValue:i) else{return nil}
                var options=c.displayOptions;options.scaleFilter=filter;c.displayEngine=options
            case let ("integer",.toggle(v)):
                var options=c.displayOptions;options.integerScaling=v;c.displayEngine=options
            case let ("volume",.percent(v)): c.volume=v
            case let ("mute",.toggle(v)): c.muted=v
            default: return nil
            }
        }
        return c
    }
}
