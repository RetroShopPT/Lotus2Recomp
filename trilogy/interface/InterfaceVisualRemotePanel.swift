#if canImport(SwiftUI)
import SwiftUI

/// Optional controller-first companion to the mouse/touch Visual Studio.
/// Host forwards normalized commands to the bound navigator and dispatches
/// its requests. All swatches come from the Display Engine adapter.
@available(macOS 12.0, iOS 15.0, *)
public struct InterfaceVisualRemotePanel:View {
    @Binding private var navigator:InterfaceVisualRemoteNavigator
    private let presentation:InterfacePresentation
    private let theme:InterfaceTheme
    private let preview:(InterfaceVisualOption)->Image?
    private let submit:(InterfaceVisualRemoteRequest)->Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(navigator:Binding<InterfaceVisualRemoteNavigator>,presentation:InterfacePresentation = .init(mode:.bigPicture),
                theme:InterfaceTheme = .demoscene,preview:@escaping(InterfaceVisualOption)->Image? = {_ in nil},
                submit:@escaping(InterfaceVisualRemoteRequest)->Void) {
        _navigator=navigator; self.presentation=presentation; self.theme=theme
        self.preview=preview; self.submit=submit
    }
    private var accent:Color { InterfacePresentationChrome.accent(theme:theme,dark:colorScheme == .dark) }
    public var body:some View {
        GeometryReader { geometry in
            let snapshot=navigator.snapshot
            let width=Double(geometry.size.width)-2*presentation.padding-4
            let columns=presentation.columns(contentWidth:width,largeText:sizeCategory.isAccessibilityCategory)
            VStack(alignment:.leading,spacing:presentation.spacing) {
                InterfacePresentationHeader(title:InterfaceText.visualStudio.text(snapshot.language),
                    language:snapshot.language,presentation:presentation,theme:theme,accent:accent)
                ScrollViewReader { reader in
                    ScrollView {
                        if let comparison=snapshot.comparison {
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:presentation.spacing),count:width>=600 && !sizeCategory.isAccessibilityCategory ? 2 : 1),spacing:presentation.spacing) {
                                comparisonTile(comparison.current,heading:InterfaceText.current.text(snapshot.language))
                                comparisonTile(comparison.proposed,heading:InterfaceText.proposed.text(snapshot.language))
                            }.padding(.bottom,presentation.spacing)
                        }
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:presentation.spacing,alignment:.topLeading),count:navigator.columns),spacing:presentation.spacing) {
                            ForEach(snapshot.controls) { item in
                                tile(item,snapshot:snapshot).id(item.id)
                            }
                        }.padding(2)
                    }.task(id:navigator.focused) {
                        if !Task.isCancelled,let id=navigator.focused { reader.scrollTo(id,anchor:nil) }
                    }
                }
                Divider()
                if let option=snapshot.draft.catalog.option(snapshot.draft.selectedID) {
                    Label(option.title,systemImage:"checkmark.circle")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(accent)
                }
                if presentation.mode == .bigPicture { InterfaceNavigationLegend(language:snapshot.language) }
            }.padding(presentation.padding)
             .task(id:columns) { if !Task.isCancelled { navigator.resize(columns:columns) } }
        }.tint(accent)
    }
    private func title(_ id:InterfaceVisualControl,snapshot:InterfaceVisualRemoteSnapshot)->String {
        let language=snapshot.language
        switch id {
        case .browse(.all): return InterfaceText.all.text(language)
        case .browse(.favorites): return InterfaceText.favorites.text(language)
        case .browse(.compare): return InterfaceText.compare.text(language)
        case .search: return InterfaceText.search.text(language)
        case .clearSearch: return InterfaceText.clearSearch.text(language)
        case .option(let key): return snapshot.draft.catalog.option(key)?.title ?? key
        case .favorite(let key):
            let on=snapshot.library?.isFavorite(kind:snapshot.draft.catalog.kind,id:key)==true
            return (on ? InterfaceText.removeFavorite : InterfaceText.addFavorite).text(language)
        case .apply: return InterfaceText.apply.text(language)
        case .cancel: return InterfaceText.cancel.text(language)
        }
    }
    private func symbol(_ id:InterfaceVisualControl,snapshot:InterfaceVisualRemoteSnapshot)->String {
        switch id {
        case .browse(.all): return "square.grid.2x2"
        case .browse(.favorites): return "star.fill"
        case .browse(.compare): return "rectangle.split.2x1"
        case .search: return "magnifyingglass"
        case .clearSearch: return "xmark.circle"
        case .option(let key): return snapshot.draft.selectedID==key ? "checkmark.circle.fill" : "circle"
        case .favorite(let key): return snapshot.library?.isFavorite(kind:snapshot.draft.catalog.kind,id:key)==true ? "star.fill" : "star"
        case .apply: return "checkmark.circle"
        case .cancel: return "arrow.uturn.backward"
        }
    }
    private func detail(_ id:InterfaceVisualControl,snapshot:InterfaceVisualRemoteSnapshot)->String {
        switch id {
        case .search: return snapshot.query
        case .option(let key):
            guard let option=snapshot.draft.catalog.option(key) else { return "" }
            var parts=[option.detail]
            if key==snapshot.draft.catalog.selectedID { parts.append(InterfaceText.current.text(snapshot.language)) }
            if key==snapshot.draft.selectedID && snapshot.draft.dirty { parts.append(InterfaceText.proposed.text(snapshot.language)) }
            if !option.available { parts.append(InterfaceText.unavailable.text(snapshot.language)) }
            return parts.filter{!$0.isEmpty}.joined(separator:" • ")
        case .favorite(let key): return snapshot.draft.catalog.option(key)?.title ?? key
        default: return ""
        }
    }
    @ViewBuilder private func swatch(_ option:InterfaceVisualOption)->some View {
        if let image=preview(option) {
            image.resizable().interpolation(.none).scaledToFit().frame(maxWidth:.infinity)
                .frame(height:presentation.previewHeight).accessibilityHidden(true)
        } else {
            Text(InterfaceText.previewUnavailable.text(navigator.snapshot.language)).font(.caption)
                .foregroundStyle(.secondary).frame(maxWidth:.infinity).frame(height:presentation.previewHeight)
        }
    }
    private func comparisonTile(_ option:InterfaceVisualOption,heading:String)->some View {
        VStack(alignment:.leading,spacing:8) {
            Text(heading).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            swatch(option)
            Text(option.title).font(.headline)
            if !option.detail.isEmpty { Text(option.detail).font(.caption).foregroundStyle(.secondary) }
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
            .background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
    }
    private func tile(_ item:InterfaceVisualControlItem,snapshot:InterfaceVisualRemoteSnapshot)->some View {
        let focused=navigator.focused==item.id
        let selected:Bool
        switch item.id {
        case .browse(let mode): selected=snapshot.mode==mode
        case .option(let id): selected=snapshot.draft.selectedID==id
        default: selected=false
        }
        let description=detail(item.id,snapshot:snapshot)
        return Button {
            guard navigator.snapshot==snapshot else { return }
            if case .request(let request)=navigator.activate(item.id) { submit(request) }
        } label: {
            VStack(alignment:.leading,spacing:8) {
                if case .option(let id)=item.id,let option=snapshot.draft.catalog.option(id) { swatch(option) }
                HStack(alignment:.firstTextBaseline,spacing:6) {
                    Image(systemName:item.enabled ? symbol(item.id,snapshot:snapshot) : "lock")
                        .foregroundStyle(focused || selected ? accent : Color.secondary).accessibilityHidden(true)
                    Text(title(item.id,snapshot:snapshot))
                        .font(presentation.mode == .bigPicture ? .title3.weight(.bold) : .headline)
                    Spacer(minLength:0)
                }
                if !description.isEmpty { Text(description).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true) }
            }.padding(presentation.mode == .bigPicture ? 16 : 10)
                .frame(maxWidth:.infinity,minHeight:presentation.minimumTileHeight,alignment:.leading)
                .background(.regularMaterial,in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(focused ? accent : selected ? accent.opacity(0.5) : Color.secondary.opacity(0.25),lineWidth:focused ? presentation.focusWidth : 1))
                .contentShape(RoundedRectangle(cornerRadius:12))
        }.buttonStyle(.plain).disabled(!item.enabled)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .animation(presentation.allowsMotion(reduceMotion:reduceMotion) ? .easeOut(duration:presentation.motionDuration) : nil,value:focused)
    }
}
#endif
