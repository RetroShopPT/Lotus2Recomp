#if canImport(SwiftUI)
import SwiftUI

/// Stateless, noninteractive OSD. The host updates the center using its
/// UI clock. No automatic dismissal or input interception in this view.
@available(macOS 12.0, iOS 15.0, *)
public struct InterfaceNoticeOverlay:View {
    private let notices:[InterfaceNotice]
    private let language:InterfaceLanguage
    private let presentation:InterfacePresentation
    public init(notices:[InterfaceNotice],language:InterfaceLanguage = .english,
                presentation:InterfacePresentation = .init()) {
        self.notices=Array(notices.prefix(3)); self.language=language; self.presentation=presentation
    }
    public var body:some View {
        VStack(alignment:.trailing,spacing:8) {
            ForEach(notices) { notice in
                HStack(alignment:.top,spacing:10) {
                    Image(systemName:symbol(notice.event.severity))
                        .font(.title3).foregroundStyle(tint(notice.event.severity)).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:4) {
                        Text(notice.event.severity.title(language)).font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(notice.event.title).font(presentation.mode == .bigPicture ? .title3.weight(.bold) : .headline)
                        if !notice.event.detail.isEmpty {
                            Text(notice.event.detail).font(.subheadline).fixedSize(horizontal:false,vertical:true)
                        }
                    }
                    Spacer(minLength:0)
                }.padding(presentation.mode == .bigPicture ? 16 : 12)
                 .frame(maxWidth:presentation.mode == .bigPicture ? 460 : 360,alignment:.leading)
                 .background(.regularMaterial,in:RoundedRectangle(cornerRadius:12))
                 .overlay(RoundedRectangle(cornerRadius:12).stroke(tint(notice.event.severity).opacity(0.45),lineWidth:1))
                 .accessibilityElement(children:.combine)
            }
        }.frame(maxWidth:.infinity,alignment:.trailing).padding(presentation.padding)
         .allowsHitTesting(false)
    }
    private func symbol(_ s:InterfaceNoticeSeverity)->String {
        switch s {
        case .information:return "info.circle"
        case .success:return "checkmark.circle"
        case .warning:return "exclamationmark.triangle"
        case .error:return "xmark.octagon"
        }
    }
    private func tint(_ s:InterfaceNoticeSeverity)->Color {
        switch s {
        case .information:return .blue
        case .success:return .green
        case .warning:return .orange
        case .error:return .red
        }
    }
}
#endif
