import Foundation

/// Local UI text only: never injects keystrokes into guest RAM or the OS.
public enum InterfaceKeyboardPurpose: Equatable {
    case search, profileName
    public var maxCharacters:Int { self == .search ? 256 : 128 }
    public var maxBytes:Int { self == .search ? 1024 : 128 }
    public func permits(_ text:String) -> Bool {
        text.utf8.count<=maxBytes && text.count<=maxCharacters &&
        text.unicodeScalars.allSatisfy{!CharacterSet.controlCharacters.contains($0)}
    }
    public func submittedText(_ text:String)->String? {
        guard permits(text) else { return nil }
        if self == .search { return text }
        let trimmed=text.trimmingCharacters(in:.whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
public enum InterfaceKeyboardPage:String,CaseIterable,Hashable {
    case letters, accents, symbols, kana
}
public enum InterfaceKeyboardKey:Hashable {
    case character(Character), page(InterfaceKeyboardPage), shift
    case space, cursorLeft, cursorRight, backspace, clear, done, cancel
}
public struct InterfaceKeyboardItem:Equatable,Identifiable {
    public let id:InterfaceKeyboardKey
    public let enabled:Bool
    fileprivate init(_ id:InterfaceKeyboardKey,_ enabled:Bool=true) { self.id=id; self.enabled=enabled }
}
public struct InterfaceKeyboardCompletion:Equatable {
    public enum Result:Equatable { case submitted(String), cancelled }
    public let editorID:UUID
    public let scope:InterfaceMenuScope
    public let purpose:InterfaceKeyboardPurpose
    public let result:Result
    fileprivate init(editorID:UUID,scope:InterfaceMenuScope,purpose:InterfaceKeyboardPurpose,result:Result) {
        self.editorID=editorID; self.scope=scope; self.purpose=purpose; self.result=result
    }
}
public enum InterfaceKeyboardResult:Equatable {
    case none, moved(InterfaceKeyboardKey), changed, completed(InterfaceKeyboardCompletion)
}

/// The keyboard and its focus geometry are host-only. A completion freezes
/// the editor. The owner checks its captured scope and consumes it once.
public struct InterfaceVirtualKeyboard:Equatable {
    public static let maxColumns=10
    public let id:UUID
    public let scope:InterfaceMenuScope
    public let purpose:InterfaceKeyboardPurpose
    public let language:InterfaceLanguage
    public private(set) var text:String
    public private(set) var cursor:Int
    public private(set) var page:InterfaceKeyboardPage
    public private(set) var uppercase=false
    public private(set) var columns:Int
    public private(set) var focused:InterfaceKeyboardKey?
    public private(set) var completion:InterfaceKeyboardCompletion?

    public init?(scope:InterfaceMenuScope,purpose:InterfaceKeyboardPurpose,language:InterfaceLanguage,
                 initialText:String="",columns:Int=6) {
        guard purpose.permits(initialText) else { return nil }
        id=UUID(); self.scope=scope; self.purpose=purpose; self.language=language
        text=initialText; cursor=initialText.count
        page=language == .japanese ? .kana : .letters
        self.columns=Self.bound(columns)
        focused=items.first(where:{$0.enabled})?.id
    }
    private static func bound(_ columns:Int)->Int { max(1,min(maxColumns,columns)) }
    public static func columns(contentWidth:Double,bigPicture:Bool=false,largeText:Bool=false)->Int {
        guard contentWidth.isFinite,contentWidth>0 else { return 1 }
        let minimum=largeText ? 104.0 : bigPicture ? 82.0 : 66.0
        return Int(min(Double(maxColumns),max(1,floor((contentWidth+8)/(minimum+8)))))
    }
    public var pages:[InterfaceKeyboardPage] {
        language == .japanese ? [.letters,.accents,.symbols,.kana] : [.letters,.accents,.symbols]
    }
    private var characters:[Character] {
        let raw:String
        switch page {
        case .letters:
            switch language {
            case .french: raw="azertyuiopqsdfghjklmwxcvbn"
            case .german: raw="qwertzuiopasdfghjklyxcvbnm"
            default: raw="qwertyuiopasdfghjklzxcvbnm"
            }
        case .accents:
            raw="áàâãäåæçéèêëíìîïñóòôõöœøúùûüýÿß"
        case .symbols:
            raw="1234567890-_.@+/:?!,;()[]&%#'=~"
        case .kana:
            raw="あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽぁぃぅぇぉゃゅょっー"
        }
        // Some uppercase forms expand to several characters (e.g. ß).
        // Keep only single-character forms and deduplicate stable key IDs.
        var seen=Set<Character>()
        return raw.map { character -> Character in
            guard uppercase && (page == .letters || page == .accents) else { return character }
            let upper=String(character).uppercased(with:language.locale)
            return upper.count==1 ? upper.first! : character
        }.filter { seen.insert($0).inserted }
    }
    private func insertion(_ c:Character)->(String,Int)? {
        let split=text.index(text.startIndex,offsetBy:cursor)
        let prefix=String(text[..<split])+String(c)
        let next=prefix+String(text[split...])
        guard purpose.permits(next) else { return nil }
        return (next,min(prefix.count,next.count))
    }
    public var items:[InterfaceKeyboardItem] {
        guard completion==nil else { return [] }
        var keys=pages.map{InterfaceKeyboardItem(.page($0))}
        keys.append(.init(.shift,page == .letters || page == .accents))
        keys += characters.map{.init(.character($0),insertion($0) != nil)}
        keys += [.init(.space,insertion(" ") != nil),.init(.cursorLeft,cursor>0),
                 .init(.cursorRight,cursor<text.count),.init(.backspace,cursor>0),
                 .init(.clear,!text.isEmpty),.init(.done,purpose.submittedText(text) != nil),.init(.cancel)]
        return keys
    }
    public var beforeCursor:String { String(text.prefix(cursor)) }
    public var afterCursor:String { String(text.dropFirst(cursor)) }
    private mutating func repairFocus(preferred:InterfaceKeyboardKey?) {
        let keys=items
        if let preferred=preferred,keys.contains(where:{$0.id==preferred && $0.enabled}) { focused=preferred }
        else { focused=keys.first(where:{$0.enabled})?.id }
    }
    public mutating func resize(columns:Int) { self.columns=Self.bound(columns) }
    /// Optional native input/IME; never called automatically. Scope the
    /// callback to the captured editor and validate the whole text.
    @discardableResult public mutating func replaceText(_ value:String,editorID:UUID)->Bool {
        guard id==editorID,completion==nil,purpose.permits(value) else { return false }
        let old=focused
        text=value; cursor=value.count; repairFocus(preferred:old)
        return true
    }
    private mutating func close(_ result:InterfaceKeyboardCompletion.Result)->InterfaceKeyboardResult {
        let value=InterfaceKeyboardCompletion(editorID:id,scope:scope,purpose:purpose,result:result)
        completion=value; focused=nil
        return .completed(value)
    }
    public mutating func activate(_ key:InterfaceKeyboardKey,editorID:UUID)->InterfaceKeyboardResult {
        guard id==editorID,completion==nil,items.contains(where:{$0.id==key && $0.enabled}) else { return .none }
        focused=key
        switch key {
        case .page(let next): page=next
        case .shift: uppercase.toggle()
        case .character(let c):
            guard let next=insertion(c) else { return .none }
            text=next.0; cursor=next.1
        case .space:
            guard let next=insertion(" ") else { return .none }
            text=next.0; cursor=next.1
        case .cursorLeft: cursor-=1
        case .cursorRight: cursor+=1
        case .backspace:
            let index=text.index(text.startIndex,offsetBy:cursor-1)
            text.remove(at:index); cursor-=1
            cursor=min(cursor,text.count)
        case .clear: text=""; cursor=0
        case .done:
            guard let submitted=purpose.submittedText(text) else { return .none }
            return close(.submitted(submitted))
        case .cancel: return close(.cancelled)
        }
        repairFocus(preferred:key)
        return .changed
    }
    public mutating func handle(_ command:InterfaceMenuCommand)->InterfaceKeyboardResult {
        guard completion==nil else { return .none }
        if command == .back { return activate(.cancel,editorID:id) }
        let keys=items
        guard let focused=focused,let index=keys.firstIndex(where:{$0.id==focused && $0.enabled}) else { return .none }
        if command == .confirm { return activate(focused,editorID:id) }
        guard let next=InterfaceGridFocus.move(from:index,enabled:keys.map(\.enabled),
            columns:columns,command:command,maximumColumns:Self.maxColumns) else { return .none }
        self.focused=keys[next].id
        return .moved(keys[next].id)
    }
}

/// One-shot bridge to the actual IE14 search flow. The UI cannot complete
/// another editor's request, or submit after a changed draft/library/session.
public struct InterfaceVisualSearchKeyboard {
    private struct Pending {
        let editorID:UUID
        let scope:InterfaceMenuScope
        let request:InterfaceVisualRemoteRequest
    }
    private var pending:Pending?
    public init() {}
    public var active:Bool { pending != nil }
    public mutating func begin(_ request:InterfaceVisualRemoteRequest,
        navigator:InterfaceVisualRemoteNavigator,studio:InterfaceVisualStudio,
        library:InterfaceVisualLibrary?,host:InterfaceHostSession)->InterfaceVirtualKeyboard? {
        guard pending==nil,request.action == .editSearch,
              request.isCurrent(snapshot:navigator.snapshot,studio:studio,library:library,host:host),
              let token=host.token,let revision=host.revision else { return nil }
        let scope=InterfaceMenuScope(session:token,revision:revision)
        guard let keyboard=InterfaceVirtualKeyboard(scope:scope,purpose:.search,
            language:navigator.snapshot.language,initialText:navigator.snapshot.query) else { return nil }
        pending = .init(editorID:keyboard.id,scope:scope,request:request)
        return keyboard
    }
    /// Matching completion is consumed even if the underlying host is stale.
    /// A cancelled editor never mutates the search query.
    @discardableResult public mutating func finish(_ keyboard:InterfaceVirtualKeyboard,
        navigator:inout InterfaceVisualRemoteNavigator,studio:InterfaceVisualStudio,
        library:InterfaceVisualLibrary?,host:InterfaceHostSession)->Bool {
        guard let current=pending,let completion=keyboard.completion,
              current.editorID==keyboard.id,current.editorID==completion.editorID,
              completion.scope==current.scope,completion.purpose == .search else { return false }
        pending=nil
        guard current.scope.isCurrent(host:host),
              current.request.isCurrent(snapshot:navigator.snapshot,studio:studio,library:library,host:host) else { return false }
        switch completion.result {
        case .cancelled: return true
        case .submitted(let text):
            return navigator.completeSearch(text,request:current.request,studio:studio,library:library,host:host)
        }
    }
    public mutating func invalidate() { pending=nil }
}
