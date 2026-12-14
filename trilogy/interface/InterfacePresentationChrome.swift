#if canImport(SwiftUI)
import SwiftUI

@available(macOS 12.0, iOS 15.0, *)
enum InterfacePresentationChrome {
    static func color(_ rgb:UInt32) -> Color {
        Color(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
    static func accent(theme:InterfaceTheme, dark:Bool) -> Color {
        let rgb=theme.palette.accent
        let gain:Double=dark ? 1 : 0.58
        return Color(red:Double((rgb>>16)&255)/255*gain,green:Double((rgb>>8)&255)/255*gain,blue:Double(rgb&255)/255*gain)
    }
    static func rule(theme:InterfaceTheme, accent:Color) -> LinearGradient {
        LinearGradient(colors:theme == .demoscene ? [accent,.purple,.pink,accent] : [accent,accent],startPoint:.leading,endPoint:.trailing)
    }
}

@available(macOS 12.0, iOS 15.0, *)
struct InterfacePresentationHeader:View {
    let title:String
    let language:InterfaceLanguage
    let presentation:InterfacePresentation
    let theme:InterfaceTheme
    let accent:Color
    var body: some View {
        VStack(alignment:.leading,spacing:presentation.mode == .bigPicture ? 10 : 6) {
            if presentation.mode == .bigPicture {
                HStack(spacing:8) {
                    Image(systemName:"gamecontroller").accessibilityHidden(true)
                    Text(InterfaceText.bigPicture.text(language).uppercased())
                        .font(.caption.weight(.semibold)).tracking(2)
                }.foregroundStyle(accent)
            }
            Text(title)
                .font(presentation.mode == .bigPicture ? .largeTitle.weight(.heavy) : .title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal:false,vertical:true)
            Capsule().fill(InterfacePresentationChrome.rule(theme:theme,accent:accent))
                .frame(height:presentation.mode == .bigPicture ? 5 : 3).accessibilityHidden(true)
        }
    }
}

/// Informational hints, not simulated controller buttons.
@available(macOS 12.0, iOS 15.0, *)
struct InterfaceNavigationLegend:View {
    let language:InterfaceLanguage
    var body: some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:16) {
                Label(InterfaceText.navigation.text(language),systemImage:"arrow.up.and.down.and.arrow.left.and.right")
                Label(InterfaceText.select.text(language),systemImage:"checkmark.circle")
                Label(InterfaceText.back.text(language),systemImage:"arrow.uturn.backward")
            }.font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                .fixedSize(horizontal:true,vertical:false)
        }
    }
}
#endif
