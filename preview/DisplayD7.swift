import Foundation
import Metal

// D7: host-only output policy. No changes to guest timing or raster.
struct DisplayD7Settings {
    var edrRequested=false
    var bloom:Float=0
    var pacing=false
    var motion=false
    var radius:Int=2
    var normalized:Self {
        var s=self
        s.bloom=s.bloom.isFinite ? min(1,max(0,s.bloom)):0
        s.radius=min(4,max(1,s.radius))
        return s
    }
    static func headroom(requested:Bool,available:Double)->Float {
        guard requested,available.isFinite,available>1 else{return 1}
        return Float(min(4,available))
    }
}

// These are actual drawable presentation timestamps, not GPU completions.
// Count explicit zero timestamps separately; out-of-order callbacks cannot
// manufacture a negative interval or a missed refresh.
struct DisplayD7Pacing {
    private(set) var generation:UInt64=0
    private(set) var dropped=0,invalid=0,late=0,intervalCount=0
    private var last:Double?
    private var samples=[Double]()
    private(set) var target=120
    mutating func reset(fps:Int){
        generation &+= 1
        target=max(1,min(1000,fps));dropped=0;invalid=0;late=0;intervalCount=0
        last=nil;samples.removeAll(keepingCapacity:true)
    }
    mutating func record(time:Double,token:UInt64) {
        guard token==generation else{return}
        if time==0{dropped+=1;return}
        guard time.isFinite,time>0 else{invalid+=1;return}
        if let prev=last {
            let dt=time-prev
            guard dt>0 else{invalid+=1;return}
            // A gap may reflect VRR, a pause or the compositor, not necessarily
            // an application drop. Label it late instead of inferring drops.
            if dt>1.5/Double(target){late+=1}
            intervalCount+=1;samples.append(dt)
            if samples.count>240{samples.removeFirst()}
        }
        last=time
    }
    func percentile(_ p:Double)->Double? {
        guard !samples.isEmpty,p.isFinite else{return nil}
        let a=samples.sorted()
        return a[Int((Double(a.count-1)*max(0,min(1,p))).rounded(.up))]*1000
    }
    var summary:String{
        let p50=percentile(0.5).map{String(format:"%.2f",$0)} ?? "--"
        let p95=percentile(0.95).map{String(format:"%.2f",$0)} ?? "--"
        return "Present \(target) Hz | p50/p95 \(p50)/\(p95) ms | late \(late) | drop \(dropped) | n \(intervalCount)"
    }
}

// D7 optional linear-light, five-tap separable bloom + EDR output conversion.
// The first pass is the unmodified D6 SDR renderer. No readback in production.
private let d7MetalSource="""
#include <metal_stdlib>
using namespace metal;
struct D7V { float4 position [[position]]; };
vertex D7V d7_vertex(uint i [[vertex_id]]) {
    float2 p=float2(i==1?3.0:-1.0,i==2?3.0:-1.0);
    return D7V{float4(p,0,1)};
}
bool d7_inside(int2 p,float4 v) {
    float2 c=float2(p)+0.5;
    return all(c>=v.xy)&&all(c<v.xy+v.zw);
}
float3 d7_decode(float3 c) {
    return select(c/12.92,pow((c+0.055)/1.055,float3(2.4)),c>0.04045);
}
float3 d7_encode(float3 c) {
    c=clamp(c,0.0,1.0);
    return select(c*12.92,1.055*pow(c,float3(1.0/2.4))-0.055,c>0.0031308);
}
float3 d7_highlight(texture2d<float,access::read> src,int2 p,float4 v) {
    if(!d7_inside(p,v)||any(p<0)||p.x>=int(src.get_width())||p.y>=int(src.get_height()))return float3(0);
    float3 c=d7_decode(src.read(uint2(p)).rgb);
    return max(c-0.4,float3(0));
}
constant float d7_weights[5]={0.0625,0.25,0.375,0.25,0.0625};
kernel void d7_horizontal(texture2d<float,access::read> src [[texture(0)]],
    texture2d<half,access::write> dst [[texture(1)]],constant float4 &v [[buffer(0)]],
    constant uint &radius [[buffer(1)]],uint2 id [[thread_position_in_grid]]) {
    if(id.x>=dst.get_width()||id.y>=dst.get_height())return;
    float3 sum=float3(0);
    if(d7_inside(int2(id),v)){
        for(int i=-2;i<=2;++i)sum+=d7_weights[i+2]*d7_highlight(src,int2(id)+int2(i*int(radius),0),v);
    }
    dst.write(half4(half3(sum),0),id);
}
fragment float4 d7_output(D7V in [[stage_in]],texture2d<float,access::read> src [[texture(0)]],
    texture2d<float,access::read> horizontal [[texture(1)]],
    constant float4 &v [[buffer(0)]],constant float4 &settings [[buffer(1)]]) {
    int2 p=int2(in.position.xy);
    float4 raw=src.read(uint2(p));
    bool edr=settings.z>0.5;
    // Explicit no-op path preserves bytes in SDR, even if a post-pass was requested.
    if(!edr && settings.x<=0)return raw;
    float3 c=d7_decode(raw.rgb);
    if(d7_inside(p,v)){
        if(settings.x>0){
            float3 halo=float3(0);
            for(int i=-2;i<=2;++i){
                int2 q=p+int2(0,i*int(settings.y));
                if(d7_inside(q,v)&&all(q>=0)&&q.x<int(horizontal.get_width())&&q.y<int(horizontal.get_height()))
                    halo+=d7_weights[i+2]*horizontal.read(uint2(q)).rgb;
            }
            c+=settings.x*halo;
        }
        // Artistic expansion of SDR highlights, not HDR source reconstruction.
        if(edr){
            float peak=max(c.r,max(c.g,c.b));
            c*=1.0+(settings.w-1.0)*0.5*smoothstep(0.65,1.0,peak);
        }
    }
    return float4(edr?clamp(c,0.0,settings.w):d7_encode(c),raw.a);
}
"""

enum DisplayD7Error:Error {case pipeline,texture,command,format}
final class DisplayD7Postprocess {
    private let device:MTLDevice
    private let horizontal:MTLComputePipelineState
    private let sdr:MTLRenderPipelineState,edr:MTLRenderPipelineState
    init(device:MTLDevice)throws {
        self.device=device
        let lib=try device.makeLibrary(source:d7MetalSource,options:nil)
        guard let h=lib.makeFunction(name:"d7_horizontal"),let v=lib.makeFunction(name:"d7_vertex"),
              let f=lib.makeFunction(name:"d7_output") else{throw DisplayD7Error.pipeline}
        horizontal=try device.makeComputePipelineState(function:h)
        func make(_ format:MTLPixelFormat)throws->MTLRenderPipelineState {
            let d=MTLRenderPipelineDescriptor()
            d.vertexFunction=v;d.fragmentFunction=f;d.colorAttachments[0].pixelFormat=format
            return try device.makeRenderPipelineState(descriptor:d)
        }
        sdr=try make(.bgra8Unorm);edr=try make(.rgba16Float)
    }
    // Per-command textures remain immutable until the GPU completes. Bound
    // allocations to 64 MiB total scratch for a single submission.
    func scratch(width:Int,height:Int,bloom:Bool)throws->(MTLTexture,MTLTexture?) {
        guard width>0,height>0,width<=8192,height<=8192,
              width*height<=64*1024*1024/(bloom ? 12:4) else{throw DisplayD7Error.texture}
        let a=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:width,height:height,mipmapped:false)
        a.storageMode = .private;a.usage=[.shaderRead,.renderTarget]
        guard let source=device.makeTexture(descriptor:a) else{throw DisplayD7Error.texture}
        if !bloom{return(source,nil)}
        let b=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:width,height:height,mipmapped:false)
        b.storageMode = .private;b.usage=[.shaderRead,.shaderWrite]
        guard let temp=device.makeTexture(descriptor:b) else{throw DisplayD7Error.texture}
        return(source,temp)
    }
    func encode(_ cmd:MTLCommandBuffer,source:MTLTexture,temporary:MTLTexture?,
                output:MTLRenderPassDescriptor,viewport:SIMD4<Float>,settings:DisplayD7Settings,headroom:Float)throws {
        let cfg=settings.normalized
        guard let target=output.colorAttachments[0].texture,
              target.width==source.width,target.height==source.height,
              target.device===device,source.device===device,
              source.pixelFormat == .bgra8Unorm,source.usage.contains(.shaderRead),
              target.pixelFormat == .bgra8Unorm || target.pixelFormat == .rgba16Float,
              source !== target,source.parent==nil,target.parent==nil,
              source.buffer==nil,target.buffer==nil,
              viewport.x.isFinite,viewport.y.isFinite,viewport.z.isFinite,viewport.w.isFinite,
              viewport.x>=0,viewport.y>=0,viewport.z>0,viewport.w>0,
              viewport.x+viewport.z<=Float(source.width)+0.001,viewport.y+viewport.w<=Float(source.height)+0.001 else{throw DisplayD7Error.format}
        let isEDR=target.pixelFormat == .rgba16Float
        var v=viewport
        if cfg.bloom>0 {
            guard let t=temporary,t.width==source.width,t.height==source.height,t.device===device,
                  t.pixelFormat == .rgba16Float,t.usage.contains(.shaderRead),t.usage.contains(.shaderWrite),
                  t !== target,t !== source,t.parent==nil,t.buffer==nil,
                  let e=cmd.makeComputeCommandEncoder() else{throw DisplayD7Error.command}
            var r=UInt32(cfg.radius)
            e.setComputePipelineState(horizontal);e.setTexture(source,index:0);e.setTexture(t,index:1)
            e.setBytes(&v,length:16,index:0);e.setBytes(&r,length:4,index:1)
            let x=horizontal.threadExecutionWidth,y=max(1,min(8,horizontal.maxTotalThreadsPerThreadgroup/x))
            e.dispatchThreads(MTLSize(width:source.width,height:source.height,depth:1),threadsPerThreadgroup:MTLSize(width:x,height:y,depth:1));e.endEncoding()
        }
        guard let e=cmd.makeRenderCommandEncoder(descriptor:output) else{throw DisplayD7Error.command}
        var p=SIMD4<Float>(cfg.bloom,Float(cfg.radius),isEDR ? 1:0,Self.safeHeadroom(headroom))
        e.setRenderPipelineState(isEDR ? edr:sdr)
        e.setFragmentTexture(source,index:0);e.setFragmentTexture(cfg.bloom>0 ? temporary:source,index:1)
        e.setFragmentBytes(&v,length:16,index:0);e.setFragmentBytes(&p,length:16,index:1)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3);e.endEncoding()
    }
    static func safeHeadroom(_ value:Float)->Float{value.isFinite ? max(1,min(4,value)):1}
}

