#if canImport(SwiftUI) && os(macOS)
import AppKit
import SwiftUI

/// Modal integration candidate. The existing game must be paused by the caller.
/// Apply persists only requested settings, not emulation or game timing changes.
@available(macOS 12.0, *)
private final class SagaDialogModel:ObservableObject {
    @Published var archive:SagaProfileArchive
    init(_ archive:SagaProfileArchive){self.archive=archive}
}
@available(macOS 12.0, *)
private struct SagaDialogContent:View {
    @ObservedObject var model:SagaDialogModel
    let capabilities:SagaCapabilities
    var body:some View {
        SagaOptionsView(archive:$model.archive,capabilities:capabilities)
            .frame(width:580,height:540)
    }
}
@available(macOS 12.0, *)
enum SagaPreferencesDialog {
    @MainActor static func run(defaults:UserDefaults, capabilities:SagaCapabilities = .currentLotus){
        let archive:SagaProfileArchive
        do {archive=try SagaProfileArchive.load(from:defaults)}
        catch {showError("Existing SAGA settings could not be read. They have not been overwritten.");return}
        let model=SagaDialogModel(archive)
        let view=NSHostingView(rootView:SagaDialogContent(model:model,capabilities:capabilities))
        view.frame=NSRect(x:0,y:0,width:580,height:540)
        let alert=NSAlert();alert.messageText="Graphics Studio — SAGA Experimental"
        alert.informativeText="Configure individual requests. Pending options do not change the original game."
        alert.accessoryView=view
        alert.addButton(withTitle:"Apply");alert.addButton(withTitle:"Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else{return}
        do {try model.archive.save(to:defaults)}
        catch {showError("Settings could not be saved: \(error)")}
    }
    @MainActor private static func showError(_ message:String){
        let alert=NSAlert();alert.alertStyle = .warning;alert.messageText="SAGA settings";alert.informativeText=message;alert.runModal()
    }
}
#endif
