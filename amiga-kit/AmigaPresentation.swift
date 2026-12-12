import Cocoa
import Metal
import MetalKit
import GameController

private let w=320, h=200, rgbaBytes=320*200*4
private let shader="""
#include <metal_stdlib>
using namespace metal;
struct VOut { float4 position [[position]]; float2 uv; };
vertex VOut amiga_kit_vertex(uint id [[vertex_id]]) {
    constexpr float2 pos[]={{-1,1},{-1,-1},{1,1},{1,-1}};
    constexpr float2 uv[]={{0,0},{0,1},{1,0},{1,1}};
    return {float4(pos[id],0,1),uv[id]};
}
fragment float4 amiga_kit_fragment(VOut in [[stage_in]],texture2d<float> tex [[texture(0)]]) {
    constexpr sampler nearest(coord::normalized,address::clamp_to_edge,filter::nearest);
    return tex.sample(nearest,in.uv);
}
"""
enum PreviewError: Error { case metal, pipeline, texture, command, mismatch }
final class Presenter {
    let device:MTLDevice, queue:MTLCommandQueue, pipeline:MTLRenderPipelineState, image:MTLTexture
    init() throws {
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else {throw PreviewError.metal}
        device=d;queue=q
        let lib=try d.makeLibrary(source:shader,options:nil)
        let desc=MTLRenderPipelineDescriptor()
        desc.vertexFunction=lib.makeFunction(name:"amiga_kit_vertex")
        desc.fragmentFunction=lib.makeFunction(name:"amiga_kit_fragment")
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
        let scale=min(Double(width)/Double(w),Double(height)/Double(h))
        let vw=Double(w)*scale,vh=Double(h)*scale
        e.setViewport(MTLViewport(originX:(Double(width)-vw)/2,originY:(Double(height)-vh)/2,width:vw,height:vh,znear:0,zfar:1))
        e.setRenderPipelineState(pipeline)
        e.setFragmentTexture(image,index:0)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        e.endEncoding()
        if let drawable=present {cmd.present(drawable)}
        cmd.commit();cmd.waitUntilCompleted() // serialize texture reuse; no GPU/CPU race
        guard cmd.status == .completed else {throw PreviewError.command}
    }
    func selfTest() throws {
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
    }
}
enum Controls {
    static func key(_ code:UInt16)->UInt32 {
        switch code {case 123,0:return 1;case 124,2:return 2;case 126,13:return 4;case 125,1:return 8;case 49,36:return 16;default:return 0}
    }
    static func axes(x:Float,y:Float,fire:Bool)->UInt32 {
        var v:UInt32=fire ? 16:0
        if x < -0.4 {v|=1};if x > 0.4 {v|=2};if y > 0.4 {v|=4};if y < -0.4 {v|=8}
        return v
    }
    static func combine(_ a:UInt32,_ b:UInt32)->UInt32 {
        var v=(a|b)&31
        if v&3==3 {v &= ~UInt32(3)}
        if v&12==12 {v &= ~UInt32(12)}
        return v
    }
    static func controller(_ c:GCController)->UInt32 {
        guard let g=c.extendedGamepad else{return 0}
        let fire=g.buttonA.isPressed||g.buttonX.isPressed||g.rightTrigger.isPressed
        return combine(axes(x:g.dpad.xAxis.value,y:g.dpad.yAxis.value,fire:fire),axes(x:g.leftThumbstick.xAxis.value,y:g.leftThumbstick.yAxis.value,fire:false))
    }
    static func selfTest() {
        precondition(key(123)==1&&key(124)==2&&key(126)==4&&key(125)==8&&key(49)==16)
        precondition(key(0)==1&&key(2)==2&&key(13)==4&&key(1)==8&&key(36)==16)
        precondition(axes(x:0.39,y:-0.39,fire:false)==0)
        precondition(axes(x:-0.8,y:0.9,fire:true)==21)
        precondition(combine(1,2)==0&&combine(4,8|16)==16)
        print("PASS: keyboard map, joystick thresholds, diagonal, Fire and opposite-direction neutralization")
    }
}
