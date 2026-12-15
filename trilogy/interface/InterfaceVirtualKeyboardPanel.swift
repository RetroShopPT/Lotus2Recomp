#if canImport(SwiftUI)
import SwiftUI

/// The host binds the editor, delivers normalized commands, consumes the
/// completion once and retains focus/neutral gating during transitions.
@available(macOS 12.0, iOS 15.0, *)
public struct InterfaceVirtualKeyboardPanel:View {
    @Binding private var keyboard:InterfaceVirtualKeyboard
    private let presentation:InterfacePresentation
    private let theme:InterfaceTheme
    private let complete:(InterfaceKeyboardCompletion)->Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(keyboard:Binding<InterfaceVirtualKeyboard>,presentation:InterfacePresentation = .init(),
                theme:InterfaceTheme = .demoscene,complete:@escaping(InterfaceKeyboardCompletion)->Void) {
        _keyboard=keyboard; self.presentation=presentation; self.theme=theme; self.complete=complete
    }
    private var accent:Color { InterfacePresentationChrome.accent(theme:theme,dark:colorScheme == .dark) }
    public var body:some View {
        GeometryReader { geometry in
            let id=keyboard.id
            let columns=InterfaceVirtualKeyboard.columns(contentWidth:Double(geometry.size.width)-2*presentation.padding-4,
                bigPicture:presentation.mode == .bigPicture,largeText:sizeCategory.isAccessibilityCategory)
            VStack(alignment:.leading,spacing:presentation.spacing) {
                InterfacePresentationHeader(title:InterfaceText.keyboard.text(keyboard.language),
                    language:keyboard.language,presentation:presentation,theme:theme,accent:accent)
                VStack(alignment:.leading,spacing:4) {
                    Text((keyboard.purpose == .search ? InterfaceText.search : .profileName).text(keyboard.language))
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text("\(Text(keyboard.beforeCursor))\(Text("│").foregroundColor(accent))\(Text(keyboard.afterCursor))")
                        .font(.title3.monospaced()).textSelection(.disabled)
                        .lineLimit(4).frame(maxWidth:.infinity,alignment:.leading)
                        .accessibilityLabel(keyboard.text)
                    Text("\(keyboard.text.utf8.count) / \(keyboard.purpose.maxBytes) B")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }.padding(12).background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:keyboard.columns),spacing:8) {
                            ForEach(keyboard.items) { item in key(item,editorID:id).id(item.id) }
                        }.padding(2)
                    }.task(id:keyboard.focused) {
                        if !Task.isCancelled,let focused=keyboard.focused { reader.scrollTo(focused,anchor:nil) }
                    }
                }
                if presentation.mode == .bigPicture { InterfaceNavigationLegend(language:keyboard.language) }
            }.padding(presentation.padding).task(id:columns) {
                if !Task.isCancelled,keyboard.id==id { keyboard.resize(columns:columns) }
            }
        }.tint(accent)
    }
    private func title(_ key:InterfaceKeyboardKey)->String {
        let lang=keyboard.language
        switch key {
        case .character(let c): return String(c)
        case .page(let page):
            switch page {
            case .letters: return InterfaceText.letters.text(lang)
            case .accents: return InterfaceText.accents.text(lang)
            case .symbols: return InterfaceText.symbols.text(lang)
            case .kana: return InterfaceText.kana.text(lang)
            }
        case .shift: return InterfaceText.shift.text(lang)
        case .space: return InterfaceText.space.text(lang)
        case .cursorLeft: return InterfaceText.cursorLeft.text(lang)
        case .cursorRight: return InterfaceText.cursorRight.text(lang)
        case .backspace: return InterfaceText.backspace.text(lang)
        case .clear: return InterfaceText.clear.text(lang)
        case .done: return InterfaceText.done.text(lang)
        case .cancel: return InterfaceText.cancel.text(lang)
        }
    }
    private func visibleTitle(_ key:InterfaceKeyboardKey)->String {
        switch key {
        case .shift: return keyboard.uppercase ? "⇪" : "⇧"
        case .space: return "␣"
        case .cursorLeft: return "←"
        case .cursorRight: return "→"
        case .backspace: return "⌫"
        default: return title(key)
        }
    }
    private func key(_ item:InterfaceKeyboardItem,editorID:UUID)->some View {
        let focused=keyboard.focused==item.id
        let selected:Bool
        switch item.id {
        case .page(let p): selected=keyboard.page==p
        case .shift: selected=keyboard.uppercase
        default: selected=false
        }
        return Button {
            if case .completed(let result)=keyboard.activate(item.id,editorID:editorID) { complete(result) }
        } label: {
            Text(visibleTitle(item.id))
                .font(presentation.mode == .bigPicture ? .title3.weight(.semibold) : .body.weight(.medium))
                .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7)
                .padding(4).frame(maxWidth:.infinity,minHeight:presentation.mode == .bigPicture ? 60 : 48)
                .background(.regularMaterial,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(focused ? accent : selected ? accent.opacity(0.5) : Color.secondary.opacity(0.25),lineWidth:focused ? presentation.focusWidth : 1))
        }.buttonStyle(.plain).disabled(!item.enabled)
         .accessibilityLabel(title(item.id)).accessibilityAddTraits(selected ? .isSelected : [])
         .animation(presentation.allowsMotion(reduceMotion:reduceMotion) ? .easeOut(duration:presentation.motionDuration) : nil,value:focused)
    }
}
#endif
