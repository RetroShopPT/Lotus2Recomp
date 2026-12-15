import Foundation

/// Only three existing host appearance selections. No new shader, guest timing or audio path.
enum LotusVisualAdapter {
    static let presetKeys = ["pixel","scanlines","monitor","arcade"]
    static func catalogs(_ config: AmigaGameConfiguration) throws -> [InterfaceVisualCatalog] {
        let masks = CRTMask.allCases.map { InterfaceVisualOption(id:$0.key,title:$0.name,detail:$0.detail,group:"Shadow masks") }
        let presets = CRTMode.allCases.map { InterfaceVisualOption(id:presetKeys[$0.rawValue],title:$0.name,group:"Picture presets") }
        let filters = DisplayScaleFilter.allCases.map {
            InterfaceVisualOption(id:$0.key,title:$0.title,detail:$0.isAdvanced ? "Advanced spatial filter; GPU cost varies." : "Existing host sampling mode.",group:"Scaling filters")
        }
        guard presetKeys.indices.contains(config.displayMode) else { throw InterfaceVisualCatalog.ValidationError.invalidSelection }
        return try [
            InterfaceVisualCatalog(kind:.shadowMask,options:masks,selectedID:config.selectedMask.key),
            InterfaceVisualCatalog(kind:.displayPreset,options:presets,selectedID:presetKeys[config.displayMode]),
            InterfaceVisualCatalog(kind:.scaleFilter,options:filters,selectedID:config.displayOptions.scaleFilter.key)
        ]
    }
    static func applying(_ changes: [InterfaceVisualChoice], to original: AmigaGameConfiguration) -> AmigaGameConfiguration? {
        guard Set(changes.map(\.kind)).count==changes.count else{return nil}
        var next=original
        for change in changes {
            switch change.kind {
            case .shadowMask:
                guard let mask=CRTMask.allCases.first(where:{$0.key==change.optionID}) else{return nil}
                next.shadowMask=mask.rawValue
            case .displayPreset:
                guard let index=presetKeys.firstIndex(of:change.optionID) else{return nil}
                next.displayMode=index
            case .scaleFilter:
                guard let filter=DisplayScaleFilter.allCases.first(where:{$0.key==change.optionID}) else{return nil}
                var options=next.displayOptions;options.scaleFilter=filter;next.displayEngine=options
            }
        }
        return next
    }

    /// The caller scopes this suite to the candidate app. Refuse corrupt data, never replace it.
    static let libraryKey="InterfaceEngine.VisualLibrary.v1"
    static func loadLibrary(_ defaults: UserDefaults) throws -> InterfaceVisualLibrary {
        guard let value=defaults.object(forKey:libraryKey) else{return .init()}
        guard let bytes=value as? Data else{throw InterfaceVisualLibrary.Failure.invalidData}
        return try InterfaceVisualLibrary.decode(bytes)
    }
    static func saveLibrary(_ value: InterfaceVisualLibrary, defaults: UserDefaults) throws {
        _=try loadLibrary(defaults)
        let bytes=try value.data()
        defaults.set(bytes,forKey:libraryKey)
        guard defaults.data(forKey:libraryKey)==bytes else{throw InterfaceVisualLibrary.Failure.invalidData}
    }
    static func selfTest() throws {
        var original=AmigaGameConfiguration()
        original.volume=0.73;original.classicHID=true;original.swapPorts=true
        original.selectVideo(.ntsc);original.presentationFPS=120;original.promotionEnhanced=true
        var options=original.displayOptions;options.d9AdaptiveBloom=true;options.d10RealtimeProtection=true;original.displayEngine=options
        let catalogs=try catalogs(original)
        precondition(catalogs.map{$0.options.count} == [18,4,6])
        let changes:[InterfaceVisualChoice]=[.init(kind:.shadowMask,optionID:"fine-slot"),.init(kind:.displayPreset,optionID:"monitor"),.init(kind:.scaleFilter,optionID:"lanczos2")]
        let next=applying(changes,to:original)!
        var expected=original;expected.shadowMask=CRTMask.fineSlot.rawValue;expected.displayMode=2
        options.scaleFilter = .lanczos2;expected.displayEngine=options
        precondition(next==expected)
        precondition(applying([.init(kind:.shadowMask,optionID:"unknown")],to:original)==nil)
        precondition(applying([changes[0],changes[0]],to:original)==nil)
        let suite="LotusVisualTest."+UUID().uuidString,d=UserDefaults(suiteName:suite)!
        defer{d.removePersistentDomain(forName:suite)}
        var lib=try loadLibrary(d)
        precondition(lib.setFavorite(true,id:"fine-slot",catalog:catalogs[0]))
        let profile=try lib.capture(name:"Original setup",catalogs:catalogs)
        try saveLibrary(lib,defaults:d)
        let loaded=try loadLibrary(d);precondition(loaded==lib)
        let recall=lib.changes(for:profile,catalogs:try Self.catalogs(next))!
        precondition(recall.count==3)
        let restored=applying(recall,to:next)!
        precondition(restored.selectedMask==original.selectedMask && restored.displayMode==original.displayMode && restored.displayOptions.scaleFilter==original.displayOptions.scaleFilter)
        d.set(Data([0xff,0]),forKey:libraryKey)
        do{try saveLibrary(lib,defaults:d);preconditionFailure("Corrupt store overwritten")}catch{}
        precondition(d.data(forKey:libraryKey)==Data([0xff,0]))
        print("PASS: real Lotus IE11 catalog (18 masks, four presets, six filters), isolated profile mapping and corrupt store protection")
    }
}
