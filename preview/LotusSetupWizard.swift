import Cocoa

// Use the game's actual display and renderer, even if the Studio is on a
// different monitor. Auto follows display changes after applying the profile.
struct LotusSetupHost {
    let metalDevice:String
    let maximumFPS:Int
    let neon:Bool
    var cap:Int { maximumFPS > 0 ? maximumFPS : 60 }
    static let fallback=Self(metalDevice:"Metal",maximumFPS:60,neon:false)
    var summary:String {
        "\(metalDevice)  •  \(cap) Hz  •  " + (neon ? "ARM64 NEON" : "Standard comparison")
    }
}

// Visual presets never set a CPU, guest clock, controller or audio preference.
enum LotusSetupPreset: Int, CaseIterable {
    case performance, balanced, authenticCRT, enhancedCRT, maxPerformance
    var title:String {
        switch self{
        case .performance:return "Optimal Performance"
        case .maxPerformance:return "Max Performance"
        case .balanced:return "Balanced (Recommended)"
        case .authenticCRT:return "Authentic CRT"
        case .enhancedCRT:return "Enhanced CRT"
        }
    }
    var detail:String {
        switch self{
        case .maxPerformance:return "Auto refresh • Pixel Perfect • Metal texture reuse • Adaptive queue • Realtime Protection. No CRT mask or bloom."
        case .performance:return "60 FPS presentation • Pixel Perfect • Nearest • No mask, bloom or interpolation. Low rendering overhead."
        case .balanced:return "60 FPS presentation • Classic monitor • Bilinear • Subtle PVM grille. Moderate rendering overhead."
        case .authenticCRT:return "60 FPS presentation • 4:3 classic monitor • Fine Slot mask • Original motion. Restrained phosphor styling."
        case .enhancedCRT:return "Auto presentation • 4:3 classic monitor • Bicubic • Fine Slot mask • Optional half-resolution bloom and Smooth Motion on restart."
        }
    }
    func applying(to current:AmigaGameConfiguration,host:LotusSetupHost = .fallback,interpolate:Bool=false)->AmigaGameConfiguration{
        var v=current
        // Explicit visual baseline prevents old HDR/bloom/quality settings
        // from leaking into the performance preset.
        var o=DisplayEngineOptions.standard
        o.exactTextureReuse=true;o.texturePool=true
        o.d8ReuseScratch=true;o.d10RealtimeProtection=true
        v.aspect43=true;v.presentationFPS=60
        v.promotionEnhanced=false;v.softPicture=false;v.smoothMotion=false
        v.maskPitch=0;v.maskCompensation=true
        switch self{
        case .performance,.maxPerformance:
            v.displayMode=CRTMode.pixel.rawValue;v.intensity=0
            v.shadowMask=CRTMask.off.rawValue;v.maskStrength=0
            o.scaleFilter = .nearest
            if self == .maxPerformance {
                v.presentationFPS=0
                v.promotionEnhanced=true
                v.smoothMotion=interpolate && host.cap > 60
                o.neonCompare=host.neon
                o.adaptiveQueue=true
            }
        case .balanced:
            v.displayMode=CRTMode.monitor.rawValue;v.intensity=0.45
            v.shadowMask=CRTMask.fine.rawValue;v.maskStrength=0.25
            o.scaleFilter = .bilinear
        case .authenticCRT:
            v.displayMode=CRTMode.monitor.rawValue;v.intensity=0.7
            v.shadowMask=CRTMask.fineSlot.rawValue;v.maskStrength=0.45
            o.scaleFilter = .bilinear;o.phosphorGlow=0.10
            o.integerScaling=true
        case .enhancedCRT:
            v.displayMode=CRTMode.monitor.rawValue;v.intensity=0.7
            v.shadowMask=CRTMask.fineSlot.rawValue;v.maskStrength=0.4
            o.scaleFilter = .bicubic;o.phosphorGlow=0.15
            o.adaptiveQuality=true;o.optimizedSampling=true
            o.d7Bloom=0.18;o.d8HalfBloom=true;o.d7Motion=true
            v.presentationFPS=0;v.promotionEnhanced=true;v.smoothMotion=true
        }
        v.displayEngine=o;v.normalize();return v
    }
    static func selfTest(){
        var original=AmigaGameConfiguration()
        original.engine = .musashi;original.selectVideo(.ntsc)
        original.volume=0.74;original.muted=true;original.classicHID=true
        original.swapPorts=true;original.fireButton=4
        var dirty=DisplayEngineOptions.standard;dirty.d7EDR=true;dirty.d7Bloom=1
        dirty.d12DirectEDR=true;dirty.scaleFilter = .lanczos3
        original.displayEngine=dirty
        for p in allCases{
            let result=p.applying(to:original)
            precondition(result.engine==original.engine && result.video==original.video)
            precondition(result.volume==original.volume && result.muted==original.muted && result.classicHID==original.classicHID && result.swapPorts==original.swapPorts && result.fireButton==original.fireButton)
            precondition(result.crtProfiles==original.crtProfiles)
            precondition(result.aspect43 && !result.displayOptions.d7EDR && !result.displayOptions.d12DirectEDR)
            precondition(result.displayOptions.d10RealtimeProtection && result.displayOptions.texturePool)
            precondition(p.applying(to:result)==result)
        }
        let fast=performance.applying(to:original)
        precondition(fast.selectedMask == .off && fast.displayOptions.d7Bloom==0 && !fast.motionEnabled && fast.fpsLimit==60)
        let crt=authenticCRT.applying(to:original)
        precondition(crt.selectedMask == .fineSlot && crt.displayOptions.integerScaling && !crt.motionEnabled)
        let enhanced=enhancedCRT.applying(to:original)
        precondition(enhanced.displayOptions.d8HalfBloom && enhanced.motionEnabled && enhanced.fpsLimit==0)
        for hz in [0,50,60,90,120,144,165,240] {
            for neon in [false,true] {
                let host=LotusSetupHost(metalDevice:"Test",maximumFPS:hz,neon:neon)
                for motion in [false,true] {
                    let r=maxPerformance.applying(to:original,host:host,interpolate:motion)
                    precondition(r.presentationFPS==0 && r.promotionEnabled && r.preferredFPS(screenMaximum:hz)==host.cap)
                    precondition(r.preferredFPS(screenMaximum:hz,activeVideo:.enhanced)==host.cap)
                    precondition(r.motionEnabled == (motion && hz>60))
                    precondition(r.displayOptions.neonCompare==neon && r.displayOptions.adaptiveQueue)
                    precondition(r.displayOptions.exactTextureReuse && r.displayOptions.texturePool)
                    precondition(r.selectedMask == .off && r.displayOptions.d7Bloom==0 && r.displayOptions.scaleFilter == .nearest)
                    precondition(r.engine==original.engine && r.video==original.video && r.volume==original.volume && r.muted==original.muted)
                    precondition(maxPerformance.applying(to:r,host:host,interpolate:motion)==r)
                }
            }
        }
        print("PASS: five Setup Wizard profiles, 32 Max Performance cases, CPU, timing, audio and input preservation")
    }
}

// Native single-sheet wizard: select a goal, review actual proposed values,
// apply or cancel. The existing Studio owns pause and the settings lifecycle.
final class LotusSetupWizardView:NSView {
    private let picker=NSPopUpButton(frame:.zero,pullsDown:false)
    private let summary=NSTextField(wrappingLabelWithString:"")
    private let hardware=NSTextField(labelWithString:"")
    private let motion=NSButton(checkboxWithTitle:"Smooth Motion on high-refresh displays",target:nil,action:nil)
    private var host=LotusSetupHost.fallback
    func configure(_ host:LotusSetupHost, selected:LotusSetupPreset){
        self.host=host
        hardware.stringValue=host.summary
        picker.selectItem(at:selected.rawValue)
        motion.state = .off
        refresh()
    }
    func proposal(for value:AmigaGameConfiguration)->AmigaGameConfiguration{
        selection.applying(to:value,host:host,interpolate:motion.state == .on)
    }
    var selection:LotusSetupPreset{LotusSetupPreset(rawValue:picker.indexOfSelectedItem) ?? .balanced}
    override init(frame:NSRect){
        super.init(frame:frame)
        picker.addItems(withTitles:LotusSetupPreset.allCases.map(\.title))
        picker.selectItem(at:LotusSetupPreset.balanced.rawValue)
        picker.target=self;picker.action=#selector(refresh)
        picker.setAccessibilityLabel("Setup profile")
        summary.maximumNumberOfLines=0;summary.font=NSFont.systemFont(ofSize:13)
        let label=NSTextField(labelWithString:"CHOOSE YOUR VISUAL PROFILE")
        label.font=NSFont.monospacedSystemFont(ofSize:13,weight:.semibold)
        hardware.textColor = .systemTeal
        hardware.font=NSFont.monospacedSystemFont(ofSize:12,weight:.semibold)
        hardware.lineBreakMode = .byTruncatingMiddle
        let advice=NSTextField(wrappingLabelWithString:"CPU, game timing, audio, controllers and saved profiles stay unchanged. Restart to finish applying advanced output settings. Refresh targets are display requests.")
        advice.font=NSFont.systemFont(ofSize:12);advice.textColor = .secondaryLabelColor
        advice.maximumNumberOfLines=0
        let stack=NSStackView(views:[label,picker,hardware,summary,motion,advice])
        stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=12
        stack.translatesAutoresizingMaskIntoConstraints=false;addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:leadingAnchor),stack.trailingAnchor.constraint(equalTo:trailingAnchor),stack.topAnchor.constraint(equalTo:topAnchor),stack.bottomAnchor.constraint(lessThanOrEqualTo:bottomAnchor),
            hardware.widthAnchor.constraint(equalTo:stack.widthAnchor),picker.widthAnchor.constraint(equalTo:stack.widthAnchor),summary.widthAnchor.constraint(equalTo:stack.widthAnchor),advice.widthAnchor.constraint(equalTo:stack.widthAnchor)])
        refresh()
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    @objc private func refresh(){
        let maxMode=selection == .maxPerformance
        summary.stringValue=selection.detail
        hardware.isHidden = !maxMode
        motion.isHidden = !maxMode || host.cap<=60
        motion.toolTip="Add interpolated frames at the cost of extra GPU work. Leave off for minimum processing."
    }
    static func selfTest(){
        let view=LotusSetupWizardView(frame:NSRect(x:0,y:0,width:440,height:225))
        precondition(view.selection == .balanced)
        for preset in LotusSetupPreset.allCases{
            view.picker.selectItem(at:preset.rawValue);view.refresh()
            precondition(view.selection==preset && view.summary.stringValue==preset.detail)
        }
        view.configure(.init(metalDevice:"M1 Pro",maximumFPS:120,neon:true),selected:.maxPerformance)
        precondition(view.selection == .maxPerformance && !view.motion.isHidden && view.hardware.stringValue.contains("120 Hz"))
        view.motion.state = .on
        precondition(view.proposal(for:AmigaGameConfiguration()).motionEnabled)
        view.configure(.fallback,selected:.maxPerformance)
        precondition(view.motion.isHidden && !view.proposal(for:AmigaGameConfiguration()).motionEnabled)
        print("PASS: native Setup Wizard picker, direct Max entry, screen review and motion opt-in")
    }
}
