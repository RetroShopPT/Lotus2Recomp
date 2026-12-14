import Cocoa
import SwiftUI

/// Owns the visual sheet only. The game host owns the actual configuration and pause state.
@available(macOS 12.0, *)
@MainActor final class LotusVisualSheetModel: ObservableObject {
    @Published private(set) var draft: InterfaceVisualDraft?
    @Published private(set) var library: InterfaceVisualLibrary?
    @Published private(set) var catalogs:[InterfaceVisualCatalog]=[]
    @Published private(set) var notice:String?
    @Published private(set) var mode=0
    @Published private(set) var profileScope=UUID()
    private var host=InterfaceHostSession()
    private var studio=InterfaceVisualStudio()
    private var profileCoordinator=InterfaceVisualProfileCoordinator()
    private var snapshot:AmigaGameConfiguration?
    private var ended=false
    private let defaults:UserDefaults
    private let read:()->AmigaGameConfiguration?
    private let commit:(AmigaGameConfiguration,AmigaGameConfiguration)->AmigaGameConfiguration?
    let theme:InterfaceTheme
    let language:InterfaceLanguage
    private var maskImages:[String:NSImage]=[:]

    init(defaults:UserDefaults,theme:InterfaceTheme,read:@escaping()->AmigaGameConfiguration?,
         commit:@escaping(AmigaGameConfiguration,AmigaGameConfiguration)->AmigaGameConfiguration?) {
        self.defaults=defaults;self.theme=theme;self.language=LotusInterfacePreferences.language(defaults);self.read=read;self.commit=commit
        do{library=try LotusVisualAdapter.loadLibrary(defaults)}
        catch{notice="Visual library is unreadable. Existing data are preserved."}
        reload()
    }
    private func reload() {
        studio.invalidate();profileCoordinator.invalidate();draft=nil;profileScope=UUID()
        guard !ended,let value=read(),let c=try? LotusVisualAdapter.catalogs(value),
              let config=try? InterfaceHostConfiguration(features:[.display:.init(.available)]) else {
            snapshot=nil;catalogs=[];notice="This Studio session is no longer available.";return
        }
        snapshot=value;catalogs=c
        _=try? host.open(gameID:"ultimate-lotus-2",configuration:config)
        // Static swatches come from the existing Display Engine, not a live framebuffer.
        maskImages=Dictionary(uniqueKeysWithValues:CRTMask.allCases.map {
            ($0.key,$0.swatch(strength:value.shadowStrength,pitch:max(1,value.shadowPitch),compensation:value.shadowCompensation))
        })
        if mode<3{beginMode()}
    }
    private func beginMode() {
        guard catalogs.indices.contains(mode),studio.begin(catalogs[mode],host:host) else{return}
        draft=studio.draft
    }
    func changeMode(_ value:Int) {
        guard !ended,(0...3).contains(value),value != mode,draft?.dirty != true,profileCoordinator.pending==nil else{return}
        if let draft=draft{_=studio.cancel(draftID:draft.id)}
        draft=nil;mode=value;profileScope=UUID()
        if mode<3{beginMode()}
    }
    func select(_ id:UUID,_ option:String) {
        guard !ended,read()==snapshot,studio.select(option,draftID:id) else{return}
        draft=studio.draft
    }
    func preview(_ option:InterfaceVisualOption)->Image? {
        guard mode==0,let image=maskImages[option.id] else{return nil}
        return Image(nsImage:image)
    }
    func cancel(_ id:UUID) {
        guard !ended,studio.cancel(draftID:id) else{return}
        draft=nil;notice=nil;reload()
    }
    func apply(_ id:UUID) {
        guard !ended,let original=snapshot,read()==original,catalogs.indices.contains(mode) else{notice="Settings changed; reopen the visual sheet.";return}
        let catalog=catalogs[mode]
        guard let intent=studio.prepare(draftID:id,current:catalog,host:host),
              studio.isCurrent(intent,current:catalog,host:host),
              let proposed=LotusVisualAdapter.applying([.init(kind:catalog.kind,optionID:intent.optionID)],to:original) else{return}
        let actual=commit(original,proposed)
        _=studio.finish(intent)
        notice=actual==proposed ? "Applied." : "The host did not confirm the requested settings."
        reload()
    }
    func setFavorite(_ id:UUID,_ option:String,_ enabled:Bool) {
        guard !ended,read()==snapshot,let d=studio.draft,d.id==id, var value=library else{return}
        guard value.setFavorite(enabled,id:option,catalog:d.catalog) else{return}
        persist(value)
    }
    private func persist(_ value:InterfaceVisualLibrary) {
        do{try LotusVisualAdapter.saveLibrary(value,defaults:defaults);library=try LotusVisualAdapter.loadLibrary(defaults);notice="Visual library saved."}
        catch{notice="Unable to save the visual library; existing data preserved.";library=try? LotusVisualAdapter.loadLibrary(defaults)}
    }
    func profile(_ scope:UUID,_ action:InterfaceVisualProfileAction) {
        guard !ended,scope==profileScope,mode==3,let original=snapshot,read()==original,var value=library,
              studio.draft==nil,studio.pending==nil else{return}
        do{
            switch action {
            case .capture(let name): _=try value.capture(name:name,catalogs:catalogs);persist(value)
            case .rename(let id,let name):try value.rename(id,to:name);persist(value)
            case .remove(let id):if value.remove(id){persist(value)}
            case .recall(let id):
                guard let intent=profileCoordinator.prepare(id:id,library:value,catalogs:catalogs,host:host,studio:studio),
                      profileCoordinator.isCurrent(intent,library:value,catalogs:catalogs,host:host,studio:studio),
                      let proposed=LotusVisualAdapter.applying(intent.changes,to:original) else{return}
                let actual=commit(original,proposed)
                _=profileCoordinator.finish(intent)
                notice=actual==proposed ? "Profile applied." : "The host did not confirm the profile."
                reload()
            }
        }catch{notice="Profile operation rejected: "+String(describing:error)}
    }
    static func selfTest() throws {
        let suite="LotusVisualSheetTest."+UUID().uuidString,d=UserDefaults(suiteName:suite)!
        defer{d.removePersistentDomain(forName:suite)}
        var current=AmigaGameConfiguration();current.volume=0.61;current.classicHID=true
        current.selectVideo(.ntsc)
        let original=current
        var live=true,applies=0
        let model=LotusVisualSheetModel(defaults:d,theme:.demoscene,read:{live ? current:nil},commit:{expected,proposed in
            guard live,current==expected else{return nil}
            applies+=1;current=proposed;return current
        })
        let first=model.draft!
        precondition(model.preview(first.catalog.options[2]) != nil)
        model.select(first.id,"rgb")
        precondition(model.draft?.dirty==true && current==original && applies==0)
        model.changeMode(1);precondition(model.mode==0)
        model.setFavorite(first.id,"rgb",true)
        precondition(model.library?.isFavorite(kind:.shadowMask,id:"rgb")==true && current==original)
        model.cancel(first.id)
        precondition(model.draft?.dirty==false && current==original)
        model.select(first.id,"bgr");precondition(model.draft?.dirty==false)
        let fresh=model.draft!.id;model.select(fresh,"rgb");model.apply(fresh)
        precondition(current.selectedMask == .rgb && applies==1 && current.volume==original.volume && current.video==original.video && current.classicHID)
        model.apply(fresh);precondition(applies==1)
        model.changeMode(3)
        let scope=model.profileScope
        model.profile(scope,.capture("RGB profile"))
        let profile=model.library!.profiles.first!.id
        model.changeMode(1);let preset=model.draft!.id
        model.select(preset,"monitor");model.apply(preset)
        model.changeMode(2);let filter=model.draft!.id
        model.select(filter,"lanczos2");model.apply(filter)
        model.changeMode(3)
        model.profile(scope,.recall(profile));precondition(applies==3)
        model.profile(model.profileScope,.recall(profile))
        precondition(applies==4 && current.displayMode==original.displayMode && current.displayOptions.scaleFilter==original.displayOptions.scaleFilter)
        model.changeMode(0);let stale=model.draft!.id;model.select(stale,"bgr")
        current.volume=0.25
        model.apply(stale);precondition(applies==4 && current.selectedMask == .rgb)
        model.close();live=false
        model.apply(stale);model.profile(model.profileScope,.remove(profile));precondition(applies==4)
        let persisted=try LotusVisualAdapter.loadLibrary(d)
        precondition(persisted.profiles.count==1 && persisted.isFavorite(kind:.shadowMask,id:"rgb"))
        print("PASS: native IE11 visual sheet transactions, static previews, canceled/stale drafts, exact profile recall, persistence and host readback")
    }

    func close() {
        ended=true;studio.invalidate();profileCoordinator.invalidate()
        if let token=host.token{_=host.close(token)}
        draft=nil;profileScope=UUID();snapshot=nil
    }
}

@available(macOS 12.0, *)
@MainActor struct LotusVisualSheet:View {
    @ObservedObject var model:LotusVisualSheetModel
    let done:()->Void
    var body:some View {
        VStack(spacing:8) {
            Picker(InterfaceText.visualStudio.text(model.language),selection:Binding(get:{model.mode},set:{model.changeMode($0)})) {
                Text(InterfaceText.shadowMasks.text(model.language)).tag(0);Text(InterfaceText.displayPresets.text(model.language)).tag(1);Text(InterfaceText.scaleFilters.text(model.language)).tag(2);Text(InterfaceText.profiles.text(model.language)).tag(3)
            }.pickerStyle(.segmented).disabled(model.draft?.dirty==true).padding([.horizontal,.top])
            if let draft=model.draft {
                InterfaceVisualPanel(draft:draft,labels:.localized(model.language),theme:model.theme,searchLocale:model.language.locale,library:model.library,
                    setFavorite:{model.setFavorite($0,$1,$2)},preview:{model.preview($0)},
                    select:{model.select($0,$1)},apply:{model.apply($0)},cancel:{model.cancel($0)})
                if draft.dirty{Text("Apply or cancel the current draft before switching catalogs.").font(.caption).foregroundStyle(.secondary)}
            } else if model.mode==3,let library=model.library {
                InterfaceVisualProfilesPanel(library:library,catalogs:model.catalogs,scope:model.profileScope,labels:.localized(model.language),notice:model.notice,submit:{model.profile($0,$1)})
            } else {Text("Visual library unavailable. Existing preferences are preserved.").padding()}
            if model.mode != 3,let notice=model.notice{Text(notice).font(.caption).foregroundStyle(.secondary)}
            HStack {
                Text("Static previews • host appearance only").font(.caption).foregroundStyle(.secondary)
                Spacer();Button(InterfaceText.back.text(model.language),action:done)
            }.padding()
        }.frame(minWidth:640,idealWidth:760,minHeight:500,idealHeight:620)
    }
}
