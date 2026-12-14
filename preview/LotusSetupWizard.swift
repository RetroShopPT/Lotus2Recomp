import Cocoa

// Deterministic host-only starting profiles. No benchmark or hardware
// identification claim. Keep all other preferences, including named CRT
// profiles, CPU, guest timing, volume and controller configuration.
enum LotusSetupPreset: Int, CaseIterable {
    case performance, balanced, authenticCRT, enhancedCRT
    var title:String {
        switch self{
        case .performance:return "Optimal Performance"
        case .balanced:return "Balanced (Recommended)"
        case .authenticCRT:return "Authentic CRT"
        case .enhancedCRT:return "Enhanced CRT"
        }
    }
    var detail:String {
        switch self{
        case .performance:return "60 FPS presentation • Pixel Perfect • Nearest • No mask, bloom or interpolation. Low rendering overhead."
        case .balanced:return "60 FPS presentation • Classic monitor • Bilinear • Subtle PVM grille. Moderate rendering overhead."
        case .authenticCRT:return "60 FPS presentation • 4:3 classic monitor • Fine Slot mask • Original motion. Restrained phosphor styling."
        case .enhancedCRT:return "Auto presentation • 4:3 classic monitor • Bicubic • Fine Slot mask • Optional half-resolution bloom and Smooth Motion on restart."
        }
    }
    func applying(to current:AmigaGameConfiguration)->AmigaGameConfiguration{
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
        case .performance:
            v.displayMode=CRTMode.pixel.rawValue;v.intensity=0
            v.shadowMask=CRTMask.off.rawValue;v.maskStrength=0
            o.scaleFilter = .nearest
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
        print("PASS: Setup Wizard four deterministic host presets, visual baseline, idempotence and CPU/timing/audio/controller/profile preservation")
    }
}

// Native single-sheet wizard: select a goal, review actual proposed values,
// apply or cancel. The existing Studio owns pause and the settings lifecycle.
final class LotusSetupWizardView:NSView {
    private let picker=NSPopUpButton(frame:.zero,pullsDown:false)
    private let summary=NSTextField(wrappingLabelWithString:"")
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
        let advice=NSTextField(wrappingLabelWithString:"CPU, Amiga timing, audio, controllers and saved profiles stay unchanged. Advanced D7–D12 options apply after restart. These are starting profiles, not measured performance guarantees.")
        advice.font=NSFont.systemFont(ofSize:12);advice.textColor = .secondaryLabelColor
        advice.maximumNumberOfLines=0
        let stack=NSStackView(views:[label,picker,summary,advice])
        stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=12
        stack.translatesAutoresizingMaskIntoConstraints=false;addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:leadingAnchor),stack.trailingAnchor.constraint(equalTo:trailingAnchor),stack.topAnchor.constraint(equalTo:topAnchor),stack.bottomAnchor.constraint(lessThanOrEqualTo:bottomAnchor),
            picker.widthAnchor.constraint(equalTo:stack.widthAnchor),summary.widthAnchor.constraint(equalTo:stack.widthAnchor),advice.widthAnchor.constraint(equalTo:stack.widthAnchor)])
        refresh()
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    @objc private func refresh(){summary.stringValue=selection.detail}
    static func selfTest(){
        let view=LotusSetupWizardView(frame:NSRect(x:0,y:0,width:440,height:225))
        precondition(view.selection == .balanced)
        for preset in LotusSetupPreset.allCases{
            view.picker.selectItem(at:preset.rawValue);view.refresh()
            precondition(view.selection==preset && view.summary.stringValue==preset.detail)
        }
        print("PASS: native Setup Wizard profile picker and live review")
    }
}
