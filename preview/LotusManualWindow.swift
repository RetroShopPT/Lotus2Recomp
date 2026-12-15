import Cocoa
import WebKit
import CryptoKit

enum LotusManualError: LocalizedError {
    case unavailable, invalid
    var errorDescription: String? {
        switch self {
        case .unavailable: return "The offline user manual is missing from this build."
        case .invalid: return "The offline manual catalogue is incomplete or damaged."
        }
    }
}

struct LotusManualCatalogue {
    struct Entry: Decodable {
        let code, label, file, sha256, sourceSHA256: String
        let chapters: Int
    }
    private struct Manifest: Decodable {
        let schema: Int
        let edition, englishSHA256: String
        let languages: [Entry]
    }
    let root: URL
    let entries: [Entry]
    let edition: String
    private static let supported = ["en","pt-PT","es","fr","it","de"]
    private static func digest(_ data:Data)->String {SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()}
    private static func bounded(_ url:URL,limit:Int)throws->Data{
        let values=try url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard values.isRegularFile==true,values.isSymbolicLink != true,let size=values.fileSize,size>0,size<=limit else{throw LotusManualError.invalid}
        let data=try Data(contentsOf:url)
        guard data.count==size else{throw LotusManualError.invalid};return data
    }
    static func load(bundle:Bundle = .main)throws->Self{
        guard let root=bundle.resourceURL?.appendingPathComponent("Manuals",isDirectory:true) else{throw LotusManualError.unavailable}
        return try load(root:root)
    }
    static func load(root:URL)throws->Self{
        let manifest=try JSONDecoder().decode(Manifest.self,from:bounded(root.appendingPathComponent("manifest.json"),limit:32_768))
        let codes=manifest.languages.map(\.code)
        guard manifest.schema==1,manifest.edition=="0.36.1",
              codes==["en"] || codes==supported,
              manifest.languages.first?.sourceSHA256==manifest.englishSHA256 else{throw LotusManualError.invalid}
        for e in manifest.languages {
            guard e.file=="Manual-"+e.code+".html",e.chapters==13,!e.label.isEmpty,e.label.utf8.count<=128,
                  e.sourceSHA256.count==64 else{throw LotusManualError.invalid}
            let data=try bounded(root.appendingPathComponent(e.file),limit:524_288)
            guard digest(data)==e.sha256,
                  let html=String(data:data,encoding:.utf8),html.contains("lang=\""+e.code+"\""),
                  html.contains("content=\""+e.sourceSHA256+"\"") else{throw LotusManualError.invalid}
        }
        return Self(root:root,entries:manifest.languages,edition:manifest.edition)
    }
    func preferredIndex(_ saved:String?,preferred:[String]=Locale.preferredLanguages)->Int{
        if let saved=saved,let index=entries.firstIndex(where:{$0.code==saved}){return index}
        for language in preferred{
            if let index=entries.firstIndex(where:{language.caseInsensitiveCompare($0.code) == .orderedSame}){return index}
            let base=language.split(separator:"-").first?.lowercased()
            if let index=entries.firstIndex(where:{$0.code.split(separator:"-").first?.lowercased()==base}){return index}
        }
        return 0
    }
    func url(at index:Int)->URL {root.appendingPathComponent(entries[index].file)}
}

final class LotusManualWindow: NSWindowController, NSWindowDelegate, WKNavigationDelegate, NSSearchFieldDelegate {
    private let catalogue:LotusManualCatalogue
    private let defaults:UserDefaults
    private let web:WKWebView
    private let languages=NSPopUpButton(frame:.zero,pullsDown:false)
    private let search=NSSearchField(frame:.zero)
    private let status=NSTextField(labelWithString:"")
    private let closed:()->Void
    private var currentURL:URL?
    private var selection=0
    private var loaded:((Bool)->Void)?
    private var closeSent=false
    init(catalogue:LotusManualCatalogue,defaults:UserDefaults,closed:@escaping()->Void){
        self.catalogue=catalogue;self.defaults=defaults;self.closed=closed
        let settings=WKWebViewConfiguration()
        settings.websiteDataStore = .nonPersistent()
        settings.defaultWebpagePreferences.allowsContentJavaScript=false
        web=WKWebView(frame:.zero,configuration:settings)
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:1050,height:760),styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
        w.title="Ultimate Lotus 2 — User Manual"
        w.minSize=NSSize(width:640,height:420);w.isReleasedWhenClosed=false
        w.collectionBehavior.insert(.fullScreenAuxiliary)
        super.init(window:w)
        w.delegate=self;web.navigationDelegate=self
        let title=NSTextField(labelWithString:"USER MANUAL  /  "+catalogue.edition)
        title.font=NSFont.monospacedSystemFont(ofSize:12,weight:.semibold)
        languages.addItems(withTitles:catalogue.entries.map(\.label))
        languages.target=self;languages.action=#selector(changeLanguage)
        languages.setAccessibilityLabel("Manual language")
        search.placeholderString="Find in manual";search.target=self;search.action=#selector(findNext);search.delegate=self
        search.sendsSearchStringImmediately=false
        let previous=NSButton(title:"Previous",target:self,action:#selector(findPrevious))
        let next=NSButton(title:"Next",target:self,action:#selector(findNext))
        let smaller=NSButton(title:"A−",target:self,action:#selector(zoomOut));smaller.setAccessibilityLabel("Decrease text size")
        let larger=NSButton(title:"A+",target:self,action:#selector(zoomIn));larger.setAccessibilityLabel("Increase text size")
        let reset=NSButton(title:"100%",target:self,action:#selector(resetZoom))
        let close=NSButton(title:"Close",target:self,action:#selector(closeReader));close.keyEquivalent="\u{1b}"
        let first=NSStackView(views:[title,languages,NSView(),smaller,reset,larger,close])
        first.orientation = .horizontal;first.alignment = .centerY;first.spacing=8
        title.setContentHuggingPriority(.required,for:.horizontal);languages.setContentHuggingPriority(.required,for:.horizontal)
        let second=NSStackView(views:[search,previous,next,status])
        second.orientation = .horizontal;second.alignment = .centerY;second.spacing=8
        status.textColor = .secondaryLabelColor;status.font=NSFont.systemFont(ofSize:11)
        search.setContentHuggingPriority(.defaultLow,for:.horizontal);status.setContentHuggingPriority(.required,for:.horizontal)
        let root=NSView()
        for v in [first,second,web]{v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
        NSLayoutConstraint.activate([
            first.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:16),first.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-16),first.topAnchor.constraint(equalTo:root.topAnchor,constant:12),
            second.leadingAnchor.constraint(equalTo:first.leadingAnchor),second.trailingAnchor.constraint(equalTo:first.trailingAnchor),second.topAnchor.constraint(equalTo:first.bottomAnchor,constant:8),
            web.leadingAnchor.constraint(equalTo:root.leadingAnchor),web.trailingAnchor.constraint(equalTo:root.trailingAnchor),web.topAnchor.constraint(equalTo:second.bottomAnchor,constant:12),web.bottomAnchor.constraint(equalTo:root.bottomAnchor)
        ])
        w.contentView=root;w.center()
        selection=catalogue.preferredIndex(defaults.string(forKey:"LotusManual.language"))
        languages.selectItem(at:selection);loadLanguage(selection)
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    func showReader(){showWindow(nil);window?.makeKeyAndOrderFront(nil)}
    private func loadLanguage(_ index:Int,remember:Bool=false,completion:((Bool)->Void)?=nil){
        guard catalogue.entries.indices.contains(index) else{completion?(false);return}
        selection=index;languages.selectItem(at:index);search.stringValue="";status.stringValue="Loading…"
        if remember{defaults.set(catalogue.entries[index].code,forKey:"LotusManual.language")}
        let url=catalogue.url(at:index);currentURL=url;loaded=completion
        web.stopLoading();web.loadFileURL(url,allowingReadAccessTo:url)
    }
    @objc private func changeLanguage(){loadLanguage(languages.indexOfSelectedItem,remember:true)}
    @objc private func findNext(){find(backwards:false)}
    @objc private func findPrevious(){find(backwards:true)}
    private func find(backwards:Bool){
        let query=search.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !query.isEmpty else{status.stringValue="";return}
        let config=WKFindConfiguration();config.backwards=backwards;config.wraps=true;config.caseSensitive=false
        web.find(query,configuration:config){[weak self] result in self?.status.stringValue=result.matchFound ? "Match found":"No match"}
    }
    @objc private func zoomOut(){web.pageZoom=max(0.75,web.pageZoom-0.1)}
    @objc private func zoomIn(){web.pageZoom=min(2.0,web.pageZoom+0.1)}
    @objc private func resetZoom(){web.pageZoom=1}
    @objc private func closeReader(){window?.performClose(nil)}
    func windowWillClose(_ notification:Notification){if !closeSent{closeSent=true;web.stopLoading();closed()}}
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){
        status.stringValue="Offline  •  "+catalogue.entries[selection].code
        let done=loaded;loaded=nil;done?(true)
    }
    func webView(_ webView:WKWebView,didFail navigation:WKNavigation!,withError error:Error){finishFailure()}
    func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){finishFailure()}
    private func finishFailure(){status.stringValue="Manual could not be opened";let done=loaded;loaded=nil;done?(false)}
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
        guard let url=action.request.url else{decisionHandler(.cancel);return}
        if url.isFileURL,let current=currentURL,url.standardizedFileURL.path==current.standardizedFileURL.path,
           url.fragment==nil || url.fragment?.hasPrefix("chapter-")==true{
            decisionHandler(.allow);return
        }
        // Only a deliberate link click may open a known project reference.
        if action.navigationType == .linkActivated,url.scheme=="https",url.host=="github.com",
           url.path.hasPrefix("/RetroShopPT/"){
            NSWorkspace.shared.open(url)
        }
        decisionHandler(.cancel)
    }
    // Real WebKit qualification of every bundled language in the packaged app.
    func testAllLanguages(completion:@escaping(Bool)->Void){
        func next(_ index:Int){
            if index==catalogue.entries.count {completion(true);return}
            loadLanguage(index){[weak self] ok in
                guard let self=self,ok else{completion(false);return}
                let c=WKFindConfiguration();c.wraps=true
                self.web.find("LOTUS_D8_MASK",configuration:c){result in
                    guard result.matchFound else{completion(false);return}
                    self.zoomIn();guard self.web.pageZoom>1 else{completion(false);return}
                    self.resetZoom();print("PASS: native offline manual "+self.catalogue.entries[index].code+" loaded, text found, zoom reset")
                    next(index+1)
                }
            }
        }
        next(0)
    }
}
