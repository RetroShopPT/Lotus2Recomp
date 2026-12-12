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
                                      constant float4 &crt [[buffer(0)]]) {
    constexpr sampler nearest(coord::normalized,address::clamp_to_edge,filter::nearest);
    float4 raw=tex.sample(nearest,in.uv);
    if(crt.x<=0.0) return raw;
    float2 size=float2(tex.get_width(),tex.get_height());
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
    var name:String {["Pixel perfect","Scanlines","CRT Monitor","CRT Arcade"][rawValue]}
    func parameters(_ intensity:Float)->SIMD4<Float> {
        let v=max(0,min(1,intensity))
        switch self {
        case .pixel:return .zero
        case .scanlines:return SIMD4<Float>(v*0.50,0,0,0)
        case .monitor:return SIMD4<Float>(v*0.72,v*0.18,v*0.10,v*0.09)
        case .arcade:return SIMD4<Float>(v*0.92,v*0.35,v*0.16,v*0.13)
        }
    }
}
enum PreviewError: Error { case metal, pipeline, texture, command, mismatch }
final class Presenter {
    let device:MTLDevice, queue:MTLCommandQueue, pipeline:MTLRenderPipelineState, image:MTLTexture
    var mode:CRTMode = .monitor
    var intensity:Float = 0.8
    var aspect43=false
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
        upload(Data(repeating:0,count:rgbaBytes))
    }
    func upload(_ data:Data) {
        guard data.count==rgbaBytes else{return}
        data.withUnsafeBytes { b in
            if let p=b.baseAddress {
                image.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:p,bytesPerRow:w*4)
            }
        }
    }
    func encode(_ pass:MTLRenderPassDescriptor,width:Int,height:Int,present:MTLDrawable?=nil) throws {
        guard width>0,height>0,let cmd=queue.makeCommandBuffer(),let e=cmd.makeRenderCommandEncoder(descriptor:pass) else {throw PreviewError.command}
        let aspect=aspect43 ? 4.0/3.0:Double(w)/Double(h)
        let vw=min(Double(width),Double(height)*aspect),vh=vw/aspect
        e.setViewport(MTLViewport(originX:(Double(width)-vw)/2,originY:(Double(height)-vh)/2,width:vw,height:vh,znear:0,zfar:1))
        e.setRenderPipelineState(pipeline)
        e.setFragmentTexture(image,index:0)
        var settings=mode.parameters(intensity)
        e.setFragmentBytes(&settings,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        e.endEncoding()
        if let drawable=present {cmd.present(drawable)}
        cmd.commit();cmd.waitUntilCompleted() // serialize texture reuse; no GPU/CPU race
        guard cmd.status == .completed else {throw PreviewError.command}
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
        mode = .scanlines;intensity=1
        try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        func rgb(_ x:Int,_ y:Int)->[UInt8] {let i=(y*640+x)*4;return Array(bytes[i..<i+3])}
        let bright=rgb(100,40),dark=rgb(100,41)
        guard bright.allSatisfy({abs(Int($0)-128)<=1}),
              dark.allSatisfy({abs(Int($0)-64)<=1}),
              rgb(100,42)==bright,rgb(100,43)==dark,
              rgb(100,39)==[0,0,0] else {throw PreviewError.mismatch}
        mode = .arcade;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        let r=rgb(99,40),g=rgb(100,40),b=rgb(101,40)
        guard r[2]>r[1],g[1]>g[2],b[0]>b[1] else {throw PreviewError.mismatch}
        mode = .monitor;intensity=0;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(100,40)==[128,128,128],rgb(100,41)==[128,128,128] else {throw PreviewError.mismatch}
        mode = .pixel;aspect43=true;try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(100,0)==[128,128,128],rgb(100,479)==[128,128,128] else {throw PreviewError.mismatch}
        print("PASS: CRT bright/dark rows \(bright[0])/\(dark[0]), RGB aperture mask, zero-intensity bypass, 4:3 viewport")
    }
}
