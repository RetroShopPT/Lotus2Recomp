import Cocoa

// This adapter is the only place that converts an IE17 picture proposal
// into the renderer's native options. A fresh baseline drops stale HDR/bloom.
extension InterfaceDisplayPlan {
    func applying(to current: AmigaGameConfiguration) -> AmigaGameConfiguration {
        var v = current
        var o = DisplayEngineOptions.standard
        o.exactTextureReuse = exactTextureReuse
        o.texturePool = texturePool
        o.d8ReuseScratch = true
        o.d10RealtimeProtection = realtimeProtection
        v.aspect43 = true
        v.presentationFPS = automaticRefresh ? 0 : 60
        v.promotionEnhanced = automaticRefresh
        v.softPicture = false
        v.smoothMotion = smoothMotion
        v.maskPitch = 0
        v.maskCompensation = true
        v.displayMode = (mask == .off ? CRTMode.pixel : CRTMode.monitor).rawValue
        v.intensity = intensity
        v.maskStrength = maskStrength
        switch mask {
        case .off: v.shadowMask = CRTMask.off.rawValue
        case .fine: v.shadowMask = CRTMask.fine.rawValue
        case .fineSlot: v.shadowMask = CRTMask.fineSlot.rawValue
        }
        switch filter {
        case .nearest: o.scaleFilter = .nearest
        case .bilinear: o.scaleFilter = .bilinear
        case .bicubic: o.scaleFilter = .bicubic
        }
        o.phosphorGlow = glow
        o.integerScaling = integerScaling
        o.neonCompare = neonCompare
        o.adaptiveQueue = adaptiveQueue
        o.d7Bloom = bloom
        if preset == .enhancedCRT {
            o.adaptiveQuality = true
            o.optimizedSampling = true
            o.d8HalfBloom = true
            o.d7Motion = true
        }
        v.displayEngine = o
        v.normalize()
        return v
    }
}

extension InterfaceSetupHost {
    var summary: String {
        "\(metalDevice)  •  \(cap) Hz  •  " + (neon ? "ARM64 NEON" : "Standard comparison")
    }
}

extension InterfaceSetupPreset {
    func applying(to current: AmigaGameConfiguration, host: InterfaceSetupHost = .fallback,
                  interpolate: Bool = false) -> AmigaGameConfiguration {
        plan(host: host, interpolate: interpolate).applying(to: current)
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
                let host=InterfaceSetupHost(metalDevice:"Test",maximumFPS:hz,neon:neon)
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
