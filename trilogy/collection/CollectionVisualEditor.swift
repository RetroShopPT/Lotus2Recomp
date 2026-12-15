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
    typealias ProfileEditor = InterfaceVisualProfileEditor
    @Published private var searchKeyboard: InterfaceVirtualKeyboard?
    @Published private(set) var profileEditor: ProfileEditor?
    @Published private(set) var banner: InterfaceNotice?
    private var searchBridge = InterfaceVisualSearchKeyboard()
    private var messages = InterfaceNoticeCenter()
    private var sequence: UInt64 = 0

    var keyboard: InterfaceVirtualKeyboard? { profileEditor?.keyboard ?? searchKeyboard }
    var navigationPage: UUID? {
        keyboard?.id ?? profileEditor?.navigator.snapshot.scope.pageID ?? navigator?.snapshot.draft.id
    }
    private var context: ProfileEditor.Context {
        .init(host: host, catalogs: catalogs, studio: studio, recall: recall)
    }

    private func startProfiles() {
        guard mode == 3, !closed, let library = library, libraryIsCurrent() else { return }
        guard let editor = try? ProfileEditor(context: context, store: store, language: language),
              editor.archive.library == library else {
            rejectProfileEdit(.profileStale)
            return
        }
        profileEditor = editor
        profileScope = editor.navigator.snapshot.scope.pageID
    }

    private func rejectProfileEdit(_ reason: InterfaceText) {
        profileEditor?.invalidate()
        profileEditor = nil
        profileScope = UUID()
        stored = nil
        library = nil
        report(reason, .error, error: reason.text(language))
    }

    // A view can adjust focus and keyboard layout, never replace the store
    // snapshot or roll back a newer edit through a captured binding.
    func updateProfileEditor(_ next: ProfileEditor) {
        guard !closed, var editor = profileEditor, next.navigator.snapshot.scope == editor.navigator.snapshot.scope,
              editor.keyboard?.id == next.keyboard?.id else { return }
        if let key = next.keyboard { editor.updateKeyboard(key) }
        else { editor.updateMenu(next.navigator) }
        profileEditor = editor
    }

    func receiveProfile(_ input: ProfileEditor.Input, close: () -> Void) {
        dispatchProfile(close: close) { $0.receive(input, context: $1) }
    }

    private func dispatchProfile(close: () -> Void,
                                 _ send: (inout ProfileEditor, ProfileEditor.Context) -> ProfileEditor.Outcome) {
        guard !closed, mode == 3, var editor = profileEditor else { return }
        guard let actual = actual, read() == actual else {
            rejectProfileEdit(.profileStale)
            return
        }
        let outcome = send(&editor, context)
        switch outcome {
        case .back:
            profileEditor = nil
            profileScope = UUID()
            close()
            return
        case .stale, .failed:
            rejectProfileEdit(outcome == .stale ? .profileStale : .profileFailed)
            return
        case .saved, .renamed:
            // Reflect the verified store snapshot into favorites and recall.
            guard let fresh = try? store.load(gameID: "ultimate-lotus-2"), fresh.archive == editor.archive else {
                rejectProfileEdit(.profileStale)
                return
            }
            stored = fresh
            library = fresh.archive.library
            notice = nil
        case .editing, .cancelled, .unchanged, .duplicate, .none: break
        }
        if let event = editor.takeNotice(sequence: sequence + 1) {
            sequence += 1
            if messages.post(event, host: host, now: ProcessInfo.processInfo.systemUptime) {
                banner = messages.visible.first
            }
        }
        profileScope = editor.navigator.snapshot.scope.pageID
        profileEditor = editor
    }

    func profilePreview(_ id: String) -> Image? {
        swatches[id].map { Image(nsImage: $0) }
    }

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
        searchKeyboard = nil
        profileEditor?.invalidate()
        profileEditor = nil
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

    func updateKeyboard(_ next: InterfaceVirtualKeyboard) {
        guard !closed, let current = keyboard, next.id == current.id,
              current.completion == nil, next.scope == current.scope else { return }
        if profileEditor != nil { profileEditor?.updateKeyboard(next) }
        else { searchKeyboard = next }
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
        if result.purpose == .profileName {
            receiveProfile(.completed(result), close: {})
            return
        }
        searchKeyboard = nil
        defer { searchBridge.invalidate() }
        guard case .submitted = result.result, let value = actual, read() == value,
              result.scope.isCurrent(host: host), libraryIsCurrent(),
              var n = navigator, searchBridge.finish(editor, navigator: &n, studio: studio,
                                                     library: library, host: host) else { return }
        navigator = n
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
        if mode == 3 { startProfiles(); return }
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
        discardText()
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
        if profileEditor != nil {
            dispatchProfile(close: close) { $0.handle(command, context: $1) }
            return
        }
        if var editor = searchKeyboard {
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
            searchKeyboard = searchBridge.begin(request, navigator: n, studio: studio, library: library, host: host)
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
    enum ProfileAction { case remove(UUID), recall(UUID) }

    func profile(_ scope: UUID, _ action: ProfileAction) {
        guard !closed, keyboard == nil, scope == profileScope, mode == 3, profileEditor != nil,
              let value = actual, read() == value, var next = library, libraryIsCurrent() else { return }
        switch action {
        case .remove(let id):
            guard next.remove(id) else { return }
            profileEditor = nil
            persist(next, title: .delete)
            startProfiles()
        case .recall(let id):
            guard let intent = recall.prepare(id: id, library: next, catalogs: catalogs, host: host, studio: studio),
                  recall.isCurrent(intent, library: next, catalogs: catalogs, host: host, studio: studio),
                  let proposed = value.applying(intent.changes) else { return }
            let accepted = commit(value, proposed)
            _ = recall.finish(intent)
            reload()
            let success = accepted == proposed && actual == proposed
            report(.profiles, success ? .success : .error, error: success ? nil : "Renderer did not confirm the profile.")
        }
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
        try require(catalogs.map{$0.options.count} == [18,4,6],"Visual catalogs")
        try activate(.search)
        typeNatively { _ in "rgb" }
        guard var editor = keyboard, case .completed(let text) = editor.activate(.done, editorID: editor.id)
        else { throw CollectionError.protocolError("Missing IE16 search editor") }
        updateKeyboard(editor)
        completeText(text)
        try require(navigator?.snapshot.query == "rgb" && read() == baseline, "IE16 scoped search failed")
        try activate(.clearSearch)
        try activate(.option("rgb"))
        try require(read()==baseline,"Draft unexpectedly changed renderer")
        try activate(.favorite("rgb"))
        try require(library?.isFavorite(kind:.shadowMask,id:"rgb")==true,"Favorite not saved")
        try activate(.browse(.compare))
        try require(navigator?.snapshot.comparison != nil && read()==baseline,"A/B changed renderer")
        try activate(.apply)
        try require(read()?.mask == .rgb && banner?.event.severity == .success,"Mask readback and notification")
        for mask in [CRTMask.rgbSlot, .bgrSlot, .horizontal, .roundDot] {
            try activate(.option(mask.key))
            try activate(.apply)
            try require(read()?.mask == mask, "D14 mask readback")
        }
        changeMode(1);try activate(.option("monitor"));try activate(.apply)
        changeMode(2);try activate(.option("bilinear"));try activate(.apply)
        guard let selected=read() else{throw CollectionError.protocolError("Missing applied selection")}
        try require(selected.mask == .roundDot && selected.picture == .monitor && selected.filter == .bilinear,"Three selections")
        changeMode(3)
        guard let request = profileEditor?.navigator.request(for: "capture") else {
            throw CollectionError.protocolError("Missing IE16 save action")
        }
        receiveProfile(.menu(request), close: {})
        typeNatively { _ in "Qualification profile" }
        guard var name = keyboard, case .completed(let capture) = name.activate(.done, editorID: name.id)
        else { throw CollectionError.protocolError("Missing IE16 capture editor") }
        updateKeyboard(name)
        completeText(capture)
        try require(banner?.event.severity == .success, "Profile save notification missing")
        guard let saved=library?.profiles.last?.id else{throw CollectionError.protocolError("Profile not captured")}
        guard let second = profileEditor?.navigator.request(for: "capture") else {
            throw CollectionError.protocolError("Editor did not rearm")
        }
        receiveProfile(.menu(second), close: {})
        typeNatively { _ in "qualification profile" }
        guard let duplicate = keyboard?.id else { throw CollectionError.protocolError("Missing retry editor") }
        finishTyping(id: duplicate)
        try require(profileEditor?.feedback == .profileDuplicate && keyboard?.text == "qualification profile" &&
                    keyboard?.id != duplicate && library?.profiles.count == 1 && read() == selected, "Duplicate profile")
        command(.back, close: {})
        changeMode(0);try activate(.option("off"));try activate(.apply)
        changeMode(3);profile(profileScope,.recall(saved))
        try require(read()==selected,"Profile recall readback")
        changeMode(0);try activate(.option("bgr"))
        try activate(.cancel);try require(read()==selected,"Cancel changed renderer")
        print("PASS IE16/D14 four new mask readbacks, search, draft, static A/B, favorites, three Metal settings, OSD, keyboard profile capture/recall and cancel")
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

    private struct Removal {
        let scope: UUID
        let id: UUID
        let name: String
    }
    @State private var removal: Removal?

    var body: some View {
        VStack(spacing: 8) {
            if model.keyboard == nil { tabs }
            if let editor = model.profileEditor {
                let page = editor.navigator.snapshot.scope.pageID
                InterfaceVisualProfileEditorPanel(editor: Binding(get: {
                    guard let next = model.profileEditor, next.navigator.snapshot.scope.pageID == page else { return editor }
                    return next
                }, set: { model.updateProfileEditor($0) }), presentation: model.presentation,
                    preview: model.profilePreview, submit: { model.receiveProfile($0, close: done) })
                    .id(page)
            } else if let keyboard = model.keyboard {
                InterfaceVirtualKeyboardPanel(keyboard: Binding(
                    get: { model.keyboard?.id == keyboard.id ? model.keyboard ?? keyboard : keyboard },
                    set: { model.updateKeyboard($0) }),
                    presentation: model.presentation, complete: model.completeText)
                    .id(keyboard.id)
            } else if let n = model.navigator {
                InterfaceVisualRemotePanel(navigator: Binding(get: { model.navigator ?? n }, set: { model.updateNavigation($0) }),
                    presentation: model.presentation, theme: .demoscene, preview: { model.preview($0) },
                    submit: { model.submit($0, close: done) })
            } else {
                Text(InterfaceText.unavailable.text(model.language)).padding()
                Spacer()
            }
            if let keyboard = model.keyboard {
                HStack {
                    Button { model.typeNatively(typeText) } label: {
                        Label(InterfaceText.keyboard.text(model.language) + " (macOS)", systemImage: "keyboard")
                    }
                    Spacer()
                    Button(InterfaceText.cancel.text(model.language)) {
                        if model.keyboard?.id == keyboard.id { model.command(.back, close: done) }
                    }
                    Button(InterfaceText.done.text(model.language)) { model.finishTyping(id: keyboard.id) }
                        .disabled(keyboard.purpose.submittedText(keyboard.text) == nil)
                }.padding(.horizontal)
            } else {
                footer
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

    private var tabs: some View {
        Picker(InterfaceText.visualStudio.text(model.language),
               selection: Binding(get: { model.mode }, set: { model.changeMode($0) })) {
            Text(InterfaceText.shadowMasks.text(model.language)).tag(0)
            Text(InterfaceText.displayPresets.text(model.language)).tag(1)
            Text(InterfaceText.scaleFilters.text(model.language)).tag(2)
            Text(InterfaceText.profiles.text(model.language)).tag(3)
        }.pickerStyle(.segmented).disabled(model.navigator?.snapshot.draft.dirty == true).padding([.horizontal, .top])
    }

    private var footer: some View {
        HStack {
            if let library = model.library, model.profileEditor != nil {
                let labels = InterfaceVisualProfilesPanel.Labels.localized(model.language)
                let scope = model.profileScope
                Menu(labels.recall) {
                    ForEach(library.profiles) { profile in
                        let changes = library.changes(for: profile.id, catalogs: model.catalogs)
                        let status = changes == nil ? labels.unavailable : (changes?.isEmpty == true ? labels.active : "")
                        Button(status.isEmpty ? profile.name : profile.name + " · " + status) {
                            model.profile(scope, .recall(profile.id))
                        }.disabled(changes?.isEmpty != false)
                    }
                }.disabled(library.profiles.isEmpty).fixedSize()
                Menu(labels.remove) {
                    ForEach(library.profiles) { profile in
                        Button(profile.name) { removal = .init(scope: scope, id: profile.id, name: profile.name) }
                    }
                }.disabled(library.profiles.isEmpty).fixedSize()
                 .confirmationDialog(labels.confirmRemove, isPresented: Binding(
                     get: { removal?.scope == model.profileScope },
                     set: { if !$0 { removal = nil } }), titleVisibility: .visible, presenting: removal) { target in
                     Button(labels.remove, role: .destructive) { model.profile(target.scope, .remove(target.id)) }
                     Button(labels.cancel, role: .cancel) {}
                 } message: { target in Text(target.name) }
            }
            if let banner = model.banner, model.profileEditor?.feedback == nil {
                InterfaceNoticeOverlay(notices: [banner], language: model.language)
                    .padding(.vertical, -8)
                    .frame(maxWidth: 384)
                    .allowsHitTesting(false)
            } else if model.mode != 3 {
                Text("Paused • display settings only • audio stays paused").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if model.profileEditor == nil { Button(InterfaceText.back.text(model.language), action: done) }
        }.padding(.horizontal)
    }
}
