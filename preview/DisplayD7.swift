import Foundation
import Metal
import UltimateMetalPacing

// A layer owns the pool of drawable textures. The engine's one- or
// two-command in-flight gate remains independent. Never resize for transient
// adaptive-queue changes, which would add churn during a missed deadline.
enum LotusDrawablePool {
    static func change(enabled:Bool, idle:Bool, synchronized:Bool,
                       screenHz:Int, requestedHz:Int, lowLatency:Bool,
                       current:Int)->Int? {
        guard enabled, idle else{return nil}
        let target=Int(ump_drawable_depth(Double(screenHz), Double(requestedHz),
                                          synchronized ? 1:0, lowLatency ? 1:0))
        return target==0 || current==target ? nil:target
    }
}

// One bounded ring per metric. Preserve the maximum across window rotations.
private struct LotusTimingWindow {
    private let capacity:Int
    private var values=[Double]()
    private var next=0
    private(set) var maximum:Double?
    init(_ capacity:Int){self.capacity=capacity}
    var count:Int{values.count}
    mutating func record(_ seconds:Double){
        maximum=max(maximum ?? seconds, seconds)
        if values.count<capacity {values.append(seconds);return}
        values[next]=seconds
        next+=1
        if next==capacity{next=0}
    }
    mutating func reset(){values.removeAll(keepingCapacity:true);next=0;maximum=nil}
    var ordered:[Double]{values.sorted()}
    static func milliseconds(_ seconds:Double?)->String{
        seconds.map{String(format:"%.2f",$0*1000)} ?? "--"
    }
}

// D7: host-only output policy. No changes to guest timing or raster.
struct DisplayD7Settings:Equatable {
    var edrRequested=false
    var bloom:Float=0
    var pacing=false
    var motion=false
    var radius:Int=2
    var halfBloom=false
    var reuseScratch=false
    var adaptiveBloom=false
    var directEDR=false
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
    // D11: count all submissions and observed callbacks in the current
    // generation. A missing or zero timestamp is not proof of a drop.
    private(set) var submissions=0,callbacks=0,validTimestamps=0
    var callbackCoverage:Double?{submissions>0 ? Double(callbacks)/Double(submissions):nil}
    var timestampCoverage:Double?{submissions>0 ? Double(validTimestamps)/Double(submissions):nil}
    var unobserved:Int{max(0,submissions-callbacks)}
    var sufficientCoverage:Bool{
        submissions>=150 && callbacks<=submissions && intervalCount>=149 &&
            (timestampCoverage ?? 0)>=0.95
    }
    mutating func noteSubmission(token:UInt64){
        guard token==generation else{return}
        submissions+=1
    }
    private var last:Double?
    private var samples=LotusTimingWindow(240)
    private(set) var target=120
    mutating func reset(fps:Int){
        generation &+= 1
        target=max(1,min(1000,fps));dropped=0;invalid=0;late=0;intervalCount=0
        submissions=0;callbacks=0;validTimestamps=0
        last=nil;samples.reset()
    }
    mutating func record(time:Double,token:UInt64) {
        guard token==generation else{return}
        callbacks+=1
        if time==0{dropped+=1;return}
        guard time.isFinite,time>0 else{invalid+=1;return}
        if let prev=last {
            let dt=time-prev
            guard dt>0 else{invalid+=1;return}
            // A gap may reflect VRR, a pause or the compositor, not necessarily
            // an application drop. Label it late instead of inferring drops.
            if dt>1.5/Double(target){late+=1}
            intervalCount+=1;samples.record(dt)
        }
        validTimestamps+=1;last=time
    }
    private func sample(_ p:Double, in a:[Double])->Double? {
        guard !a.isEmpty,p.isFinite else{return nil}
        return a[Int((Double(a.count-1)*max(0,min(1,p))).rounded(.up))]
    }
    func percentile(_ p:Double)->Double? {sample(p,in:samples.ordered).map{$0*1000}}
    var maximumMS:Double?{samples.maximum.map{$0*1000}}
    var summary:String{
        let sorted=samples.ordered
        let p50=LotusTimingWindow.milliseconds(sample(0.5,in:sorted))
        let p95=LotusTimingWindow.milliseconds(sample(0.95,in:sorted))
        let p99=LotusTimingWindow.milliseconds(sample(0.99,in:sorted))
        let worst=LotusTimingWindow.milliseconds(samples.maximum)
        let coverage=timestampCoverage.map{String(format:"%.1f%%",$0*100)} ?? "--"
        return "Request \(target) Hz | recent p50/p95 \(p50)/\(p95) ms | recent p99 \(p99) ms | max since reset \(worst) ms | late \(late) | no timestamp \(dropped) | invalid \(invalid) | n \(intervalCount) | submitted \(submissions) callbacks \(callbacks) valid \(validTimestamps) unobserved \(unobserved) coverage \(coverage)"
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
// D8: threshold in linear light before averaging the 2x2 pixel blocks.
kernel void d8_prefilter(texture2d<float,access::read> src [[texture(0)]],
    texture2d<half,access::write> dst [[texture(1)]],constant float4 &v [[buffer(0)]],
    uint2 id [[thread_position_in_grid]]) {
    if(id.x>=dst.get_width()||id.y>=dst.get_height())return;
    int2 p=int2(id)*2;
    float3 c=d7_highlight(src,p,v)+d7_highlight(src,p+int2(1,0),v)
        +d7_highlight(src,p+int2(0,1),v)+d7_highlight(src,p+int2(1,1),v);
    dst.write(half4(half3(c*0.25),0),id);
}
kernel void d8_horizontal(texture2d<half,access::read> src [[texture(0)]],
    texture2d<half,access::write> dst [[texture(1)]],constant uint &radius [[buffer(0)]],
    uint2 id [[thread_position_in_grid]]) {
    if(id.x>=dst.get_width()||id.y>=dst.get_height())return;
    float3 sum=float3(0);
    for(int i=-2;i<=2;++i){
        int x=int(id.x)+i*int(radius);
        if(x>=0&&x<int(src.get_width()))sum+=d7_weights[i+2]*float3(src.read(uint2(x,id.y)).rgb);
    }
    dst.write(half4(half3(sum),0),id);
}
fragment float4 d7_output(D7V in [[stage_in]],texture2d<float,access::read> src [[texture(0)]],
    texture2d<float,access::sample> horizontal [[texture(1)]],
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
            if(settings.y<0){
                // Half-res image: sample at full-pixel centres mapped into
                // the 2x2 block grid. Zero outside the allocated texture.
                constexpr sampler linear(coord::pixel,address::clamp_to_zero,filter::linear);
                float2 uv=(float2(p)+0.5)*0.5;
                float r=-settings.y;
                for(int i=-2;i<=2;++i)
                    halo+=d7_weights[i+2]*horizontal.sample(linear,uv+float2(0,float(i)*r)).rgb;
            }else{
                for(int i=-2;i<=2;++i){
                    int2 q=p+int2(0,i*int(settings.y));
                    if(d7_inside(q,v)&&all(q>=0)&&q.x<int(horizontal.get_width())&&q.y<int(horizontal.get_height()))
                        halo+=d7_weights[i+2]*horizontal.read(uint2(q)).rgb;
                }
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
    private let prefilter:MTLComputePipelineState,halfHorizontal:MTLComputePipelineState
    private let scratchPool=DisplayD8ScratchPool()
    var poolSummary:String{scratchPool.summary}
    func purgeIdleScratch(){scratchPool.purgeIdle()}
    private let sdr:MTLRenderPipelineState,edr:MTLRenderPipelineState
    init(device:MTLDevice)throws {
        self.device=device
        let lib=try device.makeLibrary(source:d7MetalSource,options:nil)
        guard let h=lib.makeFunction(name:"d7_horizontal"),let v=lib.makeFunction(name:"d7_vertex"),
              let f=lib.makeFunction(name:"d7_output"),
              let a=lib.makeFunction(name:"d8_prefilter"),let b=lib.makeFunction(name:"d8_horizontal") else{throw DisplayD7Error.pipeline}
        horizontal=try device.makeComputePipelineState(function:h)
        prefilter=try device.makeComputePipelineState(function:a)
        halfHorizontal=try device.makeComputePipelineState(function:b)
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
    func borrow(width:Int,height:Int,bloom:Bool,half:Bool,reuse:Bool,command:MTLCommandBuffer)throws->DisplayD8Scratch {
        let key=DisplayD8ScratchKey(width:width,height:height,bloom:bloom,half:half && bloom)
        guard key.bytes>0,key.bytes<=64*1024*1024 else{throw DisplayD7Error.texture}
        let make:()->DisplayD8Scratch?={
            let a=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:width,height:height,mipmapped:false)
            a.storageMode = .private;a.usage=[.shaderRead,.renderTarget]
            guard let source=self.device.makeTexture(descriptor:a) else{return nil}
            if !bloom{return DisplayD8Scratch(source:source,temporary:nil,bright:nil)}
            let b=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:key.blurWidth,height:key.blurHeight,mipmapped:false)
            b.storageMode = .private;b.usage=[.shaderRead,.shaderWrite]
            guard let temp=self.device.makeTexture(descriptor:b) else{return nil}
            let bright=key.half ? self.device.makeTexture(descriptor:b):nil
            if key.half && bright==nil{return nil}
            return DisplayD8Scratch(source:source,temporary:temp,bright:bright)
        }
        // A lease is pinned until completion, or until a discarded uncommitted
        // buffer releases its completion closure. Never recycle live surfaces.
        let lease=try scratchPool.take(key:key,reuse:reuse,make:make)
        command.addCompletedHandler{[lease] _ in lease.finish()}
        return lease.scratch
    }
    func encode(_ cmd:MTLCommandBuffer,source:MTLTexture,temporary:MTLTexture?,bright:MTLTexture?=nil,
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
            let half=cfg.halfBloom
            let bw=half ? (source.width+1)/2:source.width,bh=half ? (source.height+1)/2:source.height
            guard let t=temporary,t.width==bw,t.height==bh,t.device===device,
                  t.pixelFormat == .rgba16Float,t.usage.contains(.shaderRead),t.usage.contains(.shaderWrite),
                  t !== target,t !== source,t.parent==nil,t.buffer==nil else{throw DisplayD7Error.command}
            func dispatch(_ e:MTLComputeCommandEncoder,_ pipe:MTLComputePipelineState) {
                let x=pipe.threadExecutionWidth,y=max(1,min(8,pipe.maxTotalThreadsPerThreadgroup/x))
                e.dispatchThreads(MTLSize(width:bw,height:bh,depth:1),threadsPerThreadgroup:MTLSize(width:x,height:y,depth:1))
                e.endEncoding()
            }
            var r=UInt32(half ? max(1,(cfg.radius+1)/2):cfg.radius)
            if half{
                guard let b=bright,b.width==bw,b.height==bh,b.device===device,
                      b.pixelFormat == .rgba16Float,b.usage.contains(.shaderRead),b.usage.contains(.shaderWrite),
                      b !== source,b !== target,b !== t,b.parent==nil,b.buffer==nil,
                      let e=cmd.makeComputeCommandEncoder() else{throw DisplayD7Error.command}
                e.setComputePipelineState(prefilter);e.setTexture(source,index:0);e.setTexture(b,index:1)
                e.setBytes(&v,length:16,index:0);dispatch(e,prefilter)
                guard let h=cmd.makeComputeCommandEncoder() else{throw DisplayD7Error.command}
                h.setComputePipelineState(halfHorizontal);h.setTexture(b,index:0);h.setTexture(t,index:1)
                h.setBytes(&r,length:4,index:0);dispatch(h,halfHorizontal)
            }else{
                guard let e=cmd.makeComputeCommandEncoder() else{throw DisplayD7Error.command}
                e.setComputePipelineState(horizontal);e.setTexture(source,index:0);e.setTexture(t,index:1)
                e.setBytes(&v,length:16,index:0);e.setBytes(&r,length:4,index:1);dispatch(e,horizontal)
            }
        }
        guard let e=cmd.makeRenderCommandEncoder(descriptor:output) else{throw DisplayD7Error.command}
        let radius=cfg.halfBloom ? -Float(max(1,(cfg.radius+1)/2)):Float(cfg.radius)
        var p=SIMD4<Float>(cfg.bloom,radius,isEDR ? 1:0,Self.safeHeadroom(headroom))
        e.setRenderPipelineState(isEDR ? edr:sdr)
        e.setFragmentTexture(source,index:0);e.setFragmentTexture(cfg.bloom>0 ? temporary:source,index:1)
        e.setFragmentBytes(&v,length:16,index:0);e.setFragmentBytes(&p,length:16,index:1)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3);e.endEncoding()
    }
    static func safeHeadroom(_ value:Float)->Float{value.isFinite ? max(1,min(4,value)):1}
}


// D8 scratch cache is independent of guest textures. Total tracked logical
// bytes include active and idle leases. No unbounded allocation fallback.
struct DisplayD8ScratchKey:Equatable {
    let width:Int,height:Int,bloom:Bool,half:Bool
    var blurWidth:Int{half ? (width+1)/2:width}
    var blurHeight:Int{half ? (height+1)/2:height}
    var bytes:Int{
        guard width>0,height>0,width<=8192,height<=8192 else{return 0}
        return width*height*4+(bloom ? blurWidth*blurHeight*(half ? 16:8):0)
    }
}
struct DisplayD8Scratch {let source:MTLTexture,temporary:MTLTexture?,bright:MTLTexture?}
final class DisplayD8ScratchLease {
    let scratch:DisplayD8Scratch
    private let lock=NSLock()
    private var release:(()->Void)?
    init(_ scratch:DisplayD8Scratch,release:@escaping ()->Void){self.scratch=scratch;self.release=release}
    func finish(){
        lock.lock();let f=release;release=nil;lock.unlock();f?()
    }
    deinit{finish()}
}
final class DisplayD8ScratchPool {
    private let lock=NSLock()
    private let budget:Int
    private var idle:[(DisplayD8ScratchKey,DisplayD8Scratch)]=[]
    private var bytes=0,active=0,hits=0,allocs=0,refused=0
    private var generation:UInt64=0
    init(budget:Int=96*1024*1024){self.budget=max(0,budget)}
    var summary:String{
        lock.lock();defer{lock.unlock()}
        return "Scratch active \(active) idle \(idle.count) bytes \(bytes) hits \(hits) alloc \(allocs) refused \(refused)"
    }
    func take(key:DisplayD8ScratchKey,reuse:Bool,make:()->DisplayD8Scratch?)throws->DisplayD8ScratchLease{
        lock.lock();defer{lock.unlock()}
        let cost=key.bytes
        guard cost>0,cost<=budget else{refused+=1;throw DisplayD7Error.texture}
        let scratch:DisplayD8Scratch
        if reuse,let i=idle.lastIndex(where:{$0.0==key}){
            scratch=idle.remove(at:i).1;hits+=1
        }else{
            while !idle.isEmpty && (bytes>budget-cost || !reuse){
                bytes-=idle.removeFirst().0.bytes
            }
            guard bytes<=budget-cost,let made=make() else{refused+=1;throw DisplayD7Error.texture}
            scratch=made;bytes+=cost;allocs+=1
        }
        active+=1
        let token=generation
        return DisplayD8ScratchLease(scratch){[weak self] in
            self?.put(key:key,scratch:scratch,reuse:reuse,generation:token)
        }
    }
    func purgeIdle(){
        lock.lock();defer{lock.unlock()}
        generation &+= 1
        for entry in idle{bytes-=entry.0.bytes}
        idle.removeAll(keepingCapacity:true)
    }
    private func put(key:DisplayD8ScratchKey,scratch:DisplayD8Scratch,reuse:Bool,generation token:UInt64){
        lock.lock();defer{lock.unlock()}
        active-=1
        if reuse && token==generation{
            // Keep the most recently returned surfaces; small stale entries
            // must not prevent reuse of a new output resolution.
            while idle.count>=4{bytes-=idle.removeFirst().0.bytes}
            idle.append((key,scratch))
        }else{bytes-=key.bytes}
    }
}

// MiSTer shadow-mask file compatibility, original parser. Input assets are
// user-supplied; this does not redistribute any third-party mask patterns.
// https://github.com/MiSTer-devel/ShadowMasks_MiSTer (format specification).
// Main_MiSTer legacy v1 defaults to on nibble 2 / off nibble A.
enum DisplayD8MaskError:Error {case size,syntax,dimension,duplicate}
struct DisplayD8MaskVariant {
    let minimumHeight:Int,width:Int,height:Int,cells:[UInt16]
    // RGB palette bits (4,2,1); inactive gain off/16, active 1+on/16.
    static func color(_ word:UInt16)->SIMD4<Float16>{
        let palette=word>>8,high=Float16(1)+Float16((word>>4)&15)/16,low=Float16(word&15)/16
        return SIMD4(palette&4 != 0 ? high:low,palette&2 != 0 ? high:low,palette&1 != 0 ? high:low,1)
    }
    func texture(device:MTLDevice,rotated:Bool)throws->MTLTexture {
        let w=rotated ? height:width,h=rotated ? width:height
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:w,height:h,mipmapped:false)
        d.storageMode = .shared;d.usage = .shaderRead
        guard let t=device.makeTexture(descriptor:d) else{throw DisplayD7Error.texture}
        var colors=[SIMD4<Float16>]()
        for y in 0..<h{for x in 0..<w{
            let sx=rotated ? y:x,sy=rotated ? height-1-x:y
            colors.append(Self.color(cells[sy*width+sx]))
        }}
        colors.withUnsafeBytes{t.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w*8)}
        return t
    }
}
struct DisplayD8MaskFile {
    let variants:[DisplayD8MaskVariant]
    static func load(url:URL)throws->Self{
        let file=try FileHandle(forReadingFrom:url);defer{try? file.close()}
        let d=try file.read(upToCount:65537) ?? Data()
        guard d.count<=65536,let s=String(data:d,encoding:.utf8) else{throw DisplayD8MaskError.size}
        return try parse(s)
    }
    static func parse(_ raw:String)throws->Self {
        guard raw.utf8.count<=65536 else{throw DisplayD8MaskError.size}
        let lines=raw.replacingOccurrences(of:"\u{FEFF}",with:"").components(separatedBy:.newlines).map{
            $0.split(separator:"#",maxSplits:1,omittingEmptySubsequences:false).first.map(String.init)?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        }.filter{!$0.isEmpty}
        guard !lines.isEmpty else{throw DisplayD8MaskError.syntax}
        func parts(_ s:String)->[String]{s.split(separator:",",omittingEmptySubsequences:false).map{$0.trimmingCharacters(in:.whitespaces)}}
        var i=0,result=[DisplayD8MaskVariant](),seen=Set<Int>()
        while i<lines.count{
            var minHeight=0,version2=false
            if lines[i].lowercased().hasPrefix("resolution="){
                guard let h=Int(lines[i].dropFirst(11)),h>=0,h<=16384 else{throw DisplayD8MaskError.syntax}
                minHeight=h;i+=1
            }else if !result.isEmpty{throw DisplayD8MaskError.syntax}
            if i<lines.count && lines[i].lowercased()=="v2"{version2=true;i+=1}
            guard i<lines.count else{throw DisplayD8MaskError.syntax}
            let dim=parts(lines[i]);i+=1
            guard dim.count==2,let w=Int(dim[0]),let h=Int(dim[1]),(1...16).contains(w),(1...16).contains(h) else{throw DisplayD8MaskError.dimension}
            guard !seen.contains(minHeight),result.count<32 else{throw DisplayD8MaskError.duplicate}
            seen.insert(minHeight)
            var cells=[UInt16]()
            for _ in 0..<h{
                guard i<lines.count else{throw DisplayD8MaskError.syntax}
                let row=parts(lines[i]);i+=1
                guard row.count==w else{throw DisplayD8MaskError.dimension}
                for c in row{
                    guard !c.isEmpty,c.count<=(version2 ? 3:1),
                          c.utf8.allSatisfy({(48...57).contains($0)||(65...70).contains($0)||(97...102).contains($0)}),
                          let v=UInt16(c,radix:16),v<=(version2 ? 0x7ff:7) else{throw DisplayD8MaskError.syntax}
                    cells.append(version2 ? v:(v<<8)|0x2a)
                }
            }
            result.append(DisplayD8MaskVariant(minimumHeight:minHeight,width:w,height:h,cells:cells))
        }
        return Self(variants:result.sorted{$0.minimumHeight<$1.minimumHeight})
    }
    func variant(forHeight height:Int)->DisplayD8MaskVariant?{variants.last{$0.minimumHeight<=height}}
}

// D9: presentation-only budget governor. The requested preference is
// immutable. GPU completion timestamps—not CPU time or late scanout alone—
// drive adaptation. One step per generation; old command buffers cannot
// immediately degrade the new tier again.
enum DisplayD9BloomTier:Int,Equatable {case off=0,half=1,full=2}
struct DisplayD9AdaptiveBloom {
    struct Context:Equatable {
        let maximum:DisplayD9BloomTier
        let strength:Float,radius:Int,width:Int,height:Int,fps:Int
        let edr:Bool
    }
    private var context:Context?
    private(set) var generation:UInt64=0,tier:DisplayD9BloomTier = .off
    private(set) var downgraded=0,recovered=0,scratchFailures=0,windows=0
    private(set) var lastGPUP90:Double?
    private var samples=[Double](),heavy=0,quiet=0
    static let windowSize=45
    var active:Bool{context != nil}
    mutating func invalidate(){
        generation &+= 1;context=nil;tier = .off
        downgraded=0;recovered=0;scratchFailures=0;windows=0
        lastGPUP90=nil;clearEvidence()
    }
    private mutating func clearEvidence(){
        samples.removeAll(keepingCapacity:true);heavy=0;quiet=0
    }
    mutating func prepare(_ requested:DisplayD7Settings,width:Int,height:Int,fps:Int,edr:Bool,live:Bool)->DisplayD7Settings{
        let r=requested.normalized
        // An offscreen diagnostic must not disturb a live policy.
        guard live else{return r}
        guard r.adaptiveBloom,r.bloom>0,width>0,height>0 else{
            if active{invalidate()};return r
        }
        let c=Context(maximum:r.halfBloom ? .half:.full,strength:r.bloom,radius:r.radius,
                      width:width,height:height,fps:(1...1000).contains(fps) ? fps:60,edr:edr)
        if c != context{
            invalidate();context=c;tier=c.maximum
        }
        return effective(r)
    }
    func effective(_ requested:DisplayD7Settings)->DisplayD7Settings{
        var r=requested.normalized
        guard active && r.adaptiveBloom else{return r}
        if tier == .off{r.bloom=0}
        else if tier == .half{r.halfBloom=true}
        return r
    }
    private mutating func move(_ next:DisplayD9BloomTier){
        guard tier != next else{return}
        if next.rawValue<tier.rawValue{downgraded+=1}else{recovered+=1}
        tier=next;generation &+= 1;clearEvidence()
    }
    mutating func scratchFailed(token:UInt64){
        guard token==generation,active,tier != .off else{return}
        scratchFailures+=1
        if let next=DisplayD9BloomTier(rawValue:tier.rawValue-1){move(next)}
    }
    mutating func completed(gpuSeconds:Double?,ok:Bool,token:UInt64){
        guard token==generation,let c=context else{return}
        guard ok,let g=gpuSeconds,g.isFinite,g>0,g<=10 else{clearEvidence();return}
        samples.append(g)
        guard samples.count==Self.windowSize else{return}
        let a=samples.sorted(),p=a[(a.count*9+9)/10-1]
        samples.removeAll(keepingCapacity:true);windows+=1;lastGPUP90=p
        let budget=1/Double(c.fps)
        if p>budget*0.85{
            heavy=min(2,heavy+1);quiet=0
            if heavy==2,tier != .off,let next=DisplayD9BloomTier(rawValue:tier.rawValue-1){move(next)}
        }else if p<=budget*0.45{
            heavy=0;quiet=min(8,quiet+1)
            if quiet==8,tier.rawValue<c.maximum.rawValue,let next=DisplayD9BloomTier(rawValue:tier.rawValue+1){move(next)}
        }else{heavy=0;quiet=0}
    }
    var summary:String{
        guard let c=context else{return "Bloom governor inactive"}
        let gpu=lastGPUP90.map{String(format:"%.2f",$0*1000)} ?? "--"
        return "Bloom \(tier)/\(c.maximum) | GPU p90 \(gpu) ms | windows \(windows) down \(downgraded) up \(recovered) scratch \(scratchFailures)"
    }
}

// D9 session boundary for hosts that swap game adapters (Lotus Trilogy).
// The host must stop producing frames, quiesce, then reopen only after
// GPU completion; it remains responsible for CPU/audio/input lifecycles.
struct DisplayD9SessionGate {
    private(set) var generation:UInt64=0
    private(set) var accepting=true
    mutating func quiesce(){if accepting{accepting=false;generation &+= 1}}
    @discardableResult mutating func reopen(inFlight:Int)->Bool{
        guard !accepting,inFlight==0 else{return false}
        accepting=true;generation &+= 1;return true
    }
    func permits(_ token:UInt64)->Bool{accepting && token==generation}
}

// D10 host-only realtime protection. Use observed guest field delivery,
// never change guest clocks or schedule CPU/audio from a display callback.
enum DisplayD10Tier:Int,Equatable {case requested=0,efficient=1,protect=2
    func hostFPS(_ requested:Int)->Int{self == .requested ? requested:min(requested,60)}
    var allowCompensation:Bool{self == .requested}
    var allowBlend:Bool{self != .protect}
    var allowEDR:Bool{self != .protect}
}
struct DisplayD10Governor {
    private(set) var tier:DisplayD10Tier = .requested
    private(set) var enabled=false,requestedFPS=60
    private(set) var nominalFields=50.0
    private(set) var down=0,up=0,windows=0
    // D11: a recovery that collapses soon afterward doubles the next
    // healthy-window requirement. Bounded and reset only by new settings.
    private(set) var recoveryWindows=12,failedRecoveries=0
    private var probation=0
    private(set) var lastFields:Double?
    private var anchor:(time:Double,fields:UInt64)?
    private var hot=0,quiet=0
    mutating func configure(enabled:Bool,requestedFPS:Int,nominalFields:Double){
        let fps=(1...1000).contains(requestedFPS) ? requestedFPS:60
        let nominal=nominalFields.isFinite && nominalFields>0 && nominalFields<=1000 ? nominalFields:50
        guard self.enabled != enabled || self.requestedFPS != fps || self.nominalFields != nominal else{return}
        self.enabled=enabled;self.requestedFPS=fps;self.nominalFields=nominal
        tier = .requested;down=0;up=0;windows=0;recoveryWindows=12;failedRecoveries=0;lastFields=nil;reanchor()
    }
    mutating func reanchor(){anchor=nil;hot=0;quiet=0;probation=0;lastFields=nil}
    var effectiveFPS:Int{tier.hostFPS(requestedFPS)}
    @discardableResult mutating func observe(time:Double,fields:UInt64)->Bool{
        guard enabled,time.isFinite,time>=0 else{return false}
        guard let a=anchor else{anchor=(time,fields);return false}
        guard time>=a.time,fields>=a.fields,time-a.time<=5 else{reanchor();anchor=(time,fields);return false}
        let elapsed=time-a.time
        guard elapsed>=1 else{return false}
        anchor=(time,fields)
        let rate=Double(fields-a.fields)/elapsed
        lastFields=rate;windows+=1
        // Two slow one-second windows; recover after 12 healthy windows,
        // increasing to 24/48 after a failed recovery within six windows.
        // Never adapt based on render FPS or missing timestamps.
        if rate<nominalFields*0.90{
            hot=min(2,hot+1);quiet=0
            if hot==2,let next=DisplayD10Tier(rawValue:tier.rawValue+1){
                if probation>0{
                    recoveryWindows=min(48,recoveryWindows*2);failedRecoveries+=1
                }
                probation=0;tier=next;down+=1;hot=0;quiet=0;return true
            }
        }else if rate>=nominalFields*0.97 && rate<=nominalFields*1.10{
            quiet=min(recoveryWindows,quiet+1);hot=0
            if quiet==recoveryWindows,let next=DisplayD10Tier(rawValue:tier.rawValue-1){
                tier=next;up+=1;hot=0;quiet=0;probation=6;return true
            }
        }else{hot=0;quiet=0}
        if probation>0{probation-=1}
        return false
    }
    var summary:String{
        guard enabled else{return "Realtime protection inactive"}
        let fields=lastFields.map{String(format:"%.2f",$0)} ?? "--"
        return "QoS \(tier) | request \(requestedFPS)/effective \(effectiveFPS) Hz | guest \(fields) fields/s | windows \(windows) down \(down) up \(up) recovery \(recoveryWindows) failed recoveries \(failedRecoveries)"
    }
}
// Qualification observes completed real drawable submissions. A reduced tier
// cannot satisfy a motion-flow requirement it intentionally disables; it
// must instead demonstrate the actual reduced rendering policy.
enum DisplayD10SmokeGate {
    static func motionQualified(compensatedPairs:Int,tier:DisplayD10Tier?,downgrades:Int,
                                reducedDraws:Int,policyViolations:Int)->Bool{
        guard policyViolations==0 else{return false}
        if compensatedPairs>20{return true}
        guard let tier=tier,tier != .requested,downgrades>0 else{return false}
        return reducedDraws>20
    }
}
// Diagnostic only: bounded recent samples, never a feedback path into the
// emulated clock. Main-thread draw and worker handoff durations measured
// independently. Missing/invalid values do not become zero samples.
struct DisplayD10Timing {
    private var values=LotusTimingWindow(120)
    mutating func record(_ seconds:Double){
        guard seconds.isFinite,seconds>=0,seconds<=10 else{return}
        values.record(seconds)
    }
    mutating func reset(){values.reset()}
    var count:Int{values.count}
    var p90:Double?{count==0 ? nil:values.ordered[(count*9+9)/10-1]*1000}
    var summary:String{
        guard count>0 else{return "--"}
        let ordered=values.ordered
        let p90=ordered[(count*9+9)/10-1]
        let p99=ordered[(count*99+99)/100-1]
        return String(format:"%.2f ms (n=%d) p99 %.2f ms max %.2f ms",p90*1000,count,p99*1000,(values.maximum ?? 0)*1000)
    }
}

// Main-thread wakeups only. The audio budget and video timeline still decide
// whether a tick may advance a field. Never block AppKit on a kernel wait.
final class LotusTickSource {
    private var regular: Timer?
    private var precise: DispatchSourceTimer?
    private var generation = 0
    private var stopped = false
    private let enabled: Bool
    private let foreground: () -> Bool
    private let tick: () -> Void
    var usingStrict: Bool { precise != nil }

    init(enabled: Bool, foreground: @escaping () -> Bool, tick: @escaping () -> Void) {
        self.enabled = enabled
        self.foreground = foreground
        self.tick = tick
        arm(strict: enabled && foreground())
    }

    private func arm(strict: Bool) {
        generation += 1
        let current = generation
        regular?.invalidate()
        regular = nil
        precise?.cancel()
        precise = nil
        if strict {
            let source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
            source.schedule(deadline: .now() + .milliseconds(2), repeating: .milliseconds(2), leeway: .nanoseconds(0))
            source.setEventHandler { [weak self] in self?.fire(current) }
            precise = source
            source.activate()
        } else {
            regular = Timer.scheduledTimer(withTimeInterval: 0.002, repeats: true) { [weak self] _ in
                self?.fire(current)
            }
        }
    }

    private func fire(_ current: Int) {
        guard !stopped, generation == current else { return }
        let strict = enabled && foreground()
        if strict != usingStrict { arm(strict: strict) }
        tick()
    }

    func invalidate() {
        stopped = true
        regular?.invalidate()
        regular = nil
        precise?.cancel()
        precise = nil
    }
    deinit { invalidate() }
}
