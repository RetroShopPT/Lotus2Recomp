import AppKit
import SwiftUI

/// Stable host-only selections shared with the single-game Lotus visual library.
struct CollectionVisualSelection:Equatable {
    var mask:CRTMask = .off
    var picture:CRTMode = .pixel
    var filter:DisplayScaleFilter = .nearest
    static let baseline=Self()
    private static let pictureKeys=["pixel","scanlines","monitor","arcade"]
    func catalogs()throws->[InterfaceVisualCatalog]{
        try [
            .init(kind:.shadowMask,options:CRTMask.allCases.map{.init(id:$0.key,title:$0.name,detail:$0.detail)},selectedID:mask.key),
            .init(kind:.displayPreset,options:CRTMode.allCases.map{.init(id:Self.pictureKeys[$0.rawValue],title:$0.name)},selectedID:Self.pictureKeys[picture.rawValue]),
            .init(kind:.scaleFilter,options:DisplayScaleFilter.allCases.map{.init(id:$0.key,title:$0.title)},selectedID:filter.key)
        ]
    }
    func applying(_ changes:[InterfaceVisualChoice])->Self?{
        guard Set(changes.map(\.kind)).count==changes.count else{return nil}
        var next=self
        for change in changes{
            switch change.kind{
            case .shadowMask:guard let m=CRTMask.allCases.first(where:{$0.key==change.optionID}) else{return nil};next.mask=m
            case .displayPreset:guard let i=Self.pictureKeys.firstIndex(of:change.optionID),let p=CRTMode(rawValue:i) else{return nil};next.picture=p
            case .scaleFilter:guard let f=DisplayScaleFilter.allCases.first(where:{$0.key==change.optionID}) else{return nil};next.filter=f
            }
        }
        return next
    }
}

/// The collection host owns the stopped GPU boundary and worker generation.
/// This model owns a single modal edit scope; it cannot start or resume a guest.
@available(macOS 12.0,*)
@MainActor final class CollectionVisualEditor:ObservableObject {
    @Published private(set) var navigator:InterfaceVisualRemoteNavigator?
    @Published private(set) var mode=0
    @Published private(set) var library:InterfaceVisualLibrary?
    @Published private(set) var catalogs:[InterfaceVisualCatalog]=[]
    @Published private(set) var profileScope=UUID()
    @Published private(set) var notice:String?
    let language:InterfaceLanguage
    let presentation:InterfacePresentation
    private let store:InterfaceGameVisualStore
    private var stored:InterfaceGameVisualStore.Snapshot?
    private let read:()->CollectionVisualSelection?
    private let commit:(CollectionVisualSelection,CollectionVisualSelection)->CollectionVisualSelection?
    private var actual:CollectionVisualSelection?
    private var host=InterfaceHostSession()
    private var studio=InterfaceVisualStudio()
    private var recall=InterfaceVisualProfileCoordinator()
    private var closed=false
    private var swatches:[String:NSImage]=[:]

    init(store:InterfaceGameVisualStore,language:InterfaceLanguage,presentation:InterfacePresentation,
         read:@escaping()->CollectionVisualSelection?,commit:@escaping(CollectionVisualSelection,CollectionVisualSelection)->CollectionVisualSelection?){
        self.store=store;self.language=language;self.presentation=presentation;self.read=read;self.commit=commit
        do{stored=try store.load(gameID:"ultimate-lotus-2");library=stored?.archive.library}
        catch{notice="Visual library unreadable. Existing data are preserved."}
        swatches=Dictionary(uniqueKeysWithValues:CRTMask.allCases.map{($0.key,$0.swatch(strength:0.55,pitch:1,compensation:true))})
        reload()
    }
    private func reload(){
        studio.invalidate();recall.invalidate();navigator=nil;profileScope=UUID()
        guard !closed,let v=read(),let c=try? v.catalogs(),
              let config=try? InterfaceHostConfiguration(features:[.display:.init(.available)]) else{actual=nil;catalogs=[];return}
        actual=v;catalogs=c
        _=try? host.open(gameID:"ultimate-lotus-2",configuration:config)
        begin()
    }
    private func begin(){
        guard catalogs.indices.contains(mode),studio.begin(catalogs[mode],host:host),let draft=studio.draft else{return}
        navigator=InterfaceVisualRemoteNavigator(snapshot:.init(draft:draft,library:library,language:language,favoriteEditing:library != nil),columns:2)
    }
    private func refreshDraft(){
        guard var n=navigator,let draft=studio.draft else{return}
        n.refresh(draft:draft,library:library,language:language,favoriteEditing:library != nil);navigator=n
    }
    func updateNavigation(_ next:InterfaceVisualRemoteNavigator){
        guard !closed,read()==actual,next.snapshot.isCurrent(studio:studio,library:library,host:host) else{return}
        navigator=next
    }
    func changeMode(_ value:Int){
        guard !closed,read()==actual,(0...3).contains(value),value != mode,studio.draft?.dirty != true,recall.pending==nil else{return}
        if let d=studio.draft{_=studio.cancel(draftID:d.id)}
        navigator=nil;mode=value;profileScope=UUID();begin()
    }
    func preview(_ option:InterfaceVisualOption)->Image?{
        guard mode==0,let image=swatches[option.id] else{return nil};return Image(nsImage:image)
    }
    private func persist(_ next:InterfaceVisualLibrary){
        guard let old=stored else{return}
        do{let archive=try InterfaceGameVisualArchive(gameID:"ultimate-lotus-2",library:next)
            stored=try store.replace(archive,expected:old);library=stored?.archive.library;notice="Visual library saved."
        }catch{notice="Visual library write rejected; reopen the editor.";stored=nil;library=nil}
        refreshDraft()
    }
    func command(_ command:InterfaceMenuCommand,search:(String)->String?,close:()->Void){
        guard !closed,read()==actual,var n=navigator else{return}
        let result=n.handle(command);navigator=n
        if case .request(let request)=result{submit(request,search:search,close:close)}
    }
    func submit(_ request:InterfaceVisualRemoteRequest,search:(String)->String?,close:()->Void){
        guard !closed,let value=actual,read()==value,let n=navigator,
              request.isCurrent(snapshot:n.snapshot,studio:studio,library:library,host:host),catalogs.indices.contains(mode) else{return}
        switch request.action{
        case .editSearch:
            if let text=search(n.snapshot.query),!closed,read()==value,
               var current=navigator,current.completeSearch(text,request:request,studio:studio,library:library,host:host){navigator=current}
        case .select(let id):
            if studio.select(id,draftID:request.draftID){refreshDraft()}
        case .setFavorite(let id,let enabled):
            if var next=library,next.setFavorite(enabled,id:id,catalog:catalogs[mode]){persist(next)}
        case .apply:
            let catalog=catalogs[mode]
            guard let intent=studio.prepare(draftID:request.draftID,current:catalog,host:host),
                  studio.isCurrent(intent,current:catalog,host:host),
                  let proposed=value.applying([.init(kind:catalog.kind,optionID:intent.optionID)]) else{return}
            let accepted=commit(value,proposed);_=studio.finish(intent)
            notice=accepted==proposed ? "Applied to Metal Presenter." : "Renderer did not confirm the requested settings."
            reload()
        case .cancel:
            if studio.cancel(draftID:request.draftID){navigator=nil;close()}
        }
    }
    func profile(_ scope:UUID,_ action:InterfaceVisualProfileAction){
        guard !closed,scope==profileScope,mode==3,let value=actual,read()==value,var next=library else{return}
        do{
            switch action{
            case .capture(let name):_=try next.capture(name:name,catalogs:catalogs);persist(next)
            case .rename(let id,let name):try next.rename(id,to:name);persist(next)
            case .remove(let id):if next.remove(id){persist(next)}
            case .recall(let id):
                guard let intent=recall.prepare(id:id,library:next,catalogs:catalogs,host:host,studio:studio),
                      recall.isCurrent(intent,library:next,catalogs:catalogs,host:host,studio:studio),
                      let proposed=value.applying(intent.changes) else{return}
                let accepted=commit(value,proposed);_=recall.finish(intent)
                notice=accepted==proposed ? "Profile applied to Metal Presenter." : "Renderer did not confirm the profile."
                reload()
            }
        }catch{notice="Profile operation rejected: "+String(describing:error)}
    }
    /// Exercise the same remote requests and profile coordinator against the actual host.
    func qualificationExercise()throws{
        func require(_ value:Bool,_ message:String)throws{
            if !value{throw CollectionError.protocolError(message)}
        }
        func activate(_ control:InterfaceVisualControl)throws{
            guard var n=navigator else{throw CollectionError.protocolError("Missing visual draft")}
            let result=n.activate(control);updateNavigation(n)
            if case .request(let request)=result{submit(request,search:{_ in "rgb"},close:{})}
            else if result == .none{throw CollectionError.protocolError("Visual action unavailable")}
        }
        guard let baseline=read() else{throw CollectionError.protocolError("Missing renderer readback")}
        try require(catalogs.map{$0.options.count} == [14,4,6],"Visual catalogs")
        try activate(.option("rgb"))
        try require(read()==baseline,"Draft unexpectedly changed renderer")
        try activate(.favorite("rgb"))
        try require(library?.isFavorite(kind:.shadowMask,id:"rgb")==true,"Favorite not saved")
        try activate(.browse(.compare))
        try require(navigator?.snapshot.comparison != nil && read()==baseline,"A/B changed renderer")
        try activate(.apply)
        try require(read()?.mask == .rgb,"Mask readback")
        changeMode(1);try activate(.option("monitor"));try activate(.apply)
        changeMode(2);try activate(.option("bilinear"));try activate(.apply)
        guard let selected=read() else{throw CollectionError.protocolError("Missing applied selection")}
        try require(selected.mask == .rgb && selected.picture == .monitor && selected.filter == .bilinear,"Three selections")
        changeMode(3);profile(profileScope,.capture("Qualification profile"))
        guard let saved=library?.profiles.last?.id else{throw CollectionError.protocolError("Profile not captured")}
        changeMode(0);try activate(.option("off"));try activate(.apply)
        changeMode(3);profile(profileScope,.recall(saved))
        try require(read()==selected,"Profile recall readback")
        changeMode(0);try activate(.option("bgr"))
        try activate(.cancel);try require(read()==selected,"Cancel changed renderer")
        print("PASS IE14 Visual Remote: real catalog draft, static A/B, favorite persistence, three Metal settings, profile capture/recall and cancel")
    }
    func invalidate(){
        closed=true;studio.invalidate();recall.invalidate();navigator=nil;profileScope=UUID();actual=nil
        if let token=host.token{_=host.close(token)}
    }
}

@available(macOS 12.0,*)
@MainActor struct CollectionVisualEditorSheet:View {
    @ObservedObject var model:CollectionVisualEditor
    let search:(String)->String?
    let done:()->Void
    var body:some View {
        VStack(spacing:8){
            Picker(InterfaceText.visualStudio.text(model.language),selection:Binding(get:{model.mode},set:{model.changeMode($0)})){
                Text(InterfaceText.shadowMasks.text(model.language)).tag(0)
                Text(InterfaceText.displayPresets.text(model.language)).tag(1)
                Text(InterfaceText.scaleFilters.text(model.language)).tag(2)
                Text(InterfaceText.profiles.text(model.language)).tag(3)
            }.pickerStyle(.segmented).disabled(model.navigator?.snapshot.draft.dirty==true).padding([.horizontal,.top])
            if let n=model.navigator{
                InterfaceVisualRemotePanel(navigator:Binding(get:{model.navigator ?? n},set:{model.updateNavigation($0)}),
                    presentation:model.presentation,theme:.demoscene,preview:{model.preview($0)},
                    submit:{model.submit($0,search:search,close:done)})
            }else if model.mode==3,let library=model.library{
                InterfaceVisualProfilesPanel(library:library,catalogs:model.catalogs,scope:model.profileScope,
                    labels:.localized(model.language),notice:model.notice,submit:{model.profile($0,$1)})
            }else{Text(InterfaceText.unavailable.text(model.language)).padding()}
            if model.mode != 3,let message=model.notice{Text(message).font(.caption).foregroundStyle(.secondary)}
            HStack{
                Text("Paused • host appearance only • no live audio").font(.caption).foregroundStyle(.secondary)
                Spacer();Button(InterfaceText.back.text(model.language),action:done)
            }.padding()
        }.frame(minWidth:640,idealWidth:1000,minHeight:500,idealHeight:680)
    }
}
