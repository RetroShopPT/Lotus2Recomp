#if canImport(SwiftUI)
import SwiftUI

@available(macOS 12.0, iOS 15.0, *)
public extension InterfaceVisualPanel.Labels {
    static func localized(_ language: InterfaceLanguage) -> Self {
        func t(_ key: InterfaceText) -> String { key.text(language) }
        return .init(title:t(.visualStudio),search:t(.search),empty:t(.noMatches),
            unavailable:t(.unavailable),current:t(.current),apply:t(.apply),cancel:t(.cancel),
            previewUnavailable:t(.previewUnavailable),allOptions:t(.all),favorites:t(.favorites),
            addFavorite:t(.addFavorite),removeFavorite:t(.removeFavorite),compare:t(.compare),proposed:t(.proposed))
    }
}
@available(macOS 12.0, iOS 15.0, *)
public extension InterfaceVisualProfilesPanel.Labels {
    static func localized(_ language: InterfaceLanguage) -> Self {
        func t(_ key: InterfaceText) -> String { key.text(language) }
        return .init(title:t(.profiles),name:t(.profileName),capture:t(.saveCurrent),recall:t(.apply),
            rename:t(.rename),remove:t(.delete),cancel:t(.cancel),confirmRemove:t(.confirmDelete),
            unavailable:t(.unavailable),active:t(.current),empty:t(.noProfiles))
    }
}
#endif
