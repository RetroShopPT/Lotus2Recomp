#if canImport(SwiftUI)
import SwiftUI

/// A host-scoped request. The adapter verifies its scope against the currently
/// open panel and serializes preference writes and display transactions.
public enum InterfaceVisualProfileAction: Equatable {
    case capture(String), recall(UUID), rename(UUID,String), remove(UUID)
}

@available(macOS 12.0, iOS 15.0, *)
public struct InterfaceVisualProfilesPanel: View {
    public struct Labels {
        public var title, name, capture, recall, rename, remove, cancel, confirmRemove, unavailable, active, empty: String
        public init(title: String = "Visual profiles", name: String = "Profile name",
                    capture: String = "Save current", recall: String = "Apply", rename: String = "Rename",
                    remove: String = "Delete", cancel: String = "Cancel", confirmRemove: String = "Delete this profile?",
                    unavailable: String = "Unavailable", active: String = "Current", empty: String = "No saved profiles") {
            self.title=title; self.name=name; self.capture=capture; self.recall=recall; self.rename=rename
            self.remove=remove; self.cancel=cancel; self.confirmRemove=confirmRemove
            self.unavailable=unavailable; self.active=active; self.empty=empty
        }
    }
    private let library: InterfaceVisualLibrary
    private let catalogs: [InterfaceVisualCatalog]
    private let scope: UUID
    private let labels: Labels
    private let enabled: Bool
    private let notice: String?
    private let submit: (UUID,InterfaceVisualProfileAction) -> Void
    @State private var input=""
    @State private var inputScope: UUID?
    @State private var editing: UUID?
    @State private var editName=""
    @State private var editScope: UUID?
    @State private var pendingRemoval: UUID?
    @State private var removalScope: UUID?
    public init(library: InterfaceVisualLibrary,catalogs: [InterfaceVisualCatalog],
                scope: UUID, labels: Labels = .init(), enabled: Bool = true, notice: String? = nil,
                submit: @escaping (UUID,InterfaceVisualProfileAction) -> Void) {
        self.library=library; self.catalogs=catalogs; self.scope=scope
        self.labels=labels; self.enabled=enabled; self.notice=notice; self.submit=submit
    }
    private var inputBinding: Binding<String> {
        Binding(get:{ inputScope==scope ? input : "" },set:{ inputScope=scope; input=$0 })
    }
    private var captureAllowed: Bool {
        !catalogs.isEmpty && Set(catalogs.map(\.kind)).count==catalogs.count &&
        catalogs.allSatisfy{ $0.option($0.selectedID)?.available==true } &&
        library.profiles.count<InterfaceVisualLibrary.maxProfiles
    }
    private struct RemovalCandidate { let id: UUID; let scope: UUID }
    private var removalCandidate: RemovalCandidate? {
        guard removalScope==scope, let id=pendingRemoval else { return nil }
        return .init(id:id,scope:scope)
    }
    private var showRemoval: Binding<Bool> {
        Binding(get:{ removalScope==scope && pendingRemoval != nil },set:{ if !$0 { pendingRemoval=nil; removalScope=nil } })
    }
    public var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(labels.title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            HStack {
                TextField(labels.name,text:inputBinding).textFieldStyle(.roundedBorder)
                Button(labels.capture) { submit(scope,.capture(inputBinding.wrappedValue)) }
                    .disabled(!captureAllowed || inputBinding.wrappedValue.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            if let notice=notice, !notice.isEmpty {
                Text(notice).font(.caption).foregroundStyle(.secondary)
            }
            if library.profiles.isEmpty {
                Text(labels.empty).foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:10) {
                        ForEach(library.profiles) { profile in row(profile) }
                    }
                }
            }
        }.padding().disabled(!enabled)
         .confirmationDialog(labels.confirmRemove,isPresented:showRemoval,titleVisibility:.visible,presenting:removalCandidate) { candidate in
             Button(labels.remove,role:.destructive) {
                 if candidate.scope==scope, library.profile(candidate.id) != nil { submit(candidate.scope,.remove(candidate.id)) }
                 pendingRemoval=nil; removalScope=nil
             }
             Button(labels.cancel,role:.cancel) { pendingRemoval=nil; removalScope=nil }
         }
    }
    private func row(_ profile: InterfaceVisualProfile) -> some View {
        let changes=library.changes(for:profile.id,catalogs:catalogs)
        return VStack(alignment:.leading,spacing:6) {
            if editing==profile.id && editScope==scope {
                HStack {
                    TextField(labels.name,text:$editName).textFieldStyle(.roundedBorder)
                    Button(labels.rename) { submit(scope,.rename(profile.id,editName)); editing=nil; editScope=nil }
                        .disabled(editName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    Button(labels.cancel) { editing=nil; editScope=nil }
                }
            } else {
                HStack {
                    Text(profile.name).font(.headline)
                    Spacer()
                    if changes==nil { Text(labels.unavailable).font(.caption).foregroundStyle(.secondary) }
                    else if changes?.isEmpty==true { Text(labels.active).font(.caption).foregroundStyle(.secondary) }
                }
            }
            // Only host-supplied translated option names are displayed; a
            // missing option is identified by its stable key, not guessed.
            ForEach(profile.choices,id:\.kind) { choice in
                Text(catalogs.first(where:{$0.kind==choice.kind})?.option(choice.optionID)?.title ?? choice.optionID)
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button(labels.recall) { submit(scope,.recall(profile.id)) }
                    .disabled(changes?.isEmpty != false)
                Spacer()
                Button(labels.rename) { editing=profile.id; editScope=scope; editName=profile.name }
                Button(labels.remove,role:.destructive) { pendingRemoval=profile.id; removalScope=scope }
            }
        }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
         .background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
    }
}
#endif
