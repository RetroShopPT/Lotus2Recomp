#if canImport(SwiftUI)
import SwiftUI

/// The host supplies localized text and optional precomputed preview images
/// (e.g. Display Engine swatches). The interface never generates a mask or
/// renders a guest framebuffer. All callbacks carry the captured draft ID.
@available(macOS 12.0, iOS 15.0, *)
public struct InterfaceVisualPanel: View {
    public struct Labels {
        public var title, search, empty, unavailable, current, apply, cancel, previewUnavailable: String
        public var allOptions, favorites, addFavorite, removeFavorite, compare, proposed: String
        public init(title: String = "Visual Studio", search: String = "Search",
                    empty: String = "No matching options", unavailable: String = "Unavailable",
                    current: String = "Current", apply: String = "Apply", cancel: String = "Cancel",
                    previewUnavailable: String = "Preview unavailable", allOptions: String = "All",
                    favorites: String = "Favorites", addFavorite: String = "Add favorite",
                    removeFavorite: String = "Remove favorite", compare: String = "Compare A/B",
                    proposed: String = "Proposed") {
            self.title=title; self.search=search; self.empty=empty; self.unavailable=unavailable
            self.current=current; self.apply=apply; self.cancel=cancel; self.previewUnavailable=previewUnavailable
            self.allOptions=allOptions; self.favorites=favorites; self.addFavorite=addFavorite
            self.removeFavorite=removeFavorite; self.compare=compare; self.proposed=proposed
        }
    }
    private let draft: InterfaceVisualDraft
    private let labels: Labels
    private let theme: InterfaceTheme
    private let searchLocale: Locale
    private let preview: (InterfaceVisualOption) -> Image?
    private let select: (UUID,String) -> Void
    private let apply: (UUID) -> Void
    private let cancel: (UUID) -> Void
    private let library: InterfaceVisualLibrary?
    private let setFavorite: ((UUID,String,Bool) -> Void)?
    private enum BrowseMode { case all, favorites, compare }
    @State private var browseMode: BrowseMode = .all
    @State private var browseDraft: UUID?
    @State private var query=""
    @State private var queryDraft: UUID?
    @Environment(\.colorScheme) private var colorScheme
    public init(draft: InterfaceVisualDraft, labels: Labels = .init(),
                theme: InterfaceTheme = .demoscene,
                searchLocale: Locale = .current,
                library: InterfaceVisualLibrary? = nil,
                setFavorite: ((UUID,String,Bool) -> Void)? = nil,
                preview: @escaping (InterfaceVisualOption) -> Image? = { _ in nil },
                select: @escaping (UUID,String) -> Void, apply: @escaping (UUID) -> Void,
                cancel: @escaping (UUID) -> Void) {
        self.draft=draft; self.labels=labels; self.theme=theme; self.searchLocale=searchLocale; self.preview=preview
        self.select=select; self.apply=apply; self.cancel=cancel
        self.library=library; self.setFavorite=setFavorite
    }

    private var activeMode: BrowseMode {
        guard browseDraft==draft.id else { return .all }
        if browseMode == .compare && InterfaceVisualComparison(draft:draft)==nil { return .all }
        if browseMode == .favorites && library==nil { return .all }
        return browseMode
    }
    private func show(_ mode: BrowseMode) { browseDraft=draft.id; browseMode=mode }
    private var activeQuery: String { queryDraft == draft.id ? query : "" }
    private var searchBinding: Binding<String> {
        Binding(get: { activeQuery }, set: { queryDraft=draft.id; query=$0 })
    }
    private var accent: Color {
        let rgb=theme.palette.accent
        let gain:Double = colorScheme == .dark ? 1 : 0.58
        return Color(red:Double((rgb>>16)&255)/255*gain, green:Double((rgb>>8)&255)/255*gain, blue:Double(rgb&255)/255*gain)
    }

    public var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(labels.title).font(.title2.weight(.bold)).accessibilityAddTraits(.isHeader)
            Capsule().fill(LinearGradient(colors:theme == .demoscene ? [accent,.purple,.pink,accent] : [accent,accent],startPoint:.leading,endPoint:.trailing)).frame(height:3).accessibilityHidden(true)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:8) {
                modeButton(labels.allOptions,mode:.all)
                if library != nil { modeButton(labels.favorites,mode:.favorites) }
                modeButton(labels.compare,mode:.compare)
                    .disabled(InterfaceVisualComparison(draft:draft)==nil)
                }.fixedSize(horizontal:true,vertical:false)
            }
            if activeMode == .compare, let comparison=InterfaceVisualComparison(draft:draft) {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:190),spacing:12)],spacing:12) {
                        comparisonTile(comparison.current,heading:labels.current)
                        comparisonTile(comparison.proposed,heading:labels.proposed)
                    }
                }
            } else {
                TextField(labels.search,text:searchBinding).textFieldStyle(.roundedBorder)
                let options=library?.matching(draft.catalog,query:activeQuery,favoritesOnly:activeMode == .favorites,locale:searchLocale)
                    ?? draft.catalog.matching(activeQuery,locale:searchLocale)
                if options.isEmpty {
                    Text(labels.empty).foregroundStyle(.secondary)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:190),spacing:12)],spacing:12) {
                            ForEach(options) { option in tile(option) }
                        }.padding(2)
                    }
                }
            }
            Divider()
            HStack {
                Text(draft.catalog.option(draft.selectedID)?.title ?? "—").font(.subheadline)
                Spacer()
                Button(labels.cancel) { cancel(draft.id) }.keyboardShortcut(.cancelAction)
                Button(labels.apply) { apply(draft.id) }.keyboardShortcut(.defaultAction)
                    .disabled(!draft.dirty)
            }
        }.padding().tint(accent)
    }
    private func modeButton(_ title: String, mode: BrowseMode) -> some View {
        Button { show(mode) } label: {
            Text(title).font(.subheadline.weight(activeMode == mode ? .semibold : .regular))
                .padding(.horizontal,8).padding(.vertical,5)
                .background(activeMode == mode ? accent.opacity(0.14) : Color.clear,in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain)
         .accessibilityAddTraits(activeMode == mode ? .isSelected : [])
    }
    @ViewBuilder private func swatch(_ option: InterfaceVisualOption, height: CGFloat) -> some View {
        if let image=preview(option) {
            image.resizable().interpolation(.none).scaledToFit()
                .frame(maxWidth:.infinity).frame(height:height).accessibilityHidden(true)
        } else {
            Text(labels.previewUnavailable).font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth:.infinity).frame(height:height)
        }
    }
    private func comparisonTile(_ option: InterfaceVisualOption, heading: String) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text(heading).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            swatch(option,height:96)
            Text(option.title).font(.headline)
            if !option.detail.isEmpty { Text(option.detail).font(.caption).foregroundStyle(.secondary) }
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
         .background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
    }
    private func tile(_ option: InterfaceVisualOption) -> some View {
        let selected=option.id==draft.selectedID
        let favorite=library?.isFavorite(kind:draft.catalog.kind,id:option.id)==true
        return VStack(alignment:.leading,spacing:6) {
            Button { select(draft.id,option.id) } label: {
                VStack(alignment:.leading,spacing:6) {
                    swatch(option,height:64)
                    HStack {
                        Text(option.title).font(.headline)
                        Spacer(minLength:4)
                        Image(systemName:selected ? "checkmark.circle.fill" : "circle")
                    }
                    if !option.group.isEmpty { Text(option.group).font(.caption).foregroundStyle(.secondary) }
                    if !option.detail.isEmpty { Text(option.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true) }
                    if !option.available { Text(labels.unavailable).font(.caption).foregroundStyle(.secondary) }
                    if option.id==draft.catalog.selectedID { Text(labels.current).font(.caption).foregroundStyle(.secondary) }
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(!option.available)
             .accessibilityAddTraits(selected ? .isSelected : [])
            if library != nil, let setFavorite=setFavorite {
                HStack {
                    Spacer()
                    Button { setFavorite(draft.id,option.id,!favorite) } label: {
                        Image(systemName:favorite ? "star.fill" : "star")
                            .foregroundStyle(favorite ? accent : Color.secondary)
                            .padding(6)
                    }.buttonStyle(.plain).disabled(!option.available && !favorite)
                     .accessibilityLabel((favorite ? labels.removeFavorite : labels.addFavorite) + ": " + option.title)
                }
            }
        }
        .padding(10).frame(maxWidth:.infinity,alignment:.leading)
        .background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).stroke(selected ? accent : Color.secondary.opacity(0.25),lineWidth:selected ? 2 : 1))
    }
}
#endif
