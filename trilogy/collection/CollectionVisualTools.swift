import AppKit
import SwiftUI

enum CollectionVisualTools {
    static func gameID(_ game:CatalogGame)->String? {
        switch game.id {
        case "lotus1": return "ultimate-lotus-1"
        case "lotus2": return "ultimate-lotus-2"
        case "lotus3": return "ultimate-lotus-3"
        default:return nil
        }
    }
    private struct LotusSettingsVisualPayload:Decodable {
        let schema:Int
        let visualLibrary:Data?
    }
    static func readArchive(_ url:URL,gameID:String)throws->InterfaceGameVisualArchive {
        // The published Lotus II IE12 backup v2 contains a visual library.
        // Extract that field only; never restore game/CPU/audio/input preferences.
        if url.pathExtension.lowercased()=="lotusbackup" {
            guard gameID=="ultimate-lotus-2" else{throw InterfaceGameVisualArchive.Failure.wrongGame}
            let envelope=try BackupEngine.inspect(BackupEngine.read(url),game:gameID)
            let payload=try JSONDecoder().decode(LotusSettingsVisualPayload.self,from:envelope.payload)
            guard payload.schema==2,let bytes=payload.visualLibrary else{throw InterfaceGameVisualArchive.Failure.invalidArchive}
            return try .init(gameID:gameID,library:InterfaceVisualLibrary.decode(bytes))
        }

        let v=try url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard url.isFileURL,v.isRegularFile==true,v.isSymbolicLink != true,let size=v.fileSize,
              size>0,size<=InterfaceGameVisualArchive.maxBytes else{throw InterfaceGameVisualArchive.Failure.invalidArchive}
        let h=try FileHandle(forReadingFrom:url);defer{try? h.close()}
        let bytes=try h.read(upToCount:InterfaceGameVisualArchive.maxBytes+1) ?? Data()
        guard bytes.count==size else{throw InterfaceGameVisualArchive.Failure.invalidArchive}
        return try InterfaceGameVisualArchive.decode(bytes,expectedGameID:gameID)
    }
    static func export(_ archive:InterfaceGameVisualArchive,to url:URL)throws {
        guard url.isFileURL else{throw InterfaceGameVisualArchive.Failure.invalidArchive}
        let bytes=try archive.data()
        try bytes.write(to:url,options:.withoutOverwriting)
        guard try readArchive(url,gameID:archive.gameID)==archive else{throw InterfaceGameVisualArchive.Failure.invalidArchive}
    }
    static func describe(_ archive:InterfaceGameVisualArchive)->String {
        let library=archive.library
        let names=library.profiles.prefix(8).map{$0.name}.joined(separator:"\n")
        return "\(library.favorites.count) favorites · \(library.profiles.count) profiles" +
            (names.isEmpty ? "":"\n\n"+names) +
            (library.profiles.count>8 ? "\n…":"") +
            "\n\nStored selections only. Open Visual Studio in a paused Lotus II Metal session to apply compatible profiles."
    }
}

@available(macOS 12.0,*)
@MainActor final class CollectionMenuModel:ObservableObject {
    @Published var navigator:InterfaceMenuNavigator
    let language:InterfaceLanguage
    let presentation:InterfacePresentation
    private var host=InterfaceHostSession()
    private let read:()->String?
    private let initial:String
    private var completed=false
    private var destination:String?
    init?(selected:String,language:InterfaceLanguage,presentation:InterfacePresentation = .init(),read:@escaping()->String?){
        self.read=read;self.initial=selected;self.language=language;self.presentation=presentation
        guard let config=try? InterfaceHostConfiguration(features:[:]),
              (try? host.open(gameID:"ultimate-lotus-trilogy",configuration:config)) != nil,
              let session=host.token,let revision=host.revision else{return nil}
        // All cards can be inspected. Selecting a card is NOT authorization to launch a guest.
        let items=CatalogGame.entries.map { game in
            InterfaceMenuItem(id:game.id,title:"\(game.year) — "+game.title,
                detail:game.spec==nil ? InterfaceText.unavailable.text(language)+" • "+game.note : InterfaceText.experimental.text(language)+" • "+game.note)
        }
        guard let snap=try? InterfaceMenuSnapshot(scope:.init(session:session,revision:revision),items:items) else{return nil}
        navigator=InterfaceMenuNavigator(snapshot:snap,columns:2,preferredID:selected)
    }
    func command(_ command:InterfaceMenuCommand,complete:()->Void){
        guard !completed,read()==initial else{return}
        if case .request(let request)=navigator.handle(command){submit(request,complete:complete)}
    }
    func submit(_ request:InterfaceMenuRequest,complete:()->Void){
        guard !completed,read()==initial,request.isCurrent(snapshot:navigator.snapshot,host:host) else{return}
        if case .activate(let id)=request.route {
            guard CatalogGame.entries.contains(where:{$0.id==id}) else{return}
            destination=id
        }
        completed=true;complete()
    }
    func finish()->String?{
        let result=read()==initial ? destination:nil
        destination=nil;completed=true
        if let token=host.token{_=host.close(token)}
        return result
    }
}
@available(macOS 12.0,*)
@MainActor struct CollectionMenuSheet:View {
    @ObservedObject var model:CollectionMenuModel
    let complete:()->Void
    var body:some View {
        InterfaceMenuPanel(navigator:$model.navigator,title:InterfaceText.gameLibrary.text(model.language),
            language:model.language,theme:.demoscene,presentation:model.presentation,submit:{model.submit($0,complete:complete)})
            .frame(minWidth:600,idealWidth:780,minHeight:400,idealHeight:500)
    }
}
@available(macOS 12.0,*)
@MainActor final class CollectionMenuWindow:NSWindow {
    let controller = CollectionControllerSampler()
    var navigationPage: () -> UUID? = { nil }
    var route:((InterfaceMenuCommand)->Void)?

    func endNavigation() {
        controller.stop()
        route = nil
        navigationPage = { nil }
        customNavigationAllowed = { false }
    }
    var customNavigationAllowed:()->Bool = {true}
    override func sendEvent(_ event:NSEvent) {
        guard customNavigationAllowed() else{super.sendEvent(event);return}
        let editing=firstResponder is NSTextView || firstResponder is NSTextField
        if let command=InterfaceMenuAppKitKeys.command(for:event,menuFocused:isKeyWindow && NSApp.isActive,textEditing:editing),let route=route {
            route(command);return
        }
        if route != nil,isKeyWindow,NSApp.isActive,!editing,event.type == .keyDown,event.isARepeat,
           event.modifierFlags.intersection([.command,.control,.option,.shift]).isEmpty,
           [UInt16(36),76,49,53].contains(event.keyCode){return}
        super.sendEvent(event)
    }
}
