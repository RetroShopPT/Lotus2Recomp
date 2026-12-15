import Cocoa
import Metal
import MetalFX

// Original calibration signals, generated once. No game frames or screen capture.
enum StudioSignal: Int, CaseIterable {
    case horizon, chart, sweep
    static let width = 256, height = 160
    private static let signals = allCases.map { $0.generate() }
    var pixels: Data { Self.signals[rawValue] }

    // A looping vector trace and three traveling patches. Each source frame
    // is independent. All trails in the preview come from the Metal history.
    private static let grid:Data = {
        var bytes=Data(count:width*height*4)
        bytes.withUnsafeMutableBytes { raw in
            let p=raw.bindMemory(to:UInt8.self)
            for y in 0..<height {for x in 0..<width {
                let i=4*(y*width+x)
                let cross=(x%16==0 && y%16==0)
                let edge=(x==8 || x==247 || y==8 || y==151) && (8...247).contains(x) && (8...151).contains(y)
                let line=(x%16==0 || y%16==0)
                let level:UInt8=edge ? 68:(cross ? 45:line ? 20:6)
                p[i]=level/2;p[i+1]=level;p[i+2]=level+16;p[i+3]=255
                if (104...107).contains(y) && (16...239).contains(x) {
                    let step=UInt8((x-16)*255/223)
                    p[i]=step;p[i+1]=step;p[i+2]=step
                }
            }}
        }
        return bytes
    }()
    static func motion(at time:Double)->Data {
        var bytes=grid
        let cycle=2*Double.pi*(time.truncatingRemainder(dividingBy:4)/4)
        bytes.withUnsafeMutableBytes { raw in
            let p=raw.bindMemory(to:UInt8.self)
            func point(_ x:Int,_ y:Int,_ rgb:(UInt8,UInt8,UInt8)) {
                guard x>=0,x<width,y>=0,y<height else{return}
                let i=(y*width+x)*4
                p[i]=max(p[i],rgb.0);p[i+1]=max(p[i+1],rgb.1);p[i+2]=max(p[i+2],rgb.2)
            }
            let colors:[(UInt8,UInt8,UInt8)]=[(65,230,255),(255,67,179),(246,205,81)]
            for lane in 0..<3 {
                let phase=cycle*Double(lane+1)+Double(lane)*2.1
                let color=colors[lane]
                let cx=128+Int(103*sin(phase)), cy=116+lane*12
                for d in -3...3 {
                    for j in -2...2 {point(cx+d,cy+j,color)}
                    point(128+d,cy,(42,70,100))
                }
            }
            // Rotating Lissajous trace sampled at subpixel spacing.
            for j in 0..<580 {
                let u=2.0*Double.pi*Double(j)/580
                let x=128+Int((91*sin(u+cycle)).rounded())
                let y=59+Int((38*sin(2*u-cycle)).rounded())
                let c=colors[(j/145)%3]
                point(x,y,c);point(x,y+1,c)
            }
            for i in 0..<8 {
                let t=cycle+Double(i)*Double.pi/4
                let x=128+Int(104*cos(t)),y=58+Int(41*sin(t))
                for dy in -2...2 {for dx in -2...2 where dx*dx+dy*dy<=5 {point(x+dx,y+dy,(255,255,255))}}
            }
        }
        return bytes
    }

    private func generate() -> Data {
        if self == .sweep {return Self.motion(at:0)}
        let w = Self.width, h = Self.height
        var rgba = [UInt8](repeating: 255, count: w*h*4)
        func pixel(_ x: Int, _ y: Int, _ rgb: Int) {
            guard (0..<w).contains(x), (0..<h).contains(y) else { return }
            let i = (y*w+x)*4
            rgba[i] = UInt8((rgb >> 16) & 255)
            rgba[i+1] = UInt8((rgb >> 8) & 255)
            rgba[i+2] = UInt8(rgb & 255)
        }
        func blend(_ a: Int, _ b: Int, _ t: Double) -> Int {
            let v = min(1,max(0,t))
            var color = 0
            for shift in [0,8,16] {
                let left = Double((a >> shift) & 255)
                let right = Double((b >> shift) & 255)
                color |= Int(left + (right-left)*v) << shift
            }
            return color
        }
        if self == .chart {
            let colors = [0xffffff,0xffff00,0x00ffff,0x00ff00,0xff00ff,0xff0000,0x0000ff,0x121212]
            for y in 0..<h {
                for x in 0..<w {
                    var color = colors[x/32]
                    if y >= 54 { color = x*0x010101 }
                    if y >= 84 {
                        let step = 1 << (x/64)
                        color = ((x/step + y/step) & 1) == 0 ? 0xeeeeee : 0x121212
                    }
                    if y >= 128 { color = (x/16)*17*0x010101 }
                    let radius = hypot(Double(x-128),Double(y-80))
                    if abs(radius-69)<0.6 || x%32==0 || y%32==0 { color ^= 0xffffff }
                    if x==0 || y==0 || x==w-1 || y==h-1 { color=0xff4b8f }
                    pixel(x,y,color)
                }
            }
            return Data(rgba)
        }
        // Sunset, distant ridges, water reflections and a perspective test grid.
        var seed: UInt32 = 404
        func rand(_ n:Int) -> Int {
            seed = seed &* 1664525 &+ 1013904223
            return Int(seed >> 8) % n
        }
        for y in 0..<h {
            let color: Int
            if y < 46 { color=blend(0x0b0b32,0x56206d,Double(y)/46) }
            else if y < 90 { color=blend(0x56206d,0xff467d,Double(y-46)/44) }
            else if y < 111 { color=blend(0x346aca,0x161340,Double(y-90)/21) }
            else { color=blend(0x1e1b4f,0x070b21,Double(y-111)/49) }
            for x in 0..<w { pixel(x,y,color) }
        }
        for i in 0..<140 {
            let x=rand(w), y=rand(63)
            pixel(x,y,rand(3)==0 ? 0xffeded : 0x9684da)
            if i%16==0 {
                for d in [-1,1] { pixel(x+d,y,0x9888fc); pixel(x,y+d,0x9888fc) }
            }
        }
        for y in 23...90 {
            if y>54 && (y-55)%6 < 1+(y-55)/15 { continue }
            let dx=Int(sqrt(Double(38*38-(y-61)*(y-61))))
            for x in (132-dx)...(132+dx) {
                pixel(x,y,blend(0xffed94,0xff3976,Double(y-23)/60))
            }
        }
        for j in 0...2 {
            var top=68+j*5
            for x in 0..<w {
                let dx=abs(x-132)
                let floor=87-min(34,dx/3)+j*6
                top=max(floor-9,min(floor+10,top+rand(5)-2))
                if top<91 {
                    for y in top...90 {
                        pixel(x,y,[0x733495,0x3c256d,0x191844][j])
                    }
                    pixel(x,top,[0xde4a9a,0x8550da,0x3a49b3][j])
                }
            }
        }
        for y in 91..<111 {
            for _ in 0..<25 {
                let x=rand(w), len=rand(10)
                let color = abs(x-132)<42-rand(23) ? 0xff709b : 0x4276c9
                for n in 0...len { pixel(x+n,y,color) }
            }
        }
        for y in 111..<h {
            let z=Double(y-100)
            for x in 0..<w {
                let line=Double(x-128)/(z*0.91)
                if abs(line-line.rounded())*z < 0.53 || [111,114,118,124,134,151].contains(y) {
                    pixel(x,y,blend(0x4863dc,0xfa3ba3,Double(y-111)/47))
                }
            }
        }
        for (x,y,lean) in [(33,39,1),(57,63,-1),(223,50,-1),(245,74,1)] {
            let height=115-y
            for dy in 0...height {
                let u=Double(dy)/Double(height)
                let center=x-Int(9*sin(u*2))*lean
                for d in -1...1+Int(u*2) { pixel(center+d,y+dy,0x0b0a23) }
            }
            for side in [-1,1] {
                for b in 0..<4 {
                    let length=(22+b*3)*height/72
                    for i in 0...length {
                        let t=Double(i)/Double(length)
                        let pos=x+side*i
                        let row=y+Int(t*(Double(b*10-21)+t*18)-8*sin(t*3))
                        let leaf=Int(5*sin(t*3.1))+rand(3)
                        for j in 0...leaf where i%3 != 1 || j<2 { pixel(pos-side*j/3,row+j,0x0c0924) }
                    }
                }
            }
        }
        return Data(rgba)
    }
}

// Generic display families, with independent optical and mask controls.
// No measurement of a specific manufacturer or tube is implied.
enum StudioMonitor: Int, CaseIterable {
    case broadcast, home, television, arcade, vga, longGlow
    var name:String {["Broadcast","Home RGB","Triad TV","Arcade","VGA","Long glow"][rawValue]}
    var details:String {[
        "Fine vertical grille, very little curvature and a short decay.",
        "A warm beige RGB monitor with a lightly bowed slot mask.",
        "Rounded corners, a staggered triad and wider color separation.",
        "Cabinet glass, pronounced scanlines and a coarse aperture.",
        "Flat screen, fine mask and well-aligned color channels.",
        "A long visible trail for comparing fast moving highlights."
    ][rawValue]}
    var casing:Int {[0x465269,0xd5cbb0,0x96654b,0x474071,0xa9b8bb,0x226361][rawValue]}
    func applying(to base:CRTProfile)->CRTProfile {
        let v:[(CRTMode,CRTMask,Double,Double,Double,Double,Double,Double)]=[
            (.monitor,.fine,0.46,0.39,0.10, 0.00, 0.00, 5),
            (.monitor,.rgbSlot,0.58,0.49,0.37, 0.20,-0.15,13),
            (.monitor,.delta,0.62,0.64,0.90, 0.60,-0.50,32),
            (.arcade,.arcade,0.94,0.61,0.73,-0.35, 0.40,19),
            (.monitor,.fineSlot,0.27,0.28,0.00, 0.00, 0.00, 0),
            (.scanlines,.roundDot,0.79,0.46,0.48,-0.25, 0.25,85)]
        let (mode,mask,beam,strength,bend,r,b,life)=v[rawValue]
        var p=base
        p.mode=mode.rawValue;p.mask=mask.rawValue;p.intensity=beam;p.maskStrength=strength
        p.maskPitch=1;p.maskCompensation=true
        p.optics=CRTOptics(curvature:bend,red:r,blue:b,halfLifeMS:life).canonical
        return p
    }
}

enum StudioLook: Int, CaseIterable {
    case clean, scan, grille, slot, dots, mono
    var name: String { ["Pixel","Scanlines","Grille","Slots","Dots","Mono"][rawValue] }
    func applying(to base: CRTProfile) -> CRTProfile {
        let values: [(CRTMode,CRTMask,Double,Double)] = [
            (.pixel,.off,0,0), (.scanlines,.off,1,0), (.monitor,.fine,0.46,0.38),
            (.arcade,.rgbSlot,0.88,0.65), (.monitor,.roundDot,0.56,0.68), (.pixel,.horizontal,0,0.54)
        ]
        let (mode,mask,beam,strength)=values[rawValue]
        var p=base
        p.mode=mode.rawValue; p.mask=mask.rawValue
        p.intensity=beam; p.maskStrength=strength
        p.maskPitch=1; p.maskCompensation=true;p.optics=nil
        return p
    }
}

// One serial preview worker per sheet. Independent textures and queues keep
// the game presenter and its timing, motion and epoch history untouched.
final class StudioRenderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let presenter: RTGPresenter
    private var sources = [StudioSignal: MTLTexture]()
    private var scaler: MTLFXSpatialScaler?
    private var scalerSize: SIMD4<Int>?
    private var scalerOutput: MTLTexture?
    private let left=CRTPhosphor(),right=CRTPhosphor()
    private var lastMotion:(CRTProfile,CRTProfile)?
    private var lastTime:Double?
    private var galleryIcons:[CGImage]?
    func gallery() throws->[CGImage] {
        if let icons=galleryIcons {return icons}
        let icons=try StudioMonitor.allCases.map { monitor in
            try render(.horizon,scale:1,profile:monitor.applying(to:.clean),metalFX:false)
        }
        galleryIcons=icons
        return icons
    }
    private var previous: (StudioSignal,Int,CRTProfile,CGImage)?

    init() throws {
        guard let d=MTLCreateSystemDefaultDevice(), let q=d.makeCommandQueue() else { throw PreviewError.metal }
        device=d; queue=q
        presenter=try RTGPresenter(device:d)
        guard let layout=RTGSurfaceLayout(width:StudioSignal.width,height:StudioSignal.height) else { throw PreviewError.texture }
        for s in StudioSignal.allCases { sources[s]=try presenter.upload(s.pixels,layout:layout) }
    }
    #if STUDIO_TEST
    var testSpatialFrames:Int{presenter.spatial.encoded}
    var testSpatialPool:DisplayPoolStats{presenter.spatial.stats}
    func testTexture(_ bytes:Data,layout:RTGSurfaceLayout)throws->MTLTexture{
        try presenter.upload(bytes,layout:layout)
    }
    func solid(_ layout:RTGSurfaceLayout,level:UInt8)throws->MTLTexture{
        var data=Data(repeating:level,count:layout.width*layout.height*4)
        for i in stride(from:3,to:data.count,by:4){data[i]=255}
        return try testTexture(data,layout:layout)
    }
    #endif
    func pair(_ signal: StudioSignal, scale: Int, original: CRTProfile, draft: CRTProfile,
              metalFX: Bool,time:Double?=nil) throws -> (CGImage,CGImage) {
        if signal == .sweep,let t=time,t.isFinite {
            guard let layout=RTGSurfaceLayout(width:StudioSignal.width,height:StudioSignal.height) else{throw PreviewError.texture}
            let src=try presenter.upload(StudioSignal.motion(at:t),layout:layout)
            if metalFX || lastMotion?.0 != original || lastMotion?.1 != draft || t <= (lastTime ?? -1) {
                left.reset();right.reset()
            }
            lastMotion=metalFX ? nil:(original,draft);lastTime=t
            let a=try render(signal,scale:scale,profile:metalFX ? .clean:original,metalFX:false,input:src,history:left,time:t)
            let b=try render(signal,scale:scale,profile:draft,metalFX:metalFX,input:src,history:right,time:t)
            return (a,b)
        }
        if lastTime != nil {left.reset();right.reset();lastTime=nil;lastMotion=nil}
        let base = metalFX ? CRTProfile.clean : original
        let a: CGImage
        if let prior=previous, prior.0==signal && prior.1==scale && prior.2==base {
            a=prior.3
        } else {
            a=try render(signal,scale:scale,profile:base,metalFX:false)
            previous=(signal,scale,base,a)
        }
        let b = !metalFX && base == draft ? a : try render(signal,scale:scale,profile:draft,metalFX:metalFX)
        return (a,b)
    }
    func render(_ signal: StudioSignal, scale: Int, profile: CRTProfile, metalFX: Bool,
                input:MTLTexture?=nil, history:CRTPhosphor?=nil,time:Double=0) throws -> CGImage {
        guard (1...2).contains(scale), let source=input ?? sources[signal], let command=queue.makeCommandBuffer() else {
            throw PreviewError.command
        }
        let w=512*scale, h=320*scale
        let targetDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
        targetDesc.storageMode = .shared
        targetDesc.usage = [.renderTarget,.shaderRead]
        guard let target=device.makeTexture(descriptor:targetDesc) else { throw PreviewError.texture }
        if metalFX {
            guard MTLFXSpatialScalerDescriptor.supportsDevice(device) else { throw PreviewError.pipeline }
            let size=SIMD4(source.width,source.height,w,h)
            if scaler == nil || scalerSize != size {
                let descriptor=MTLFXSpatialScalerDescriptor()
                descriptor.inputWidth=source.width; descriptor.inputHeight=source.height
                descriptor.outputWidth=w; descriptor.outputHeight=h
                descriptor.colorTextureFormat = .rgba8Unorm
                descriptor.outputTextureFormat = .bgra8Unorm
                descriptor.colorProcessingMode = .perceptual
                scaler=descriptor.makeSpatialScaler(device:device)
                scalerSize=size;scalerOutput=nil
            }
            guard let fx=scaler else { throw PreviewError.pipeline }
            // MetalFX requires a private destination. Read back only the finished
            // test signal through a blit, never a game drawable.
            targetDesc.storageMode = .private
            targetDesc.usage = fx.outputTextureUsage
            if scalerOutput == nil {scalerOutput=device.makeTexture(descriptor:targetDesc)}
            guard let output=scalerOutput else { throw PreviewError.texture }
            fx.colorTexture=source
            fx.outputTexture=output
            fx.encode(commandBuffer:command)
            guard let blit=command.makeBlitCommandEncoder() else { throw PreviewError.command }
            blit.copy(from:output,to:target)
            blit.endEncoding()
        } else {
            try presenter.encode(command,source:source,target:target,profile:profile,phosphor:history,time:time)
        }
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed else { throw command.error ?? PreviewError.command }
        var bytes=Data(count:w*h*4)
        bytes.withUnsafeMutableBytes { raw in
            target.getBytes(raw.baseAddress!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
        }
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipFirst.rawValue))
        guard let provider=CGDataProvider(data:bytes as CFData),
              let image=CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:w*4,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,provider:provider,
                                decode:nil,shouldInterpolate:false,intent:.defaultIntent) else {throw PreviewError.texture}
        return image
    }
}
