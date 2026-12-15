import Cocoa
import Metal
import MetalFX

// Original calibration signals, generated once. No game frames or screen capture.
enum StudioSignal: Int, CaseIterable {
    case horizon, chart
    static let width = 256, height = 160
    private static let signals = allCases.map { $0.generate() }
    var pixels: Data { Self.signals[rawValue] }

    private func generate() -> Data {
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
        p.maskPitch=1; p.maskCompensation=true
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
    private var scalerWidth = 0
    private var previous: (StudioSignal,Int,CRTProfile,CGImage)?

    init() throws {
        guard let d=MTLCreateSystemDefaultDevice(), let q=d.makeCommandQueue() else { throw PreviewError.metal }
        device=d; queue=q
        presenter=try RTGPresenter(device:d)
        guard let layout=RTGSurfaceLayout(width:StudioSignal.width,height:StudioSignal.height) else { throw PreviewError.texture }
        for s in StudioSignal.allCases { sources[s]=try presenter.upload(s.pixels,layout:layout) }
    }
    func pair(_ signal: StudioSignal, scale: Int, original: CRTProfile, draft: CRTProfile,
              metalFX: Bool) throws -> (CGImage,CGImage) {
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
    func render(_ signal: StudioSignal, scale: Int, profile: CRTProfile, metalFX: Bool) throws -> CGImage {
        guard (1...2).contains(scale), let source=sources[signal], let command=queue.makeCommandBuffer() else {
            throw PreviewError.command
        }
        let w=512*scale, h=320*scale
        let targetDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
        targetDesc.storageMode = .shared
        targetDesc.usage = [.renderTarget,.shaderRead]
        guard let target=device.makeTexture(descriptor:targetDesc) else { throw PreviewError.texture }
        if metalFX {
            guard MTLFXSpatialScalerDescriptor.supportsDevice(device) else { throw PreviewError.pipeline }
            if scaler == nil || scalerWidth != w {
                let descriptor=MTLFXSpatialScalerDescriptor()
                descriptor.inputWidth=source.width; descriptor.inputHeight=source.height
                descriptor.outputWidth=w; descriptor.outputHeight=h
                descriptor.colorTextureFormat = .rgba8Unorm
                descriptor.outputTextureFormat = .bgra8Unorm
                descriptor.colorProcessingMode = .perceptual
                scaler=descriptor.makeSpatialScaler(device:device)
                scalerWidth=w
            }
            guard let fx=scaler else { throw PreviewError.pipeline }
            // MetalFX requires a private destination. Read back only the finished
            // test signal through a blit, never a game drawable.
            targetDesc.storageMode = .private
            targetDesc.usage = fx.outputTextureUsage
            guard let output=device.makeTexture(descriptor:targetDesc) else { throw PreviewError.texture }
            fx.colorTexture=source
            fx.outputTexture=output
            fx.encode(commandBuffer:command)
            guard let blit=command.makeBlitCommandEncoder() else { throw PreviewError.command }
            blit.copy(from:output,to:target)
            blit.endEncoding()
        } else {
            try presenter.encode(command,source:source,target:target,profile:profile)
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
