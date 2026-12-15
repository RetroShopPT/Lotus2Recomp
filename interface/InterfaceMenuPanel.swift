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
    private let presentation: InterfacePresentation
    private let preview: ((InterfaceMenuItem) -> Image?)?
    private let submit: (InterfaceMenuRequest) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(navigator: Binding<InterfaceMenuNavigator>, title: String? = nil,
                language: InterfaceLanguage = .english, theme: InterfaceTheme = .demoscene,
                presentation: InterfacePresentation = .init(),
                preview: ((InterfaceMenuItem) -> Image?)? = nil,
                submit: @escaping (InterfaceMenuRequest) -> Void) {
        _navigator=navigator; self.language=language; self.preview=preview
        self.title=title ?? InterfaceText.menu.text(language)
        self.theme=theme; self.presentation=presentation; self.submit=submit
    }
    private var accent: Color {
        let rgb=theme.palette.accent
        let gain:Double = colorScheme == .dark ? 1 : 0.58
        return Color(red:Double((rgb>>16)&255)/255*gain,green:Double((rgb>>8)&255)/255*gain,blue:Double(rgb&255)/255*gain)
    }
    public var body: some View {
        GeometryReader { geometry in
            let columns=presentation.columns(contentWidth:Double(geometry.size.width)-2*presentation.padding-4,largeText:sizeCategory.isAccessibilityCategory)
            let snapshot=navigator.snapshot
            VStack(alignment:.leading,spacing:presentation.spacing) {
                InterfacePresentationHeader(title:title,language:language,presentation:presentation,theme:theme,accent:accent)
                if snapshot.items.isEmpty {
                    Text(InterfaceText.emptyMenu.text(language)).foregroundStyle(.secondary)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollViewReader { reader in
                        ScrollView {
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:presentation.spacing,alignment:.topLeading),count:navigator.columns),spacing:presentation.spacing) {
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
                if presentation.mode == .bigPicture { InterfaceNavigationLegend(language:language) }
            }.padding(presentation.padding)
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
                if let image = preview?(item) {
                    image.resizable().interpolation(.none).scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: presentation.previewHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .accessibilityHidden(true)
                }
                HStack(alignment:.firstTextBaseline) {
                    Text(item.title).font(presentation.mode == .bigPicture ? .title3.weight(.bold) : .headline)
                    Spacer(minLength:4)
                    Image(systemName:!item.enabled ? "lock" : selected ? "checkmark.circle.fill" : "chevron.right")
                        .foregroundStyle(selected ? accent : Color.secondary)
                        .accessibilityHidden(true)
                }
                if !item.detail.isEmpty {
                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal:false,vertical:true)
                }
            }.padding(presentation.padding).frame(maxWidth:.infinity,minHeight:presentation.minimumTileHeight,alignment:.leading)
             .background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
             .overlay(RoundedRectangle(cornerRadius:10).stroke(selected ? accent : Color.secondary.opacity(0.25),lineWidth:selected ? presentation.focusWidth : 1))
             .contentShape(RoundedRectangle(cornerRadius:10))
        }.buttonStyle(.plain).disabled(!item.enabled)
         .accessibilityAddTraits(selected ? .isSelected : [])
         .animation(presentation.allowsMotion(reduceMotion:reduceMotion) ? .easeOut(duration:presentation.motionDuration) : nil,value:selected)
    }
}
#endif
