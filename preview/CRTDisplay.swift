import Foundation
import Metal

private let w=320,h=200,rgbaBytes=320*200*4
private let shader="""
#include <metal_stdlib>
using namespace metal;
struct VOut { float4 position [[position]]; float2 uv; };
vertex VOut amiga_crt_vertex(uint id [[vertex_id]]) {
    constexpr float2 pos[]={{-1,1},{-1,-1},{1,1},{1,-1}};
    constexpr float2 uv[]={{0,0},{0,1},{1,0},{1,1}};
    return {float4(pos[id],0,1),uv[id]};
}
fragment float4 amiga_crt_fragment(VOut in [[stage_in]],texture2d<float> tex [[texture(0)]],
                                      constant float4 &crt [[buffer(0)]],
                                      constant float4 &viewport [[buffer(1)]],
                                      constant uint &style [[buffer(2)]],
                                      texture2d<float> previous [[texture(1)]],
                                      constant float2 &presentation [[buffer(3)]]) {
    constexpr sampler nearest(coord::normalized,address::clamp_to_edge,filter::nearest);
    constexpr sampler linear(coord::normalized,address::clamp_to_edge,filter::linear);
    float4 raw=presentation.x>0.5?tex.sample(linear,in.uv):tex.sample(nearest,in.uv);
    // Temporal blending only in the experimental display mode. Large
    // color changes prefer the current frame to limit double images.
    if(presentation.y<1.0){
        float4 old=presentation.x>0.5?previous.sample(linear,in.uv):previous.sample(nearest,in.uv);
        float change=max(abs(raw.r-old.r),max(abs(raw.g-old.g),abs(raw.b-old.b)));
        float weight=mix(presentation.y,1.0,smoothstep(0.12,0.42,change));
        raw=mix(old,raw,weight);
    }
    if(crt.x<=0.0) return raw;
    float2 size=float2(tex.get_width(),tex.get_height());
    // NeoGeo-compatible presentation overlay. The original SDL filter
    // uses output pixel centres and source-line pitch. Anchor it to the
    // actual game viewport, not letterbox borders.
    if(style!=0u){
        float2 local=in.position.xy-viewport.xy;
        float2 uv=local/viewport.zw;
        float phase=sin(3.141592653589793*uv.y*size.y);
        float gain=1.0-0.18*crt.x*phase*phase;
        float3 mask=float3(1.0);
        if(style==2u){
            float2 n=2.0*uv-1.0;
            gain*=1.0-0.10*crt.x*dot(n,n)/2.0;
            uint stripe=uint(max(0.0,floor(local.x)))%3u;
            mask=float3(stripe==0u?1.0:1.0-0.06*crt.x,
                        stripe==1u?1.0:1.0-0.06*crt.x,
                        stripe==2u?1.0:1.0-0.06*crt.x);
        }
        // Match the source filter's 8-bit modulation texture quantization.
        float3 modulation=floor(clamp(gain*mask,0.0,1.0)*255.0)/255.0;
        return float4(raw.rgb*modulation,raw.a);
    }
    float scaleY=1.0/max(fwidth(in.uv.y)*size.y,0.00001);
    float fade=smoothstep(1.0,2.0,scaleY);
    // Phase chosen for distinct bright/dark rows at integer 2x.
    float phase=fract(in.uv.y*size.y);
    float beam=0.5+0.5*cos(6.28318530718*(phase-0.25));
    float scan=1.0-crt.x*fade*(1.0-beam);
    float3 c=raw.rgb;
    if(crt.z>0.0){
        float2 dx=float2(1.0/size.x,0.0);
        float3 spread=(tex.sample(nearest,in.uv-dx).rgb+tex.sample(nearest,in.uv+dx).rgb)*0.5;
        c=mix(c,spread,crt.z*fade);
    }
    uint stripe=uint(floor(in.position.x))%3u;
    float3 grille=float3(stripe==0u?1.0:1.0-crt.y*fade,
                         stripe==1u?1.0:1.0-crt.y*fade,
                         stripe==2u?1.0:1.0-crt.y*fade);
    // Mild beam gain balances dark rows without crushing black.
    float gain=1.0+crt.w*fade*beam;
    return float4(clamp(c*scan*grille*gain,0.0,1.0),raw.a);
}
"""
enum CRTMode: Int, CaseIterable {
    case pixel, scanlines, monitor, arcade
    var name:String {["Pixel perfect","NeoGeo Scanlines","CRT Monitor (Classic)","NeoGeo CRT"][rawValue]}
    var style:UInt32 {self == .scanlines ? 1:self == .arcade ? 2:0}
    func parameters(_ intensity:Float)->SIMD4<Float> {
        let v=max(0,min(1,intensity))
        switch self {
        case .pixel:return .zero
        case .scanlines:return SIMD4<Float>(v,0,0,0)
        case .monitor:return SIMD4<Float>(v*0.72,v*0.18,v*0.10,v*0.09)
        case .arcade:return SIMD4<Float>(v,0,0,0)
        }
    }
}
enum PreviewError: Error { case metal, pipeline, texture, command, mismatch }
final class Presenter {
    let device:MTLDevice, queue:MTLCommandQueue, pipeline:MTLRenderPipelineState
    private var image:MTLTexture
    private var inFlight=0
    var canSubmit:Bool {inFlight<2}
    var mode:CRTMode = .arcade
    var intensity:Float = 1.0
    var aspect43=false
    var softPicture=false
    var smoothMotion=false {didSet{if oldValue != smoothMotion{resetMotion()}}}
    private var previous:MTLTexture?
    private var transitionStart:Double?
    private var lastSequence:UInt64?
    func resetMotion(){transitionStart=nil;lastSequence=nil;previous=nil}
    var motionInterval:Double=0.020
    static func motionPhase(elapsed:Double,interval:Double=0.020)->Float {Float(max(0,min(1,elapsed/max(0.001,interval))))}

    init() throws {
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else {throw PreviewError.metal}
        device=d;queue=q
        let lib=try d.makeLibrary(source:shader,options:nil)
        let desc=MTLRenderPipelineDescriptor()
        desc.vertexFunction=lib.makeFunction(name:"amiga_crt_vertex")
        desc.fragmentFunction=lib.makeFunction(name:"amiga_crt_fragment")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline=try d.makeRenderPipelineState(descriptor:desc)
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:false)
        td.storageMode = .shared;td.usage = .shaderRead
        guard let t=d.makeTexture(descriptor:td) else {throw PreviewError.texture}
        image=t
        guard upload(Data(repeating:0,count:rgbaBytes)) else{throw PreviewError.texture}
    }
    // A published source texture is immutable. Metal command buffers retain
    // their resources, so future uploads never overwrite pixels in flight.
    @discardableResult func upload(_ data:Data,sequence:UInt64?=nil)->Bool {
        guard data.count==rgbaBytes else{return false}
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:false)
        td.storageMode = .shared;td.usage = .shaderRead
        guard let t=device.makeTexture(descriptor:td) else{return false}
        data.withUnsafeBytes{b in
            if let ptr=b.baseAddress{t.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:ptr,bytesPerRow:w*4)}
        }
        if smoothMotion,let seq=sequence,let last=lastSequence,last<UInt64.max,seq==last+1 {
            previous=image;transitionStart=ProcessInfo.processInfo.systemUptime
        }else{previous=nil;transitionStart=nil}
        image=t;lastSequence=smoothMotion ? sequence:nil
        return true
    }
    @discardableResult func encode(_ pass:MTLRenderPassDescriptor,width:Int,height:Int,present:MTLDrawable?=nil,completion:((Bool)->Void)?=nil) throws->Bool {
        if present != nil && !canSubmit{return false}
        guard width>0,height>0,let cmd=queue.makeCommandBuffer(),let e=cmd.makeRenderCommandEncoder(descriptor:pass) else {throw PreviewError.command}
        let aspect=aspect43 ? 4.0/3.0:Double(w)/Double(h)
        let vw=min(Double(width),Double(height)*aspect),vh=vw/aspect
        e.setViewport(MTLViewport(originX:(Double(width)-vw)/2,originY:(Double(height)-vh)/2,width:vw,height:vh,znear:0,zfar:1))
        e.setRenderPipelineState(pipeline)
        e.setFragmentTexture(image,index:0);e.setFragmentTexture(previous ?? image,index:1)
        let phase=transitionStart.map{Self.motionPhase(elapsed:ProcessInfo.processInfo.systemUptime-$0,interval:motionInterval)} ?? 1
        var presentation=SIMD2<Float>(softPicture ? 1:0,smoothMotion ? phase:1)
        e.setFragmentBytes(&presentation,length:MemoryLayout<SIMD2<Float>>.stride,index:3)
        var settings=mode.parameters(intensity)
        e.setFragmentBytes(&settings,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
        var viewport=SIMD4<Float>(Float((Double(width)-vw)/2),Float((Double(height)-vh)/2),Float(vw),Float(vh))
        var style=mode.style
        e.setFragmentBytes(&viewport,length:MemoryLayout<SIMD4<Float>>.stride,index:1)
        e.setFragmentBytes(&style,length:MemoryLayout<UInt32>.stride,index:2)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        e.endEncoding()
        if let drawable=present{
            inFlight+=1
            cmd.present(drawable)
            cmd.addCompletedHandler{[weak self] result in
                let ok=result.status == .completed
                DispatchQueue.main.async{
                    if let self=self{self.inFlight-=1}
                    completion?(ok)
                }
            }
            cmd.commit()
        }else{
            // Readback tests remain synchronous and deterministic.
            cmd.commit();cmd.waitUntilCompleted()
            guard cmd.status == .completed else{throw PreviewError.command}
        }
        return true
    }
    func selfTest() throws {
        mode = .pixel;aspect43=false
        var input=Data(count:rgbaBytes)
        input.withUnsafeMutableBytes { raw in
            let p=raw.bindMemory(to:UInt8.self)
            for y in 0..<h {for x in 0..<w {
                let i=(y*w+x)*4
                p[i]=x<160 ? 255:0;p[i+1]=y<100 ? 255:0;p[i+2]=UInt8((x+y)&255);p[i+3]=255
            }}
        }
        upload(input)
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:640,height:480,mipmapped:false)
        desc.storageMode = .shared;desc.usage = .renderTarget
        guard let output=device.makeTexture(descriptor:desc) else {throw PreviewError.texture}
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=output
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        try encode(pass,width:640,height:480)
        var bytes=[UInt8](repeating:0,count:640*480*4)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        for y in 0..<480 {for x in 0..<640 {
            let i=(y*640+x)*4
            if y<40||y>=440 {
                guard bytes[i]==0,bytes[i+1]==0,bytes[i+2]==0,bytes[i+3]==255 else {throw PreviewError.mismatch}
            } else {
                let sx=x/2,sy=(y-40)/2,j=(sy*320+sx)*4
                guard bytes[i]==input[j+2],bytes[i+1]==input[j+1],bytes[i+2]==input[j],bytes[i+3]==255 else {throw PreviewError.mismatch}
            }
        }}
        print("PASS: Metal presentation on \(device.name), 307200 BGRA pixels, nearest sampling and letterbox")
        // Uniform gray and black fixtures isolate scanline modulation and
        // physical-pixel aperture grille from source-image variation.
        var gray=Data(repeating:128,count:rgbaBytes)
        for i in stride(from:3,to:gray.count,by:4){gray[i]=255}
        upload(gray)
        // Independent double-precision reference from the shared NeoGeo
        // overlay formula, with the same 8-bit modulation quantization.
        func reference(_ x:Int,_ y:Int,_ vw:Int,_ vh:Int,_ crt:Bool,_ channel:Int)->Int {
            let nx=2.0*(Double(x)+0.5)/Double(vw)-1.0
            let ny=2.0*(Double(y)+0.5)/Double(vh)-1.0
            let pitch=Double(vh)/Double(h)
            let phase=sin(Double.pi*(Double(y)+0.5)/pitch)
            let scan=1.0-0.18*phase*phase
            let gain=scan*(crt ? 1.0-0.10*(nx*nx+ny*ny)/2.0:1.0)
            let mask=crt && x%3 != channel ? 0.94:1.0
            return Int((128.0*Double(Int(255.0*gain*mask))/255.0).rounded())
        }
        var filterPixels=0
        for (vw,vh,oh) in [(640,400,480),(960,600,640),(800,500,520)] {
            let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:vw,height:oh,mipmapped:false)
            td.storageMode = .shared;td.usage = .renderTarget
            guard let target=device.makeTexture(descriptor:td) else {throw PreviewError.texture}
            let testPass=MTLRenderPassDescriptor()
            testPass.colorAttachments[0].texture=target
            testPass.colorAttachments[0].loadAction = .clear
            testPass.colorAttachments[0].storeAction = .store
            testPass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
            let offset=(oh-vh)/2
            for crt in [false,true] {
                mode=crt ? .arcade:.scanlines;intensity=1
                try encode(testPass,width:vw,height:oh)
                var out=[UInt8](repeating:0,count:vw*oh*4)
                target.getBytes(&out,bytesPerRow:vw*4,from:MTLRegionMake2D(0,0,vw,oh),mipmapLevel:0)
                for y in 0..<oh {for x in 0..<vw {
                    let i=(y*vw+x)*4
                    if y<offset || y>=offset+vh {
                        guard out[i]==0,out[i+1]==0,out[i+2]==0,out[i+3]==255 else {throw PreviewError.mismatch}
                    } else {
                        for c in 0..<3 {
                            guard abs(Int(out[i+2-c])-reference(x,y-offset,vw,vh,crt,c))<=1 else {throw PreviewError.mismatch}
                        }
                        guard out[i+3]==255 else {throw PreviewError.mismatch}
                        filterPixels+=1
                    }
                }}
            }
        }
        print("PASS: NeoGeo scanlines/CRT, \(filterPixels) pixels, 2x/2.5x/3x, 18% beam, 6% mask, 10% vignette, <=1 channel rounding")
        // Retain the previous monitor mode as an optional presentation style.
        mode = .monitor;intensity=1;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        func rgb(_ x:Int,_ y:Int)->[UInt8] {let i=(y*640+x)*4;return Array(bytes[i..<i+3])}
        let r=rgb(99,40),g=rgb(100,40),b=rgb(101,40)
        guard r[2]>r[1],g[1]>g[2],b[0]>b[1] else {throw PreviewError.mismatch}
        mode = .arcade;intensity=0;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(100,40)==[128,128,128],rgb(100,41)==[128,128,128] else {throw PreviewError.mismatch}
        mode = .monitor;intensity=0;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(100,40)==[128,128,128],rgb(100,41)==[128,128,128] else {throw PreviewError.mismatch}
        mode = .pixel;aspect43=true;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(100,0)==[128,128,128],rgb(100,479)==[128,128,128] else {throw PreviewError.mismatch}
        print("PASS: classic monitor RGB mask, NeoGeo/classic zero-intensity bypass, 4:3 viewport")
        mode = .pixel;aspect43=false;softPicture=true;upload(input)
        try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        // Red edge at source x=160: linear interpolation at 2x gives
        // approximately 75% and 25%, instead of nearest 100% and 0%.
        guard abs(Int(rgb(319,100)[2])-191)<=1,abs(Int(rgb(320,100)[2])-64)<=1 else{throw PreviewError.mismatch}
        softPicture=false;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(319,100)[2]==255,rgb(320,100)[2]==0 else{throw PreviewError.mismatch}
        precondition(Self.motionPhase(elapsed:0)==0 && Self.motionPhase(elapsed:0.01)==0.5 && Self.motionPhase(elapsed:0.020)==1)
        precondition(abs(Self.motionPhase(elapsed:1.0/120,interval:1.0/60)-0.5)<0.00001)
        smoothMotion=true;upload(gray,sequence:1);upload(input,sequence:2)
        precondition(transitionStart != nil)
        upload(gray,sequence:4);precondition(transitionStart==nil)
        smoothMotion=false;precondition(previous==nil && transitionStart==nil)
        print("PASS: optional Soft Picture edge interpolation, nearest rollback, experimental motion phase and discontinuity reset")
    }
}
