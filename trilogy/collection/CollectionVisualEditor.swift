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

    // The host serializes every edit. Only the currently visible editor can
    // submit, and a submitted search never writes to the renderer or store.
    @Published private(set) var keyboard: InterfaceVirtualKeyboard?
    @Published private(set) var banner: InterfaceNotice?
    private var searchBridge = InterfaceVisualSearchKeyboard()
    private var renameID: UUID?
    private var messages = InterfaceNoticeCenter()
    private var sequence: UInt64 = 0

    private func report(_ title: InterfaceText, _ severity: InterfaceNoticeSeverity, error: String? = nil) {
        notice = error
        guard let token = host.token else { return }
        sequence += 1
        let event = InterfaceNoticeEvent(session: token, sequence: sequence, severity: severity,
                                         title: title.text(language), duration: 3)
        if messages.post(event, host: host, now: ProcessInfo.processInfo.systemUptime) {
            banner = messages.visible.first
        }
    }

    func expireNotices(now: Double) {
        if messages.update(host: host, now: now), banner != messages.visible.first {
            banner = messages.visible.first
        }
    }

    private func discardText() {
        searchBridge.invalidate()
        keyboard = nil
        renameID = nil
    }

    // Reject a stale library even for recall, which would otherwise bypass
    // the store's write-time comparison. A corrupt library stays untouched.
    private func libraryIsCurrent() -> Bool {
        guard let library = library else { return true }
        guard let current = try? store.load(gameID: "ultimate-lotus-2"),
              current.archive.library == library else {
            report(.profiles, .error, error: "Visual library changed or is unreadable. Reopen the editor.")
            return false
        }
        return true
    }

    func editProfile(scope: UUID, id: UUID? = nil) {
        guard !closed, mode == 3, profileScope == scope, keyboard == nil,
              let value = actual, value == read(), let library = library, libraryIsCurrent(),
              let token = host.token, let revision = host.revision else { return }
        var initial = ""
        if let id = id {
            guard let profile = library.profile(id) else { return }
            initial = profile.name
        } else if library.profiles.count >= InterfaceVisualLibrary.maxProfiles { return }
        let page = InterfaceMenuScope(pageID: scope, session: token, revision: revision)
        renameID = id
        keyboard = InterfaceVirtualKeyboard(scope: page, purpose: .profileName,
                                            language: language, initialText: initial)
    }

    func updateKeyboard(_ next: InterfaceVirtualKeyboard) {
        guard !closed, let current = keyboard, next.id == current.id,
              current.completion == nil, next.scope == current.scope else { return }
        keyboard = next
    }

    func typeNatively(_ typeText: (String) -> String?) {
        guard var editor = keyboard, let text = typeText(editor.text) else { return }
        if editor.replaceText(text, editorID: editor.id) { updateKeyboard(editor) }
        else if keyboard?.id == editor.id {
            report(.keyboard, .warning, error: "Text is too long or contains a control character.")
        }
    }

    /// Keep Done reachable without scrolling, including on the kana page.
    func finishTyping(id: UUID) {
        guard var editor = keyboard, editor.id == id,
              case .completed(let result) = editor.activate(.done, editorID: id) else { return }
        updateKeyboard(editor)
        completeText(result)
    }

    func completeText(_ result: InterfaceKeyboardCompletion) {
        guard !closed, let editor = keyboard, editor.completion == result,
              editor.id == result.editorID else { return }
        let target = renameID
        keyboard = nil
        renameID = nil
        defer { searchBridge.invalidate() }
        guard case .submitted(let text) = result.result,
              let value = actual, read() == value, result.scope.isCurrent(host: host),
              libraryIsCurrent() else { return }
        switch result.purpose {
        case .search:
            guard var n = navigator, searchBridge.finish(editor, navigator: &n, studio: studio,
                                                         library: library, host: host) else { return }
            navigator = n
        case .profileName:
            guard result.scope.pageID == profileScope else { return }
            if let id = target { profile(profileScope, .rename(id, text)) }
            else { profile(profileScope, .capture(text)) }
        }
    }

    init(store:InterfaceGameVisualStore,language:InterfaceLanguage,presentation:InterfacePresentation,
         read:@escaping()->CollectionVisualSelection?,commit:@escaping(CollectionVisualSelection,CollectionVisualSelection)->CollectionVisualSelection?){
        self.store=store;self.language=language;self.presentation=presentation;self.read=read;self.commit=commit
        do{stored=try store.load(gameID:"ultimate-lotus-2");library=stored?.archive.library}
        catch{notice="Visual library unreadable. Existing data are preserved."}
        swatches=Dictionary(uniqueKeysWithValues:CRTMask.allCases.map{($0.key,$0.swatch(strength:0.55,pitch:1,compensation:true))})
        reload()
    }
    private func reload(){
        discardText()
        messages = InterfaceNoticeCenter()
        banner = nil
        if let token = host.token { _ = host.close(token) }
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
        guard !closed,keyboard == nil,read()==actual,next.snapshot.isCurrent(studio:studio,library:library,host:host) else{return}
        navigator=next
    }
    func changeMode(_ value:Int){
        guard !closed,keyboard == nil,read()==actual,(0...3).contains(value),value != mode,studio.draft?.dirty != true,recall.pending==nil else{return}
        if let d=studio.draft{_=studio.cancel(draftID:d.id)}
        navigator=nil;mode=value;profileScope=UUID();begin()
    }
    func preview(_ option:InterfaceVisualOption)->Image?{
        guard mode==0,let image=swatches[option.id] else{return nil};return Image(nsImage:image)
    }
    private func persist(_ next:InterfaceVisualLibrary, title: InterfaceText){
        guard let old=stored else{return}
        do{let archive=try InterfaceGameVisualArchive(gameID:"ultimate-lotus-2",library:next)
            stored = try store.replace(archive, expected: old)
            library = stored?.archive.library
            profileScope = UUID()
            report(title, .success)
        } catch {
            report(title, .error, error: "Visual library write rejected. Reopen the editor.")
            stored = nil
            library = nil
        }
        refreshDraft()
    }
    func command(_ command: InterfaceMenuCommand, close: () -> Void) {
        guard !closed else { return }
        if var editor = keyboard {
            let result = editor.handle(command)
            updateKeyboard(editor)
            if case .completed(let completion) = result { completeText(completion) }
            return
        }
        guard read() == actual, var n = navigator else { return }
        let result = n.handle(command)
        navigator = n
        if case .request(let request) = result { submit(request, close: close) }
    }
    func submit(_ request: InterfaceVisualRemoteRequest, close: () -> Void) {
        guard !closed, keyboard == nil, let value = actual, read() == value, let n = navigator,
              request.isCurrent(snapshot:n.snapshot,studio:studio,library:library,host:host),catalogs.indices.contains(mode) else{return}
        switch request.action {
        case .editSearch:
            guard libraryIsCurrent() else { return }
            keyboard = searchBridge.begin(request, navigator: n, studio: studio, library: library, host: host)
        case .select(let id):
            if studio.select(id,draftID:request.draftID){refreshDraft()}
        case .setFavorite(let id,let enabled):
            if var next=library,next.setFavorite(enabled,id:id,catalog:catalogs[mode]){persist(next, title: enabled ? .addFavorite : .removeFavorite)}
        case .apply:
            let catalog=catalogs[mode]
            guard let intent=studio.prepare(draftID:request.draftID,current:catalog,host:host),
                  studio.isCurrent(intent,current:catalog,host:host),
                  let proposed=value.applying([.init(kind:catalog.kind,optionID:intent.optionID)]) else{return}
            let accepted=commit(value,proposed);_=studio.finish(intent)
            reload()
            let success = accepted == proposed && actual == proposed
            report(.apply, success ? .success : .error, error: success ? nil : "Renderer did not confirm the requested settings.")
        case .cancel:
            if studio.cancel(draftID:request.draftID){navigator=nil;close()}
        }
    }
    func profile(_ scope:UUID,_ action:InterfaceVisualProfileAction){
        guard !closed, keyboard == nil, scope == profileScope, mode == 3,
              let value = actual, read() == value, var next = library, libraryIsCurrent() else { return }
        do{
            switch action{
            case .capture(let name):_=try next.capture(name:name,catalogs:catalogs);persist(next, title: .saveCurrent)
            case .rename(let id,let name):try next.rename(id,to:name);persist(next, title: .rename)
            case .remove(let id):if next.remove(id){persist(next, title: .delete)}
            case .recall(let id):
                guard let intent=recall.prepare(id:id,library:next,catalogs:catalogs,host:host,studio:studio),
                      recall.isCurrent(intent,library:next,catalogs:catalogs,host:host,studio:studio),
                      let proposed=value.applying(intent.changes) else{return}
                let accepted=commit(value,proposed);_=recall.finish(intent)
                reload()
                let success = accepted == proposed && actual == proposed
                report(.profiles, success ? .success : .error, error: success ? nil : "Renderer did not confirm the profile.")
            }
        } catch { report(.profiles, .error, error: "Profile operation rejected. " + String(describing: error)) }
    }
    /// Exercise the same remote requests and profile coordinator against the actual host.
    func qualificationExercise()throws{
        func require(_ value:Bool,_ message:String)throws{
            if !value{throw CollectionError.protocolError(message)}
        }
        func activate(_ control:InterfaceVisualControl)throws{
            guard var n=navigator else{throw CollectionError.protocolError("Missing visual draft")}
            let result=n.activate(control);updateNavigation(n)
            if case .request(let request)=result{submit(request,close:{})}
            else if result == .none{throw CollectionError.protocolError("Visual action unavailable")}
        }
        guard let baseline=read() else{throw CollectionError.protocolError("Missing renderer readback")}
        try require(catalogs.map{$0.options.count} == [14,4,6],"Visual catalogs")
        try activate(.search)
        typeNatively { _ in "rgb" }
        guard var editor = keyboard, case .completed(let text) = editor.activate(.done, editorID: editor.id)
        else { throw CollectionError.protocolError("Missing IE15 search editor") }
        updateKeyboard(editor)
        completeText(text)
        try require(navigator?.snapshot.query == "rgb" && read() == baseline, "IE15 scoped search failed")
        try activate(.clearSearch)
        try activate(.option("rgb"))
        try require(read()==baseline,"Draft unexpectedly changed renderer")
        try activate(.favorite("rgb"))
        try require(library?.isFavorite(kind:.shadowMask,id:"rgb")==true,"Favorite not saved")
        try activate(.browse(.compare))
        try require(navigator?.snapshot.comparison != nil && read()==baseline,"A/B changed renderer")
        try activate(.apply)
        try require(read()?.mask == .rgb && banner?.event.severity == .success,"Mask readback and notification")
        changeMode(1);try activate(.option("monitor"));try activate(.apply)
        changeMode(2);try activate(.option("bilinear"));try activate(.apply)
        guard let selected=read() else{throw CollectionError.protocolError("Missing applied selection")}
        try require(selected.mask == .rgb && selected.picture == .monitor && selected.filter == .bilinear,"Three selections")
        changeMode(3)
        editProfile(scope: profileScope)
        typeNatively { _ in "Qualification profile" }
        guard var name = keyboard, case .completed(let capture) = name.activate(.done, editorID: name.id)
        else { throw CollectionError.protocolError("Missing IE15 capture editor") }
        updateKeyboard(name)
        completeText(capture)
        try require(banner?.event.severity == .success, "Profile save notification missing")
        guard let saved=library?.profiles.last?.id else{throw CollectionError.protocolError("Profile not captured")}
        changeMode(0);try activate(.option("off"));try activate(.apply)
        changeMode(3);profile(profileScope,.recall(saved))
        try require(read()==selected,"Profile recall readback")
        changeMode(0);try activate(.option("bgr"))
        try activate(.cancel);try require(read()==selected,"Cancel changed renderer")
        print("PASS IE15 search, draft, static A/B, favorites, three Metal settings, OSD, keyboard profile capture/recall and cancel")
    }
    func invalidate(){
        discardText()
        messages = InterfaceNoticeCenter()
        banner = nil
        closed=true;studio.invalidate();recall.invalidate();navigator=nil;profileScope=UUID();actual=nil
        if let token=host.token{_=host.close(token)}
    }
}

@available(macOS 12.0,*)
@MainActor struct CollectionVisualEditorSheet: View {
    @ObservedObject var model: CollectionVisualEditor
    let typeText: (String) -> String?
    let done: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if let keyboard = model.keyboard {
                InterfaceVirtualKeyboardPanel(keyboard: Binding(
                    get: { model.keyboard ?? keyboard }, set: { model.updateKeyboard($0) }),
                    presentation: model.presentation, complete: model.completeText)
                    .id(keyboard.id)
                HStack {
                    Button { model.typeNatively(typeText) } label: {
                        Label(InterfaceText.keyboard.text(model.language) + " (macOS)", systemImage: "keyboard")
                    }
                    Spacer()
                    Button(InterfaceText.cancel.text(model.language)) { model.command(.back, close: done) }
                    Button(InterfaceText.done.text(model.language)) { model.finishTyping(id: keyboard.id) }
                        .disabled(keyboard.purpose.submittedText(keyboard.text) == nil)
                }.padding(.horizontal)
            } else {
                studio
            }
            if let message = model.notice {
                Text(message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, 8)
        .frame(minWidth: 640, idealWidth: 1000, minHeight: 500, idealHeight: 680)
        .task(id: model.banner?.id) {
            guard let banner = model.banner else { return }
            let remaining = max(0, banner.expiresAt - ProcessInfo.processInfo.systemUptime)
            do { try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000) + 1_000_000) }
            catch { return }
            if !Task.isCancelled { model.expireNotices(now: ProcessInfo.processInfo.systemUptime) }
        }
    }

    @ViewBuilder private var studio: some View {
        Picker(InterfaceText.visualStudio.text(model.language),
               selection: Binding(get: { model.mode }, set: { model.changeMode($0) })) {
            Text(InterfaceText.shadowMasks.text(model.language)).tag(0)
            Text(InterfaceText.displayPresets.text(model.language)).tag(1)
            Text(InterfaceText.scaleFilters.text(model.language)).tag(2)
            Text(InterfaceText.profiles.text(model.language)).tag(3)
        }.pickerStyle(.segmented).disabled(model.navigator?.snapshot.draft.dirty == true).padding([.horizontal, .top])
        if let n = model.navigator {
            InterfaceVisualRemotePanel(navigator: Binding(get: { model.navigator ?? n }, set: { model.updateNavigation($0) }),
                presentation: model.presentation, theme: .demoscene, preview: { model.preview($0) },
                submit: { model.submit($0, close: done) })
        } else if model.mode == 3, let library = model.library {
            let scope = model.profileScope
            HStack {
                Label(InterfaceText.keyboard.text(model.language), systemImage: "keyboard")
                Button(InterfaceText.saveCurrent.text(model.language)) { model.editProfile(scope: scope) }
                    .disabled(library.profiles.count >= InterfaceVisualLibrary.maxProfiles)
                Menu(InterfaceText.rename.text(model.language)) {
                    ForEach(library.profiles) { profile in
                        Button(profile.name) { model.editProfile(scope: scope, id: profile.id) }
                    }
                }.disabled(library.profiles.isEmpty).fixedSize()
                Spacer()
            }.padding(.horizontal)
            InterfaceVisualProfilesPanel(library: library, catalogs: model.catalogs, scope: scope,
                labels: .localized(model.language), submit: { model.profile($0,$1) })
        } else {
            Text(InterfaceText.unavailable.text(model.language)).padding()
        }
        HStack {
            if let banner = model.banner {
                InterfaceNoticeOverlay(notices: [banner], language: model.language)
                    .padding(.vertical, -8)
                    .frame(maxWidth: 384)
                    .allowsHitTesting(false)
            } else {
                Text("Paused • display settings only • audio stays paused").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(InterfaceText.back.text(model.language), action: done)
        }.padding(.horizontal)
    }
}
