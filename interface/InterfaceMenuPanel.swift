#if canImport(SwiftUI)
import SwiftUI

/// Responsive, controlled menu launcher. The host owns the navigator binding,
/// forwards controller/keyboard commands, validates requests, and owns all
/// real navigation and engine actions. No input monitors are installed.
@available(macOS 12.0, iOS 15.0, *)
public struct InterfaceMenuPanel: View {
    @Binding private var navigator: InterfaceMenuNavigator
    private let title: String
    private let language: InterfaceLanguage
    private let theme: InterfaceTheme
    private let submit: (InterfaceMenuRequest) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.sizeCategory) private var sizeCategory

    public init(navigator: Binding<InterfaceMenuNavigator>, title: String? = nil,
                language: InterfaceLanguage = .english, theme: InterfaceTheme = .demoscene,
                submit: @escaping (InterfaceMenuRequest) -> Void) {
        _navigator=navigator; self.language=language
        self.title=title ?? InterfaceText.menu.text(language)
        self.theme=theme; self.submit=submit
    }
    private var accent: Color {
        let rgb=theme.palette.accent
        let gain:Double = colorScheme == .dark ? 1 : 0.58
        return Color(red:Double((rgb>>16)&255)/255*gain,green:Double((rgb>>8)&255)/255*gain,blue:Double(rgb&255)/255*gain)
    }
    public var body: some View {
        GeometryReader { geometry in
            let columns=InterfaceMenuLayout.columns(contentWidth:Double(geometry.size.width-24),largeText:sizeCategory.isAccessibilityCategory)
            let snapshot=navigator.snapshot
            VStack(alignment:.leading,spacing:12) {
                Text(title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
                Capsule().fill(LinearGradient(colors:theme == .demoscene ? [accent,.purple,.pink,accent] : [accent,accent],startPoint:.leading,endPoint:.trailing))
                    .frame(height:3).accessibilityHidden(true)
                if snapshot.items.isEmpty {
                    Text(InterfaceText.emptyMenu.text(language)).foregroundStyle(.secondary)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollViewReader { reader in
                        ScrollView {
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:12,alignment:.topLeading),count:navigator.columns),spacing:12) {
                                ForEach(snapshot.items) { item in
                                    tile(item,snapshot:snapshot).id(item.id)
                                }
                            }.padding(2)
                        }
                        .task(id:navigator.focusedID) {
                            if !Task.isCancelled, let id=navigator.focusedID { reader.scrollTo(id,anchor:nil) }
                        }
                    }
                }
                Divider()
                HStack {
                    if let id=navigator.focusedID, let item=snapshot.item(id) {
                        Text(item.title).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(InterfaceText.back.text(language)) {
                        guard navigator.snapshot==snapshot else { return }
                        if case .request(let request)=navigator.handle(.back) { submit(request) }
                    }
                }
            }.padding(12)
             .task(id:columns) {
                 if !Task.isCancelled { navigator.resize(columns:columns) }
             }
        }.tint(accent)
    }
    private func tile(_ item: InterfaceMenuItem,snapshot: InterfaceMenuSnapshot) -> some View {
        let selected=navigator.focusedID==item.id
        return Button {
            guard navigator.snapshot==snapshot, let request=navigator.request(for:item.id),
                  navigator.focus(item.id) else { return }
            submit(request)
        } label: {
            VStack(alignment:.leading,spacing:7) {
                HStack(alignment:.firstTextBaseline) {
                    Text(item.title).font(.headline)
                    Spacer(minLength:4)
                    Image(systemName:!item.enabled ? "lock" : selected ? "checkmark.circle.fill" : "chevron.right")
                        .foregroundStyle(selected ? accent : Color.secondary)
                        .accessibilityHidden(true)
                }
                if !item.detail.isEmpty {
                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal:false,vertical:true)
                }
            }.padding(12).frame(maxWidth:.infinity,minHeight:84,alignment:.leading)
             .background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
             .overlay(RoundedRectangle(cornerRadius:10).stroke(selected ? accent : Color.secondary.opacity(0.25),lineWidth:selected ? 2 : 1))
             .contentShape(RoundedRectangle(cornerRadius:10))
        }.buttonStyle(.plain).disabled(!item.enabled)
         .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
#endif
