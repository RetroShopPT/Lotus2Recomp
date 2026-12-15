import Foundation

// Host-only presentation options. No guest memory, clock or game simulation.
// Pixel values are encoded SDR (not a linear-light or HDR calibration).
struct DisplayTone: Codable, Equatable {
    var gain=1.0, contrast=1.0, saturation=1.0, gamma=1.0
    static let neutral=Self()
    private static func clamp(_ x:Double,_ lo:Double,_ hi:Double)->Double {
        x.isFinite ? min(hi,max(lo,x)):1
    }
    mutating func normalize(){
        gain=Self.clamp(gain,0.5,1.5);contrast=Self.clamp(contrast,0.5,1.5)
        saturation=Self.clamp(saturation,0,2);gamma=Self.clamp(gamma,0.5,2)
    }
    var shaderParameters:SIMD4<Float>{
        var v=self;v.normalize();return SIMD4(Float(v.gain),Float(v.contrast),Float(v.saturation),Float(v.gamma))
    }
    // Scalar reference for the Metal fragment, including neutral identity.
    func reference(_ rgb:SIMD3<Float>)->SIMD3<Float>{
        let p=shaderParameters
        if p==SIMD4<Float>(repeating:1){return rgb}
        let luminance=rgb.x*0.2126+rgb.y*0.7152+rgb.z*0.0722
        let c=SIMD3<Float>(repeating:luminance)+(rgb-SIMD3<Float>(repeating:luminance))*p.z
        let v=(c-SIMD3<Float>(repeating:0.5))*p.y+SIMD3<Float>(repeating:0.5)
        return SIMD3<Float>(pow(min(1,max(0,v.x*p.x)),1/p.w),pow(min(1,max(0,v.y*p.x)),1/p.w),pow(min(1,max(0,v.z*p.x)),1/p.w))
    }
}
// D4: spatial filters, independent of the guest clock and CRT overlay.
// IDs are stable. Legacy delegates to the original Soft Picture setting.
enum DisplayScaleFilter:Int,Codable,CaseIterable {
    case legacy=0,nearest,bilinear,bicubic,lanczos2,lanczos3
    var title:String {["Legacy (Soft Picture)","Nearest · Pixel Perfect","Bilinear","Bicubic · Catmull-Rom","Lanczos 2","Lanczos 3"][rawValue]}
    var key:String {["legacy","nearest","bilinear","bicubic","lanczos2","lanczos3"][rawValue]}
    var radius:Int {self == .lanczos3 ? 3:2}
    var isAdvanced:Bool {rawValue>=Self.bicubic.rawValue}
    // Fixed support is designed for magnification, not low-pass minification.
    // If either axis shrinks, explicitly fall back to the original linear sampler.
    func effective(sourceWidth:Int,sourceHeight:Int,viewport:DisplayViewport)->Self {
        if isAdvanced && (viewport.width+1e-8<Double(sourceWidth) || viewport.height+1e-8<Double(sourceHeight)){return .bilinear}
        return self
    }
    private static func sinc(_ x:Double)->Double {
        if abs(x)<1e-10{return 1}
        if x==x.rounded(){return 0}
        let t=Double.pi*x;return sin(t)/t
    }
    func weight(_ distance:Double)->Double {
        let x=abs(distance)
        switch self {
        case .bicubic:
            if x<1{return ((1.5*x-2.5)*x)*x+1}
            if x<2{return ((-0.5*x+2.5)*x-4)*x+2}
            return 0
        case .lanczos2,.lanczos3:
            let r=Double(radius);return x<r ? Self.sinc(x)*Self.sinc(x/r):0
        default:return max(0,1-x)
        }
    }
    // Portable CPU reference for GPU parity. Inputs are encoded SDR RGBA,
    // not linear-light HDR. Coordinates are normalized and clamped at edges.
    func reference(uv:SIMD2<Double>,width:Int,height:Int,softPicture:Bool=false,
                   optimized:Bool=false,read:(Int,Int)->SIMD4<Double>)->SIMD4<Double>? {
        guard (1...4096).contains(width),(1...4096).contains(height),uv.x.isFinite,uv.y.isFinite else{return nil}
        let u=min(1,max(0,uv.x)),v=min(1,max(0,uv.y))
        let f=self == .legacy ? (softPicture ? Self.bilinear:Self.nearest):self
        func pixel(_ x:Int,_ y:Int)->SIMD4<Double>{read(min(width-1,max(0,x)),min(height-1,max(0,y)))}
        if f == .nearest{return pixel(Int(floor(u*Double(width))),Int(floor(v*Double(height))))}
        let x=u*Double(width)-0.5,y=v*Double(height)-0.5
        let ix=Int(floor(x)),iy=Int(floor(y)),fx=x-Double(ix),fy=y-Double(iy)
        if f == .bilinear{
            let a=pixel(ix,iy)*(1-fx)+pixel(ix+1,iy)*fx
            let b=pixel(ix,iy+1)*(1-fx)+pixel(ix+1,iy+1)*fx
            return a*(1-fy)+b*fy
        }
        if optimized {
            let offsets=Array((1-f.radius)...f.radius)
            let wx=offsets.map{f.weight(Double($0)-fx)},wy=offsets.map{f.weight(Double($0)-fy)}
            let norm=wx.reduce(0,+)*wy.reduce(0,+)
            if abs(norm)<1e-8{return pixel(ix,iy)}
            var total=SIMD4<Double>.zero
            for j in offsets.indices where wy[j] != 0 {
                var row=SIMD4<Double>.zero
                for i in offsets.indices where wx[i] != 0{row += pixel(ix+offsets[i],iy+offsets[j])*wx[i]}
                total += row*wy[j]
            }
            let value=total/norm
            return SIMD4(min(1,max(0,value.x)),min(1,max(0,value.y)),min(1,max(0,value.z)),min(1,max(0,value.w)))
        }
        var total=SIMD4<Double>.zero, sum=0.0
        for j in (1-f.radius)...f.radius {for i in (1-f.radius)...f.radius {
            let k=f.weight(Double(i)-fx)*f.weight(Double(j)-fy)
            total += pixel(ix+i,iy+j)*k;sum+=k
        }}
        if abs(sum)<1e-8{return pixel(ix,iy)}
        let value=total/sum
        return SIMD4(min(1,max(0,value.x)),min(1,max(0,value.y)),min(1,max(0,value.z)),min(1,max(0,value.w)))
    }
}

// D16 uses source-pixel offsets and a time constant independent of output Hz.
// Canonical nil completely bypasses the new effects in old profiles.
struct CRTOptics: Codable, Equatable {
    var curvature=0.0, red=0.0, blue=0.0, halfLifeMS=0.0
    // D17 additions are optional for backwards-compatible D16 profile decoding.
    var halo:Double? = nil, glass:Double? = nil, beamShape:Double? = nil, maskSoftness:Double? = nil
    var canonical:Self? {
        func clamp(_ n:Double,_ lo:Double,_ hi:Double)->Double {n.isFinite ? min(hi,max(lo,n)):0}
        var clean=Self(curvature:clamp(curvature,0,1),red:clamp(red,-1.5,1.5),
                       blue:clamp(blue,-1.5,1.5),halfLifeMS:clamp(halfLifeMS,0,100))
        func optional(_ n:Double?)->Double? {
            let v=clamp(n ?? 0,0,1); return v>0 ? v:nil
        }
        clean.halo=optional(halo);clean.glass=optional(glass)
        clean.beamShape=optional(beamShape);clean.maskSoftness=optional(maskSoftness)
        return clean == Self() ? nil:clean
    }
    var shaderVector:SIMD4<Float> {
        guard let v=canonical else{return .zero}
        return SIMD4(Float(v.curvature)*0.16,Float(v.red),Float(v.blue),0)
    }
    var surfaceVector:SIMD4<Float> {
        guard let v=canonical else{return .zero}
        return SIMD4(Float(v.halo ?? 0),Float(v.glass ?? 0),Float(v.beamShape ?? 0),Float(v.maskSoftness ?? 0))
    }
    func remaining(after seconds:Double)->Float {
        guard let v=canonical,v.halfLifeMS>0,seconds.isFinite,seconds>0,seconds<0.5 else{return 0}
        return Float(exp2(-1000*seconds/v.halfLifeMS))
    }
}

struct DisplayEngineOptions: Codable, Equatable {
    var metalFXSpatial:Bool?
    var optics:CRTOptics?
    var scaleFilter=DisplayScaleFilter.legacy
    var integerScaling=false
    var exactTextureReuse=false
    var texturePool=false
    var neonCompare=false
    var adaptiveQuality=false
    var optimizedSampling=false
    var phosphorGlow=0.0
    // D7 output settings are host-only, applied on the next launch.
    var d7EDR=false
    var d7Bloom=0.0
    var d7Radius=2
    var d7Motion=false
    var d7Pacing=false
    var d8HalfBloom=false
    var d8ReuseScratch=false
    var d9AdaptiveBloom=false
    var d10RealtimeProtection=false
    var d12DirectEDR=false
    var queueDepth=2
    var adaptiveQueue=false
    var telemetry=false
    var vignette=0.0
    var cornerRadius=0.0
    var tone=DisplayTone.neutral
    static let standard=Self()
    mutating func normalize(){
        if metalFXSpatial != true {metalFXSpatial=nil}
        optics=optics?.canonical
        if !(1...2).contains(queueDepth){queueDepth=2};tone.normalize()
        vignette=vignette.isFinite ? min(1,max(0,vignette)):0
        cornerRadius=cornerRadius.isFinite ? min(0.25,max(0,cornerRadius)):0
        phosphorGlow=phosphorGlow.isFinite ? min(1,max(0,phosphorGlow)):0
        d7Bloom=d7Bloom.isFinite ? min(1,max(0,d7Bloom)):0
        d7Radius=min(4,max(1,d7Radius))
    }
    var edgeParameters:SIMD4<Float>{var v=self;v.normalize();return SIMD4(Float(v.vignette),Float(v.cornerRadius),v.optimizedSampling ? 1:0,Float(v.phosphorGlow))}
}
// Missing or malformed optional enhancement fields must not reset other
// game preferences. Keep valid values when adding future options.
extension DisplayTone {
    private enum CodingKeys:String,CodingKey{case gain,contrast,saturation,gamma}
    init(from decoder:Decoder)throws{
        self = .neutral
        guard let c=try? decoder.container(keyedBy:CodingKeys.self) else{return}
        gain=(try? c.decode(Double.self,forKey:.gain)) ?? 1
        contrast=(try? c.decode(Double.self,forKey:.contrast)) ?? 1
        saturation=(try? c.decode(Double.self,forKey:.saturation)) ?? 1
        gamma=(try? c.decode(Double.self,forKey:.gamma)) ?? 1
        normalize()
    }
}
extension DisplayEngineOptions {
    private enum CodingKeys:String,CodingKey{case metalFXSpatial,optics,integerScaling,exactTextureReuse,texturePool,neonCompare,adaptiveQuality,optimizedSampling,phosphorGlow,d7EDR,d7Bloom,d7Radius,d7Motion,d7Pacing,d8HalfBloom,d8ReuseScratch,d9AdaptiveBloom,d10RealtimeProtection,d12DirectEDR,queueDepth,adaptiveQueue,telemetry,tone,vignette,cornerRadius,scaleFilter}
    init(from decoder:Decoder)throws{
        self = .standard
        guard let c=try? decoder.container(keyedBy:CodingKeys.self) else{return}
        metalFXSpatial=(try? c.decode(Bool.self,forKey:.metalFXSpatial)) == true ? true:nil
        integerScaling=(try? c.decode(Bool.self,forKey:.integerScaling)) ?? false
        scaleFilter=(try? c.decode(DisplayScaleFilter.self,forKey:.scaleFilter)) ?? .legacy
        exactTextureReuse=(try? c.decode(Bool.self,forKey:.exactTextureReuse)) ?? false
        texturePool=(try? c.decode(Bool.self,forKey:.texturePool)) ?? false
        neonCompare=(try? c.decode(Bool.self,forKey:.neonCompare)) ?? false
        adaptiveQuality=(try? c.decode(Bool.self,forKey:.adaptiveQuality)) ?? false
        optimizedSampling=(try? c.decode(Bool.self,forKey:.optimizedSampling)) ?? false
        optics=(try? c.decode(CRTOptics.self,forKey:.optics))?.canonical
        phosphorGlow=(try? c.decode(Double.self,forKey:.phosphorGlow)) ?? 0
        d7EDR=(try? c.decode(Bool.self,forKey:.d7EDR)) ?? false
        d7Bloom=(try? c.decode(Double.self,forKey:.d7Bloom)) ?? 0
        d7Radius=(try? c.decode(Int.self,forKey:.d7Radius)) ?? 2
        d7Motion=(try? c.decode(Bool.self,forKey:.d7Motion)) ?? false
        d7Pacing=(try? c.decode(Bool.self,forKey:.d7Pacing)) ?? false
        d8HalfBloom=(try? c.decode(Bool.self,forKey:.d8HalfBloom)) ?? false
        d8ReuseScratch=(try? c.decode(Bool.self,forKey:.d8ReuseScratch)) ?? false
        d9AdaptiveBloom=(try? c.decode(Bool.self,forKey:.d9AdaptiveBloom)) ?? false
        d10RealtimeProtection=(try? c.decode(Bool.self,forKey:.d10RealtimeProtection)) ?? false
        d12DirectEDR=(try? c.decode(Bool.self,forKey:.d12DirectEDR)) ?? false
        queueDepth=(try? c.decode(Int.self,forKey:.queueDepth)) ?? 2
        adaptiveQueue=(try? c.decode(Bool.self,forKey:.adaptiveQueue)) ?? false
        telemetry=(try? c.decode(Bool.self,forKey:.telemetry)) ?? false
        vignette=(try? c.decode(Double.self,forKey:.vignette)) ?? 0
        cornerRadius=(try? c.decode(Double.self,forKey:.cornerRadius)) ?? 0
        tone=(try? c.decode(DisplayTone.self,forKey:.tone)) ?? .neutral
        normalize()
    }
}
struct DisplayViewport: Equatable {
    let x,y,width,height:Double
    // Non-nil for a successful integer fit. For 4:3 correction, only
    // vertical scale is integer; horizontal scale uses corrected aspect.
    let integerRows:Int?
    static func fit(width:Int,height:Int,sourceWidth:Int,sourceHeight:Int,aspect43:Bool,integer:Bool)->Self? {
        guard width>0,height>0,sourceWidth>0,sourceHeight>0,
              width<=32768,height<=32768,sourceWidth<=32768,sourceHeight<=32768 else{return nil}
        let aspect=aspect43 ? 4.0/3.0:Double(sourceWidth)/Double(sourceHeight)
        let vw=min(Double(width),Double(height)*aspect),vh=vw/aspect
        if integer {
            // A small epsilon avoids dropping a full scale step due to FP
            // representation of 4:3. Recheck the final rectangle against bounds.
            var rows=Int(floor(vh/Double(sourceHeight)+1e-10))
            while rows>=1 {
                let ih=Double(rows*sourceHeight)
                let iw=aspect43 ? (ih*aspect).rounded(.down):Double(rows*sourceWidth)
                if iw>=1,iw<=Double(width),ih<=Double(height){
                    return Self(x:floor((Double(width)-iw)/2),y:floor((Double(height)-ih)/2),width:iw,height:ih,integerRows:rows)
                }
                rows-=1
            }
        }
        // Preserve the exact existing viewport calculation on default or
        // undersized displays; no crop or forced stretch.
        return Self(x:(Double(width)-vw)/2,y:(Double(height)-vh)/2,width:vw,height:vh,integerRows:nil)
    }
    var shaderVector:SIMD4<Float>{SIMD4(Float(x),Float(y),Float(width),Float(height))}
}
// CPU-side exact repeat decision. System Data equality stays the default.
// The optional C path uses explicit ARM64 NEON when compiled for that ISA.
struct DisplayTextureHistory {
    private var bytes:Data?
    mutating func reset(){bytes=nil}
    static var neonAvailable:Bool {
        #if DISPLAY_NATIVE_COMPARE
        return display_equal_has_neon() != 0
        #else
        return false
        #endif
    }
    func canReuse(_ candidate:Data,enabled:Bool,neon:Bool=false)->Bool{
        guard enabled,let prior=bytes,prior.count==candidate.count else{return false}
        #if DISPLAY_NATIVE_COMPARE
        if neon && Self.neonAvailable{
            return prior.withUnsafeBytes{ (a:UnsafeRawBufferPointer) in
                candidate.withUnsafeBytes{ (b:UnsafeRawBufferPointer) in
                    display_equal_bytes(a.bindMemory(to:UInt8.self).baseAddress,b.bindMemory(to:UInt8.self).baseAddress,prior.count) != 0
                }
            }
        }
        #endif
        return prior==candidate
    }
    mutating func publish(_ data:Data,enabled:Bool){bytes=enabled ? data:nil}
}
struct DisplayEngineCounters {
    private(set) var allocations:UInt64=0,reused:UInt64=0,uploadedBytes:UInt64=0,backpressure:UInt64=0
    mutating func upload(bytes:Int,reused:Bool){
        if reused{self.reused &+= 1}else{allocations &+= 1;uploadedBytes &+= UInt64(max(0,bytes))}
    }
    mutating func queueFull(){backpressure &+= 1}
    var summary:String{"Uploads \(allocations) | Reuse \(reused) | Upload \(uploadedBytes/1024) KiB | Busy \(backpressure)"}
}

// Optional encoded-SDR output-space effects. Local coordinates in physical pixels.
// A rounded viewport is a presentation mask, never an alteration of guest raster.
struct DisplayEdgeFilter {
    static func factor(local:SIMD2<Float>,size:SIMD2<Float>,options:DisplayEngineOptions)->Float {
        guard size.x>0,size.y>0,size.x.isFinite,size.y.isFinite,local.x.isFinite,local.y.isFinite else{return 1}
        let p=options.edgeParameters
        if p.x==0 && p.y==0{return 1}
        let uv=local/size,n=uv*2-SIMD2<Float>(repeating:1)
        let shade=1-p.x*min(1,max(0,(n.x*n.x+n.y*n.y)*0.5))
        if p.y==0{return shade}
        let radius=p.y*min(size.x,size.y)
        let centered=local-size*0.5
        let q=SIMD2(abs(centered.x),abs(centered.y))-size*0.5+SIMD2<Float>(repeating:radius)
        let positive=SIMD2(max(q.x,0),max(q.y,0))
        let distance=sqrt(positive.x*positive.x+positive.y*positive.y)+min(max(q.x,q.y),0)-radius
        return shade*min(1,max(0,0.5-distance))
    }
}
// Completion telemetry is not scanout/input-to-photon timing. Only bounded,
// finite samples from the current presentation generation are accepted.
struct DisplayPacing {
    static let windowSize=30
    private(set) var depth=2
    private(set) var targetFPS=60
    private(set) var generation:UInt64=0
    private(set) var lastWallP90:Double?,lastGPUP90:Double?
    private var wall=[Double](),gpu=[Double](),pressure=false,quietWindows=0
    mutating func reset(fps:Int){
        targetFPS=(1...1000).contains(fps) ? fps:60;generation &+= 1
        depth=2;lastWallP90=nil;lastGPUP90=nil;wall.removeAll(keepingCapacity:true)
        gpu.removeAll(keepingCapacity:true);pressure=false;quietWindows=0
    }
    mutating func queueFull(){pressure=true;depth=2;quietWindows=0}
    private static func p90(_ samples:[Double])->Double?{
        guard !samples.isEmpty else{return nil}
        let sorted=samples.sorted();return sorted[(sorted.count*9+9)/10-1]
    }
    mutating func completed(wallSeconds:Double,gpuSeconds:Double?,ok:Bool,generation token:UInt64){
        guard token==generation else{return}
        guard ok,wallSeconds.isFinite,wallSeconds>=0,wallSeconds<=10 else{
            depth=2;quietWindows=0;pressure=true;return
        }
        wall.append(wallSeconds)
        if let g=gpuSeconds,g.isFinite,g>=0,g<=10{gpu.append(g)}
        guard wall.count==Self.windowSize else{return}
        lastWallP90=Self.p90(wall);lastGPUP90=Self.p90(gpu)
        let budget=1/Double(targetFPS),p90=lastWallP90 ?? budget
        // Hysteresis: three quiet windows before reducing queue depth;
        // restore depth two after any pressure or one expensive window.
        if pressure || p90>budget*0.85{depth=2;quietWindows=0}
        else if p90<=budget*0.60{quietWindows=min(3,quietWindows+1);if quietWindows==3{depth=1}}
        else{quietWindows=0}
        wall.removeAll(keepingCapacity:true);gpu.removeAll(keepingCapacity:true);pressure=false
    }
    var summary:String{
        let w=lastWallP90.map{String(format:"%.2f",$0*1000)} ?? "—"
        let g=lastGPUP90.map{String(format:"%.2f",$0*1000)} ?? "—"
        return "Completion p90 \(w) ms | GPU p90 \(g) ms"
    }
}

// RTG is a host surface contract, not an Amiga RTG register or mode driver.
// A fixed memory budget also protects callers from malformed mode descriptions.
struct RTGSurfaceLayout: Equatable {
    static let maxDimension=4096, maxBytes=64*1024*1024
    let width,height,rowBytes,byteCount:Int
    init?(width:Int,height:Int,rowBytes:Int?=nil){
        guard (1...Self.maxDimension).contains(width),(1...Self.maxDimension).contains(height) else{return nil}
        let tight=width*4,stride=rowBytes ?? tight
        guard stride>=tight,stride<=Self.maxBytes,(stride%4)==0 else{return nil}
        let (bytes,overflow)=stride.multipliedReportingOverflow(by:height)
        guard !overflow,bytes<=Self.maxBytes else{return nil}
        self.width=width;self.height=height;self.rowBytes=stride;byteCount=bytes
    }
    func accepts(_ data:Data)->Bool{data.count==byteCount}
    func viewport(targetWidth:Int,targetHeight:Int,profile:CRTProfile)->DisplayViewport?{
        guard RTGSurfaceLayout(width:targetWidth,height:targetHeight) != nil else{return nil}
        return DisplayViewport.fit(width:targetWidth,height:targetHeight,sourceWidth:width,sourceHeight:height,aspect43:profile.aspect43,integer:profile.integerScaling)
    }
}

// A profile changes appearance only. Never copy a CPU, guest timing, refresh,
// audio, interpolation, input, queue depth or diagnostic setting into a profile.
struct CRTProfile: Codable, Equatable {
    var metalFXSpatial:Bool?
    var mode=0,intensity=1.0,aspect43=false,softPicture=false,integerScaling=false
    var mask=1,maskStrength=0.55,maskPitch=0,maskCompensation=true
    var tone=DisplayTone.neutral,vignette=0.0,cornerRadius=0.0
    var scaleFilter:DisplayScaleFilter?
    var phosphorGlow:Double?
    var optics:CRTOptics?
    static let clean=Self()
    mutating func normalize(){
        if metalFXSpatial != true {metalFXSpatial=nil}
        optics=optics?.canonical
        if scaleFilter == .legacy{scaleFilter=nil}
        if let g=phosphorGlow{phosphorGlow=g.isFinite && g>0 ? min(1,g):nil}
        mode=(0...3).contains(mode) ? mode:0
        intensity=intensity.isFinite ? min(1,max(0,intensity)):1
        mask=CRTMask(rawValue:mask)==nil ? 1:mask
        maskStrength=maskStrength.isFinite ? min(1,max(0,maskStrength)):0.55
        maskPitch=(0...3).contains(maskPitch) ? maskPitch:0
        tone.normalize();vignette=vignette.isFinite ? min(1,max(0,vignette)):0
        cornerRadius=cornerRadius.isFinite ? min(0.25,max(0,cornerRadius)):0
    }
    var options:DisplayEngineOptions{var o=DisplayEngineOptions.standard;o.tone=tone;o.vignette=vignette;o.cornerRadius=cornerRadius;o.integerScaling=integerScaling;o.scaleFilter=scaleFilter ?? .legacy;o.phosphorGlow=phosphorGlow ?? 0;o.optics=optics;o.metalFXSpatial=metalFXSpatial;o.normalize();return o}

}
extension CRTProfile {
    private enum CodingKeys:String,CodingKey{case metalFXSpatial,optics,mode,intensity,aspect43,softPicture,integerScaling,mask,maskStrength,maskPitch,maskCompensation,tone,vignette,cornerRadius,scaleFilter,phosphorGlow}
    init(from decoder:Decoder)throws{
        let c=try decoder.container(keyedBy:CodingKeys.self)
        metalFXSpatial=(try? c.decode(Bool.self,forKey:.metalFXSpatial)) == true ? true:nil
        mode=try c.decode(Int.self,forKey:.mode);intensity=try c.decode(Double.self,forKey:.intensity)
        aspect43=try c.decode(Bool.self,forKey:.aspect43);softPicture=try c.decode(Bool.self,forKey:.softPicture)
        integerScaling=try c.decode(Bool.self,forKey:.integerScaling);mask=try c.decode(Int.self,forKey:.mask)
        maskStrength=try c.decode(Double.self,forKey:.maskStrength);maskPitch=try c.decode(Int.self,forKey:.maskPitch)
        maskCompensation=try c.decode(Bool.self,forKey:.maskCompensation);tone=try c.decode(DisplayTone.self,forKey:.tone)
        vignette=try c.decode(Double.self,forKey:.vignette);cornerRadius=try c.decode(Double.self,forKey:.cornerRadius)
        scaleFilter=try? c.decode(DisplayScaleFilter.self,forKey:.scaleFilter)
        optics=try? c.decode(CRTOptics.self,forKey:.optics)
        phosphorGlow=try? c.decode(Double.self,forKey:.phosphorGlow)
        normalize()
    }
}
struct CRTProfileLibrary: Codable, Equatable {
    struct Entry:Codable,Equatable {let name:String;let profile:CRTProfile}
    static let capacity=16
    private(set) var entries:[Entry]=[]
    init(){}
    static func validName(_ s:String)->String?{
        let n=s.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !n.isEmpty,n.utf8.count<=64,!n.unicodeScalars.contains(where:{CharacterSet.controlCharacters.contains($0)}) else{return nil}
        return n
    }
    private static func key(_ n:String)->String{n.precomposedStringWithCanonicalMapping.lowercased()}
    @discardableResult mutating func save(name:String,profile:CRTProfile,replace:Bool=false)->Bool{
        guard let n=Self.validName(name) else{return false}
        var p=profile;p.normalize()
        if let i=entries.firstIndex(where:{Self.key($0.name)==Self.key(n)}){
            guard replace else{return false};entries[i]=Entry(name:n,profile:p);return true
        }
        guard entries.count<Self.capacity else{return false};entries.append(Entry(name:n,profile:p));return true
    }
    @discardableResult mutating func remove(at i:Int)->Bool{guard entries.indices.contains(i) else{return false};entries.remove(at:i);return true}
    private enum CodingKeys:String,CodingKey{case entries}
    private struct Lossy:Decodable{let value:Entry?;init(from decoder:Decoder)throws{value=try? Entry(from:decoder)}}
    init(from decoder:Decoder)throws{
        self.init()
        guard let c=try? decoder.container(keyedBy:CodingKeys.self),var a=try? c.nestedUnkeyedContainer(forKey:.entries) else{return}
        // Bounded decode; bad entries and duplicate names do not erase good ones.
        for _ in 0..<Self.capacity where !a.isAtEnd {
            guard let item=try? a.decode(Lossy.self) else{break}
            if let e=item.value{_ = save(name:e.name,profile:e.profile)}
        }
    }
}

// D5: bounded idle/active resource cache. A lease is a lifetime token: the
// resource cannot return to the cache until the last owner releases the token.
// A GPU submission must retain the lease (not just the resource) to completion.
final class DisplayResourceLease<Resource> {
    let resource:Resource
    private let returned:((Resource)->Void)?
    init(_ resource:Resource,returned:((Resource)->Void)?=nil){self.resource=resource;self.returned=returned}
    deinit{returned?(resource)}
}
// Single-owner completion pin: release exactly once from the completion
// handler. If a command is discarded, ARC releases the pin and its leases.
final class DisplayCompletionPin<Resource> {
    private var leases:[DisplayResourceLease<Resource>]
    init(_ leases:[DisplayResourceLease<Resource>]){self.leases=leases}
    func release(){leases.removeAll()}
}
struct DisplayPoolStats:Equatable {
    var created:UInt64=0,hits:UInt64=0,bypasses:UInt64=0
    var active=0,idle=0,logicalBytes=0
    var summary:String{"Pool \(hits) hits / \(created) new | \(active) active / \(idle) idle | \(logicalBytes/1024) KiB logical | \(bypasses) bypass"}
}
// All bookkeeping is serialized, including returns from GPU completion
// threads. Limits cover tracked resources, not caller-owned fallback resources
// or actual driver memory overhead. No waiting for a GPU slot; exhaustion
// uses the old unpooled allocation path. Factory must not call this pool.
final class DisplayLeasePool<Key:Equatable,Resource> {
    private struct Entry{let key:Key,bytes:Int,resource:Resource}
    private let lock=NSLock(),limit:Int,budget:Int
    private var idle=[Entry](),stats=DisplayPoolStats(),enabled=false,generation:UInt64=0
    init(limit:Int,budget:Int){self.limit=max(0,limit);self.budget=max(0,budget)}
    var snapshot:DisplayPoolStats{lock.lock();defer{lock.unlock()};return stats}
    private func removeIdle(){for e in idle{stats.logicalBytes-=e.bytes};idle.removeAll();stats.idle=0}
    func setEnabled(_ value:Bool){
        lock.lock();defer{lock.unlock()}
        guard enabled != value else{return};enabled=value;generation &+= 1
        removeIdle()
    }
    func purgeIdle(){lock.lock();defer{lock.unlock()};removeIdle()}
    func checkout(key:Key,bytes:Int,allocate:()->Resource?)->DisplayResourceLease<Resource>?{
        guard bytes>0 else{return nil}
        lock.lock();defer{lock.unlock()}
        if enabled,let i=idle.firstIndex(where:{$0.key==key && $0.bytes==bytes}){
            let e=idle.remove(at:i);stats.idle-=1;stats.active+=1;stats.hits &+= 1
            return lease(e,generation:generation)
        }
        if enabled,limit>0,bytes<=budget{
            // Evict old idle entries only; never recycle active storage.
            while !idle.isEmpty && (stats.active+stats.idle>=limit || stats.logicalBytes>budget-bytes){
                let e=idle.removeFirst();stats.idle-=1;stats.logicalBytes-=e.bytes
            }
            if stats.active+stats.idle<limit && stats.logicalBytes<=budget-bytes{
                guard let r=allocate() else{return nil}
                stats.active+=1;stats.logicalBytes+=bytes;stats.created &+= 1
                return lease(Entry(key:key,bytes:bytes,resource:r),generation:generation)
            }
        }
        guard let r=allocate() else{return nil}
        stats.bypasses &+= 1
        return DisplayResourceLease(r)
    }
    private func lease(_ entry:Entry,generation token:UInt64)->DisplayResourceLease<Resource>{
        let key=entry.key,bytes=entry.bytes
        return DisplayResourceLease(entry.resource){[weak self] resource in
            guard let self=self else{return}
            self.lock.lock();defer{self.lock.unlock()}
            self.stats.active-=1
            if self.enabled && token==self.generation{
                self.idle.append(Entry(key:key,bytes:bytes,resource:resource));self.stats.idle+=1
            }else{self.stats.logicalBytes-=bytes}
        }
    }
}

// D6: opt-in spatial quality controller; never changes refresh, guest clock,
// CRT or user preference. Only valid GPU duration for the current tier counts.
struct DisplayAdaptiveQuality {
    struct Context:Equatable {
        let requested:DisplayScaleFilter
        let fps:Int
        let viewport:DisplayViewport
        let enabled:Bool
    }
    private(set) var context:Context?
    private(set) var effective:DisplayScaleFilter = .legacy
    private(set) var generation:UInt64=0
    private(set) var lastP50:Double?,lastP90:Double?,lastP99:Double?
    private var samples=[Double](),hot=0,quiet=0
    private var tiers:[DisplayScaleFilter] {
        guard let c=context else{return [.legacy]}
        guard c.enabled else{return [c.requested]}
        switch c.requested {
        case .lanczos3:return [.lanczos3,.lanczos2,.bicubic,.bilinear]
        case .lanczos2:return [.lanczos2,.bicubic,.bilinear]
        case .bicubic:return [.bicubic,.bilinear]
        default:return [c.requested]
        }
    }
    private var tier=0
    mutating func invalidate(){context=nil;generation &+= 1;tier=0;effective = .legacy;clearWindow()}
    private mutating func clearWindow(){samples.removeAll(keepingCapacity:true);hot=0;quiet=0;lastP50=nil;lastP90=nil;lastP99=nil}
    @discardableResult mutating func prepare(requested:DisplayScaleFilter,fps:Int,viewport:DisplayViewport,enabled:Bool)->DisplayScaleFilter {
        let c=Context(requested:requested,fps:(1...1000).contains(fps) ? fps:60,viewport:viewport,enabled:enabled)
        if context != c{context=c;generation &+= 1;tier=0;effective=requested;clearWindow()}
        return effective
    }
    mutating func completed(gpuSeconds:Double?,ok:Bool,generation token:UInt64){
        guard let c=context,c.enabled,c.requested.isAdvanced,token==generation else{return}
        // Missing timestamps are not evidence of a cheap frame. Drop partial
        // evidence and keep the selected tier, rather than inventing a speedup.
        guard ok,let g=gpuSeconds,g.isFinite,g>0,g<=10 else{clearWindow();return}
        samples.append(g);guard samples.count==30 else{return}
        let sorted=samples.sorted();samples.removeAll(keepingCapacity:true)
        lastP50=(sorted[14]+sorted[15])/2;lastP90=sorted[26];lastP99=sorted[29]
        let budget=1/Double(c.fps),p90=sorted[26]
        if p90>budget*0.85{hot+=1;quiet=0}
        else if p90<=budget*0.45{quiet+=1;hot=0}
        else{hot=0;quiet=0}
        let choices=tiers
        var next=tier
        if hot>=2 && tier+1<choices.count{next=tier+1}
        else if quiet>=8 && tier>0{next=tier-1}
        if next != tier{tier=next;effective=choices[tier];generation &+= 1;clearWindow()}
        else{hot=min(hot,2);quiet=min(quiet,8)}
    }
    var summary:String{
        func ms(_ v:Double?)->String{v.map{String(format:"%.2f",$0*1000)} ?? "—"}
        return "Quality \(effective.key) | GPU p50/p90/p99 \(ms(lastP50))/\(ms(lastP90))/\(ms(lastP99)) ms"
    }
}

// Four-tap, source-domain highlight halo, encoded SDR only. Alpha remains
// unchanged. This is a local phosphor approximation, not physical HDR bloom.
struct DisplayPhosphorGlow {
    static func reference(_ raw:SIMD4<Double>,neighbors:[SIMD3<Double>],strength:Double)->SIMD4<Double>{
        guard strength.isFinite,strength>0,neighbors.count==4 else{return raw}
        let s=min(1,strength)
        var halo=SIMD3<Double>.zero
        for c in neighbors{for k in 0..<3{halo[k]+=max(0,c[k]-0.5)}}
        var out=raw
        for k in 0..<3{out[k]=min(1,max(0,raw[k]+s*halo[k]*0.25))}
        return out
    }
}
