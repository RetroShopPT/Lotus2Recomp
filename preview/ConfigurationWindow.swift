import Cocoa
import SwiftUI
import PDFKit
import UniformTypeIdentifiers

// Settings — host-side chrome only. No Metal or guest timing changes.
// AppKit adapter for the reusable, Foundation-only Interface Engine palette.
private struct StudioChrome {
    let theme: InterfaceTheme
    let adaptive: Bool
    var palette: InterfacePalette { theme.palette }
    static func color(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
    var background: NSColor { adaptive ? .controlBackgroundColor : Self.color(palette.background) }
    var sidebar: NSColor { adaptive ? .windowBackgroundColor : Self.color(palette.sidebar) }
    var accent: NSColor {
        guard adaptive else { return Self.color(palette.accent) }
        return NSColor(name:nil) { appearance in
            appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
                ? InterfaceDesignStudio.rgb(0xff76ad) : InterfaceDesignStudio.rgb(0xb00850)
        }
    }
    var selected: NSColor { adaptive ? InterfaceDesignStudio.rose.withAlphaComponent(0.13) : Self.color(palette.selected) }
    var ink: NSColor { adaptive ? InterfaceDesignCardAppKit.dynamic(\.title) : Self.color(palette.ink) }
    var muted: NSColor { adaptive ? InterfaceDesignCardAppKit.dynamic(\.subtitle) : Self.color(palette.muted) }
}

private final class StudioBackground: NSView {
    var fill: NSColor = .controlBackgroundColor { didSet { needsDisplay = true } }
    var ds02Section = false { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) {
        if ds02Section {
            InterfaceDesignCardAppKit.drawSection(in: bounds, appearance: effectiveAppearance)
        } else {
            fill.setFill()
            bounds.fill()
        }
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

private final class LotusStudioDocumentView: NSView {
    override var isFlipped: Bool { true }
}

/// Original AppKit configuration panel, shared by Amiga ports. Unsupported
/// game-specific functions are deliberately absent. Callbacks run on main.
final class AmigaConfigurationWindow:NSWindowController,NSWindowDelegate {
    private var config:AmigaGameConfiguration
    private let activeEngine:AmigaCPUEngine,hybridAvailable:Bool
    private let activeVideo:AmigaVideoStandard
    private let changed:(AmigaGameConfiguration)->Void
    private let setupHost: () -> InterfaceSetupHost
    private let makeAudioControls: (@MainActor () -> NSView?)?
    private(set) var audioPageActive = false
    private let readVisual:(()->AmigaGameConfiguration?)?
    private let applyVisual:((AmigaGameConfiguration,AmigaGameConfiguration)->AmigaGameConfiguration?)?
    private var stickSheet: NSWindow?
    private let stickHost: (() -> AmigaStickPanel.Host?)?
    private var monitorSheet: NSWindow?
    private let monitorHost: (() -> AmigaInputMonitorPanel.Host?)?
    private var assignSheet: NSWindow?
    private let assignmentHost: (() -> AmigaSmartAssignPanel.Host?)?
    private var feedbackSheet:NSWindow?
    private var visualSheet:NSWindow?
    private var menuSheet:NSWindow?
    private var menuCommand:((InterfaceMenuCommand)->Void)?
    private var invalidateMenu:(()->Void)?

    private var invalidateVisualSheet:(()->Void)?
    private var closingStudio=false
    private let closed:()->Void
    private let fullscreen:()->Void
    private let configureControllers:(()->Void)?
    private let displayNames:[String]
    private let buildVersion: String
    private let dashboardSnapshot: [String:[InterfaceReading]]
    private let featureSnapshot:[InterfaceFeatureRow]
    private let featureTicket:((LotusStudioAction)->InterfaceActionTicket?)?
    private let featureAction:((LotusStudioAction,InterfaceActionTicket)->Void)?
    private var featureButtons:[ObjectIdentifier:(LotusStudioAction,InterfaceActionTicket)]=[:]
    private let checkUpdates: (() -> Void)?
    private let showAbout: (() -> Void)?
    var onLanguageChange: (() -> Void)?
    private let hostTitle: String
    private var settingsName: String {
        InterfaceDesignStudio.settingsTitle(LotusInterfacePreferences.language(themeDefaults).rawValue)
    }
    private var settingsContext: String { settingsName+"  ·  "+InterfaceEngine.name+" "+InterfaceEngine.version }
    private let themeDefaults: UserDefaults
    private var studioTheme: InterfaceTheme
    private let interfaceProfile: InterfaceProfile
    private var navigation: InterfaceNavigation
    private var page: Int {
        get { navigation.selectedID }
        set { navigation.select(newValue) }
    }
    private let gameArchive=LotusGameArchive()
    private let pressArchive=LotusPressArchive()
    private var archiveSection=0
    private var showcase:LotusShowcaseView?
    private var captureFrames:[Data]
    private let recordCapture:(()->Bool)?
    private let eraseCapture:(()->Void)?
    private var archiveReader:LotusArchiveReaderWindow?
    private let studioSampler:(()->[AmigaControllerSample])?
    private var studioInput=InterfaceInputRouter(), inputTimer:Timer?
    private var controllerNavigation=false, controlIndex:Int?=nil
    private weak var highlighted:NSControl?
    private let inputHint=NSTextField(wrappingLabelWithString:"")
    private let rootView=StudioBackground(), sidebarView=StudioBackground()
    private let contents=NSStackView(), scroll=NSScrollView()
    private static let studioKey = "Lotus2.DesignStudio.v1"
    private static let largeNavigationKey = "Lotus2.DesignStudio.LargeNavigation.v1"
    private var largeNavigation: Bool { themeDefaults.bool(forKey:Self.largeNavigationKey) }
    private var navigationHeights=[NSLayoutConstraint]()
    private var currentNavigationMetrics: InterfaceDesignCardAppKit.NavigationMetrics?
    private func refreshNavigationMetrics() {
        let metrics=InterfaceDesignCardAppKit.navigationMetrics(adaptive:adaptive,
            largeRequested:largeNavigation,contentSize:rootView.bounds.size)
        guard metrics != currentNavigationMetrics else { return }
        currentNavigationMetrics=metrics
        for height in navigationHeights { height.constant=metrics.height }
        for button in navButtons { button.font=NSFont.systemFont(ofSize:metrics.fontSize,weight:.semibold) }
    }
    @objc private func largeNavigationChanged(_ sender:NSButton) {
        guard adaptive else { return }
        themeDefaults.set(sender.state == .on,forKey:Self.largeNavigationKey)
        refreshNavigationMetrics()
    }
    private var adaptive: Bool { themeDefaults.object(forKey:Self.studioKey) as? Bool ?? true }
    private var chrome: StudioChrome { StudioChrome(theme:studioTheme,adaptive:adaptive) }
    private lazy var strip = InterfaceStudioBanner(title:interfaceProfile.gameTitle,
        context:settingsContext,
        symbol:"car.fill",build:"Design Studio  ·  DS02")
    private let searchField=NSSearchField()
    private let searchInfo=NSTextField(labelWithString:"")
    private lazy var searchIndex:InterfaceDesignSearchIndex = {
        let aliases:[Int:[String]] = [
            5:["jogar","jogo","setup","assistente","wizard","max performance","desempenho","large navigation","big picture","television","televisão"],
            1:["imagem","ecrã","ecran","monitor","metalfx","video","vídeo","fps","promocao","promotion","refresh","hdr"],
            2:["máscara","mascaras","máscaras","shadow","shadow mask","scanlines","fosforo","fósforo","crt"],
            3:["som","áudio","audio","volume","paula","equalizador","eq","headphones","buffer","gravação"],
            4:["comandos","comando","controller","gamepad","joystick","hid","rumble","blissbox","gamerpro"],
            0:["processador","cpu","68000","68010","68020","neo68k","musashi","timing"],
            6:["melhorias","metal","filtro","efeitos","soft picture","motion","saga"],
            7:["atualizar","atualização","actualizacao","update","sparkle"],
            9:["arquivo","biblioteca","manual","imprensa","press","game archive"],
            8:["motores","engine","desempenho","performance","diagnóstico","diagnostico","dashboard"]
        ]
        return try! InterfaceDesignSearchIndex(entries:interfaceProfile.pages.map {
            .init(pageID:$0.id,title:$0.title,detail:$0.detail,keywords:aliases[$0.id] ?? [])
        })
    }()
    private let pageTitle=NSTextField(labelWithString:"")
    private let pageDetail=NSTextField(wrappingLabelWithString:"")
    var requestRestart:(()->Void)? {didSet{updateReadouts()}}
    private lazy var restartButton=NSButton(title:"",target:self,action:#selector(restartTapped))
    @objc private func restartTapped(){requestRestart?()}
    private let footerStatus=NSTextField(labelWithString:"")
    private var navButtons=[NSButton](), sliderReadouts=[(NSSlider,NSTextField)]()
    private var themeControl:NSPopUpButton?
    private var engineInfo:NSTextField?,videoInfo:NSTextField?
    private var maskButtons=[NSButton](),maskInfo:NSTextField?
    init(title:String,configuration:AmigaGameConfiguration,activeEngine:AmigaCPUEngine,hybridAvailable:Bool,
         displayNames:[String],activeVideo:AmigaVideoStandard = .pal,changed:@escaping(AmigaGameConfiguration)->Void,fullscreen:@escaping()->Void,configureControllers:(()->Void)?=nil,buildVersion:String="Research preview",
         checkUpdates:(()->Void)?=nil,showAbout:(()->Void)?=nil,themeDefaults:UserDefaults = .standard,
         dashboardSnapshot:[String:[InterfaceReading]]=[:],featureSnapshot:[InterfaceFeatureRow]=[],featureTicket:((LotusStudioAction)->InterfaceActionTicket?)?=nil,featureAction:((LotusStudioAction,InterfaceActionTicket)->Void)?=nil,readVisual:(()->AmigaGameConfiguration?)?=nil,applyVisual:((AmigaGameConfiguration,AmigaGameConfiguration)->AmigaGameConfiguration?)?=nil,studioSampler:(()->[AmigaControllerSample])?=nil,assignmentHost:(() -> AmigaSmartAssignPanel.Host?)?=nil,monitorHost:(() -> AmigaInputMonitorPanel.Host?)?=nil,stickHost:(() -> AmigaStickPanel.Host?)?=nil,captureFrames:[Data]=[],recordCapture:(()->Bool)?=nil,eraseCapture:(()->Void)?=nil,makeAudioControls:(@MainActor ()->NSView?)?=nil,setupHost:@escaping ()->InterfaceSetupHost={.fallback},closed:@escaping()->Void) {
        config=configuration;self.activeEngine=activeEngine;self.hybridAvailable=hybridAvailable
        self.activeVideo=activeVideo;self.displayNames=displayNames;self.changed=changed;self.fullscreen=fullscreen;self.configureControllers=configureControllers;self.closed=closed
        self.buildVersion=buildVersion;self.checkUpdates=checkUpdates;self.showAbout=showAbout
        self.captureFrames=captureFrames;self.recordCapture=recordCapture;self.eraseCapture=eraseCapture
        self.monitorHost=monitorHost
        self.stickHost=stickHost
        self.assignmentHost=assignmentHost
        self.studioSampler=studioSampler;self.dashboardSnapshot=dashboardSnapshot;self.featureSnapshot=featureSnapshot;self.featureTicket=featureTicket;self.featureAction=featureAction
        self.setupHost=setupHost
        self.makeAudioControls=makeAudioControls
        self.readVisual=readVisual;self.applyVisual=applyVisual
        let profile=LotusInterfaceProfile.make(hybridAvailable:hybridAvailable)
        self.interfaceProfile=profile;self.navigation=InterfaceNavigation(profile)
        self.themeDefaults=themeDefaults;self.studioTheme=InterfaceTheme.load(themeDefaults,fallback:profile.initialTheme)
        controllerNavigation=studioSampler != nil && themeDefaults.bool(forKey:"InterfaceEngine.ControllerNavigation.v1")
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:960,height:680),
                          styleMask:[.titled,.closable,.resizable,.utilityWindow],backing:.buffered,defer:false)
        hostTitle=title
        panel.title=title+" — "+InterfaceDesignStudio.settingsTitle(LotusInterfacePreferences.language(themeDefaults).rawValue);panel.isReleasedWhenClosed=false
        panel.contentMinSize=NSSize(width:850,height:580)
        panel.collectionBehavior.insert(.fullScreenAuxiliary)
        super.init(window:panel);panel.delegate=self;AmigaDemosceneTheme.apply(panel)
        panel.contentView=rootView
        makeStudio()
        render()
        if studioSampler != nil {startStudioInput()}
    }
    deinit{inputTimer?.invalidate()}
    private func startStudioInput(){
        let timer=Timer(timeInterval:1.0/30,repeats:true){[weak self] _ in self?.pollStudioInput()}
        inputTimer=timer;RunLoop.main.add(timer,forMode:.common)
    }
    private func pollStudioInput(){
        if let menu=menuSheet {
            guard controllerNavigation,window?.attachedSheet===menu,menu.isVisible,menu.isKeyWindow,NSApp.isActive,let route=menuCommand else{studioInput.reset();return}
            let sample=studioSampler?().first
            let mask=InterfaceCommand.normalizedMask(directions:sample?.directions ?? 0,buttons:sample?.buttons ?? 0)
            if let command=studioInput.poll(device:sample?.connection,mask:mask,now:ProcessInfo.processInfo.systemUptime,active:true){route(InterfaceMenuCommand(command))}
            return
        }
        guard controllerNavigation,let w=window,w.isVisible,w.isKeyWindow,!w.isMiniaturized,w.attachedSheet==nil,NSApp.isActive else{studioInput.reset();return}
        let sample=studioSampler?().first
        let mask=InterfaceCommand.normalizedMask(directions:sample?.directions ?? 0,buttons:sample?.buttons ?? 0)
        if let command=studioInput.poll(device:sample?.connection,mask:mask,now:ProcessInfo.processInfo.systemUptime,active:true){dispatchStudio(command)}
    }
    private func studioControls()->[NSControl]{
        func walk(_ v:NSView)->[NSControl]{
            if let c=v as? NSControl,(c is NSButton || c is NSSlider || c is NSPopUpButton || c is NSSegmentedControl){return c.isEnabled && !c.isHiddenOrHasHiddenAncestor ? [c]:[]}
            return v.subviews.flatMap(walk)
        }
        return (themeControl.map{[$0 as NSControl]} ?? [])+walk(contents)
    }
    private func clearStudioHighlight(){highlighted?.layer?.borderWidth=0;highlighted=nil}
    private func refreshStudioFocus(){
        clearStudioHighlight()
        guard controllerNavigation else{inputHint.stringValue=studioSampler == nil ? "Mouse / keyboard navigation":"Enable controller navigation in Play (mouse/keyboard).";return}
        let controls=studioControls()
        guard let i=controlIndex,controls.indices.contains(i) else{controlIndex=nil;inputHint.stringValue="D-pad ↑↓ pages • A / button 1: controls • B / button 2: return";return}
        let c=controls[i];c.wantsLayer=true;c.layer?.borderColor=chrome.accent.cgColor;c.layer?.borderWidth=2;c.layer?.cornerRadius=4;highlighted=c
        c.scrollToVisible(c.bounds)
        let label=c.accessibilityLabel() ?? (c as? NSButton)?.title ?? "Control"
        inputHint.stringValue="\(label) • ↑↓ focus • ←→ adjust • A select • B pages"
    }
    private func dispatchStudio(_ command:InterfaceCommand){
        if controlIndex == nil {
            switch command{
            case .up,.down:
                let query=searchField.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
                if !query.isEmpty {
                    let matched=searchIndex.results(for:query).map(\.pageID)
                    guard !matched.isEmpty else {refreshStudioFocus();return}
                    let current=matched.firstIndex(of:page) ?? (command == .up ? 0 : matched.count-1)
                    let next=(current+(command == .up ? -1:1)+matched.count)%matched.count
                    if let b=navButtons.first(where:{$0.tag==matched[next]}){navigate(b)}
                }else {
                    navigation.move(command == .up ? -1:1)
                    if let b=navButtons.first(where:{$0.tag==page}){navigate(b)}
                }
            case .right,.confirm:if !studioControls().isEmpty{controlIndex=0}
            case .back:done();return
            case .left:break
            }
        }else{
            let controls=studioControls()
            guard let i=controlIndex,controls.indices.contains(i) else{controlIndex=nil;refreshStudioFocus();return}
            let c=controls[i]
            switch command{
            case .back:controlIndex=nil
            case .up,.down:controlIndex=(i+(command == .up ? -1:1)+controls.count)%controls.count
            case .confirm:
                if let button=c as? NSButton,!(button is NSPopUpButton){button.performClick(nil)}
            case .left,.right:
                let delta=command == .left ? -1:1
                if let p=c as? NSPopUpButton{
                    var next=p.indexOfSelectedItem+delta
                    while (0..<p.numberOfItems).contains(next){
                        if p.item(at:next)?.isEnabled == true{p.selectItem(at:next);if let a=p.action{NSApp.sendAction(a,to:p.target,from:p)};break}
                        next+=delta
                    }
                }else if let seg=c as? NSSegmentedControl{
                    let next=seg.selectedSegment+delta
                    if (0..<seg.segmentCount).contains(next),seg.isEnabled(forSegment:next){seg.selectedSegment=next;if let a=seg.action{NSApp.sendAction(a,to:seg.target,from:seg)}}
                }else if let slider=c as? NSSlider{
                    slider.doubleValue=max(slider.minValue,min(slider.maxValue,slider.doubleValue+Double(delta)*(slider.maxValue-slider.minValue)*0.05))
                    if let a=slider.action{NSApp.sendAction(a,to:slider.target,from:slider)}
                }
            }
        }
        if window?.isVisible==true{refreshStudioFocus()}
    }
    @objc private func studioNavigationChanged(_ b:NSButton){
        controllerNavigation=b.state == .on;themeDefaults.set(controllerNavigation,forKey:"InterfaceEngine.ControllerNavigation.v1");controlIndex=nil;studioInput.reset();refreshStudioFocus()
    }
    private func makeStudio(){
        rootView.wantsLayer=true;sidebarView.wantsLayer=true
        sidebarView.layer?.cornerRadius=10
        pageTitle.font=InterfaceDesignStudio.rounded(24)
        pageDetail.font=NSFont.systemFont(ofSize:12,weight:.medium)
        pageDetail.maximumNumberOfLines=2
        searchField.placeholderString="Search settings…"
        searchField.setAccessibilityLabel("Search settings")
        searchField.target=self
        searchField.action=#selector(searchSettingsChanged(_:))
        searchField.sendsSearchStringImmediately=true
        searchField.sendsWholeSearchString=false
        searchInfo.font = NSFont.systemFont(ofSize:11,weight:.medium)
        searchInfo.lineBreakMode = .byTruncatingTail
        searchInfo.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        footerStatus.font=NSFont.monospacedSystemFont(ofSize:10,weight:.medium)
        footerStatus.lineBreakMode = .byTruncatingTail
        footerStatus.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        let nav=NSStackView();nav.orientation = .vertical;nav.alignment = .leading;nav.spacing=4
        let symbols = ["play.fill","display","tv","waveform","gamecontroller.fill",
                       "cpu","slider.horizontal.3","arrow.triangle.2.circlepath","books.vertical","square.grid.2x2.fill"]
        for (index,item) in interfaceProfile.pages.enumerated(){
            let b=InterfaceDesignNavigationButton(frame:.zero)
            b.title="  "+item.title;b.target=self;b.action=#selector(navigate(_:))
            b.tag=item.id;b.setButtonType(.pushOnPushOff);b.isBordered=false;b.alignment = .left
            b.onKeyboardStep = { [weak self, weak b] step in
                guard let self = self, let b = b else { return false }
                return self.moveNavigationFocus(from: b, step: step)
            }
            b.font=NSFont.systemFont(ofSize:13,weight:.semibold)
            if symbols.indices.contains(index) {
                b.image = NSImage(systemSymbolName:symbols[index],accessibilityDescription:nil)
                b.imagePosition = .imageLeading
                b.imageScaling = .scaleProportionallyDown
            }
            b.wantsLayer=true;b.layer?.cornerRadius=6
            let key=interfaceProfile.shortcut(for:item.id) ?? ""
            b.keyEquivalent=key;b.keyEquivalentModifierMask=[.control]
            b.toolTip=item.detail+" (Control-"+key+")"
            b.setAccessibilityLabel(item.title)
            nav.addArrangedSubview(b)
            b.widthAnchor.constraint(equalTo:nav.widthAnchor).isActive=true
            let height=b.heightAnchor.constraint(equalToConstant:28)
            height.isActive=true;navigationHeights.append(height)
            navButtons.append(b)
        }
        let themeLabel=NSTextField(labelWithString:"INTERFACE THEME")
        themeLabel.font=NSFont.monospacedSystemFont(ofSize:10,weight:.semibold)
        themeLabel.textColor = .secondaryLabelColor
        let themes=pop(InterfaceTheme.allCases.map{interfaceProfile.title(for:$0)},InterfaceTheme.allCases.firstIndex(of:studioTheme) ?? 0,#selector(themeChanged(_:)))
        themes.addItem(withTitle:"Design Studio · Auto")
        themes.setAccessibilityLabel("Interface theme");themeControl=themes
        for v in [nav,themeLabel,themes]{v.translatesAutoresizingMaskIntoConstraints=false;sidebarView.addSubview(v)}
        NSLayoutConstraint.activate([
            nav.topAnchor.constraint(equalTo:sidebarView.topAnchor,constant:12),nav.leadingAnchor.constraint(equalTo:sidebarView.leadingAnchor,constant:12),nav.trailingAnchor.constraint(equalTo:sidebarView.trailingAnchor,constant:-12),
            themeLabel.topAnchor.constraint(greaterThanOrEqualTo:nav.bottomAnchor,constant:12),themeLabel.leadingAnchor.constraint(equalTo:nav.leadingAnchor),
            themes.topAnchor.constraint(equalTo:themeLabel.bottomAnchor,constant:5),themes.leadingAnchor.constraint(equalTo:nav.leadingAnchor),themes.trailingAnchor.constraint(equalTo:nav.trailingAnchor),themes.bottomAnchor.constraint(equalTo:sidebarView.bottomAnchor,constant:-12)
        ])
        // A flipped document view keeps navigation anchored at the top even
        // when an individual page is shorter than the visible scroll area.
        scroll.drawsBackground=false;scroll.hasVerticalScroller=true;scroll.autohidesScrollers=true
        scroll.borderType = .noBorder;scroll.scrollerStyle = .overlay
        let document=LotusStudioDocumentView()
        scroll.documentView=document
        contents.orientation = .vertical;contents.alignment = .leading;contents.spacing=12
        document.translatesAutoresizingMaskIntoConstraints=false;contents.translatesAutoresizingMaskIntoConstraints=false
        document.addSubview(contents)
        let clip=scroll.contentView
        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo:clip.leadingAnchor),document.trailingAnchor.constraint(equalTo:clip.trailingAnchor),document.topAnchor.constraint(equalTo:clip.topAnchor),
            contents.topAnchor.constraint(equalTo:document.topAnchor,constant:4),contents.leadingAnchor.constraint(equalTo:document.leadingAnchor,constant:2),contents.trailingAnchor.constraint(equalTo:document.trailingAnchor,constant:-12),contents.bottomAnchor.constraint(equalTo:document.bottomAnchor,constant:-8)
        ])
        let reset=NSButton(title:"Restore Defaults",target:self,action:#selector(confirmReset))
        let done=NSButton(title:"Return to Game",target:self,action:#selector(done));done.keyEquivalent="\r"
        inputHint.font=NSFont.systemFont(ofSize:11);inputHint.maximumNumberOfLines=2
        let footer=NSStackView(views:[reset,footerStatus,NSView(),restartButton,done]);footer.orientation = .horizontal;footer.alignment = .centerY;footer.spacing=10
        for v in [strip,sidebarView,pageTitle,pageDetail,searchField,searchInfo,inputHint,scroll,footer]{v.translatesAutoresizingMaskIntoConstraints=false;rootView.addSubview(v)}
        NSLayoutConstraint.activate([
            strip.leadingAnchor.constraint(equalTo:rootView.leadingAnchor),strip.trailingAnchor.constraint(equalTo:rootView.trailingAnchor),
            strip.topAnchor.constraint(equalTo:rootView.topAnchor),strip.heightAnchor.constraint(equalToConstant:74),
            sidebarView.leadingAnchor.constraint(equalTo:rootView.leadingAnchor,constant:22),sidebarView.topAnchor.constraint(equalTo:strip.bottomAnchor,constant:12),sidebarView.widthAnchor.constraint(equalToConstant:206),sidebarView.bottomAnchor.constraint(equalTo:footer.topAnchor,constant:-14),
            pageTitle.leadingAnchor.constraint(equalTo:sidebarView.trailingAnchor,constant:22),pageTitle.topAnchor.constraint(equalTo:sidebarView.topAnchor,constant:4),pageTitle.trailingAnchor.constraint(equalTo:rootView.trailingAnchor,constant:-22),
            pageDetail.leadingAnchor.constraint(equalTo:pageTitle.leadingAnchor),pageDetail.trailingAnchor.constraint(equalTo:pageTitle.trailingAnchor),pageDetail.topAnchor.constraint(equalTo:pageTitle.bottomAnchor,constant:4),
            searchField.leadingAnchor.constraint(equalTo:pageTitle.leadingAnchor),searchField.topAnchor.constraint(equalTo:pageDetail.bottomAnchor,constant:8),
            searchField.widthAnchor.constraint(equalToConstant:250),searchField.heightAnchor.constraint(equalToConstant:27),
            searchInfo.leadingAnchor.constraint(equalTo:searchField.trailingAnchor,constant:12),
            searchInfo.trailingAnchor.constraint(equalTo:pageTitle.trailingAnchor),searchInfo.centerYAnchor.constraint(equalTo:searchField.centerYAnchor),
            inputHint.leadingAnchor.constraint(equalTo:pageTitle.leadingAnchor),inputHint.trailingAnchor.constraint(equalTo:pageTitle.trailingAnchor),inputHint.topAnchor.constraint(equalTo:searchField.bottomAnchor,constant:8),
            scroll.leadingAnchor.constraint(equalTo:pageTitle.leadingAnchor),scroll.trailingAnchor.constraint(equalTo:pageTitle.trailingAnchor),scroll.topAnchor.constraint(equalTo:inputHint.bottomAnchor,constant:10),scroll.bottomAnchor.constraint(equalTo:sidebarView.bottomAnchor),
            footer.leadingAnchor.constraint(equalTo:rootView.leadingAnchor,constant:22),footer.trailingAnchor.constraint(equalTo:rootView.trailingAnchor,constant:-22),footer.bottomAnchor.constraint(equalTo:rootView.bottomAnchor,constant:-14)
        ])
    }
    private func refreshChrome(){
        let t=chrome
        guard let panel = window else { return }
        if adaptive {
            if panel.appearance != nil { InterfaceDesignStudio.style(panel) }
        } else if panel.appearance?.name != .darkAqua { AmigaDemosceneTheme.apply(panel) }
        panel.backgroundColor=t.background;rootView.fill=adaptive ? InterfaceDesignCardAppKit.dynamic(\.canvas) : t.background
        sidebarView.fill=t.sidebar
        pageTitle.textColor=t.ink;pageDetail.textColor=t.muted;searchInfo.textColor=t.muted
        footerStatus.textColor=t.muted;inputHint.textColor=t.accent
        let item=navigation.selectedPage
        pageTitle.stringValue=item.title;pageDetail.stringValue=item.detail
        for b in navButtons{
            let active=b.tag==page;b.state=active ? .on:.off
            (b as? InterfaceDesignNavigationButton)?.adaptiveCard=adaptive
            b.contentTintColor=adaptive ? t.ink : (active ? t.accent:t.ink)
            b.layer?.backgroundColor=adaptive ? NSColor.clear.cgColor : (active ? t.selected:NSColor.clear).cgColor
            b.needsDisplay=true
        }
        refreshNavigationMetrics()
        refreshSearchResults()
        themeControl?.selectItem(at:adaptive ? InterfaceTheme.allCases.count : (InterfaceTheme.allCases.firstIndex(of:studioTheme) ?? 0))
        updateReadouts()
    }
    private func updateReadouts(){
        let restart=(config.engine.effective(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked)) != activeEngine || config.video != activeVideo
        restartButton.isHidden = !restart || requestRestart==nil
        restartButton.title=LotusRestartText(LotusInterfacePreferences.language(themeDefaults)).now+"…"
        footerStatus.stringValue=restart ? "RESTART TO APPLY CPU / TIMING" : "LIVE SETTINGS • HOST UI"
        for (slider,label) in sliderReadouts{label.stringValue=String(format:"%.0f%%",slider.doubleValue*100)}
    }
    private func refreshSearchResults(){
        let query=searchField.stringValue
        let matches=searchIndex.results(for:query)
        let all=query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
        let ids=Set(matches.map(\.pageID))
        for button in navButtons { button.isHidden = !all && !ids.contains(button.tag) }
        let count=matches.count
        let language=LotusInterfacePreferences.language(themeDefaults)
        let labels:(String,String,String,String)
        switch language {
        case .english: labels=("Search settings","No results","section","result")
        case .portuguese: labels=("Pesquisar preferências","Nenhum resultado","secção","resultado")
        case .spanish: labels=("Buscar ajustes","Sin resultados","sección","resultado")
        case .french: labels=("Rechercher dans les réglages","Aucun résultat","section","résultat")
        case .italian: labels=("Cerca impostazioni","Nessun risultato","sezione","risultato")
        case .german: labels=("Einstellungen suchen","Keine Ergebnisse","Bereich","Ergebnis")
        case .japanese: labels=("設定を検索","結果なし","セクション","件")
        }
        searchField.placeholderString=labels.0+"…"
        searchField.setAccessibilityLabel(labels.0)
        let noun=all ? labels.2 : labels.3
        let plural:String
        switch language {
        case .portuguese: plural=all ? "secções" : "resultados"
        case .spanish: plural=all ? "secciones" : "resultados"
        case .italian: plural=all ? "sezioni" : "risultati"
        case .german: plural=all ? "Bereiche" : "Ergebnisse"
        case .japanese: plural=noun
        default: plural=noun+"s"
        }
        searchInfo.stringValue=count==0 ? labels.1 : "\(count) "+(count==1 ? noun : plural)
        searchInfo.setAccessibilityLabel(searchInfo.stringValue)
        // Search only changes routing visibility. Never update, persist or apply a setting.
    }
    @objc private func searchSettingsChanged(_ sender:NSSearchField){
        refreshSearchResults()
        controlIndex=nil
        clearStudioHighlight()
        refreshStudioFocus()
    }
    /// Keyboard arrows move focus only; native Space/action selects the page.
    /// Search results constrain the eligible route list; never mutate settings.
    private func moveNavigationFocus(from button: NSButton, step: Int) -> Bool {
        guard adaptive, let w = window, w.firstResponder === button else { return false }
        let eligible = navButtons.filter { !$0.isHiddenOrHasHiddenAncestor && $0.isEnabled }
        guard let id = InterfaceDesignCardAppKit.adjacentRoute(from: button.tag, step: step,
                    eligible: eligible.map({$0.tag})),
              let destination = eligible.first(where: {$0.tag == id}) else { return false }
        return w.makeFirstResponder(destination) && w.firstResponder === destination
    }
    @objc private func navigate(_ b:NSButton){openHostPage(b.tag)}
    func openHostPage(_ pageID:Int){
        guard navigation.select(pageID) else{return}
        controlIndex=nil;render();window?.contentView?.layoutSubtreeIfNeeded()
        scroll.contentView.scroll(to:.zero);scroll.reflectScrolledClipView(scroll.contentView)
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion{
            contents.alphaValue=0.65
            NSAnimationContext.runAnimationGroup { context in
                context.duration=0.14;contents.animator().alphaValue=1
            }
        }
    }
    @objc private func themeChanged(_ p:NSPopUpButton){
        if p.indexOfSelectedItem == InterfaceTheme.allCases.count {
            themeDefaults.set(true,forKey:Self.studioKey)
            render()
            return
        }
        guard InterfaceTheme.allCases.indices.contains(p.indexOfSelectedItem) else{return}
        themeDefaults.set(false,forKey:Self.studioKey)
        studioTheme=InterfaceTheme.allCases[p.indexOfSelectedItem]
        studioTheme.save(themeDefaults)
        render()
    }
    @objc private func confirmReset(){
        guard let w=window else{return}
        let a=NSAlert();a.messageText="Restore game settings?"
        a.informativeText="This restores the existing game configuration defaults. Your interface theme, separate controller profiles and SAGA research profiles are not changed."
        a.addButton(withTitle:"Restore Defaults");a.addButton(withTitle:"Cancel")
        a.beginSheetModal(for:w){[weak self] response in if response == .alertFirstButtonReturn{self?.resetDefaults()}}
    }
    @objc private func languageChanged(_ sender:NSPopUpButton){
        guard InterfaceLanguage.allCases.indices.contains(sender.indexOfSelectedItem) else{return}
        LotusInterfacePreferences.setLanguage(InterfaceLanguage.allCases[sender.indexOfSelectedItem],defaults:themeDefaults)
        window?.title=hostTitle+" — "+settingsName
        strip.updateContext(settingsContext)
        onLanguageChange?()
        refreshSearchResults()
        render()
    }
    @MainActor @objc private func openAdaptiveMenu(){
        guard #available(macOS 12.0,*),!closingStudio,let parent=window,parent.attachedSheet==nil,
              menuSheet==nil,let read=readVisual,let config=read(),
              let model=LotusMenuModel(profile:interfaceProfile,configuration:config,language:LotusInterfacePreferences.language(themeDefaults),theme:studioTheme,read:read) else{return}
        let sheet=LotusMenuWindow(contentRect:NSRect(x:0,y:0,width:780,height:600),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
        sheet.title=InterfaceText.menu.text(model.language);sheet.isReleasedWhenClosed=false
        sheet.contentMinSize=NSSize(width:600,height:420)
        let complete:()->Void={[weak parent,weak sheet] in
            guard let parent=parent,let sheet=sheet,parent.attachedSheet===sheet else{return}
            parent.endSheet(sheet,returnCode:.OK)
        }
        menuSheet=sheet;studioInput.reset()
        invalidateMenu={model.invalidate();sheet.route=nil}
        let route:(InterfaceMenuCommand)->Void={command in model.command(command,complete:complete)}
        menuCommand=route;sheet.route=route
        sheet.contentViewController=NSHostingController(rootView:LotusMenuSheet(model:model,complete:complete))
        parent.beginSheet(sheet){[weak self,weak sheet] _ in
            guard let self=self else{return}
            let destination=model.finish()
            self.invalidateMenu?();self.invalidateMenu=nil;self.menuCommand=nil
            sheet?.orderOut(nil);self.menuSheet=nil;self.studioInput.reset()
            if !self.closingStudio,let destination=destination,let button=self.navButtons.first(where:{$0.tag==destination}){self.navigate(button)}
        }
    }
    private func displayStudioRow() {
        guard readVisual != nil, applyVisual != nil else { return }
        let button=NSButton(title:"Open Display Studio…",target:self,action:#selector(openDisplayStudio))
        button.keyEquivalent="d";button.keyEquivalentModifierMask=[.command,.shift]
        button.toolTip="Compare scanlines and masks in Metal before applying. Shift-Command-D"
        row(MonicaHD.name,button,monicaLogo:true)
    }
    func openMonicaHDFromMenu() {
        guard !closingStudio,let parent=window,parent.attachedSheet==nil,visualSheet==nil,
              readVisual != nil,applyVisual != nil else{return}
        openHostPage(1)
        openDisplayStudio()
    }
    @objc private func openDisplayStudio() {
        guard !closingStudio,let parent=window,parent.attachedSheet==nil,visualSheet==nil,
              let read=readVisual,let apply=applyVisual,let original=read() else{return}
        let view=DisplayStudioView(profile:CRTProfile.capture(original))
        let sheet=NSWindow(contentRect:view.bounds,styleMask:[.titled],backing:.buffered,defer:false)
        sheet.title=MonicaHD.title;sheet.isReleasedWhenClosed=false
        sheet.contentView=view;visualSheet=sheet
        invalidateVisualSheet={ [weak view] in view?.invalidate() }
        view.onApply={ [weak self,weak sheet] profile in
            guard let self=self,!self.closingStudio,let sheet=sheet,
                  self.window?.attachedSheet===sheet,self.visualSheet===sheet,read()==original else{return false}
            var proposed=original
            profile.apply(to:&proposed);proposed.normalize()
            return apply(original,proposed)==proposed && read()==proposed
        }
        view.onClose={ [weak parent,weak sheet] in
            guard let sheet=sheet,parent?.attachedSheet===sheet else{return}
            parent?.endSheet(sheet)
        }
        parent.beginSheet(sheet){ [weak self,weak sheet] _ in
            guard let self=self,let sheet=sheet,self.visualSheet===sheet else{return}
            self.invalidateVisualSheet?();self.invalidateVisualSheet=nil
            sheet.orderOut(nil);self.visualSheet=nil
            if !self.closingStudio,let actual=read(){self.config=actual;self.render()}
        }
    }
    @MainActor @objc private func openVisualStudio(){
        guard #available(macOS 12.0,*),!closingStudio,let parent=window,parent.attachedSheet==nil,
              visualSheet==nil,let read=readVisual,let apply=applyVisual,read() != nil else{return}
        let model=LotusVisualSheetModel(defaults:themeDefaults,theme:studioTheme,read:read,commit:apply)
        let sheet=NSWindow(contentRect:NSRect(x:0,y:0,width:780,height:640),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
        sheet.title=InterfaceText.visualStudio.text(model.language);sheet.isReleasedWhenClosed=false
        sheet.contentMinSize=NSSize(width:640,height:500)
        visualSheet=sheet
        invalidateVisualSheet={model.close()}
        sheet.contentViewController=NSHostingController(rootView:LotusVisualSheet(model:model,done:{[weak parent,weak sheet] in
            guard let parent=parent,let sheet=sheet,parent.attachedSheet===sheet else{return}
            parent.endSheet(sheet,returnCode:.OK)
        }))
        parent.beginSheet(sheet){[weak self,weak sheet] _ in
            guard let self=self else{return}
            self.invalidateVisualSheet?();self.invalidateVisualSheet=nil
            sheet?.orderOut(nil);self.visualSheet=nil
            if !self.closingStudio,let actual=self.readVisual?(){
                self.config=actual;self.render()
            }
        }
    }
    @MainActor @objc private func openSagaGraphics(){
        guard #available(macOS 12.0, *),NSApp.modalWindow==nil,window?.attachedSheet==nil else{return}
        // Settings is already paused by PreviewApp. Do not change the
        // pause state, scheduler, CRT pipeline, game settings or live backend.
        SagaPreferencesDialog.run(defaults:themeDefaults,capabilities:.currentLotus)
        render()
    }
    private func sagaStatus()->String {
        do {
            let saved=try SagaProfileArchive.load(from:themeDefaults)
            let active=saved.active.resolve(.currentLotus)
            return "Requested: "+saved.active.chipset.title+" / "+saved.active.backend.title+". Effective: "+active.chipset.title+" / "+active.backend.title+". Pending research settings do not change game graphics."
        } catch {return "SAGA preferences could not be read; existing data preserved. Original graphics remain active."}
    }
    @objc private func openUpdates(){guard let action=checkUpdates else{return};window?.close();action()}
    @objc private func openAbout(){guard let action=showAbout else{return};window?.close();action()}
    private func archiveError(_ message:String){
        guard let w=window else{return}
        let alert=NSAlert();alert.messageText="Game Archive";alert.informativeText=message;alert.addButton(withTitle:"OK");alert.beginSheetModal(for:w)
    }
    @objc private func archiveSource(_ b:NSButton){
        guard let item=LotusArchiveItem(rawValue:b.tag) else{return}
        NSWorkspace.shared.open(item.source)
    }
    @objc private func archiveOpen(_ b:NSButton){
        guard let item=LotusArchiveItem(rawValue:b.tag),let url=gameArchive.local(item) else{return}
        guard let w=window,w.attachedSheet==nil else{return}
        if let reader=archiveReader,!reader.isClosed{return}
        do {
            let data=try gameArchive.read(url,item:item)
            let reader=try LotusArchiveReaderWindow(data:data,item:item,parent:w,defaults:themeDefaults)
            archiveReader=reader;reader.show()
        }catch{archiveError("The local scan is invalid or unreadable. Import a fresh copy.")}
    }
    @objc private func archiveImport(_ b:NSButton){
        guard let item=LotusArchiveItem(rawValue:b.tag),let w=window else{return}
        let panel=NSOpenPanel();panel.title="Import "+item.title;panel.canChooseDirectories=false;panel.allowsMultipleSelection=false
        panel.allowedContentTypes=item == .manual ? [.pdf]:[.jpeg,.png]
        panel.message="Choose your own scan. Import replaces the matching local slot, not the original file."
        panel.beginSheetModal(for:w){[weak self] result in
            guard let self=self,result == .OK,let url=panel.url else{return}
            do{
                let data=try self.gameArchive.read(url,item:item)
                if item == .manual {
                    guard LotusArchiveReaderWindow.validatedPDF(data) != nil else{throw LotusGameArchive.ArchiveError.unsupportedFile}
                }else{
                    guard LotusArchiveReaderWindow.validatedImage(data,maxPixelSize:640) != nil else{throw LotusGameArchive.ArchiveError.unsupportedFile}
                }
                try self.gameArchive.store(data,item:item);self.render()
            }catch{self.archiveError("Import failed. Choose a readable PDF, JPEG or PNG of the requested type within the size limit.")}
        }
    }
    private func archiveControls(_ item:LotusArchiveItem)->NSStackView{
        let open=NSButton(title:item == .manual ? "Read" : "View",target:self,action:#selector(archiveOpen(_:)))
        let add=NSButton(title:"Import…",target:self,action:#selector(archiveImport(_:)))
        let source=NSButton(title:"Original source",target:self,action:#selector(archiveSource(_:)))
        for button in [open,add,source]{button.tag=item.rawValue;button.setAccessibilityLabel(item.title+" — "+button.title)}
        open.isEnabled=gameArchive.local(item) != nil
        let controls=NSStackView(views:[open,add,source]);controls.orientation = .horizontal;controls.spacing=6
        return controls
    }
    @objc private func openShowcase(){
        archiveSection=0
        if let button=navButtons.first(where:{$0.tag==9}){navigate(button)}
    }
    @objc private func archiveSectionChanged(_ sender:NSSegmentedControl){
        guard (0...2).contains(sender.selectedSegment) else{return}
        archiveSection=sender.selectedSegment;render()
        window?.contentView?.layoutSubtreeIfNeeded();scroll.contentView.scroll(to:.zero);scroll.reflectScrolledClipView(scroll.contentView)
    }
    @objc private func playAttract(){showcase?.play(.attract)}
    @objc private func playShowcase(){showcase?.play(.presentation)}
    @objc private func pauseShowcase(){showcase?.pause()}
    @objc private func nextShowcase(){showcase?.next()}
    @objc private func playReplay(){showcase?.play(.replay)}
    @objc private func beginCapture(){
        guard recordCapture?() == true else{archiveError("Capture is unavailable. Return to the game and try again.");return}
        window?.close()
    }
    @objc private func clearCapture(){
        eraseCapture?();captureFrames.removeAll();showcase?.eraseReplay();render()
    }
    @objc private func openLongplay(){NSWorkspace.shared.open(LotusPressReview.longplay)}
    @objc private func openPressIndex(){NSWorkspace.shared.open(LotusPressReview.index)}
    @objc private func openReview(_ b:NSButton){
        guard LotusPressReview.original1991.indices.contains(b.tag) else{return}
        NSWorkspace.shared.open(LotusPressReview.original1991[b.tag].archive ?? LotusPressReview.index)
    }
    @objc private func importReviewPDF(_ b:NSButton){
        guard let slot=pressArchive.slot(b.tag),let w=window else{return}
        let review=LotusPressReview.original1991[b.tag]
        let picker=NSOpenPanel();picker.title="Import "+review.magazine+" review";picker.allowedContentTypes=[.pdf]
        picker.canChooseDirectories=false;picker.allowsMultipleSelection=false
        picker.message="Choose a private PDF of this review. Import replaces only this local slot."
        picker.beginSheetModal(for:w){[weak self] result in
            guard let self=self,result == .OK,let url=picker.url else{return}
            do{
                let data=try slot.read(url,item:.manual)
                guard LotusArchiveReaderWindow.validatedPDF(data) != nil else{throw LotusGameArchive.ArchiveError.unsupportedFile}
                try slot.store(data,item:.manual);self.render()
            }catch{self.archiveError("Import failed. Select a readable, unlocked PDF within the archive size limit.")}
        }
    }
    @objc private func readReviewPDF(_ b:NSButton){
        guard let slot=pressArchive.slot(b.tag),let url=slot.local(.manual),let w=window,w.attachedSheet==nil else{return}
        if let reader=archiveReader,!reader.isClosed{return}
        let review=LotusPressReview.original1991[b.tag]
        do{
            let data=try slot.read(url,item:.manual)
            let reader=try LotusArchiveReaderWindow(data:data,item:.manual,parent:w,defaults:themeDefaults,documentTitle:review.magazine+" — "+review.date)
            archiveReader=reader;reader.show()
        }catch{archiveError("This private review PDF could not be opened. Import a fresh copy.")}
    }
    private func archiveTabs(){
        let selector=NSSegmentedControl(labels:["Showcase","Press 1991","Manual & Covers"],trackingMode:.selectOne,target:self,action:#selector(archiveSectionChanged(_:)))
        selector.selectedSegment=archiveSection;selector.setAccessibilityLabel("Game Archive section")
        contents.addArrangedSubview(selector);selector.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
        switch archiveSection{case 0:showcaseGallery();case 1:pressGallery();default:archiveGallery()}
    }
    private func showcaseGallery(){
        note("DEMO MODE  /  ORIGINAL VECTOR ART  /  SILENT HOST PRESENTATION")
        let view=LotusShowcaseView(frames:captureFrames);showcase=view
        contents.addArrangedSubview(view);view.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
        view.heightAnchor.constraint(equalTo:view.widthAnchor,multiplier:0.375).isActive=true
        let start=NSButton(title:"Play intro",target:self,action:#selector(playShowcase))
        let pause=NSButton(title:"Pause",target:self,action:#selector(pauseShowcase))
        let next=NSButton(title:"Next scene / frame",target:self,action:#selector(nextShowcase))
        let replay=NSButton(title:"Play captured replay",target:self,action:#selector(playReplay));replay.isEnabled=view.hasReplay
        let attract=NSButton(title:"Attract loop",target:self,action:#selector(playAttract))
        let buttons=NSStackView(views:[start,pause,next]);buttons.orientation = .horizontal;buttons.spacing=6
        contents.addArrangedSubview(buttons);buttons.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
        let playlistButtons=NSStackView(views:[replay,attract]);playlistButtons.orientation = .horizontal;playlistButtons.spacing=6
        contents.addArrangedSubview(playlistButtons);playlistButtons.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
        note("A 24-second original Demoscene loop: title, developer credits, period press and technology. Attract loop alternates the intro, all period reviews and captured gameplay if available. No game input is injected. Reduce Motion is respected; Next advances manually.")
        let capture=NSButton(title:"Capture gameplay (12 seconds)",target:self,action:#selector(beginCapture));capture.isEnabled=recordCapture != nil
        let erase=NSButton(title:"Clear capture",target:self,action:#selector(clearCapture));erase.isEnabled=eraseCapture != nil && !captureFrames.isEmpty
        let actions=NSStackView(views:[capture,erase]);actions.orientation = .horizontal;actions.spacing=6
        row("Real game demo",actions)
        note(captureFrames.isEmpty ? "No capture yet. Select Capture gameplay to resume the game and play normally for up to 12 seconds. Reopen \(settingsName) to replay the actual guest images." : "Captured \(captureFrames.count) actual guest frames. Replay samples at up to 8 per second, silent, memory-only. This is a preview, not a savestate or original game FPS measurement.")
        row("External gameplay",NSButton(title:"Open Amiga longplay…",target:self,action:#selector(openLongplay)))
    }
    private func pressGallery(){
        note("THE PRESS  /  OCTOBER–DECEMBER 1991")
        note("Original scores as indexed in Lemon Amiga / Amiga Magazine Rack. No modern reviews or budget rereleases. Scales are shown as printed. Archive links may be unavailable; import your own PDF to read it offline. No scans are included.")
        for (i,review) in LotusPressReview.original1991.enumerated(){
            let score=NSTextField(labelWithString:review.score);score.font=NSFont.monospacedDigitSystemFont(ofSize:19,weight:.bold);score.textColor=chrome.accent
            score.alignment = .left;score.widthAnchor.constraint(equalToConstant:108).isActive=true
            let name=NSTextField(labelWithString:review.magazine);name.font=NSFont.systemFont(ofSize:14,weight:.semibold);name.textColor=chrome.ink
            let detail=text(review.date+"  •  Issue "+review.edition+"  •  Page "+review.page+(review.language.isEmpty ? "":"  •  "+review.language))
            detail.maximumNumberOfLines=2
            let info=NSStackView(views:[name,detail]);info.orientation = .vertical;info.alignment = .leading;info.spacing=2
            let button=NSButton(title:review.archive == nil ? "Review index":"Archive reference",target:self,action:#selector(openReview(_:)));button.tag=i
            button.setAccessibilityLabel(review.magazine+" — "+button.title)
            let read=NSButton(title:"Read local PDF",target:self,action:#selector(readReviewPDF(_:)));read.tag=i;read.isEnabled=pressArchive.slot(i)?.local(.manual) != nil
            let add=NSButton(title:"Import PDF…",target:self,action:#selector(importReviewPDF(_:)));add.tag=i
            read.setAccessibilityLabel(review.magazine+" — Read local PDF");add.setAccessibilityLabel(review.magazine+" — Import PDF")
            let heading=NSStackView(views:[score,info,NSView()]);heading.orientation = .horizontal;heading.alignment = .centerY;heading.spacing=8
            let tools=NSStackView(views:[button,add,read,NSView()]);tools.orientation = .horizontal;tools.spacing=5
            let card=NSStackView(views:[heading,tools]);card.orientation = .vertical;card.alignment = .leading;card.spacing=7
            card.wantsLayer=true;card.layer?.cornerRadius=6;card.layer?.backgroundColor=chrome.sidebar.cgColor;card.edgeInsets=NSEdgeInsets(top:8,left:9,bottom:8,right:9)
            contents.addArrangedSubview(card);card.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
        }
        row("Source",NSButton(title:"Lemon Amiga review index…",target:self,action:#selector(openPressIndex)))
    }
    private func archiveGallery(){
        note("LOTUS TURBO CHALLENGE II  /  COMMODORE AMIGA  /  1991")
        note("Gremlin Graphics • Magnetic Fields. Original manual: English, Deutsch, Français, Italiano. Read locally with page navigation, zoom and a remembered page. Sources open only when requested.")
        row("Manual (PDF)",archiveControls(.manual))
        note(gameArchive.local(.manual) == nil ? "Manual not imported — use Original source, then Import." : "Private PDF available • read in \(settingsName)")
        let gallery=NSStackView();gallery.orientation = .horizontal;gallery.distribution = .fillEqually;gallery.alignment = .top;gallery.spacing=14
        for item in [LotusArchiveItem.front,.back]{
            let label=NSTextField(labelWithString:item.title);label.font=NSFont.systemFont(ofSize:13,weight:.semibold);label.textColor=chrome.ink
            let image=NSImageView();image.imageScaling = .scaleProportionallyUpOrDown;image.imageAlignment = .alignCenter;image.wantsLayer=true;image.layer?.cornerRadius=6;image.layer?.backgroundColor=chrome.sidebar.cgColor
            image.heightAnchor.constraint(equalToConstant:220).isActive=true
            if let url=gameArchive.local(item),let data=try? gameArchive.read(url,item:item){image.image=LotusArchiveReaderWindow.validatedImage(data,maxPixelSize:640)}
            image.setAccessibilityLabel(item.title)
            let status=text(image.image == nil ? "No local scan — import or open original source.":"Private scan • stored locally")
            let col=NSStackView(views:[label,image,status,archiveControls(item)]);col.orientation = .vertical;col.alignment = .centerX;col.spacing=8
            image.widthAnchor.constraint(equalTo:col.widthAnchor).isActive=true;status.widthAnchor.constraint(equalTo:col.widthAnchor).isActive=true
            gallery.addArrangedSubview(col)
        }
        contents.addArrangedSubview(gallery);gallery.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
        note("Original artwork and manuals remain the property of their respective rights holders. No scans are bundled or downloaded automatically.")
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    private func text(_ s:String)->NSTextField {
        let t=NSTextField(wrappingLabelWithString:s);t.font=NSFont.systemFont(ofSize:12);t.textColor=chrome.muted
        t.maximumNumberOfLines=6;return t
    }
    // Each group owns its rows. Editing and keyboard order follow the original controls.
    private var groupBody: NSStackView?
    private func section(_ title:String, _ symbol:String, restart:Bool=false) {
        let card = StudioBackground()
        card.ds02Section = adaptive
        card.fill = chrome.sidebar
        card.identifier = NSUserInterfaceItemIdentifier("Studio.Section")
        card.wantsLayer = true
        card.layer?.cornerRadius = 13
        card.layer?.masksToBounds = true
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        contents.addArrangedSubview(card)
        NSLayoutConstraint.activate([
            card.widthAnchor.constraint(equalTo:contents.widthAnchor),
            stack.topAnchor.constraint(equalTo:card.topAnchor,constant:13),
            stack.bottomAnchor.constraint(equalTo:card.bottomAnchor,constant:-13),
            stack.leadingAnchor.constraint(equalTo:card.leadingAnchor,constant:16),
            stack.trailingAnchor.constraint(equalTo:card.trailingAnchor,constant:-16)
        ])
        groupBody = stack
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil)
        icon.contentTintColor = chrome.accent
        icon.widthAnchor.constraint(equalToConstant:18).isActive = true
        let heading = NSTextField(labelWithString:title)
        heading.font = InterfaceDesignStudio.rounded(16)
        heading.textColor = chrome.ink
        let header = NSStackView(views:[icon,heading,NSView()])
        header.orientation = .horizontal
        header.spacing = 7
        if restart {
            let badge = NSTextField(labelWithString:"NEXT LAUNCH")
            badge.font = .monospacedSystemFont(ofSize:10,weight:.bold)
            badge.textColor = chrome.accent
            header.addArrangedSubview(badge)
        }
        appendSetting(header)
    }
    private func appendSetting(_ view:NSView) {
        let parent = groupBody ?? contents
        parent.addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo:parent.widthAnchor).isActive = true
    }
    private func row(_ title:String,_ control:NSView,monicaLogo:Bool=false) {
        let label=NSTextField(labelWithString:title);label.font=NSFont.systemFont(ofSize:13,weight:.medium)
        label.textColor=chrome.ink
        control.setAccessibilityLabel(title)
        var views:[NSView]=[label,NSView(),control]
        if monicaLogo {
            let mark=NSImageView(image:MonicaHD.logo)
            mark.identifier=NSUserInterfaceItemIdentifier("MonicaHD.Logo")
            mark.imageScaling = .scaleProportionallyDown
            mark.widthAnchor.constraint(equalToConstant:24).isActive=true
            mark.heightAnchor.constraint(equalToConstant:24).isActive=true
            mark.setAccessibilityElement(false)
            mark.toolTip=MonicaHD.title
            views.insert(mark,at:0)
            control.setAccessibilityLabel(MonicaHD.name+" · Open Display Studio")
        }
        if let slider=control as? NSSlider{
            let value=NSTextField(labelWithString:String(format:"%.0f%%",slider.doubleValue*100))
            value.font=NSFont.monospacedDigitSystemFont(ofSize:11,weight:.medium);value.textColor=chrome.accent
            value.alignment = .right;value.widthAnchor.constraint(equalToConstant:42).isActive=true
            views.append(value);sliderReadouts.append((slider,value))
        }
        let r=NSStackView(views:views);r.orientation = .horizontal;r.alignment = .centerY;r.spacing=10
        if groupBody != nil {
            let separator = NSBox()
            separator.boxType = .separator
            appendSetting(separator)
            r.heightAnchor.constraint(greaterThanOrEqualToConstant:22).isActive = true
            if let value = control as? NSTextField { value.textColor = chrome.accent }
        }
        appendSetting(r)
    }
    private func note(_ s:String){appendSetting(text(s))}
    private func pop(_ titles:[String],_ index:Int,_ action:Selector)->NSPopUpButton {
        let p=NSPopUpButton(frame:.zero,pullsDown:false);p.addItems(withTitles:titles);p.selectItem(at:index);p.target=self;p.action=action;return p
    }
    private func slider(_ value:Double,_ action:Selector)->NSSlider {
        let s=NSSlider(value:value,minValue:0,maxValue:1,target:self,action:action)
        s.isContinuous=true;s.widthAnchor.constraint(equalToConstant:170).isActive=true;return s
    }
    private func toneSlider(_ value:Double,_ minimum:Double,_ maximum:Double,_ action:Selector)->NSSlider {
        let s=NSSlider(value:value,minValue:minimum,maxValue:maximum,target:self,action:action)
        s.isContinuous=true;s.widthAnchor.constraint(equalToConstant:170).isActive=true;return s
    }
    private func toggle(_ state:Bool,_ action:Selector)->NSButton {
        let b=NSButton(checkboxWithTitle:"",target:self,action:action);b.state=state ? .on:.off;return b
    }
    private func update(){config.normalize();changed(config);engineInfo?.stringValue=engineMessage();videoInfo?.stringValue=videoMessage();updateReadouts()}
    private func engineMessage()->String {
        let next=config.engine.effective(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked)
        return "Active: "+activeEngine.title+(next == activeEngine ? "\nCPU selection is applied at launch.":"\nNext launch: "+next.title+".")
    }
    private func videoMessage()->String {
        let active="Active: "+activeVideo.title
        return active+(config.video==activeVideo ? " • Timing is applied at launch.":" • Restart to apply "+config.video.title+".")
    }
    private func engineDashboard(){
        row("Build",NSTextField(labelWithString:buildVersion))
        note("AMIGARECOMPKIT / ENGINE DASHBOARD")
        note("Source capabilities are not hardware validation. At entry = last available host snapshot when Studio opened; Setting = current choice, which may require restart. Game simulation is paused here.")
        var readings=dashboardSnapshot
        func append(_ id:String,_ reading:InterfaceReading){readings[id,default:[]].append(reading)}
        append("cpu",.init("Active backend",activeEngine.title,.snapshot))
        append("cpu",.init("Next launch",(config.engine.effective(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked)).title,.setting))
        append("display",.init("Picture preset",displayNames.indices.contains(config.displayMode) ? displayNames[config.displayMode]:nil,.setting))
        append("display",.init("ProMotion Enhanced",config.promotionEnabled ? "On":"Off",.setting))
        append("audio",.init("Master volume",config.muted ? "Muted":String(format:"%.0f%%",config.volume*100),.setting))
        append("controller",.init("Input backend choice",config.classicHID ? "Classic USB HID":"GameController",.setting))
        append("chipset",.init("Active timing",activeVideo.title,.snapshot))
        append("chipset",.init("Next launch timing",config.video.title,.setting))
        append("interface",.init("Engine version",InterfaceEngine.version,.snapshot))
        append("interface",.init("Theme",adaptive ? "Design Studio · Auto" : interfaceProfile.title(for:studioTheme),.setting))
        append("interface",.init("Controller navigation",controllerNavigation ? "On":"Off",.setting))
        // Bad adapter data must not prevent access to the settings or credits.
        guard let dashboard=(try? InterfaceDashboard(profile:interfaceProfile,destinations:LotusInterfaceProfile.dashboardDestinations,readings:readings)) ?? (try? InterfaceDashboard(profile:interfaceProfile,destinations:LotusInterfaceProfile.dashboardDestinations)) else{return}
        for item in dashboard.rows {
            let module=item.module
            let heading=NSTextField(labelWithString:module.title+"  /  "+module.state.rawValue)
            heading.font=NSFont.systemFont(ofSize:13,weight:.semibold);heading.textColor=chrome.accent
            let detail=text(module.detail)
            let card=NSStackView(views:[heading,detail]);card.orientation = .vertical;card.alignment = .leading;card.spacing=4
            card.edgeInsets=NSEdgeInsets(top:8,left:9,bottom:8,right:9)
            card.wantsLayer=true;card.layer?.cornerRadius=6;card.layer?.backgroundColor=chrome.sidebar.cgColor
            contents.addArrangedSubview(card);card.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
            heading.lineBreakMode = .byTruncatingTail
            detail.widthAnchor.constraint(equalTo:card.widthAnchor,constant:-18).isActive=true
            for reading in item.readings {
                let label=text(reading.text);card.addArrangedSubview(label)
                label.widthAnchor.constraint(equalTo:card.widthAnchor,constant:-18).isActive=true
            }
            if let destination=item.destination {
                let b=NSButton(title:"Open "+destination.title,target:self,action:#selector(navigate(_:)))
                b.tag=destination.id;b.setAccessibilityLabel("Open "+destination.title+" for "+module.title);card.addArrangedSubview(b)
            }
        }
        if !featureSnapshot.isEmpty {
            note("INTERFACE ENGINE "+InterfaceEngine.version+" / HOST CAPABILITIES — ENTRY SNAPSHOT")
            for feature in featureSnapshot {
                let heading=NSTextField(labelWithString:feature.feature.title+"  /  "+feature.status.access.rawValue)
                heading.font=NSFont.systemFont(ofSize:13,weight:.semibold);heading.textColor=chrome.accent
                let card=NSStackView(views:[heading]);card.orientation = .vertical;card.alignment = .leading;card.spacing=4
                card.edgeInsets=NSEdgeInsets(top:8,left:9,bottom:8,right:9)
                card.wantsLayer=true;card.layer?.cornerRadius=6;card.layer?.backgroundColor=chrome.sidebar.cgColor
                contents.addArrangedSubview(card);card.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
                for line in [feature.status.detail]+feature.readings.map({$0.text}) {
                    let label=text(line);card.addArrangedSubview(label)
                    label.widthAnchor.constraint(equalTo:card.widthAnchor,constant:-18).isActive=true
                }
                for action in LotusStudioAction.allCases where action.feature == feature.feature {
                    guard let ticket=featureTicket?(action),featureAction != nil else{continue}
                    let button=NSButton(title:action.title(in:LotusInterfacePreferences.language(themeDefaults)),target:self,action:#selector(openHostFeature(_:)))
                    featureButtons[ObjectIdentifier(button)]=(action,ticket);card.addArrangedSubview(button)
                }
            }
        }
        note("Ultimate Lotus 2 • \(settingsName)\nRetrobyte / Ultimate MiSTer\nIndependent research port. Original game assets are not included in the source distribution.")
        let b=NSButton(title:"Credits and About…",target:self,action:#selector(openAbout));b.isEnabled=showAbout != nil
        row("About",b)
    }
    @objc private func openHostFeature(_ button:NSButton){
        guard let (action,ticket)=featureButtons[ObjectIdentifier(button)] else{return}
        featureAction?(action,ticket)
    }
    private func render(){
        audioPageActive = page == 3 && !closingStudio
        featureButtons.removeAll()
        controlIndex=nil;clearStudioHighlight();showcase?.pause();showcase=nil
        engineInfo=nil;videoInfo=nil;maskButtons.removeAll();maskInfo=nil;sliderReadouts.removeAll()
        groupBody = nil
        for v in contents.arrangedSubviews {contents.removeArrangedSubview(v);v.removeFromSuperview()}
        switch page {
        case 0:
            section("Processor","cpu")
            if let options=cpuOptions() {
                let language=LotusInterfacePreferences.language(themeDefaults)
                row(InterfaceStudioText.cpu.text(language),options.picker(language:language,target:self,action:#selector(engineChanged(_:))))
            }
            let info=text(engineMessage());engineInfo=info;appendSetting(info)
            row("Diagnostics",toggle(config.showDiagnostics,#selector(diagnosticsChanged(_:))))
            if AmigaCPUEngine.neoLinked {
                note("NEO68K 68000 Timing T3 — DEFAULT | EXPERIMENTAL")
                note("Timing T3 schedules 68000 memory accesses, prefetch, interrupts and address exceptions. Chipset timing is approximate. Physical cycle accuracy remains unverified.")
                note("Classic RC1 and Musashi (Compatibility) use a 68000. The experimental Musashi 68010 and 68020 change instruction timing on the same board. Games can run differently. Quit and reopen to switch. Hybrid/AOT is unavailable.")
            }else{
                note(hybridAvailable ? "Hybrid is native-first with a verified compatibility fallback. Native-only mode is not available yet." : "Musashi is the available compatibility engine in this build. CPU selection applies at the next launch.")
            }
        case 1:
            section("Timing & refresh","timer")
            displayStudioRow()
            row("Video standard",pop(AmigaVideoStandard.allCases.map{$0.title},AmigaVideoStandard.allCases.firstIndex(of:config.video) ?? 0,#selector(videoChanged(_:))))
            let timing=text(videoMessage());videoInfo=timing;appendSetting(timing)
            row("Frame rate",pop(AmigaGameConfiguration.frameRateTitles,AmigaGameConfiguration.frameRates.firstIndex(of:config.fpsLimit) ?? 0,#selector(fpsChanged(_:))))
            row("ProMotion Enhanced",toggle(config.promotionEnabled,#selector(promotionChanged(_:))))
            row("Show FPS counter",toggle(config.fpsVisible,#selector(fpsCounterChanged(_:))))
            section("Picture & scaling","photo")
            row("Picture",pop(displayNames,config.displayMode,#selector(pictureChanged(_:))))
            row("CRT intensity",slider(config.intensity,#selector(intensityChanged(_:))))
            row("4:3 aspect ratio",toggle(config.aspect43,#selector(aspectChanged(_:))))
            let display=config.displayOptions
            row("Integer scaling",toggle(display.integerScaling,#selector(integerScaleChanged(_:))))
            row("Spatial filter",pop(DisplayScaleFilter.allCases.map{$0.title},display.scaleFilter.rawValue,#selector(scaleFilterChanged(_:))))
            note("Legacy follows Soft Picture. Explicit filters override it; advanced filters use bilinear when either axis is reduced. Lanczos 3 has the highest GPU cost. Integer scaling changes geometry, not sampling.")
            section("Metal & performance","speedometer")
            row("Metal queue",pop(["Low latency · 1 frame","Balanced · 2 frames","Adaptive · experimental"],display.adaptiveQueue ? 2:display.queueDepth-1,#selector(queueDepthChanged(_:))))
            row("Exact texture reuse",toggle(display.exactTextureReuse,#selector(textureReuseChanged(_:))))
            row("Metal texture pool (experimental)",toggle(display.texturePool,#selector(texturePoolChanged(_:))))
            row("NEON exact compare (experimental)",toggle(display.neonCompare,#selector(neonCompareChanged(_:))))
            note("Texture pool recycles only released resources. NEON compare requires Exact texture reuse; "+(DisplayTextureHistory.neonAvailable ? "ARM64 NEON is compiled in.":"system comparison is used on this build."))
            row("Adaptive spatial quality (experimental)",toggle(display.adaptiveQuality,#selector(adaptiveQualityChanged(_:))))
            row("Separable spatial shader (experimental)",toggle(display.optimizedSampling,#selector(optimizedSamplingChanged(_:))))
            note("Adaptive quality can reduce advanced spatial filters using GPU completion times, then cautiously recover. It never changes refresh or the saved filter. Legacy, nearest and bilinear remain fixed. The separable shader is a research alternative, not a guaranteed speedup.")
            row("Display telemetry",toggle(display.telemetry,#selector(displayTelemetryChanged(_:))))
            note("Integer scaling uses whole source rows in physical pixels; 4:3 correction retains its aspect. Small windows fall back to fit. Reuse compares complete pixels; the frame clock is never skipped. Telemetry appears with the FPS counter.")
            section("SDR picture","sun.max")
            note("100% is neutral")
            row("Gain",toneSlider(display.tone.gain,0.5,1.5,#selector(gainChanged(_:))))
            row("Contrast",toneSlider(display.tone.contrast,0.5,1.5,#selector(contrastChanged(_:))))
            row("Saturation",toneSlider(display.tone.saturation,0,2,#selector(saturationChanged(_:))))
            row("Gamma",toneSlider(display.tone.gamma,0.5,2,#selector(gammaChanged(_:))))
            row("Vignette",slider(display.vignette,#selector(vignetteChanged(_:))))
            row("Rounded corners",toneSlider(display.cornerRadius,0,0.25,#selector(cornersChanged(_:))))
            row("Phosphor glow (SDR)",slider(display.phosphorGlow,#selector(phosphorGlowChanged(_:))))
            note("Adaptive queue uses recent Metal completion times and pressure, not physical scanout latency. Edge filters are optional and applied after SDR grading.")
            section("HDR & effects","sparkles",restart:true)
            row("HDR / EDR (experimental)",toggle(display.d7EDR,#selector(d7EDRChanged(_:))))
            row("CRT Bloom (experimental)",slider(display.d7Bloom,#selector(d7BloomChanged(_:))))
            row("Bloom radius",pop(["1 px","2 px","3 px","4 px"],display.d7Radius-1,#selector(d7RadiusChanged(_:))))
            row("D7 motion shader (experimental)",toggle(display.d7Motion,#selector(d7MotionChanged(_:))))
            row("Drawable pacing telemetry",toggle(display.d7Pacing,#selector(d7PacingChanged(_:))))
            row("Half-resolution Bloom",toggle(display.d8HalfBloom,#selector(d8HalfBloomChanged(_:))))
            row("Reuse HDR/Bloom scratch textures",toggle(display.d8ReuseScratch,#selector(d8ReuseScratchChanged(_:))))
            row("Adaptive Bloom (GPU budget)",toggle(display.d9AdaptiveBloom,#selector(d9AdaptiveBloomChanged(_:))))
            row("Realtime Protection (guest cadence)",toggle(display.d10RealtimeProtection,#selector(d10RealtimeProtectionChanged(_:))))
            row("Direct EDR (no bloom)",toggle(display.d12DirectEDR,#selector(d12DirectEDRChanged(_:))))
            note("These options apply next launch. EDR falls back to SDR; half-resolution Bloom is faster but not identical to full resolution. Scratch reuse is bounded and completion-pinned. Adaptive Bloom can temporarily reduce the selected Bloom quality without changing the saved setting. Realtime Protection coordinates host refresh, motion, spatial quality and Bloom when guest cadence falls; it does not change guest timing or saved quality. Direct EDR is experimental and uses one pass only when EDR is active without bloom. Pacing measures drawable presentation, not input latency. Reset Display Enhancements restores the original defaults.")
            section("Display actions","rectangle.expand.vertical")
            row(MonicaHD.name,NSButton(title:"Reset Display Enhancements",target:self,action:#selector(resetDisplayEngine)))
            row("Window",NSButton(title:"Toggle Full Screen",target:self,action:#selector(toggleFullscreen)))
            note("ProMotion Enhanced requests the available screen refresh and preserves guest timing. Smooth Motion is optional. Raster changes are not game simulation ticks; interpolated draws are not native game FPS. Force changes the experimental chipset timing.")
        case 2:
            section("Visual tools","tv")
            displayStudioRow()
            if readVisual != nil && applyVisual != nil {
                if #available(macOS 12.0, *) {
                    row("Visual Library",NSButton(title:"Open Visual Studio…",target:self,action:#selector(openVisualStudio)))
                    note("Browse the existing mask, picture and scaling catalogs; compare static mask swatches, save favorites and capture named selection profiles. Apply explicitly. The existing CRT gallery and complete CRT profiles remain separate.")
                }
            }
            section("Shadow masks","square.grid.3x3")
            note("Select a pattern to preview it on the game image.")
            for start in stride(from:0,to:CRTMask.allCases.count,by:5){
                let items=Array(CRTMask.allCases[start..<min(start+5,CRTMask.allCases.count)])
                let strip=NSStackView();strip.orientation = .horizontal;strip.spacing=6;strip.distribution = .fillEqually
                for m in items{
                    let b=NSButton(title:m.name,image:m.swatch(strength:config.shadowStrength,pitch:max(1,config.shadowPitch),compensation:config.shadowCompensation),target:self,action:#selector(maskChosen(_:)))
                    b.tag=m.rawValue;b.imagePosition = .imageAbove;b.setButtonType(.pushOnPushOff)
                    b.bezelStyle = .regularSquare;b.font=NSFont.systemFont(ofSize:10,weight:.medium)
                    b.toolTip=m.detail;b.state=config.selectedMask==m ? .on:.off
                    b.heightAnchor.constraint(equalToConstant:70).isActive=true
                    strip.addArrangedSubview(b);maskButtons.append(b)
                }
                appendSetting(strip)
            }
            let info=text(config.selectedMask.name+" — "+config.selectedMask.detail);maskInfo=info
            appendSetting(info)
            row("Mask intensity",slider(config.shadowStrength,#selector(maskStrengthChanged(_:))))
            row("Phosphor pitch",pop(["Auto","Fine · 1 px","Medium · 2 px","Coarse · 3 px"],config.shadowPitch,#selector(maskPitchChanged(_:))))
            row("Brightness compensation",toggle(config.shadowCompensation,#selector(maskCompensationChanged(_:))))
            section("Saved looks","square.stack")
            row("CRT profiles",NSButton(title:"Save Current Profile…",target:self,action:#selector(saveCRTProfile)))
            let load=NSButton(title:"Load Profile…",target:self,action:#selector(loadCRTProfile));load.isEnabled = !(config.crtProfiles?.entries.isEmpty ?? true)
            row("Saved profiles",load)
            let remove=NSButton(title:"Delete Profile…",target:self,action:#selector(deleteCRTProfile));remove.isEnabled=load.isEnabled
            row("Manage profiles",remove)
            note("Profiles contain appearance only: CRT, masks, scaling, color and edge effects. They do not change CPU, timing, audio, refresh, motion or queue settings.")
            note("Patterns are magnified in this gallery. Custom masks replace the built-in color grille, not scanlines or CRT beam. Original keeps the existing filter; Off disables masks. Changes apply immediately.")
        case 3:
            section("Playback","speaker.wave.2")
            row("Master volume",slider(config.volume,#selector(volumeChanged(_:))))
            row("Mute",toggle(config.muted,#selector(muteChanged(_:))))
            groupBody = nil
            if let editor=makeAudioControls?(){
                contents.addArrangedSubview(editor)
                editor.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
                note("Select a preset or adjust the sliders, then choose Apply Digital HD. Original stereo and Spatial 3D replace EQ. Changes to the audio graph last for this session.")
            }else{
                note("Paula • four channels • 48 kHz stereo. Master volume controls playback.")
            }
        case 4:
            section("Input & ports","gamecontroller")
            row("Controller backend",pop(["GameController","Classic USB HID"],config.classicHID ? 1:0,#selector(backendChanged(_:))))
            row("Swap controller ports",toggle(config.swapPorts,#selector(swapChanged(_:))))
            row("Default HID Fire",pop(["Any","1","2","3","4"],config.fireButton,#selector(fireChanged(_:))))
            section("Mapping & diagnostics","slider.horizontal.3")
            if assignmentHost != nil {
                let pt = LotusInterfacePreferences.language(themeDefaults) == .portuguese
                row(pt ? "Jogadores" : "Players", NSButton(title: pt ? "Atribuir comandos…" : "Smart Assign…",
                    target: self, action: #selector(openSmartAssign)))
            }
            if monitorHost != nil {
                let pt = LotusInterfacePreferences.language(themeDefaults) == .portuguese
                row(pt ? "Diagnóstico" : "Diagnostics", NSButton(title: pt ? "Monitor de comandos…" : "Input Monitor…",
                    target: self, action: #selector(openInputMonitor)))
            }
            if stickHost != nil {
                let pt = LotusInterfacePreferences.language(themeDefaults) == .portuguese
                row(pt ? "Analógicos" : "Analog sticks", NSButton(title: pt ? "Calibrar analógico…" : "Calibrate Stick…",
                    target: self, action: #selector(openStick)))
            }
            if configureControllers != nil {row("Controller mapping",NSButton(title:"Define Joystick Buttons…",target:self,action:#selector(openMapping)))}
            let feedbackLabels=LotusInterfacePreferences.language(themeDefaults) == .portuguese ? AmigaFeedbackSettingsPanel.Labels.portuguese:.english
            row(feedbackLabels.title,NSButton(title:feedbackLabels.review+"…",target:self,action:#selector(openFeedbackSettings)))
            note("GamerPro Advanced / Bliss-Box: choose Classic USB HID and open Controller Mapping. Adapter status, pressure snapshot and finite rumble test are explicit paused diagnostics; support depends on firmware and controller. A USB acknowledgement is not proof of motor response.")
            note("Move: arrows / WASD or D-pad / stick\nFire: Space / Return or gamepad A\nPause: Esc • \(settingsName): Command-,")
        case 5:
            section("Interface & setup","gearshape")
            note("ULTIMATE LOTUS 2  /  "+buildVersion)
            let language=LotusInterfacePreferences.language(themeDefaults)
            row("Shared UI language",pop(InterfaceLanguage.allCases.map(\.nativeName),InterfaceLanguage.allCases.firstIndex(of:language) ?? 0,#selector(languageChanged(_:))))
            let large=toggle(largeNavigation,#selector(largeNavigationChanged(_:)))
            large.isEnabled=adaptive
            row("Large navigation (TV)",large)
            note("In Design Studio · Auto, larger sidebar cards appear when the window has room. Enlarge the Settings window for 44-point targets. This does not change game video, timing or controller settings.")
            if readVisual != nil {
                if #available(macOS 12.0, *) {
                    row(InterfaceText.menu.text(language),NSButton(title:InterfaceText.open.text(language)+" "+InterfaceText.menu.text(language),target:self,action:#selector(openAdaptiveMenu)))
                    note("The adaptive menu and Visual Studio use the shared language. Game-specific descriptions and legacy controls remain English; manual language is independent.")
                }
            }
            row(InterfaceStudioText.setup.text(language),NSButton(title:InterfaceStudioText.preset.text(language)+"…",target:self,action:#selector(openSetupWizard)))
            row("Mac acceleration",NSButton(title:InterfaceStudioText.maximum.text(language)+"…",target:self,action:#selector(openMaxPerformance)))
            note("Review the Mac display target and Metal settings, or choose a classic picture profile in Setup Wizard. Game timing stays unchanged.")
            section("Current session","waveform")
            row("Active CPU",NSTextField(labelWithString:activeEngine.title))
            row("Active timing",NSTextField(labelWithString:activeVideo.title))
            row("Picture preset",NSTextField(labelWithString:displayNames.indices.contains(config.displayMode) ? displayNames[config.displayMode]:"Default"))
            if studioSampler != nil{row("Controller navigation (opt-in)",toggle(controllerNavigation,#selector(studioNavigationChanged(_:))))}
            section("Shortcuts","arrow.up.right.square")
            let dashboard=NSButton(title:"Engine Dashboard",target:self,action:#selector(navigate(_:)));dashboard.tag=8
            row("AmigaRecompKit",dashboard)
            row("Showcase",NSButton(title:"Demoscene & Game Archive",target:self,action:#selector(openShowcase)))
            row("Play",NSButton(title:"Return to Game",target:self,action:#selector(done)))
            row("Window",NSButton(title:"Toggle Full Screen",target:self,action:#selector(toggleFullscreen)))
            note("Open \(settingsName) with Command-comma in a window or full screen. F1 / Control-Command-O opens Quick Settings over the game in either display mode. Control-Command-F exits or enters game-only fullscreen. If the race was already paused, returning preserves that pause.")
        case 6:
            section("Image processing","wand.and.stars")
            row("Soft Picture",toggle(config.softEnabled,#selector(softChanged(_:))))
            row("Smooth Motion (experimental)",toggle(config.motionEnabled,#selector(motionChanged(_:))))
            section("SAGA","cpu")
            let saga=NSButton(title:"Graphics Studio — SAGA…",target:self,action:#selector(openSagaGraphics))
            if #available(macOS 12.0, *) {saga.isEnabled=true} else {saga.isEnabled=false}
            row("SAGA Enhanced R4",saga)
            note(sagaStatus())
            note("For the research route, individual settings and named profiles are saved on Apply. No experimental feature is enabled by default; the live Display and CRT controls above remain independent.")
            note("These are optional host-side presentation effects. Interpolated frames and display refresh are not new game simulation frames. CPU timing remains under the CPU Engine and Display sections.")
        case 7:
            section("Software updates","arrow.triangle.2.circlepath")
            row("Installed build",NSTextField(labelWithString:buildVersion))
            let b=NSButton(title:"Check for Updates…",target:self,action:#selector(openUpdates));b.isEnabled=checkUpdates != nil
            row("Update channel",b)
            note(checkUpdates == nil ? "Source-only integration candidate. Update checks and automatic installation are disabled so the stable app and its feed remain untouched." : "Uses the existing updater and its signature/channel policies. Update preferences remain in the application menu.")
        case 9:
            archiveTabs()
        case 8:
            engineDashboard()
        default:
            assertionFailure("Unknown Settings page")
        }
        groupBody = nil
        refreshChrome();refreshStudioFocus();window?.recalculateKeyViewLoop()
    }
    private func cpuOptions() -> InterfaceCPUOptions? {
        let linked=AmigaCPUEngine.allCases.filter { $0.available(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked) }
        let next=config.engine.effective(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked)
        guard let active=InterfaceCPUChoice(rawValue:activeEngine.rawValue),
              let selected=InterfaceCPUChoice(rawValue:next.rawValue) else{return nil}
        return InterfaceCPUOptions(supported:Set(linked.compactMap{InterfaceCPUChoice(rawValue:$0.rawValue)}),
                                   active:active,nextLaunch:selected)
    }
    @objc private func engineChanged(_ s:NSPopUpButton){
        guard let choice=cpuOptions()?.selection(from:s)?.nextLaunch,
              let engine=AmigaCPUEngine(rawValue:choice.rawValue),
              engine.available(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked) else{return}
        config.engine=engine;update()
    }
    @objc private func diagnosticsChanged(_ s:NSButton){config.showDiagnostics=s.state == .on;update()}
    @objc private func videoChanged(_ s:NSPopUpButton){config.selectVideo(AmigaVideoStandard.allCases[s.indexOfSelectedItem]);update();render()}
    @objc private func fpsChanged(_ s:NSPopUpButton){config.presentationFPS=AmigaGameConfiguration.frameRates[s.indexOfSelectedItem];update()}
    @objc private func promotionChanged(_ s:NSButton){config.promotionEnhanced=s.state == .on;update();render()}
    @objc private func fpsCounterChanged(_ s:NSButton){config.showFPS=s.state == .on;update()}
    @objc private func pictureChanged(_ s:NSPopUpButton){config.displayMode=s.indexOfSelectedItem;update()}
    @objc private func intensityChanged(_ s:NSSlider){config.intensity=s.doubleValue;update()}
    @objc private func aspectChanged(_ s:NSButton){config.aspect43=s.state == .on;update()}
    private func editDisplay(_ edit:(inout DisplayEngineOptions)->Void){
        var v=config.displayOptions;edit(&v);v.normalize();config.displayEngine=v;update()
    }
    @objc private func scaleFilterChanged(_ s:NSPopUpButton){guard let f=DisplayScaleFilter(rawValue:s.indexOfSelectedItem) else{return};editDisplay{$0.scaleFilter=f}}
    @objc private func integerScaleChanged(_ s:NSButton){editDisplay{$0.integerScaling=s.state == .on}}
    @objc private func queueDepthChanged(_ s:NSPopUpButton){editDisplay{
        $0.adaptiveQueue=s.indexOfSelectedItem==2
        if !$0.adaptiveQueue{$0.queueDepth=s.indexOfSelectedItem+1}
    }}
    @objc private func vignetteChanged(_ s:NSSlider){editDisplay{$0.vignette=s.doubleValue}}
    @objc private func cornersChanged(_ s:NSSlider){editDisplay{$0.cornerRadius=s.doubleValue}}
    @objc private func textureReuseChanged(_ s:NSButton){editDisplay{$0.exactTextureReuse=s.state == .on}}
    @objc private func texturePoolChanged(_ s:NSButton){editDisplay{$0.texturePool=s.state == .on}}
    @objc private func neonCompareChanged(_ s:NSButton){editDisplay{$0.neonCompare=s.state == .on}}
    @objc private func adaptiveQualityChanged(_ s:NSButton){editDisplay{$0.adaptiveQuality=s.state == .on}}
    @objc private func optimizedSamplingChanged(_ s:NSButton){editDisplay{$0.optimizedSampling=s.state == .on}}
    @objc private func phosphorGlowChanged(_ s:NSSlider){editDisplay{$0.phosphorGlow=s.doubleValue}}
    @objc private func d7EDRChanged(_ s:NSButton){editDisplay{$0.d7EDR=s.state == .on}}
    @objc private func d7BloomChanged(_ s:NSSlider){editDisplay{$0.d7Bloom=s.doubleValue}}
    @objc private func d7RadiusChanged(_ s:NSPopUpButton){editDisplay{$0.d7Radius=s.indexOfSelectedItem+1}}
    @objc private func d7MotionChanged(_ s:NSButton){editDisplay{$0.d7Motion=s.state == .on}}
    @objc private func d7PacingChanged(_ s:NSButton){editDisplay{$0.d7Pacing=s.state == .on}}
    @objc private func d8HalfBloomChanged(_ s:NSButton){editDisplay{$0.d8HalfBloom=s.state == .on}}
    @objc private func d8ReuseScratchChanged(_ s:NSButton){editDisplay{$0.d8ReuseScratch=s.state == .on}}
    @objc private func d9AdaptiveBloomChanged(_ s:NSButton){editDisplay{$0.d9AdaptiveBloom=s.state == .on}}
    @objc private func d10RealtimeProtectionChanged(_ s:NSButton){editDisplay{$0.d10RealtimeProtection=s.state == .on}}
    @objc private func d12DirectEDRChanged(_ s:NSButton){editDisplay{$0.d12DirectEDR=s.state == .on}}
    @objc private func displayTelemetryChanged(_ s:NSButton){editDisplay{$0.telemetry=s.state == .on}}
    @objc private func gainChanged(_ s:NSSlider){editDisplay{$0.tone.gain=s.doubleValue}}
    @objc private func contrastChanged(_ s:NSSlider){editDisplay{$0.tone.contrast=s.doubleValue}}
    @objc private func saturationChanged(_ s:NSSlider){editDisplay{$0.tone.saturation=s.doubleValue}}
    @objc private func gammaChanged(_ s:NSSlider){editDisplay{$0.tone.gamma=s.doubleValue}}
    @objc private func resetDisplayEngine(){config.displayEngine=nil;update();render()}
    private func profileNotice(_ message:String){let a=NSAlert();a.messageText=message;a.addButton(withTitle:"OK");_ = a.runModal()}
    @objc private func saveCRTProfile(){
        let a=NSAlert();a.messageText="Save CRT Profile";a.informativeText="Enter a unique name (up to 64 UTF-8 bytes)."
        let field=NSTextField(frame:NSRect(x:0,y:0,width:260,height:24));field.placeholderString="Profile name";a.accessoryView=field
        a.addButton(withTitle:"Save");a.addButton(withTitle:"Cancel");a.window.initialFirstResponder=field
        guard a.runModal() == .alertFirstButtonReturn else{return}
        var library=config.crtProfiles ?? CRTProfileLibrary()
        guard library.save(name:field.stringValue,profile:.capture(config)) else{profileNotice("Invalid name, duplicate profile or library full (16 profiles).");return}
        config.crtProfiles=library;update();render()
    }
    private func chooseCRTProfile(title:String,action:String)->Int?{
        guard let library=config.crtProfiles,!library.entries.isEmpty else{return nil}
        let a=NSAlert();a.messageText=title
        let p=NSPopUpButton(frame:NSRect(x:0,y:0,width:260,height:26),pullsDown:false);p.addItems(withTitles:library.entries.map{$0.name});a.accessoryView=p
        a.addButton(withTitle:action);a.addButton(withTitle:"Cancel")
        guard a.runModal() == .alertFirstButtonReturn,library.entries.indices.contains(p.indexOfSelectedItem) else{return nil}
        return p.indexOfSelectedItem
    }
    @objc private func loadCRTProfile(){
        guard let i=chooseCRTProfile(title:"Load CRT Profile",action:"Apply"),let library=config.crtProfiles,library.entries.indices.contains(i) else{return}
        library.entries[i].profile.apply(to:&config);update();render()
    }
    @objc private func deleteCRTProfile(){
        guard let i=chooseCRTProfile(title:"Delete CRT Profile",action:"Delete"),var library=config.crtProfiles,library.remove(at:i) else{return}
        config.crtProfiles=library;update();render()
    }
    @objc private func softChanged(_ s:NSButton){config.softPicture=s.state == .on;update()}
    @objc private func motionChanged(_ s:NSButton){config.smoothMotion=s.state == .on;update()}
    private func refreshMaskGallery(){
        for b in maskButtons{
            guard let m=CRTMask(rawValue:b.tag) else{continue}
            b.state=config.selectedMask==m ? .on:.off
            b.image=m.swatch(strength:config.shadowStrength,pitch:max(1,config.shadowPitch),compensation:config.shadowCompensation)
        }
        maskInfo?.stringValue=config.selectedMask.name+" — "+config.selectedMask.detail
    }
    @objc private func maskChosen(_ b:NSButton){config.shadowMask=b.tag;update();refreshMaskGallery()}
    @objc private func maskStrengthChanged(_ s:NSSlider){config.maskStrength=s.doubleValue;update();refreshMaskGallery()}
    @objc private func maskPitchChanged(_ s:NSPopUpButton){config.maskPitch=s.indexOfSelectedItem;update();refreshMaskGallery()}
    @objc private func maskCompensationChanged(_ s:NSButton){config.maskCompensation=s.state == .on;update();refreshMaskGallery()}
    @objc private func volumeChanged(_ s:NSSlider){config.volume=s.doubleValue;update()}
    @objc private func muteChanged(_ s:NSButton){config.muted=s.state == .on;update()}
    @objc private func backendChanged(_ s:NSPopUpButton){config.classicHID=s.indexOfSelectedItem==1;update()}
    @objc private func swapChanged(_ s:NSButton){config.swapPorts=s.state == .on;update()}
    @objc private func fireChanged(_ s:NSPopUpButton){config.fireButton=s.indexOfSelectedItem;update()}
    @objc private func toggleFullscreen(){fullscreen()}
    @objc private func openSmartAssign() {
        guard !closingStudio, let parent = window, parent.attachedSheet == nil,
              assignSheet == nil, let host = assignmentHost?() else { return }
        let pt = LotusInterfacePreferences.language(themeDefaults) == .portuguese
        let sheet = NSWindow(contentRect: NSMakeRect(0,0,660,456), styleMask: [.titled],
                             backing: .buffered, defer: false)
        sheet.title = pt ? "Atribuir comandos" : "Smart Assign"
        sheet.isReleasedWhenClosed = false
        let controller = AmigaSmartAssignPanel(host: host, portuguese: pt) {
            [weak self, weak parent, weak sheet] accepted in
            guard let self = self, !self.closingStudio, let parent = parent, let sheet = sheet,
                  self.assignSheet === sheet, parent.attachedSheet === sheet else { return }
            parent.endSheet(sheet, returnCode: accepted ? .OK : .cancel)
        }
        assignSheet = sheet
        studioInput.reset()
        sheet.contentViewController = controller
        parent.beginSheet(sheet) { [weak self, weak sheet, weak controller] _ in
            controller?.invalidate()
            sheet?.orderOut(nil)
            guard let self = self, self.assignSheet === sheet else { return }
            self.assignSheet = nil
            self.studioInput.reset()
        }
    }
    private func closeSmartAssign() {
        guard let sheet = assignSheet else { return }
        (sheet.contentViewController as? AmigaSmartAssignPanel)?.invalidate()
        if window?.attachedSheet === sheet { window?.endSheet(sheet, returnCode: .cancel) }
        assignSheet = nil
    }
    @objc private func openInputMonitor() {
        guard !closingStudio, let parent = window, parent.attachedSheet == nil,
              monitorSheet == nil, let host = monitorHost?() else { return }
        let pt = LotusInterfacePreferences.language(themeDefaults) == .portuguese
        let sheet = NSWindow(contentRect: NSMakeRect(0,0,690,524), styleMask: [.titled],
                             backing: .buffered, defer: false)
        sheet.title = pt ? "Monitor de comandos" : "Input Monitor"
        sheet.isReleasedWhenClosed = false
        let controller = AmigaInputMonitorPanel(host: host, portuguese: pt) {
            [weak self, weak parent, weak sheet] in
            guard let self = self, !self.closingStudio, let parent = parent, let sheet = sheet,
                  self.monitorSheet === sheet, parent.attachedSheet === sheet else { return }
            parent.endSheet(sheet, returnCode: .OK)
        }
        monitorSheet = sheet
        studioInput.reset()
        sheet.contentViewController = controller
        parent.beginSheet(sheet) { [weak self, weak sheet, weak controller] _ in
            controller?.invalidate()
            sheet?.orderOut(nil)
            guard let self = self, self.monitorSheet === sheet else { return }
            self.monitorSheet = nil
            self.studioInput.reset()
        }
    }
    private func closeInputMonitor() {
        guard let sheet = monitorSheet else { return }
        (sheet.contentViewController as? AmigaInputMonitorPanel)?.invalidate()
        if window?.attachedSheet === sheet { window?.endSheet(sheet, returnCode: .cancel) }
        monitorSheet = nil
    }
    @objc private func openStick() {
        guard !closingStudio, let parent = window, parent.attachedSheet == nil,
              stickSheet == nil, let host = stickHost?() else { return }
        let pt = LotusInterfacePreferences.language(themeDefaults) == .portuguese
        let sheet = NSWindow(contentRect: NSMakeRect(0,0,704,520), styleMask: [.titled],
                             backing: .buffered, defer: false)
        sheet.title = pt ? "Calibrar analógico" : "Calibrate Stick"
        sheet.isReleasedWhenClosed = false
        let controller = AmigaStickPanel(host: host, portuguese: pt) {
            [weak self, weak parent, weak sheet] in
            guard let self = self, !self.closingStudio, let parent = parent, let sheet = sheet,
                  self.stickSheet === sheet, parent.attachedSheet === sheet else { return }
            parent.endSheet(sheet, returnCode: .OK)
        }
        stickSheet = sheet
        studioInput.reset()
        sheet.contentViewController = controller
        parent.beginSheet(sheet) { [weak self, weak sheet, weak controller] _ in
            controller?.invalidate()
            sheet?.orderOut(nil)
            guard let self = self, self.stickSheet === sheet else { return }
            self.stickSheet = nil
            self.studioInput.reset()
        }
    }
    private func closeStick() {
        guard let sheet = stickSheet else { return }
        (sheet.contentViewController as? AmigaStickPanel)?.invalidate()
        if window?.attachedSheet === sheet { window?.endSheet(sheet, returnCode: .cancel) }
        stickSheet = nil
    }
    @objc private func openMapping(){configureControllers?()}
    /// Current Lotus guest interface exposes digital port flags only. The new
    /// panel is a capability preview, with no physical feedback or saved state.
    private func makeFeedbackPanel(generation:UUID,revision:UUID,
                                   reviewed:@escaping(AmigaFeedbackReviewRequest)->Void,cancelled:@escaping()->Void)->AmigaFeedbackSettingsPanel{
        let pt=LotusInterfacePreferences.language(themeDefaults) == .portuguese
        let unconfirmed=pt ? "Não confirmado":"Unconfirmed"
        return AmigaFeedbackSettingsPanel(generation:generation,revision:revision,
            contract:.digitalOnly,capabilities:[nil,nil],names:[unconfirmed,unconfirmed],draft:.init(),
            labels:pt ? .portuguese:.english,reviewed:reviewed,cancelled:cancelled)
    }
    @objc private func openFeedbackSettings(){
        guard !closingStudio,let parent=window,parent.attachedSheet==nil,feedbackSheet==nil else{return}
        let generation=UUID(),revision=UUID()
        let sheet=NSWindow(contentRect:NSRect(x:0,y:0,width:600,height:540),styleMask:[.titled],backing:.buffered,defer:false)
        sheet.title=LotusInterfacePreferences.language(themeDefaults) == .portuguese ? "Feedback dos comandos":"Controller feedback"
        sheet.isReleasedWhenClosed=false
        let finish:(NSApplication.ModalResponse)->Void={[weak self,weak parent,weak sheet] response in
            guard let self=self,!self.closingStudio,let parent=parent,let sheet=sheet,
                  self.feedbackSheet===sheet,parent.attachedSheet===sheet else{return}
            parent.endSheet(sheet,returnCode:response)
        }
        let controller=makeFeedbackPanel(generation:generation,revision:revision,reviewed:{request in
            // Explicit readback: only Original/off is supported. Never authorize hardware here.
            guard request.generation==generation,request.revision==revision,
                  request.draft.profiles==[.off,.off] else{return}
            finish(.OK)
        },cancelled:{finish(.cancel)})
        feedbackSheet=sheet;studioInput.reset()
        sheet.contentViewController=controller
        parent.beginSheet(sheet){[weak self,weak sheet] _ in
            sheet?.orderOut(nil)
            guard let self=self,self.feedbackSheet===sheet else{return}
            self.feedbackSheet=nil;self.studioInput.reset()
        }
    }
    @objc func openSetupWizard(){presentSetupWizard(.balanced)}
    @objc func openMaxPerformance(){presentSetupWizard(.maxPerformance)}
    private func presentSetupWizard(_ preferred:InterfaceSetupPreset){
        guard !closingStudio,let w=window,w.attachedSheet==nil else{return}
        let original=config
        let view=InterfaceSetupWizardView(frame:NSRect(x:0,y:0,width:500,height:270))
        view.configure(setupHost(),selected:preferred,language:LotusInterfacePreferences.language(themeDefaults))
        let alert=view.alert()
        studioInput.reset()
        alert.beginSheetModal(for:w){[weak self] response in
            guard let self=self,!self.closingStudio,response == .alertFirstButtonReturn,self.config==original else{return}
            guard let plan=view.proposal(current:self.setupHost()) else{
                self.profileNotice("The display changed. Open the wizard again to review the new target.")
                return
            }
            self.config=plan.applying(to:original)
            self.update();self.render()
        }
    }
    @objc private func resetDefaults(){config=AmigaGameConfiguration();config.engine=config.engine.effective(hybrid:hybridAvailable,neo:AmigaCPUEngine.neoLinked);update();render()}
    @objc private func done(){window?.close()}
    static func selfTest(){
        InterfaceSetupPreset.selfTest()
        _=NSApplication.shared
        let wizard=InterfaceSetupWizardView(frame:NSRect(x:0,y:0,width:500,height:270))
        precondition(wizard.selection == .balanced)
        for preset in InterfaceSetupPreset.allCases {
            wizard.configure(.fallback,selected:preset,language:.portuguese)
            precondition(wizard.selection == preset && wizard.proposal(current:.fallback)?.preset == preset)
        }
        wizard.configure(.fallback,selected:.maxPerformance,language:.portuguese)
        precondition(wizard.proposal(current:.fallback)?.adaptiveQueue == true)
        precondition(wizard.proposal(current:.init(metalDevice:"Other",maximumFPS:144,neon:true)) == nil)
        if #available(macOS 12.0, *) {
            LotusMenuModel.selfTest(profile:LotusInterfaceProfile.make(hybridAvailable:true))
            do{try LotusVisualSheetModel.selfTest()}catch{preconditionFailure("Visual sheet test failed: "+String(describing:error))}
        }
        _=NSApplication.shared
        var state=AmigaGameConfiguration(), updates=0, full=0, closes=0
        let suite="UltimateLotus2.InterfaceStudio.Test."+UUID().uuidString
        let testDefaults=UserDefaults(suiteName:suite)!
        defer{testDefaults.removePersistentDomain(forName:suite)}
        let names=["Pixel Perfect","NeoGeo Scanlines","Classic Monitor","NeoGeo CRT"]
        var testHost=LotusInterfaceSession()
        testHost.start(configuration:state,video:.pal,pictureNames:names,manualAvailable:true,backupAvailable:true)
        let features=testHost.dashboard(configuration:state,video:.pal,pictureNames:names,
            metrics:[.init(.performance,"Render errors",0,unit:"count")],now:1)
        var studioAction:LotusStudioAction?
        let panel=AmigaConfigurationWindow(title:"Test",configuration:state,activeEngine:state.engine,
            hybridAvailable:true,displayNames:names,
            changed:{state=$0;updates+=1},fullscreen:{full+=1},buildVersion:"Test",themeDefaults:testDefaults,
            featureSnapshot:features,featureTicket:{testHost.actionTicket(for:$0)},
            featureAction:{action,ticket in precondition(testHost.canOpen(action,ticket:ticket));studioAction=action},
            readVisual:{state},applyVisual:{expected,new in guard expected==state else{return nil};state=new;return state},

            assignmentHost:{
                AmigaSmartAssignPanel.Host(session:nil, sample:{ [] }, identity:{ _ in nil },
                    suggest:{ _,_ in nil }, family:{ _ in "" }, apply:{ _ in preconditionFailure("Unrequested apply") })
            },monitorHost:{ .init(read:{[]},reset:{preconditionFailure("Unrequested reset")}) },
            stickHost:{ .init(read:{[]},profiles:{[nil,nil]},apply:{_,_ in false},remove:{_ in}) },
            makeAudioControls:{
                #if PAULA_HD_RC2
                return InterfacePaulaControls.host(model:PaulaStudioModel(),supported:Set(InterfacePaulaAction.allCases),language:.english,send:{_ in})
                #else
                return nil
                #endif
            },closed:{closes+=1})
        func controls(_ root:NSView)->[NSControl]{
            (root as? NSControl).map{[$0]} ?? root.subviews.flatMap{controls($0)}
        }
        func choose(_ action:Selector,_ index:Int){
            let c=controls(panel.contents).compactMap{$0 as? NSPopUpButton}.first{$0.action==action}!
            c.selectItem(at:index);precondition(NSApp.sendAction(action,to:c.target,from:c))
        }
        func toggle(_ action:Selector,_ value:Bool){
            let c=controls(panel.contents).compactMap{$0 as? NSButton}.first{$0.action==action}!
            c.state=value ? .on:.off;precondition(NSApp.sendAction(action,to:c.target,from:c))
        }
        func slide(_ action:Selector,_ value:Double){
            let c=controls(panel.contents).compactMap{$0 as? NSSlider}.first{$0.action==action}!
            c.doubleValue=value;precondition(NSApp.sendAction(action,to:c.target,from:c))
        }
        func tab(_ index:Int){
            panel.page=index;panel.render();panel.window?.contentView?.layoutSubtreeIfNeeded()
            precondition(!panel.contents.arrangedSubviews.isEmpty)
        }
        precondition(panel.page==5 && panel.navButtons.count==10)
        precondition(panel.navButtons.allSatisfy{ ($0 as? InterfaceDesignNavigationButton)?.adaptiveCard == true })
        precondition(panel.navButtons.filter{$0.state == .on}.map(\.tag)==[5])
        precondition(panel.navButtons.allSatisfy{ !($0.accessibilityLabel() ?? "").isEmpty })
        panel.openHostPage(2)
        precondition(panel.navButtons.filter{$0.state == .on}.map(\.tag)==[2])
        panel.openHostPage(5)
        for b in panel.navButtons {
            guard let card = b as? InterfaceDesignNavigationButton else { preconditionFailure("Missing DS02 card") }
            let state = InterfaceDesignCardAppKit.navigationState(selected: card.state == .on,
                pressed: false, enabled: card.isEnabled)
            let palette = InterfaceDesignCardAppKit.palette(for: card.effectiveAppearance, state: state)
            precondition(palette.showsSelection == (card.tag == 5))
            precondition(InterfaceDesignCardAppKit.selectionCue(in: NSRect(x:0,y:0,width:180,height:28), flipped:card.isFlipped) != nil)
        }
        print("PASS DS02 navigation cards: adaptive opt-in, exclusive selected state, shape cue eligibility and accessible labels")

        // A native first responder may depend on the host keyboard-access
        // preference. Verify the actual focus transfer where it is allowed.
        let keyboardOriginal = state, keyboardUpdates = updates
        let first = panel.navButtons[0], second = panel.navButtons[1], third = panel.navButtons[2]
        precondition([first.tag,second.tag,third.tag] == [5,1,2])
        if let w = panel.window, w.makeFirstResponder(first), w.firstResponder === first {
            precondition((first as? InterfaceDesignNavigationButton)?.showsAdaptiveFocusCue == w.isKeyWindow)
            precondition((second as? InterfaceDesignNavigationButton)?.showsAdaptiveFocusCue == false)
            let down = NSEvent.keyEvent(with:.keyDown, location:.zero, modifierFlags:[.function,.numericPad],
                timestamp:0, windowNumber:w.windowNumber, context:nil, characters:"\u{F701}",
                charactersIgnoringModifiers:"\u{F701}", isARepeat:false, keyCode:125)!
            first.keyDown(with:down)
            precondition(w.firstResponder === second)
            precondition((first as? InterfaceDesignNavigationButton)?.showsAdaptiveFocusCue == false)
            precondition((second as? InterfaceDesignNavigationButton)?.showsAdaptiveFocusCue == w.isKeyWindow)
            precondition(panel.navButtons.filter{$0.state == .on}.map(\.tag)==[5])
            precondition(panel.moveNavigationFocus(from:second,step:-1))
            precondition(w.firstResponder === first)
            precondition(!panel.moveNavigationFocus(from:first,step:-1))
            second.isEnabled=false
            precondition(panel.moveNavigationFocus(from:first,step:1))
            precondition(w.firstResponder === third)
            precondition(panel.moveNavigationFocus(from:third,step:-1))
            precondition(w.firstResponder === first)
            second.isEnabled=true
            second.isHidden=true
            precondition(panel.moveNavigationFocus(from:first,step:1))
            precondition(w.firstResponder === third)
            second.isHidden=false
            _ = w.makeFirstResponder(panel.searchField)
            precondition(!panel.moveNavigationFocus(from:first,step:1))
            precondition(panel.navButtons.allSatisfy{ ($0 as? InterfaceDesignNavigationButton)?.showsAdaptiveFocusCue == false })
            print("PASS DS02 focus cue follows first responder independently of selected route (key-window gated)")
            print("PASS DS02 native keyboard event, focus transfer, disabled/hidden route skip and boundaries")
        } else {
            print("SKIP DS02 native focus transfer: host does not grant sidebar first responder")
        }
        precondition(panel.page == 5 && state == keyboardOriginal && updates == keyboardUpdates)
        let largeOriginal=state, largeUpdates=updates
        let largeToggle=controls(panel.contents).compactMap{$0 as? NSButton}.first{$0.action == #selector(largeNavigationChanged(_:))}!
        precondition(largeToggle.isEnabled && largeToggle.state == .off)
        let originalSize=panel.window!.contentView!.bounds.size
        for height in [CGFloat(580),680,760,580] {
            panel.window!.setContentSize(NSSize(width:960,height:height))
            panel.window!.contentView!.layoutSubtreeIfNeeded()
            largeToggle.state = .on
            panel.largeNavigationChanged(largeToggle)
            let expected=InterfaceDesignCardAppKit.navigationMetrics(adaptive:true,largeRequested:true,
                contentSize:panel.rootView.bounds.size)
            precondition(panel.navigationHeights.allSatisfy{$0.constant == expected.height})
            precondition(panel.navButtons.allSatisfy{$0.font?.pointSize == expected.fontSize})
            precondition(panel.navButtons.filter{$0.state == .on}.map(\.tag)==[5])
            panel.searchField.stringValue="big picture"
            panel.searchSettingsChanged(panel.searchField)
            precondition(panel.navButtons.filter{!$0.isHidden}.map(\.tag)==[5])
            precondition(panel.navigationHeights.allSatisfy{$0.constant == expected.height})
            panel.searchField.stringValue=""
            panel.searchSettingsChanged(panel.searchField)
        }
        largeToggle.state = .off
        panel.largeNavigationChanged(largeToggle)
        panel.window!.setContentSize(originalSize)
        panel.refreshNavigationMetrics()
        precondition(panel.navigationHeights.allSatisfy{$0.constant==28})
        precondition(!testDefaults.bool(forKey:Self.largeNavigationKey))
        precondition(panel.page==5 && state==largeOriginal && updates==largeUpdates)
        print("PASS DS02 opt-in large navigation: resize, search, route and game configuration isolation")
        let searchOriginal=state, searchUpdateCount=updates
        panel.searchField.stringValue="ÁUDIO"
        panel.searchSettingsChanged(panel.searchField)
        precondition(panel.navButtons.filter{!$0.isHidden}.map(\.tag)==[3])
        precondition(panel.page==5 && panel.searchInfo.stringValue=="1 result")
        panel.searchField.stringValue="máscaras"
        panel.searchSettingsChanged(panel.searchField)
        precondition(panel.navButtons.filter{!$0.isHidden}.map(\.tag)==[2])
        panel.rootView.layoutSubtreeIfNeeded()
        precondition(panel.searchField.frame.width>=240)
        precondition(!panel.searchField.frame.intersects(panel.scroll.frame))
        precondition(!panel.searchField.frame.intersects(panel.pageDetail.frame))
        if let folder=ProcessInfo.processInfo.environment["LOTUS_MONICA_PROOF_DIR"] {
            for mode in [NSAppearance.Name.aqua,.darkAqua]{
                panel.window?.appearance=NSAppearance(named:mode)
                panel.rootView.layoutSubtreeIfNeeded()
                let root=panel.rootView
                let bitmap=root.bitmapImageRepForCachingDisplay(in:root.bounds)!
                root.cacheDisplay(in:root.bounds,to:bitmap)
                let name="Lotus2-DS02-search-"+mode.rawValue+".png"
                try! bitmap.representation(using:.png,properties:[:])!
                    .write(to:URL(fileURLWithPath:folder).appendingPathComponent(name),options:.atomic)
            }
            panel.window?.appearance=nil
        }
        let crtMatch=panel.navButtons.first{$0.tag==2}!
        panel.navigate(crtMatch)
        precondition(panel.page==2 && panel.searchInfo.stringValue=="1 result")
        panel.openHostPage(5)
        panel.searchField.stringValue="sem resultados 999"
        panel.searchSettingsChanged(panel.searchField)
        precondition(panel.navButtons.allSatisfy{ $0.isHidden } && panel.page==5)
        panel.searchField.stringValue=""
        panel.searchSettingsChanged(panel.searchField)
        precondition(panel.navButtons.allSatisfy{ !$0.isHidden })
        panel.searchField.stringValue="audio"
        panel.searchSettingsChanged(panel.searchField)
        panel.dispatchStudio(.down)
        precondition(panel.page==3)
        panel.openHostPage(5)
        panel.searchField.stringValue="no matches 999"
        panel.searchSettingsChanged(panel.searchField)
        panel.dispatchStudio(.up)
        precondition(panel.page==5)
        panel.searchField.stringValue=""
        panel.searchSettingsChanged(panel.searchField)
        precondition(state==searchOriginal && updates==searchUpdateCount)
        for language in InterfaceLanguage.allCases {
            LotusInterfacePreferences.setLanguage(language,defaults:testDefaults)
            panel.refreshSearchResults()
            precondition(panel.searchField.accessibilityLabel()==panel.searchField.placeholderString?.dropLast().description)
            precondition(panel.searchInfo.stringValue.hasPrefix("10 "))
            panel.searchField.stringValue="no matches 999"
            panel.refreshSearchResults()
            precondition(!panel.searchInfo.stringValue.isEmpty && panel.navButtons.allSatisfy{$0.isHidden})
            panel.searchField.stringValue=""
        }
        LotusInterfacePreferences.setLanguage(.english,defaults:testDefaults)
        panel.refreshSearchResults()
        print("PASS DS02 search: seven localized presentations, controller routing, no configuration mutation, empty result and restored navigation")
        precondition(controls(panel.contents).contains{$0.action == #selector(openMaxPerformance)})
        precondition(panel.interfaceProfile.modules.count==6 && panel.interfaceProfile.modules.last?.id=="interface")
        panel.rootView.layoutSubtreeIfNeeded()
        precondition(panel.strip.bounds.height == 74 && panel.strip.bounds.width == panel.rootView.bounds.width)
        precondition(panel.adaptive && panel.window?.appearance == nil)
        print("PASS Lotus 2 Design Studio strip and automatic appearance")
        precondition(panel.window?.title.hasSuffix(" — Settings") == true)
        let languageTest = NSPopUpButton()
        languageTest.addItems(withTitles:InterfaceLanguage.allCases.map(\.nativeName))
        var changes = 0
        panel.onLanguageChange = { changes += 1 }
        for language in [InterfaceLanguage.portuguese,.english] {
            languageTest.selectItem(at:InterfaceLanguage.allCases.firstIndex(of:language)!)
            panel.languageChanged(languageTest)
            let expected = language == .portuguese ? "Preferências" : "Settings"
            precondition(panel.window?.title.hasSuffix(" — "+expected) == true)
            precondition(panel.settingsContext.hasPrefix(expected+"  ·"))
        }
        precondition(changes == 2)
        panel.onLanguageChange = nil
        print("PASS Settings title, header and language change callback")
        for item in panel.interfaceProfile.pages{tab(item.id);precondition(panel.navButtons.filter{$0.state == .on}.count==1)}
        #if PAULA_HD_RC2
        tab(3)
        let editor=panel.contents.arrangedSubviews.first{$0.identifier?.rawValue=="Interface.PaulaHD"}
        precondition(panel.audioPageActive && editor != nil && panel.window!.collectionBehavior.contains(.fullScreenAuxiliary))
        precondition(InterfacePaulaControls.Preset.allCases.allSatisfy{$0.gains.valid})
        precondition(InterfacePaulaControls.Preset.warm.gains == PaulaStudioEQ(bass:3,middle:0,treble:-2))
        precondition(InterfacePaulaControls.Preset.clarity.gains == PaulaStudioEQ(bass:-1,middle:2,treble:2))
        tab(5)
        precondition(!panel.audioPageActive && editor!.superview==nil)
        print("PASS: Paula HD page, monitor model, EQ presets, fullscreen auxiliary and page teardown")
        #endif
        for index in [1,2] {
            tab(index)
            let links=controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action == #selector(openDisplayStudio)}
            precondition(links.count==1 && links[0].keyEquivalent=="d")
        }
        var scoped=state
        var output=scoped.displayOptions;output.d7EDR=true;output.d10RealtimeProtection=true;scoped.displayEngine=output
        let live=scoped
        StudioLook.slot.applying(to:CRTProfile.capture(live)).apply(to:&scoped)
        precondition(scoped.selectedMask == .rgbSlot && scoped.displayOptions.d7EDR && scoped.displayOptions.d10RealtimeProtection)
        precondition(scoped.engine==live.engine && scoped.volume==live.volume && scoped.video==live.video && scoped.crtProfiles==live.crtProfiles)
        let monicaItem=PreviewApp.monicaMenuItem(target:nil)
        precondition(monicaItem.title=="Monica HD Engine…" && monicaItem.keyEquivalent=="d")
        precondition(monicaItem.keyEquivalentModifierMask==[.command,.shift])
        precondition(monicaItem.action.map{NSStringFromSelector($0)}=="showMonicaHD")
        precondition(MonicaHD.title=="Monica HD Engine  ·  Display Studio D16")
        print("PASS Monica HD Engine View menu, keyboard equivalent and editor title")
        print("PASS D15 Display Studio routes and appearance-only CRT profile")
        let monitor=StudioMonitor.television.applying(to:CRTProfile.capture(live))
        monitor.apply(to:&scoped)
        precondition(CRTProfile.capture(scoped)==monitor && scoped.displayOptions.d7EDR && scoped.displayOptions.d10RealtimeProtection)
        precondition(scoped.engine==live.engine && scoped.volume==live.volume && scoped.video==live.video && scoped.crtProfiles==live.crtProfiles)
        let encodedMonitor=try! JSONEncoder().encode(scoped)
        let restoredMonitor=try! JSONDecoder().decode(AmigaGameConfiguration.self,from:encodedMonitor)
        precondition(CRTProfile.capture(restoredMonitor)==monitor)
        print("PASS D16 monitor optics preserved through host configuration without altering playback")
        tab(8)
        let labels=controls(panel.contents).compactMap{($0 as? NSTextField)?.stringValue}
        for title in [MonicaHD.name,"Paula HD Engine","NeoChipset","NEO68K"] {
            precondition(labels.contains(where:{$0.hasPrefix(title+"  /  ")}))
        }
        print("PASS Monica HD Engine and dashboard names with original page IDs")
        for feature in features {
            precondition(labels.contains(feature.feature.title+"  /  "+feature.status.access.rawValue))
        }
        precondition(features.count==9 && labels.contains("Game save states  /  Unavailable"))
        precondition(labels.contains("Performance  /  Available"))
        precondition(labels.contains(where:{$0.contains("Render errors: 0.0 count")}))
        let featureControls=controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action==#selector(openHostFeature(_:))}
        let language=LotusInterfacePreferences.language(testDefaults)
        precondition(Set(featureControls.map(\.title)) == Set(LotusStudioAction.allCases.map{$0.title(in:language)}))
        for action in LotusStudioAction.allCases {
            let item=featureControls.first{$0.title==action.title(in:language)}!
            precondition(NSApp.sendAction(item.action!,to:item.target,from:item) && studioAction == action)
        }
        print("PASS: native IE17 Dashboard nine capabilities, CPU, setup, Max Performance, audio and tool routes, entry measurement")
        let dashboardLinks=controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action==#selector(navigate(_:))}
        precondition(dashboardLinks.map(\.tag)==[0,4,1,3,1,5])
        precondition(NSApp.sendAction(dashboardLinks[0].action!,to:dashboardLinks[0].target,from:dashboardLinks[0]) && panel.page==0 && updates==0)
        for theme in InterfaceTheme.allCases{
            let control=panel.themeControl!;control.selectItem(at:InterfaceTheme.allCases.firstIndex(of:theme)!)
            panel.themeChanged(control);precondition(InterfaceTheme.load(testDefaults)==theme)
            for pageID in [1,2] {
                tab(pageID)
                let icons=controls(panel.contents).compactMap{$0 as? NSImageView}.filter{$0.identifier?.rawValue=="MonicaHD.Logo"}
                precondition(icons.count==1 && icons[0].image?.size==NSSize(width:24,height:24))
                precondition(icons[0].frame.size==NSSize(width:24,height:24))
                if let dir=ProcessInfo.processInfo.environment["LOTUS_MONICA_PROOF_DIR"] {
                    let root=panel.rootView
                    root.layoutSubtreeIfNeeded();root.displayIfNeeded()
                    let rep=root.bitmapImageRepForCachingDisplay(in:root.bounds)!
                    root.cacheDisplay(in:root.bounds,to:rep)
                    let data=rep.representation(using:.png,properties:[:])!
                    let leaf="Monica-HD-Preferences-\(theme.rawValue)-\(pageID).png"
                    try! data.write(to:URL(fileURLWithPath:dir).appendingPathComponent(leaf),options:.atomic)
                }
            }
            print("PASS Monica HD Engine 24 pt preference logo on Display and CRT Studio",theme.rawValue)
            tab(8)
        }
        panel.themeControl!.selectItem(at:InterfaceTheme.allCases.count)
        panel.themeChanged(panel.themeControl!)
        precondition(panel.adaptive && panel.window?.appearance == nil)
        for mode in [NSAppearance.Name.aqua,.darkAqua] {
            tab(1)
            panel.window?.appearance=NSAppearance(named:mode)
            let root=panel.rootView
            root.layoutSubtreeIfNeeded()
            let sections=panel.contents.arrangedSubviews.filter{$0.identifier?.rawValue=="Studio.Section"}
            precondition(sections.count==6 && sections.allSatisfy{$0.frame.height>50})
            precondition(zip(sections,sections.dropFirst()).allSatisfy{!$0.frame.intersects($1.frame)})
            if let dir=ProcessInfo.processInfo.environment["LOTUS_MONICA_PROOF_DIR"] {
                let bitmap=root.bitmapImageRepForCachingDisplay(in:root.bounds)!
                root.cacheDisplay(in:root.bounds,to:bitmap)
                let sample=bitmap.colorAt(x:4,y:bitmap.pixelsHigh/2)!.usingColorSpace(.sRGB)!
                precondition(mode == .aqua ? sample.redComponent > 0.7 : sample.redComponent < 0.4)
                try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:dir).appendingPathComponent("Lotus2-"+mode.rawValue+".png"))
            }
        }
        panel.window?.appearance=nil
        tab(9);precondition(panel.showcase != nil)
        panel.archiveSection=1;panel.render()
        precondition(controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action==#selector(openReview(_:))}.count==LotusPressReview.original1991.count)
        precondition(controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action==#selector(importReviewPDF(_:))}.count==LotusPressReview.original1991.count)
        panel.archiveSection=2;panel.render()
        precondition(controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action==#selector(archiveImport(_:))}.count==3)
        tab(6)
        precondition(controls(panel.contents).compactMap{$0 as? NSButton}.filter{$0.action==#selector(openSagaGraphics)}.count==1)
        precondition(panel.sagaStatus().contains("Effective: OCS Classic / Original renderer"))
        precondition(testDefaults.object(forKey:SagaProfileArchive.defaultsKey)==nil)
        var requested=SagaProfileArchive();requested.active.chipset = .saga;requested.active.backend = .hybrid;requested.active.features=[.trueColor]
        try! requested.save(to:testDefaults)
        precondition(panel.sagaStatus().contains("Requested: SAGA Enhanced / Metal + NEON"))
        precondition(panel.sagaStatus().contains("Effective: OCS Classic / Original renderer"))
        precondition(updates==0 && state==AmigaGameConfiguration())
        precondition(updates==0 && state==AmigaGameConfiguration())
        tab(0)
        precondition(panel.interfaceProfile.pages.first(where:{$0.id==0})?.title=="CPU Engine")
        let cpuPicker=controls(panel.contents).compactMap{$0 as? NSPopUpButton}.first{$0.action==#selector(engineChanged(_:))}!
        precondition(cpuPicker.indexOfSelectedItem==AmigaCPUEngine.allCases.firstIndex(of:state.engine)!)
        var restartRequests=0
        panel.requestRestart={restartRequests+=1}
        let cpuEdits = AmigaCPUEngine.neoLinked ? 4 : 0
        if AmigaCPUEngine.neoLinked {
            precondition(state.engine == .t3)
            precondition(cpuPicker.selectedItem?.representedObject as? String == AmigaCPUEngine.t3.rawValue)
            precondition(cpuPicker.item(at:2)?.isEnabled == true && cpuPicker.item(at:3)?.isEnabled == true)
            choose(#selector(engineChanged(_:)),4)
            precondition(state.engine == .m68010 && panel.cpuOptions()?.active == .t3 && panel.cpuOptions()?.restartRequired == true)
            choose(#selector(engineChanged(_:)),5)
            precondition(state.engine == .m68020 && panel.cpuOptions()?.active == .t3)
            precondition(!panel.restartButton.isHidden)
            panel.restartButton.performClick(nil);precondition(restartRequests==1)
            choose(#selector(engineChanged(_:)),2)
            precondition(state.engine == .rc1)
            choose(#selector(engineChanged(_:)),3)
            precondition(state.engine == .t3 && panel.cpuOptions()?.restartRequired == false)
        }
        precondition(panel.restartButton.isHidden)
        precondition(updates == cpuEdits)
        choose(#selector(engineChanged(_:)),1);toggle(#selector(diagnosticsChanged(_:)),false)
        precondition(state.engine == .musashi && !state.showDiagnostics)
        precondition(panel.engineMessage().contains("Next launch: Musashi"))
        tab(1);choose(#selector(videoChanged(_:)),1);choose(#selector(fpsChanged(_:)),3);toggle(#selector(fpsCounterChanged(_:)),true)
        precondition(state.video == .ntsc && state.fpsLimit==90 && state.fpsVisible && panel.videoMessage().contains("Restart to apply"))
        toggle(#selector(promotionChanged(_:)),true)
        precondition(state.promotionEnabled)
        toggle(#selector(promotionChanged(_:)),false)
        precondition(!state.promotionEnabled)
        choose(#selector(fpsChanged(_:)),AmigaGameConfiguration.frameRates.firstIndex(of:240)!)
        precondition(state.fpsLimit==240 && state.preferredFPS(screenMaximum:120)==120)
        choose(#selector(videoChanged(_:)),2);precondition(state.video == .enhanced && state.videoStandard == .pal && state.motionEnabled)
        choose(#selector(videoChanged(_:)),1)
        choose(#selector(pictureChanged(_:)),1);slide(#selector(intensityChanged(_:)),0.65)
        toggle(#selector(aspectChanged(_:)),true)
        tab(6);toggle(#selector(softChanged(_:)),true);toggle(#selector(motionChanged(_:)),true)
        precondition(state.softEnabled && state.motionEnabled)
        precondition(state.displayMode==1 && abs(state.intensity-0.65)<0.001 && state.aspect43)
        tab(1)
        let fs=controls(panel.contents).compactMap{$0 as? NSButton}.first{$0.action==#selector(toggleFullscreen)}!
        precondition(NSApp.sendAction(fs.action!,to:fs.target,from:fs) && full==1)
        tab(2);precondition(panel.maskButtons.count==CRTMask.allCases.count)
        let delta=panel.maskButtons.first{$0.tag==CRTMask.delta.rawValue}!
        precondition(NSApp.sendAction(delta.action!,to:delta.target,from:delta))
        slide(#selector(maskStrengthChanged(_:)),0.72);choose(#selector(maskPitchChanged(_:)),2)
        toggle(#selector(maskCompensationChanged(_:)),false)
        precondition(state.selectedMask == .delta && abs(state.shadowStrength-0.72)<0.001 && state.shadowPitch==2 && !state.shadowCompensation)
        precondition(panel.maskButtons.filter{$0.state == .on}.count==1 && delta.state == .on)
        tab(3);slide(#selector(volumeChanged(_:)),0.42);toggle(#selector(muteChanged(_:)),true)
        precondition(abs(state.volume-0.42)<0.001 && state.muted)
        tab(4);choose(#selector(backendChanged(_:)),1);toggle(#selector(swapChanged(_:)),true);choose(#selector(fireChanged(_:)),4)
        precondition(state.classicHID && state.swapPorts && state.fireButton==4)
        let feedbackButton=controls(panel.contents).compactMap{$0 as? NSButton}.first{$0.action==#selector(openFeedbackSettings)}
        precondition(feedbackButton != nil)
        let feedbackSnapshot=state,feedbackUpdates=updates
        let feedback=panel.makeFeedbackPanel(generation:UUID(),revision:UUID(),reviewed:{_ in preconditionFailure("Unexpected review")},cancelled:{})
        _=feedback.view
        precondition(state==feedbackSnapshot && updates==feedbackUpdates)
        let smartButton = controls(panel.contents).compactMap { $0 as? NSButton }.first { $0.action == #selector(openSmartAssign) }!
        precondition(NSApp.sendAction(smartButton.action!, to: smartButton.target, from: smartButton))
        guard let sheet = panel.assignSheet, sheet.contentViewController is AmigaSmartAssignPanel else {
            preconditionFailure("Missing Smart Assign sheet")
        }
        panel.openSmartAssign()
        precondition(panel.assignSheet === sheet)
        panel.closeSmartAssign()
        precondition(panel.assignSheet == nil && state == feedbackSnapshot && updates == feedbackUpdates)
        let monitorButton = controls(panel.contents).compactMap { $0 as? NSButton }.first { $0.action == #selector(openInputMonitor) }!
        precondition(monitorButton.isEnabled)
        let probe = AmigaConfigurationWindow(title:"Input Monitor Test",configuration:state,activeEngine:state.engine,
            hybridAvailable:true,displayNames:names,changed:{_ in preconditionFailure("Unexpected change")},
            fullscreen:{},themeDefaults:testDefaults,monitorHost:{ .init(read:{[]}, reset:{}) },closed:{})
        precondition(NSApp.sendAction(monitorButton.action!, to:probe, from:monitorButton))
        guard let monitor = probe.monitorSheet, monitor.contentViewController is AmigaInputMonitorPanel else {
            preconditionFailure("Missing monitor sheet")
        }
        probe.openInputMonitor()
        precondition(probe.monitorSheet === monitor)
        probe.closeInputMonitor()
        precondition(probe.monitorSheet == nil && state == feedbackSnapshot && updates == feedbackUpdates)
        probe.close()
        print("PASS: Dev12 monitor launch, duplicate guard, close and configuration isolation")
        AmigaInputMonitorPanel.selfTest()
        let stickButton = controls(panel.contents).compactMap { $0 as? NSButton }.first { $0.action == #selector(openStick) }!
        precondition(stickButton.isEnabled)
        let calibration = AmigaConfigurationWindow(title:"Stick Test",configuration:state,activeEngine:state.engine,
            hybridAvailable:true,displayNames:names,changed:{_ in preconditionFailure("Unexpected change")},
            fullscreen:{},themeDefaults:testDefaults,
            stickHost:{ .init(read:{[]},profiles:{[nil,nil]},apply:{_,_ in false},remove:{_ in}) },closed:{})
        precondition(NSApp.sendAction(stickButton.action!,to:calibration,from:stickButton))
        guard let sheet = calibration.stickSheet, sheet.contentViewController is AmigaStickPanel else {
            preconditionFailure("Missing calibration sheet")
        }
        calibration.openStick()
        precondition(calibration.stickSheet === sheet)
        calibration.closeStick()
        precondition(calibration.stickSheet == nil && state == feedbackSnapshot && updates == feedbackUpdates)
        calibration.close()
        print("PASS: Dev13 calibration launch, duplicate guard, close and configuration isolation")
        AmigaStickPanel.selfTest()
        AmigaSmartAssignPanel.selfTest()
        print("PASS: Dev11 Controls sheet launch, duplicate open, teardown and configuration isolation")
        AmigaFeedbackSettingsPanel.selfTest()
        print("PASS: Lotus Controls page exposes Dev10 capability preview; no game settings or physical output changed")
        // D1 controls must not change unrelated game configuration.
        let prior=state;let updatesBeforeDisplay=updates
        tab(1);toggle(#selector(integerScaleChanged(_:)),true);choose(#selector(queueDepthChanged(_:)),0)
        toggle(#selector(textureReuseChanged(_:)),true);toggle(#selector(displayTelemetryChanged(_:)),true)
        slide(#selector(gainChanged(_:)),1.2);slide(#selector(contrastChanged(_:)),1.1)
        slide(#selector(saturationChanged(_:)),0.7);slide(#selector(gammaChanged(_:)),1.4)
        precondition(state.displayOptions.integerScaling && state.displayOptions.exactTextureReuse && state.displayOptions.telemetry && state.displayOptions.queueDepth==1)
        precondition(abs(state.displayOptions.tone.gain-1.2)<0.001 && abs(state.displayOptions.tone.gamma-1.4)<0.001)
        choose(#selector(queueDepthChanged(_:)),2);slide(#selector(vignetteChanged(_:)),0.5);slide(#selector(cornersChanged(_:)),0.12)
        precondition(state.displayOptions.adaptiveQueue && abs(state.displayOptions.vignette-0.5)<0.001 && abs(state.displayOptions.cornerRadius-0.12)<0.001)
        toggle(#selector(texturePoolChanged(_:)),true);toggle(#selector(neonCompareChanged(_:)),true)
        precondition(state.displayOptions.texturePool && state.displayOptions.neonCompare)
        choose(#selector(scaleFilterChanged(_:)),DisplayScaleFilter.lanczos2.rawValue)
        precondition(state.displayOptions.scaleFilter == .lanczos2)
        toggle(#selector(adaptiveQualityChanged(_:)),true);toggle(#selector(optimizedSamplingChanged(_:)),true)
        slide(#selector(phosphorGlowChanged(_:)),0.4)
        precondition(state.displayOptions.adaptiveQuality && state.displayOptions.optimizedSampling && abs(state.displayOptions.phosphorGlow-0.4)<0.001)
        toggle(#selector(d7EDRChanged(_:)),true);slide(#selector(d7BloomChanged(_:)),0.6)
        choose(#selector(d7RadiusChanged(_:)),3);toggle(#selector(d7MotionChanged(_:)),true);toggle(#selector(d7PacingChanged(_:)),true)
        precondition(state.displayOptions.d7EDR && abs(state.displayOptions.d7Bloom-0.6)<0.001 && state.displayOptions.d7Radius==4 && state.displayOptions.d7Motion && state.displayOptions.d7Pacing)
        toggle(#selector(d8HalfBloomChanged(_:)),true);toggle(#selector(d8ReuseScratchChanged(_:)),true)
        precondition(state.displayOptions.d8HalfBloom && state.displayOptions.d8ReuseScratch)
        toggle(#selector(d9AdaptiveBloomChanged(_:)),true)
        precondition(state.displayOptions.d9AdaptiveBloom)
        toggle(#selector(d10RealtimeProtectionChanged(_:)),true)
        precondition(state.displayOptions.d10RealtimeProtection)
        toggle(#selector(d12DirectEDRChanged(_:)),true)
        precondition(state.displayOptions.d12DirectEDR)
        // Twenty-seven edits plus the explicit reset callback.
        panel.resetDisplayEngine();precondition(state==prior && updates==updatesBeforeDisplay+28)
        panel.resetDefaults();precondition(state==AmigaGameConfiguration() && updates==53+cpuEdits)
        precondition(InterfaceTheme.load(testDefaults) == .classic)
        precondition(panel.footerStatus.stringValue.contains("LIVE SETTINGS"))
        panel.window?.close()
        precondition(closes==1)
        print("PASS: Settings ten pages, three persisted themes, original control bindings, CRT masks, deferred timing, defaults and close")
        // Native adapter smoke test (requires macOS AppKit). Pure routing is tested separately.
        var routed=AmigaGameConfiguration(),routedCloses=0
        let inputPanel=AmigaConfigurationWindow(title:"Input test",configuration:routed,activeEngine:.hybrid,
            hybridAvailable:true,displayNames:["Pixel Perfect","NeoGeo Scanlines","Classic Monitor","NeoGeo CRT"],
            changed:{routed=$0},fullscreen:{},themeDefaults:testDefaults,studioSampler:{[]},closed:{routedCloses+=1})
        let enable=NSButton();enable.state = .on;inputPanel.studioNavigationChanged(enable)
        precondition(inputPanel.controllerNavigation && testDefaults.bool(forKey:"InterfaceEngine.ControllerNavigation.v1"))
        inputPanel.dispatchStudio(.down);precondition(inputPanel.page==1)
        inputPanel.dispatchStudio(.confirm);precondition(inputPanel.controlIndex==0)
        inputPanel.dispatchStudio(.back);precondition(inputPanel.controlIndex==nil)
        inputPanel.page=3;inputPanel.render()
        let volumeIndex=inputPanel.studioControls().firstIndex{($0 as? NSSlider)?.action==#selector(volumeChanged(_:))}!
        inputPanel.controlIndex=volumeIndex
        let previous=routed.volume
        inputPanel.dispatchStudio(previous>0.5 ? .left:.right)
        precondition(abs(routed.volume-previous)>0.001)
        inputPanel.dispatchStudio(.back);inputPanel.dispatchStudio(.back)
        precondition(routedCloses==1)
        print("PASS: Studio native controller focus, page routing, slider target/action and close")
    }
    func windowDidResize(_ notification:Notification){refreshNavigationMetrics()}
    func windowDidResignKey(_ notification:Notification){studioInput.reset()}
    func windowDidBecomeKey(_ notification:Notification){studioInput.reset()}
    func windowWillClose(_ notification:Notification){closingStudio=true;audioPageActive=false;closeStick();closeInputMonitor();closeSmartAssign();featureButtons.removeAll();if let sheet=feedbackSheet,window?.attachedSheet===sheet{window?.endSheet(sheet,returnCode:.cancel)};feedbackSheet=nil;invalidateMenu?();invalidateMenu=nil;menuCommand=nil;if let sheet=menuSheet,window?.attachedSheet===sheet{window?.endSheet(sheet,returnCode:.cancel)};menuSheet=nil;invalidateVisualSheet?();invalidateVisualSheet=nil;if let sheet=visualSheet,window?.attachedSheet===sheet{window?.endSheet(sheet,returnCode:.cancel)};visualSheet=nil;inputTimer?.invalidate();inputTimer=nil;studioInput.reset();clearStudioHighlight();showcase?.pause();showcase=nil;archiveReader?.close();archiveReader=nil;closed()}
}
