import Cocoa
import SwiftUI

/// The launcher routes existing Studio pages, never engine commands.
@available(macOS 12.0, *)
@MainActor final class LotusMenuModel: ObservableObject {
    @Published var navigator:InterfaceMenuNavigator
    let language:InterfaceLanguage
    let theme:InterfaceTheme
    private var host:InterfaceHostSession
    private let captured:AmigaGameConfiguration
    private let read:()->AmigaGameConfiguration?
    private let destinations:[String:Int]
    private var selected:Int?
    private var valid=true

    init?(profile:InterfaceProfile,configuration:AmigaGameConfiguration,
          language:InterfaceLanguage,theme:InterfaceTheme,read:@escaping()->AmigaGameConfiguration?) {
        self.language=language;self.theme=theme;self.captured=configuration;self.read=read
        var host=InterfaceHostSession()
        guard let config=try? InterfaceHostConfiguration(features:[:]),
              (try? host.open(gameID:"ultimate-lotus-2",configuration:config)) != nil,
              let token=host.token,let revision=host.revision else{return nil}
        self.host=host
        destinations=Dictionary(uniqueKeysWithValues:profile.pages.map{("page."+String($0.id),$0.id)})
        // Game-specific titles belong to the Lotus adapter, not the shared menu graph.
        func title(_ p:InterfacePage)->String {
            let i=InterfaceLanguage.allCases.firstIndex(of:language) ?? 0
            switch p.id {
            case 0:return InterfaceStudioText.cpu.text(language)
            case 1:return InterfaceText.display.text(language)
            case 2:return InterfaceText.shadowMasks.text(language)
            case 3:return InterfaceText.audio.text(language)
            case 4:return InterfaceText.controllers.text(language)
            case 5:return ["Play","Jogar","Jugar","Jouer","Gioca","Spielen","プレイ"][i]
            case 6:return ["Enhancements","Melhorias","Mejoras","Améliorations","Miglioramenti","Verbesserungen","拡張機能"][i]
            case 7:return ["Updates","Atualizações","Actualizaciones","Mises à jour","Aggiornamenti","Updates","アップデート"][i]
            case 8:return ["Engine Dashboard","Painel dos motores","Panel de motores","Tableau des moteurs","Pannello motori","Engine-Übersicht","エンジンダッシュボード"][i]
            case 9:return ["Game Archive","Arquivo do jogo","Archivo del juego","Archives du jeu","Archivio del gioco","Spielarchiv","ゲームアーカイブ"][i]
            default:return p.title
            }
        }
        let items=profile.pages.map{InterfaceMenuItem(id:"page."+String($0.id),title:title($0),detail:$0.detail)}
        guard let snapshot=try? InterfaceMenuSnapshot(scope:.init(session:token,revision:revision),items:items) else{return nil}
        navigator=InterfaceMenuNavigator(snapshot:snapshot,columns:2)
    }
    func command(_ command:InterfaceMenuCommand,complete:()->Void){
        guard valid,read()==captured else{return}
        if case .request(let request)=navigator.handle(command){submit(request,complete:complete)}
    }
    func submit(_ request:InterfaceMenuRequest,complete:()->Void){
        guard valid,read()==captured,request.isCurrent(snapshot:navigator.snapshot,host:host) else{return}
        switch request.route{
        case .activate(let id):guard let page=destinations[id] else{return};selected=page
        case .back:selected=nil
        }
        // Consume once; prevent a delayed click from changing the destination.
        valid=false
        complete()
    }
    func finish()->Int?{
        let result=read()==captured ? selected:nil
        invalidate();return result
    }
    func invalidate(){
        valid=false;selected=nil
        if let token=host.token{_=host.close(token)}
    }
    static func selfTest(profile:InterfaceProfile){
        var config=AmigaGameConfiguration(),calls=0
        let model=LotusMenuModel(profile:profile,configuration:config,language:.portuguese,theme:.demoscene,read:{config})!
        precondition(model.navigator.snapshot.items.contains{$0.title==InterfaceText.display.text(.portuguese)})
        for language in InterfaceLanguage.allCases {
            let translated=LotusMenuModel(profile:profile,configuration:config,language:language,theme:.classic,read:{config})!
            precondition(translated.navigator.snapshot.items.count==10)
            precondition(translated.navigator.snapshot.items.map(\.id)==model.navigator.snapshot.items.map(\.id))
            precondition(translated.navigator.snapshot.item("page.1")?.title==InterfaceText.display.text(language))
            translated.invalidate()
        }
        let request=model.navigator.request(for:"page.2")!
        model.submit(request){calls+=1}
        model.submit(request){calls+=1}
        precondition(calls==1 && model.finish()==2 && model.finish()==nil)
        let stale=LotusMenuModel(profile:profile,configuration:config,language:.japanese,theme:.classic,read:{config})!
        let old=stale.navigator.request(for:"page.3")!
        config.volume=0.1
        stale.submit(old){calls+=1}
        precondition(calls==1 && stale.finish()==nil)
        print("PASS: native IE17 Studio menu localized routes, one-shot completion, stale host rejection")
    }
}

@available(macOS 12.0, *)
@MainActor struct LotusMenuSheet:View {
    @ObservedObject var model:LotusMenuModel
    let complete:()->Void
    var body:some View {
        InterfaceMenuPanel(navigator:$model.navigator,language:model.language,theme:model.theme,submit:{model.submit($0,complete:complete)})
            .frame(minWidth:600,idealWidth:780,minHeight:420,idealHeight:600)
    }
}

/// No event monitor. Intercept only normalized keys in this focused launcher.
/// The native Visual Studio text fields remain outside this keyboard path.
@available(macOS 12.0, *)
@MainActor final class LotusMenuWindow:NSWindow {
    var route:((InterfaceMenuCommand)->Void)?
    override func sendEvent(_ event:NSEvent) {
        let editing=firstResponder is NSTextView || firstResponder is NSTextField
        if let command=InterfaceMenuAppKitKeys.command(for:event,menuFocused:isKeyWindow && NSApp.isActive,textEditing:editing),
           let route=route{route(command);return}
        // The adapter rejects repeated Confirm/Back; consume those events here
        // too, rather than passing them to a focused native button a second time.
        if route != nil,isKeyWindow,NSApp.isActive,!editing,event.type == .keyDown,event.isARepeat,
           event.modifierFlags.intersection([.command,.control,.option,.shift]).isEmpty,
           [UInt16(36),76,49,53].contains(event.keyCode){return}
        super.sendEvent(event)
    }
}
