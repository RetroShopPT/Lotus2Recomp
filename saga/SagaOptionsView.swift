#if canImport(SwiftUI) && os(macOS)
import SwiftUI

/// Embeddable preferences panel. The host owns the binding, persistence errors,
/// qualification capabilities and when changes take effect. No guest calls here.
@available(macOS 12.0, *)
struct SagaOptionsView: View {
    @Binding var archive:SagaProfileArchive
    let capabilities:SagaCapabilities
    @State private var profileName=""
    @State private var message=""
    @State private var confirmReset=false
    @State private var confirmReplace=false
    var effective:SagaEffective{archive.active.resolve(capabilities)}
    private var validName:String?{SagaProfileArchive.name(profileName)}
    private func selectionReason(_ reason:String?) -> some View {
        Text(reason ?? "Available").font(.caption).foregroundColor(.secondary)
    }
    private func featureToggle(_ f:SagaFeature) -> some View {
        let requested=archive.active.features.contains(f)
        let on=effective.features.contains(f)
        return VStack(alignment:.leading,spacing:3){
            Toggle(f.title,isOn:Binding(get:{archive.active.features.contains(f)},set:{archive.active.set(f,$0)}))
            if requested && !on {selectionReason(effective.featureReasons[f] ?? "Not active.")}
            else if !capabilities.features.contains(f){selectionReason("Experimental / not qualified — saved request only")}
            else if on {selectionReason("Active in resolved policy")}
        }
    }
    private func saveProfile(){
        do {try archive.save(profileName,options:archive.active);message="Profile saved in settings.";profileName=""}
        catch {message="Could not save profile: \(error)"}
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18){
                Text("SAGA / Graphics Studio").font(.title2.monospaced().weight(.semibold))
                Text("Each change is optional. Requested settings are separate from qualified runtime capabilities. Unsupported choices remain inactive.").foregroundColor(.secondary)
                GroupBox("Chipset & acceleration"){
                    VStack(alignment:.leading,spacing:8){
                        Picker("Chipset",selection:$archive.active.chipset){ForEach(SagaChipset.allCases,id:\.self){Text($0.title).tag($0)}}
                        Text("Effective: \(effective.chipset.title)").font(.caption)
                        if let reason=effective.chipsetReason{selectionReason(reason)}
                        Picker("Backend",selection:$archive.active.backend){ForEach(SagaBackend.allCases,id:\.self){Text($0.title).tag($0)}}
                        Text("Effective policy: \(effective.backend.title)").font(.caption)
                        if let reason=effective.backendReason{selectionReason(reason)}
                    }.padding(6)
                }
                ForEach(0..<3,id:\.self){group in
                    GroupBox(["Chipset enhancements","Display & motion","Optional game visuals"][group]){
                        VStack(alignment:.leading,spacing:8){
                            if group==1{
                                Picker("Display refresh",selection:$archive.active.refresh){ForEach(SagaRefresh.allCases,id:\.self){Text($0.title).tag($0)}}
                                Text("Effective: \(effective.refresh.title)").font(.caption)
                                if let reason=effective.refreshReason{selectionReason(reason)}
                                Text("Display Hz, interpolation and unique game FPS are separate options.").font(.caption).foregroundColor(.secondary)
                                Divider()
                            }
                            ForEach(SagaFeature.allCases.filter{$0.group==group},id:\.self){featureToggle($0)}
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(6)
                    }
                }
                GroupBox("Custom profiles"){
                    VStack(alignment:.leading,spacing:8){
                        HStack {
                            TextField("Profile name",text:$profileName)
                            Button("Save"){
                                if let name=validName,archive.profiles.contains(where:{$0.name==name}){confirmReplace=true}else{saveProfile()}
                            }.disabled(validName==nil)
                        }
                        ForEach(archive.profiles){p in
                            HStack{Text(p.name);Spacer();Button("Load"){archive.load(p.name);message="Profile loaded."}}
                        }
                        if !message.isEmpty{Text(message).font(.caption).foregroundColor(.secondary)}
                    }.padding(6)
                }
                Button("Restore Classic Defaults"){confirmReset=true}
                Text("Restore changes active options only, not saved profiles or game data.").font(.caption).foregroundColor(.secondary)
            }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
        }
        .alert("Restore original settings?",isPresented:$confirmReset){Button("Restore",role:.destructive){archive.restoreClassic()};Button("Cancel",role:.cancel){}}
        .confirmationDialog("Replace saved profile?",isPresented:$confirmReplace){Button("Replace"){saveProfile()};Button("Cancel",role:.cancel){}}
    }
}
#endif
