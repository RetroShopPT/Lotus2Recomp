import Cocoa

/// Original AppKit configuration panel, shared by Amiga ports. Unsupported
/// game-specific functions are deliberately absent. Callbacks run on main.
final class AmigaConfigurationWindow:NSWindowController,NSWindowDelegate {
    private var config:AmigaGameConfiguration
    private let activeEngine:AmigaCPUEngine,hybridAvailable:Bool
    private let activeVideo:AmigaVideoStandard
    private let changed:(AmigaGameConfiguration)->Void
    private let closed:()->Void
    private let fullscreen:()->Void
    private let configureControllers:(()->Void)?
    private let displayNames:[String]
    private var page=0
    private let contents=NSStackView()
    private var engineInfo:NSTextField?,videoInfo:NSTextField?
    private var maskButtons=[NSButton](),maskInfo:NSTextField?
    init(title:String,configuration:AmigaGameConfiguration,activeEngine:AmigaCPUEngine,hybridAvailable:Bool,
         displayNames:[String],activeVideo:AmigaVideoStandard = .pal,changed:@escaping(AmigaGameConfiguration)->Void,fullscreen:@escaping()->Void,configureControllers:(()->Void)?=nil,closed:@escaping()->Void) {
        config=configuration;self.activeEngine=activeEngine;self.hybridAvailable=hybridAvailable
        self.activeVideo=activeVideo;self.displayNames=displayNames;self.changed=changed;self.fullscreen=fullscreen;self.configureControllers=configureControllers;self.closed=closed
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:660,height:610),
                          styleMask:[.titled,.closable,.utilityWindow],backing:.buffered,defer:false)
        panel.title=title+" — Configuration";panel.isReleasedWhenClosed=false
        super.init(window:panel);panel.delegate=self;AmigaDemosceneTheme.apply(panel)
        let root=NSView()
        let heading=NSTextField(labelWithString:"AMIGA RECOMP KIT")
        AmigaDemosceneTheme.eyebrow(heading)
        let subtitle=NSTextField(labelWithString:"Configuration")
        AmigaDemosceneTheme.heading(subtitle,size:27)
        let tabs=NSSegmentedControl(labels:["Game","Display","CRT Masks","Sound","Controls"],trackingMode:.selectOne,target:self,action:#selector(tabChanged(_:)))
        tabs.selectedSegment=0
        contents.orientation = .vertical;contents.alignment = .leading;contents.spacing=10
        let footer=NSStackView(views:[NSButton(title:"Restore Defaults",target:self,action:#selector(resetDefaults)),NSView(),NSButton(title:"Done",target:self,action:#selector(done))])
        footer.orientation = .horizontal
        (footer.arrangedSubviews.last as? NSButton)?.keyEquivalent="\r"
        for v in [heading,subtitle,tabs,contents,footer] {v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
        NSLayoutConstraint.activate([
            heading.topAnchor.constraint(equalTo:root.topAnchor,constant:22),heading.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:24),
            subtitle.topAnchor.constraint(equalTo:heading.bottomAnchor,constant:4),subtitle.leadingAnchor.constraint(equalTo:heading.leadingAnchor),
            tabs.topAnchor.constraint(equalTo:subtitle.bottomAnchor,constant:18),tabs.leadingAnchor.constraint(equalTo:heading.leadingAnchor),tabs.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-24),
            contents.topAnchor.constraint(equalTo:tabs.bottomAnchor,constant:24),contents.leadingAnchor.constraint(equalTo:heading.leadingAnchor),contents.trailingAnchor.constraint(equalTo:tabs.trailingAnchor),
            footer.leadingAnchor.constraint(equalTo:heading.leadingAnchor),footer.trailingAnchor.constraint(equalTo:tabs.trailingAnchor),footer.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-20),
            contents.bottomAnchor.constraint(lessThanOrEqualTo:footer.topAnchor,constant:-12)
        ])
        panel.contentView=root;render()
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    private func text(_ s:String)->NSTextField {
        let t=NSTextField(wrappingLabelWithString:s);t.font=NSFont.systemFont(ofSize:12);t.textColor = .secondaryLabelColor
        t.maximumNumberOfLines=4;return t
    }
    private func row(_ title:String,_ control:NSView) {
        let label=NSTextField(labelWithString:title);label.font=NSFont.systemFont(ofSize:13,weight:.medium)
        let r=NSStackView(views:[label,NSView(),control]);r.orientation = .horizontal;r.alignment = .centerY;r.spacing=12
        contents.addArrangedSubview(r);r.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
    }
    private func note(_ s:String){let t=text(s);contents.addArrangedSubview(t);t.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true}
    private func pop(_ titles:[String],_ index:Int,_ action:Selector)->NSPopUpButton {
        let p=NSPopUpButton(frame:.zero,pullsDown:false);p.addItems(withTitles:titles);p.selectItem(at:index);p.target=self;p.action=action;return p
    }
    private func slider(_ value:Double,_ action:Selector)->NSSlider {
        let s=NSSlider(value:value,minValue:0,maxValue:1,target:self,action:action)
        s.isContinuous=true;s.widthAnchor.constraint(equalToConstant:220).isActive=true;return s
    }
    private func toggle(_ state:Bool,_ action:Selector)->NSButton {
        let b=NSButton(checkboxWithTitle:"",target:self,action:action);b.state=state ? .on:.off;return b
    }
    private func update(){config.normalize();changed(config);engineInfo?.stringValue=engineMessage();videoInfo?.stringValue=videoMessage()}
    private func engineMessage()->String {
        let next=hybridAvailable ? config.engine:.musashi
        return "Active: "+activeEngine.title+(next == activeEngine ? "\nCPU selection is applied at launch.":"\nNext launch: "+next.title+". Quit and reopen the game to apply.")
    }
    private func videoMessage()->String {
        let active="Active: "+activeVideo.title
        return active+(config.video==activeVideo ? " • Timing is applied at launch.":" • Restart to apply "+config.video.title+".")
    }
    private func render(){
        engineInfo=nil;videoInfo=nil;maskButtons.removeAll();maskInfo=nil
        for v in contents.arrangedSubviews {contents.removeArrangedSubview(v);v.removeFromSuperview()}
        switch page {
        case 0:
            let p=pop(AmigaCPUEngine.allCases.map{$0.title},config.engine == .hybrid && hybridAvailable ? 0:1,#selector(engineChanged(_:)))
            p.item(at:0)?.isEnabled=hybridAvailable;p.autoenablesItems=false
            row("CPU engine",p)
            let info=text(engineMessage());engineInfo=info;contents.addArrangedSubview(info);info.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
            row("Diagnostics",toggle(config.showDiagnostics,#selector(diagnosticsChanged(_:))))
            note("Hybrid is native-first with a verified compatibility fallback. Native-only mode is not available yet. Settings are saved for this title.")
        case 1:
            row("Video standard",pop(AmigaVideoStandard.allCases.map{$0.title},AmigaVideoStandard.allCases.firstIndex(of:config.video) ?? 0,#selector(videoChanged(_:))))
            let timing=text(videoMessage());videoInfo=timing;contents.addArrangedSubview(timing);timing.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
            row("Frame rate",pop(AmigaGameConfiguration.frameRateTitles,AmigaGameConfiguration.frameRates.firstIndex(of:config.fpsLimit) ?? 0,#selector(fpsChanged(_:))))
            row("Show FPS counter",toggle(config.fpsVisible,#selector(fpsCounterChanged(_:))))
            row("Picture",pop(displayNames,config.displayMode,#selector(pictureChanged(_:))))
            row("CRT intensity",slider(config.intensity,#selector(intensityChanged(_:))))
            row("Soft Picture",toggle(config.softEnabled,#selector(softChanged(_:))))
            row("Smooth Motion (experimental)",toggle(config.motionEnabled,#selector(motionChanged(_:))))
            row("4:3 aspect ratio",toggle(config.aspect43,#selector(aspectChanged(_:))))
            row("Window",NSButton(title:"Toggle Full Screen",target:self,action:#selector(toggleFullscreen)))
            note("Enhanced keeps PAL game/Paula timing and reconstructs display frames at 60 Hz. Force uses experimental NTSC chipset timing. Smooth Motion is optional; the display may select a nearby rate.")
        case 2:
            note("SHADOW MASK COLLECTION  •  select a pattern to preview it on the game image")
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
                contents.addArrangedSubview(strip);strip.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
            }
            let info=text(config.selectedMask.name+" — "+config.selectedMask.detail);maskInfo=info
            contents.addArrangedSubview(info);info.widthAnchor.constraint(equalTo:contents.widthAnchor).isActive=true
            row("Mask intensity",slider(config.shadowStrength,#selector(maskStrengthChanged(_:))))
            row("Phosphor pitch",pop(["Auto","Fine · 1 px","Medium · 2 px","Coarse · 3 px"],config.shadowPitch,#selector(maskPitchChanged(_:))))
            row("Brightness compensation",toggle(config.shadowCompensation,#selector(maskCompensationChanged(_:))))
            note("Patterns are magnified in this gallery. Custom masks replace the built-in color grille, not scanlines or CRT beam. Original keeps the existing filter; Off disables masks. Changes apply immediately.")
        case 3:
            row("Master volume",slider(config.volume,#selector(volumeChanged(_:))))
            row("Mute",toggle(config.muted,#selector(muteChanged(_:))))
            note("Paula • four channels • 48 kHz stereo. Volume is applied to host playback only; the original game PCM is unchanged.")
        default:
            row("Controller backend",pop(["GameController","Classic USB HID"],config.classicHID ? 1:0,#selector(backendChanged(_:))))
            row("Swap controller ports",toggle(config.swapPorts,#selector(swapChanged(_:))))
            row("Default HID Fire",pop(["Any","1","2","3","4"],config.fireButton,#selector(fireChanged(_:))))
            if configureControllers != nil {row("Controller mapping",NSButton(title:"Define Joystick Buttons…",target:self,action:#selector(openMapping)))}
            note("Move: arrows / WASD or D-pad / stick\nFire: Space / Return or gamepad A\nPause: Esc • Configuration: Command-,")
        }
    }
    @objc private func tabChanged(_ s:NSSegmentedControl){page=s.selectedSegment;render()}
    @objc private func engineChanged(_ s:NSPopUpButton){config.engine=s.indexOfSelectedItem==0 ? .hybrid:.musashi;update()}
    @objc private func diagnosticsChanged(_ s:NSButton){config.showDiagnostics=s.state == .on;update()}
    @objc private func videoChanged(_ s:NSPopUpButton){config.selectVideo(AmigaVideoStandard.allCases[s.indexOfSelectedItem]);update();render()}
    @objc private func fpsChanged(_ s:NSPopUpButton){config.presentationFPS=AmigaGameConfiguration.frameRates[s.indexOfSelectedItem];update()}
    @objc private func fpsCounterChanged(_ s:NSButton){config.showFPS=s.state == .on;update()}
    @objc private func pictureChanged(_ s:NSPopUpButton){config.displayMode=s.indexOfSelectedItem;update()}
    @objc private func intensityChanged(_ s:NSSlider){config.intensity=s.doubleValue;update()}
    @objc private func aspectChanged(_ s:NSButton){config.aspect43=s.state == .on;update()}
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
    @objc private func openMapping(){configureControllers?()}
    @objc private func resetDefaults(){config=AmigaGameConfiguration();if !hybridAvailable{config.engine = .musashi};update();render()}
    @objc private func done(){window?.close()}
    static func selfTest(){
        _=NSApplication.shared
        var state=AmigaGameConfiguration(), updates=0, full=0, closes=0
        let panel=AmigaConfigurationWindow(title:"Test",configuration:state,activeEngine:.hybrid,
            hybridAvailable:true,displayNames:["Pixel Perfect","NeoGeo Scanlines","Classic Monitor","NeoGeo CRT"],
            changed:{state=$0;updates+=1},fullscreen:{full+=1},closed:{closes+=1})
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
        tab(0);choose(#selector(engineChanged(_:)),1);toggle(#selector(diagnosticsChanged(_:)),false)
        precondition(state.engine == .musashi && !state.showDiagnostics)
        precondition(panel.engineMessage().contains("Next launch: Musashi"))
        tab(1);choose(#selector(videoChanged(_:)),1);choose(#selector(fpsChanged(_:)),3);toggle(#selector(fpsCounterChanged(_:)),true)
        precondition(state.video == .ntsc && state.fpsLimit==90 && state.fpsVisible && panel.videoMessage().contains("Restart to apply"))
        choose(#selector(videoChanged(_:)),2);precondition(state.video == .enhanced && state.videoStandard == .pal && state.motionEnabled)
        choose(#selector(videoChanged(_:)),1)
        choose(#selector(pictureChanged(_:)),1);slide(#selector(intensityChanged(_:)),0.65)
        toggle(#selector(aspectChanged(_:)),true)
        toggle(#selector(softChanged(_:)),true);toggle(#selector(motionChanged(_:)),true)
        precondition(state.softEnabled && state.motionEnabled)
        precondition(state.displayMode==1 && abs(state.intensity-0.65)<0.001 && state.aspect43)
        let fs=controls(panel.contents).compactMap{$0 as? NSButton}.first{$0.action==#selector(toggleFullscreen)}!
        precondition(NSApp.sendAction(fs.action!,to:fs.target,from:fs) && full==1)
        tab(2);precondition(panel.maskButtons.count==10)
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
        panel.resetDefaults();precondition(state==AmigaGameConfiguration() && updates==22)
        panel.window?.close()
        precondition(closes==1)
        print("PASS: AppKit configuration five pages including interactive CRT mask gallery, target/action bindings, live changes, deferred engine, defaults and close")
    }
    func windowWillClose(_ notification:Notification){closed()}
}
