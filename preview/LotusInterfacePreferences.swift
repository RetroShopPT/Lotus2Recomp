import Foundation

/// Language of the shared UI; independent of the offline manual's language.
enum LotusInterfacePreferences {
    static let languageKey="InterfaceEngine.Language.v1"
    static func language(_ defaults:UserDefaults)->InterfaceLanguage {
        guard let value=defaults.string(forKey:languageKey) else{return .english}
        return InterfaceLanguage.resolve([value])
    }
    static func setLanguage(_ language:InterfaceLanguage,defaults:UserDefaults){
        defaults.set(language.rawValue,forKey:languageKey)
    }
}
