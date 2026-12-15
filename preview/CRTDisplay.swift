import Foundation
import Metal
import MetalFX

private let w=320,h=200,rgbaBytes=320*200*4
private let shader="""
#include <metal_stdlib>
using namespace metal;
struct VOut { float4 position [[position]]; float2 uv; };
// Motion estimation runs once per used adjacent source pair, at 40x25
// tiles. Search an 8-pixel radius, coarse then refine, using sampled RGB
// absolute differences and a small preference for short motion vectors.
float lotus_motion_cost(texture2d<float,access::read> a,texture2d<float,access::read> b,
                        int2 origin,int2 shift) {
    int2 size=int2(a.get_width(),a.get_height());
    if(any(origin+shift<int2(0)) || any(origin+shift+int2(7)>=size)) return 8.0;
    float cost=0.0;
    for(int y=1;y<8;y+=2) for(int x=1;x<8;x+=2){
        int2 p=origin+int2(x,y);
        float3 diff=abs(a.read(uint2(p)).rgb-b.read(uint2(p+shift)).rgb);
        cost+=(diff.r+diff.g+diff.b)/3.0;
    }
    return cost/16.0+0.0008*float(abs(shift.x)+abs(shift.y));
}
float4 lotus_motion_vector(texture2d<float,access::read> a,texture2d<float,access::read> b,int2 origin){
    float zero=lotus_motion_cost(a,b,origin,int2(0)),best=zero;
    int2 vector=int2(0);
    for(int y=-8;y<=8;y+=4)for(int x=-8;x<=8;x+=4){
        int2 d=int2(x,y);float cost=lotus_motion_cost(a,b,origin,d);
        if(cost<best){best=cost;vector=d;}
    }
    int2 coarse=vector;
    for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++){
        int2 d=clamp(coarse+int2(x,y),int2(-8),int2(8));
        float cost=lotus_motion_cost(a,b,origin,d);
        if(cost<best){best=cost;vector=d;}
    }
    float confidence=(zero-best>0.025 && best<0.095)?1.0:0.0;
    return float4(float2(vector),confidence,best);
}
kernel void lotus_motion_tiles(texture2d<float,access::read> old [[texture(0)]],
                               texture2d<float,access::read> current [[texture(1)]],
                               texture2d<half,access::write> forward [[texture(2)]],
                               texture2d<half,access::write> backward [[texture(3)]],
                               uint2 tile [[thread_position_in_grid]]){
    if(tile.x>=forward.get_width()||tile.y>=forward.get_height())return;
    int2 origin=int2(tile)*8;
    forward.write(half4(lotus_motion_vector(old,current,origin)),tile);
    backward.write(half4(lotus_motion_vector(current,old,origin)),tile);
}

vertex VOut amiga_crt_vertex(uint id [[vertex_id]]) {
    constexpr float2 pos[]={{-1,1},{-1,-1},{1,1},{1,-1}};
    constexpr float2 uv[]={{0,0},{0,1},{1,0},{1,1}};
    return {float4(pos[id],0,1),uv[id]};
}
float3 lotus_shadow_mask(texture2d<float,access::read> pattern,float2 local,float4 settings) {
    // All coordinates are physical drawable pixels. The strength fades
    // below useful magnification to avoid color aliasing in tiny windows.
    if(settings.x<2.0 || settings.y<=0.0)return float3(1.0);
    uint2 p=uint2(max(float2(0),floor(local)))/uint(max(1.0,settings.z));
    float3 cell=pattern.read(uint2(p.x%pattern.get_width(),p.y%pattern.get_height())).rgb;
    return mix(float3(1.0),cell,settings.y)*settings.w;
}
float4 display_grade(float4 raw, float4 p) {
    if(all(p==float4(1.0)))return raw;
    float l=dot(raw.rgb,float3(0.2126,0.7152,0.0722));
    float3 c=mix(float3(l),raw.rgb,p.z);
    c=(c-0.5)*p.y+0.5;
    c=pow(clamp(c*p.x,0.0,1.0),float3(1.0/p.w));
    return float4(c,raw.a);
}
float4 display_edge(float4 raw,float2 local,float2 size,float4 p){
    if(p.x==0.0 && p.y==0.0)return raw;
    float2 n=2.0*local/size-1.0;
    float shade=1.0-p.x*clamp(dot(n,n)*0.5,0.0,1.0);
    if(p.y>0.0){
        float radius=p.y*min(size.x,size.y);
        float2 q=abs(local-size*0.5)-size*0.5+radius;
        float d=length(max(q,float2(0.0)))+min(max(q.x,q.y),0.0)-radius;
        shade*=clamp(0.5-d,0.0,1.0);
    }
    return float4(raw.rgb*shade,raw.a);
}
// D4: bounded separable interpolation, optional fixed-support upscalers.
float display_sinc(float x) {
    if(abs(x)<1e-6)return 1.0;
    if(x==round(x))return 0.0;
    float p=3.141592653589793*x;return sin(p)/p;
}
float display_weight(float d,uint mode) {
    float x=abs(d);
    if(mode==3u){
        if(x<1.0)return ((1.5*x-2.5)*x)*x+1.0;
        if(x<2.0)return ((-0.5*x+2.5)*x-4.0)*x+2.0;
        return 0.0;
    }
    float r=mode==5u?3.0:2.0;
    return x<r?display_sinc(x)*display_sinc(x/r):0.0;
}
float4 display_base_sample(texture2d<float> tex,float2 uv,bool soft,uint mode,bool optimized) {
    constexpr sampler nearest(coord::normalized,address::clamp_to_edge,filter::nearest);
    constexpr sampler linear(coord::normalized,address::clamp_to_edge,filter::linear);
    if(mode==0u)return soft?tex.sample(linear,uv):tex.sample(nearest,uv);
    if(mode==1u)return tex.sample(nearest,uv);
    if(mode==2u || mode>5u)return tex.sample(linear,uv);
    float2 size=float2(tex.get_width(),tex.get_height());
    float2 xy=clamp(uv,0.0,1.0)*size-0.5;
    int2 base=int2(floor(xy));float2 f=fract(xy);
    int r=mode==5u?3:2,n=2*r;
    float wx[6],wy[6];
    for(int i=0;i<n;++i){float d=float(i+1-r);wx[i]=display_weight(d-f.x,mode);wy[i]=display_weight(d-f.y,mode);}
    if(optimized){
        float sx=0.0,sy=0.0;for(int i=0;i<n;++i){sx+=wx[i];sy+=wy[i];}
        float norm=sx*sy;
        if(abs(norm)<1e-6)return tex.sample(nearest,uv);
        float4 total=float4(0.0);
        for(int j=0;j<n;++j){
            if(wy[j]==0.0)continue;
            float4 row=float4(0.0);
            for(int i=0;i<n;++i){
                if(wx[i]==0.0)continue;
                int2 p=clamp(base+int2(i+1-r,j+1-r),int2(0),int2(size)-1);
                row+=tex.sample(nearest,(float2(p)+0.5)/size)*wx[i];
            }
            total+=row*wy[j];
        }
        return clamp(total/norm,0.0,1.0);
    }
    float4 sum=float4(0.0);float norm=0.0;
    for(int j=0;j<n;++j)for(int i=0;i<n;++i){
        int2 p=clamp(base+int2(i+1-r,j+1-r),int2(0),int2(size)-1);
        float k=wx[i]*wy[j];
        sum+=tex.sample(nearest,(float2(p)+0.5)/size)*k;norm+=k;
    }
    if(abs(norm)<1e-6)return tex.sample(nearest,uv);
    return clamp(sum/norm,0.0,1.0);
}
// Signed source-pixel offsets. Green and alpha remain registered.
// Displace red and blue before the hardware mask, grading and vignette.
float4 display_sample(texture2d<float> tex,float2 uv,bool soft,uint mode,bool optimized,float2 shift){
    float4 c=display_base_sample(tex,uv,soft,mode,optimized);
    if(any(shift!=float2(0.0))){
        float2 delta=shift/float(tex.get_width());
        if(shift.x!=0.0)c.r=display_base_sample(tex,uv-float2(delta.x,0),soft,mode,optimized).r;
        if(shift.y!=0.0)c.b=display_base_sample(tex,uv-float2(delta.y,0),soft,mode,optimized).b;
    }
    return c;
}
inline float4 amiga_crt_color(VOut in,texture2d<float> tex,
                                      constant float4 &crt,
                                      constant float4 &viewport,
                                      constant uint &style,
                                      texture2d<float> previous,
                                      constant float4 &presentation,
                                      texture2d<half> forward,
                                      texture2d<half> backward,
                                      texture2d<float,access::read> maskTile,
                                      constant float4 &maskSettings,
                                      constant float4 &displayTone,
                                      constant float4 &displayEdges,constant float4 &optics,constant float4 &surface) {
    constexpr sampler nearest(coord::normalized,address::clamp_to_edge,filter::nearest);
    // Warp the sampling coordinates only. Phosphor pitch remains anchored
    // to the output raster, including fractional and letterboxed viewports.
    if(optics.x>0.0){
        float2 n=2.0*in.uv-1.0;
        n*=1.0+optics.x*n.yx*n.yx;
        if(any(abs(n)>1.0))return float4(0.0,0.0,0.0,1.0);
        in.uv=0.5*(n+1.0);
    }
    uint filterMode=uint(presentation.w);
    bool optimized=displayEdges.z>0.5;
    bool motionD7=presentation.z>=2.0 || presentation.z<0.0;
    bool deferSamples=presentation.z>=2.0 && presentation.y>0.0 && presentation.y<1.0;
    float4 raw=deferSamples ? float4(0.0) : display_sample(tex,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz);
    // Temporal blending only in the experimental display mode. Large
    // color changes prefer the current frame to limit double images.
    if(presentation.y<1.0){
        float phase=presentation.y;
        float4 old=deferSamples ? float4(0.0) : display_sample(previous,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz);
        if(motionD7 && phase<=0.0)raw=old;
        else if(presentation.z>0.5){
            // Preserve endpoints exactly. At uncertain/occluded pixels
            // choose the closer source field rather than crossfading.
            if(phase<=0.0)raw=old;
            else{
                float2 size=float2(tex.get_width(),tex.get_height());
                float2 location=in.uv*size;
                int2 tile=clamp(int2(location/8.0),int2(0),int2(forward.get_width()-1,forward.get_height()-1));
                float4 f=float4(forward.read(uint2(tile))),b=float4(backward.read(uint2(tile)));
                float2 displacement=f.xy;
                if(f.z<0.5 && b.z>0.5)displacement=-b.xy;
                float2 from=location-phase*displacement;
                float2 to=location+(1.0-phase)*displacement;
                int2 maxTile=int2(forward.get_width()-1,forward.get_height()-1);
                int2 fromTile=clamp(int2(from/8.0),int2(0),maxTile);
                int2 toTile=clamp(int2(to/8.0),int2(0),maxTile);
                float4 mf=float4(forward.read(uint2(fromTile))),mb=float4(backward.read(uint2(toTile)));
                bool trusted=mf.z>0.5 && mb.z>0.5 && length(mf.xy+mb.xy)<=1.5 &&
                    length(mf.xy-displacement)<=1.5 && all(from>=float2(0.0)) && all(to>=float2(0.0)) &&
                    all(from<size) && all(to<size);
                if(trusted){
                    float2 u=from/size,v=to/size;
                    float4 p=display_sample(previous,u,presentation.x>0.5,filterMode,optimized,optics.yz);
                    float4 q=display_sample(tex,v,presentation.x>0.5,filterMode,optimized,optics.yz);
                    float3 diff=abs(p.rgb-q.rgb);
                    float disagreement=max(diff.r,max(diff.g,diff.b));
                    if(disagreement<0.15)raw=mix(p,q,phase);
                    else if(motionD7 && disagreement<0.22){
                        // Narrow confidence transition rather than a hard switch
                        // at 0.15. Strong disagreement still holds an actual field.
                        float4 nearestField=phase<0.5 ?
                            display_sample(previous,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz) :
                            display_sample(tex,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz);
                        raw=mix(mix(p,q,phase),nearestField,smoothstep(0.15,0.22,disagreement));
                    }else if(deferSamples){
                        raw=phase<0.5 ? display_sample(previous,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz) :
                            display_sample(tex,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz);
                    }else raw=phase<0.5?old:raw;
                }else if(deferSamples){
                    raw=phase<0.5 ? display_sample(previous,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz) :
                        display_sample(tex,in.uv,presentation.x>0.5,filterMode,optimized,optics.yz);
                }else raw=phase<0.5?old:raw;
            }
        }else{
            float change=max(abs(raw.r-old.r),max(abs(raw.g-old.g),abs(raw.b-old.b)));
            float weight=mix(phase,1.0,smoothstep(0.12,0.42,change));
            raw=mix(old,raw,weight);
        }
    }
    // Optional source-domain glow: choose the nearer source for the halo.
    // Do not sample an unbound previous texture or modify output alpha.
    if(displayEdges.w>0.0){
        constexpr sampler haloSampler(coord::normalized,address::clamp_to_edge,filter::linear);
        float2 delta=max(1.0,optics.w)/float2(tex.get_width(),tex.get_height());
        float3 halo=float3(0.0);
        float2 taps[4]={float2(delta.x,0.0),float2(-delta.x,0.0),float2(0.0,delta.y),float2(0.0,-delta.y)};
        for(int i=0;i<4;++i){
            float3 c=presentation.y<0.5?previous.sample(haloSampler,in.uv+taps[i]).rgb:tex.sample(haloSampler,in.uv+taps[i]).rgb;
            halo+=max(c-0.5,float3(0.0));
        }
        raw.rgb=clamp(raw.rgb+displayEdges.w*halo*0.25,0.0,1.0);
    }
    float2 local=in.position.xy-viewport.xy;
    // D17: bounded linear-light, highlight-only diffusion. No extra reads at zero.
    if(surface.x>0.0){
        constexpr sampler diffusion(coord::normalized,address::clamp_to_edge,filter::linear);
        float2 d=1.5*max(1.0,optics.w)/float2(tex.get_width(),tex.get_height());
        float2 taps[4]={float2(d.x,0),float2(-d.x,0),float2(0,d.y),float2(0,-d.y)};
        float3 spread=float3(0);
        for(int i=0;i<4;i++){
            float3 c=tex.sample(diffusion,in.uv+taps[i]).rgb;
            float3 lin=pow(max(c,0.0),float3(2.2));
            spread+=lin*smoothstep(0.35,0.85,dot(lin,float3(0.2126,0.7152,0.0722)));
        }
        float3 base=pow(max(raw.rgb,0.0),float3(2.2));
        raw.rgb=pow(clamp(base+surface.x*0.12*spread,0.0,1.0),float3(1.0/2.2));
    }
    // A restrained glass reflection in display coordinates, independent of warp.
    if(surface.y>0.0){
        float2 n=local/viewport.zw;
        float highlight=exp(-18.0*pow(n.y+0.38*n.x-0.18,2.0));
        raw.rgb=mix(raw.rgb,float3(0.52,0.68,0.85),surface.y*0.075*highlight);
    }
    float3 customMask=lotus_shadow_mask(maskTile,local,maskSettings);
    if(surface.w>0.0 && maskSettings.x>=2.0 && maskSettings.y>0.0){
        float3 neighbours=lotus_shadow_mask(maskTile,local+float2(1,0),maskSettings)
                         +lotus_shadow_mask(maskTile,local-float2(1,0),maskSettings)
                         +lotus_shadow_mask(maskTile,local+float2(0,1),maskSettings)
                         +lotus_shadow_mask(maskTile,local-float2(0,1),maskSettings);
        customMask=mix(customMask,neighbours*0.25,surface.w*0.5);
    }
    if(crt.x<=0.0) return display_edge(display_grade(float4(clamp(raw.rgb*customMask,0.0,1.0),raw.a),displayTone),local,viewport.zw,displayEdges);
    float2 size=float2(tex.get_width(),tex.get_height())/max(1.0,optics.w);
    // NeoGeo-compatible presentation overlay. The original SDL filter
    // uses output pixel centres and source-line pitch. Anchor it to the
    // actual game viewport, not letterbox borders.
    if(style!=0u){
        float2 local=in.position.xy-viewport.xy;
        float2 uv=optics.x>0.0 ? in.uv:local/viewport.zw;
        float phase=sin(3.141592653589793*uv.y*size.y);
        if(surface.z>0.0) phase=mix(phase,pow(abs(phase),0.65),surface.z);
        float gain=1.0-0.18*crt.x*phase*phase;
        float3 mask=float3(1.0);
        if(style==2u){
            float2 n=2.0*uv-1.0;
            gain*=1.0-0.10*crt.x*dot(n,n)/2.0;
            uint stripe=uint(max(0.0,floor(local.x)))%3u;
            if(maskSettings.x<0.5)mask=float3(stripe==0u?1.0:1.0-0.06*crt.x,
                        stripe==1u?1.0:1.0-0.06*crt.x,
                        stripe==2u?1.0:1.0-0.06*crt.x);
        }
        // Match the source filter's 8-bit modulation texture quantization.
        float3 modulation=floor(clamp(gain*mask,0.0,1.0)*255.0)/255.0;
        return display_edge(display_grade(float4(clamp(raw.rgb*modulation*customMask,0.0,1.0),raw.a),displayTone),local,viewport.zw,displayEdges);
    }
    float scaleY=1.0/max(fwidth(in.uv.y)*size.y,0.00001);
    float fade=smoothstep(1.0,2.0,scaleY);
    // Phase chosen for distinct bright/dark rows at integer 2x.
    float phase=fract(in.uv.y*size.y);
    float beam=0.5+0.5*cos(6.28318530718*(phase-0.25));
    if(surface.z>0.0){
        float luminance=dot(raw.rgb,float3(0.2126,0.7152,0.0722));
        beam=mix(beam,pow(beam,mix(1.8,0.65,clamp(luminance,0.0,1.0))),surface.z);
    }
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
    if(maskSettings.x>=0.5)grille=float3(1.0);
    // Mild beam gain balances dark rows without crushing black.
    float gain=1.0+crt.w*fade*beam;
    return display_edge(display_grade(float4(clamp(c*scan*grille*gain*customMask,0.0,1.0),raw.a),displayTone),local,viewport.zw,displayEdges);
}
// D12 direct EDR: preserve the intermediate BGRA8 quantization from D7.
// The original SDR output and the bloom path remain unchanged.
fragment float4 amiga_crt_fragment(VOut in [[stage_in]],texture2d<float> tex [[texture(0)]],
                                      constant float4 &crt [[buffer(0)]],
                                      constant float4 &viewport [[buffer(1)]],
                                      constant uint &style [[buffer(2)]],
                                      texture2d<float> previous [[texture(1)]],
                                      constant float4 &presentation [[buffer(3)]],
                                      texture2d<half> forward [[texture(2)]],
                                      texture2d<half> backward [[texture(3)]],
                                      texture2d<float,access::read> maskTile [[texture(4)]],
                                      constant float4 &maskSettings [[buffer(4)]],
                                      constant float4 &displayTone [[buffer(5)]],
                                      constant float4 &displayEdges [[buffer(6)]],
                                      constant float4 &optics [[buffer(8)]],constant float4 &surface [[buffer(9)]]) {
    return amiga_crt_color(in,tex,crt,viewport,style,previous,presentation,forward,backward,maskTile,maskSettings,displayTone,displayEdges,optics,surface);
}
fragment float4 amiga_crt_edr(VOut in [[stage_in]],texture2d<float> tex [[texture(0)]],
                                      constant float4 &crt [[buffer(0)]],
                                      constant float4 &viewport [[buffer(1)]],
                                      constant uint &style [[buffer(2)]],
                                      texture2d<float> previous [[texture(1)]],
                                      constant float4 &presentation [[buffer(3)]],
                                      texture2d<half> forward [[texture(2)]],
                                      texture2d<half> backward [[texture(3)]],
                                      texture2d<float,access::read> maskTile [[texture(4)]],
                                      constant float4 &maskSettings [[buffer(4)]],
                                      constant float4 &displayTone [[buffer(5)]],
                                      constant float4 &displayEdges [[buffer(6)]],constant float &headroom [[buffer(7)]],
                                      constant float4 &optics [[buffer(8)]],constant float4 &surface [[buffer(9)]]) {
    float4 raw=amiga_crt_color(in,tex,crt,viewport,style,previous,presentation,forward,backward,maskTile,maskSettings,displayTone,displayEdges,optics,surface);
    raw=rint(clamp(raw,0.0,1.0)*255.0)/255.0;
    float3 c=select(raw.rgb/12.92,pow((raw.rgb+0.055)/1.055,float3(2.4)),raw.rgb>0.04045);
    float peak=max(c.r,max(c.g,c.b));
    c*=1.0+(headroom-1.0)*0.5*smoothstep(0.65,1.0,peak);
    return float4(clamp(c,0.0,headroom),raw.a);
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
// A stream owns its own history and uses a single ordered Metal queue.
// The two half-float surfaces are allocated only for nonzero persistence.
// Store encoded color so the spatial filter and SDR/EDR paths share the
// existing transfer function. Attenuation itself happens in linear light.
final class CRTPhosphor {
    private static let code="""
    #include <metal_stdlib>
    using namespace metal;
    kernel void phosphor(texture2d<float,access::read> src [[texture(0)]],
                         texture2d<float,access::read> last [[texture(1)]],
                         texture2d<float,access::write> out [[texture(2)]],
                         constant float &retained [[buffer(0)]],
                         uint2 p [[thread_position_in_grid]]) {
        if(p.x>=out.get_width() || p.y>=out.get_height()) return;
        float4 v=src.read(p);
        if(retained>0.0) {
            float3 c=last.read(p).rgb;
            float3 energy=select(c/12.92,pow((c+0.055)/1.055,float3(2.4)),c>0.04045)*retained;
            float3 tail=select(12.92*energy,1.055*pow(energy,float3(1.0/2.4))-0.055,energy>0.0031308);
            v.rgb=max(v.rgb,tail);
        }
        out.write(v,p);
    }
    """
    private var pipeline:MTLComputePipelineState?
    private var pair=[MTLTexture]()
    private var index=0
    private var time:Double?
    private var lastLife=0.0
    private weak var queue:MTLCommandQueue?
    var surfaceCount:Int {pair.count}
    func reset(){
        time=nil;index=0;lastLife=0;pair.removeAll()
    }
    func encode(_ command:MTLCommandBuffer,source:MTLTexture,optics:CRTOptics?,at now:Double)throws->MTLTexture {
        guard let o=optics?.canonical, o.halfLifeMS>0,now.isFinite else{
            if !pair.isEmpty {reset()}
            return source
        }
        guard command.device === source.device,source.textureType == .type2D,
              source.usage.contains(.shaderRead),source.width*source.height<=4_194_304 else{throw PreviewError.mismatch}
        if command.commandQueue !== queue {
            reset();pipeline=nil;queue=command.commandQueue
        }
        if pipeline==nil {
            let library=try command.device.makeLibrary(source:Self.code,options:nil)
            guard let function=library.makeFunction(name:"phosphor") else{throw PreviewError.pipeline}
            pipeline=try command.device.makeComputePipelineState(function:function)
        }
        if pair.first?.width != source.width || pair.first?.height != source.height {
            reset()
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:source.width,height:source.height,mipmapped:false)
            d.storageMode = .private; d.usage=[.shaderRead,.shaderWrite]
            guard let a=command.device.makeTexture(descriptor:d),let b=command.device.makeTexture(descriptor:d) else{throw PreviewError.texture}
            pair=[a,b]
        }
        guard let pipeline=pipeline,let encoder=command.makeComputeCommandEncoder() else{throw PreviewError.command}
        var retained:Float = time != nil && lastLife==o.halfLifeMS ? o.remaining(after:now-time!):0
        let target=pair[1-index]
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(source,index:0)
        encoder.setTexture(retained>0 ? pair[index]:source,index:1)
        encoder.setTexture(target,index:2)
        encoder.setBytes(&retained,length:4,index:0)
        encoder.dispatchThreads(MTLSize(width:source.width,height:source.height,depth:1),
                                threadsPerThreadgroup:MTLSize(width:8,height:8,depth:1))
        encoder.endEncoding()
        index=1-index;time=now;lastLife=o.halfLifeMS
        return target
    }
}

enum PreviewError: Error { case metal, pipeline, texture, command, mismatch }
final class Presenter {
    let device:MTLDevice, queue:MTLCommandQueue, pipeline:MTLRenderPipelineState
    private let directEDRPipeline:MTLRenderPipelineState?
    private(set) var d12DirectFrames=0
    private var d12LiveMode:String?
    private var d12ModeChanges=0,d12SDRCompleted=0,d12EDRCompleted=0,d12DirectCompleted=0
    var d12OutputSummary:String{
        "Output \(d12LiveMode ?? "unmeasured") | changes \(d12ModeChanges) | completed SDR \(d12SDRCompleted) EDR reference \(d12EDRCompleted) direct \(d12DirectCompleted)"
    }
    private var imageLease:DisplayResourceLease<MTLTexture>
    private var image:MTLTexture{imageLease.resource}
    private let sourcePool=DisplayLeasePool<RTGSurfaceLayout,MTLTexture>(limit:12,budget:3*1024*1024)
    var texturePoolStats:DisplayPoolStats{sourcePool.snapshot}
    private var inFlight=0
    private var d9Bloom=DisplayD9AdaptiveBloom()
    // nil retains the independent D6/D9 policies. A selected D10 policy
    // coordinates the effective host quality without mutating preferences.
    var d10Tier:DisplayD10Tier?{didSet{
        if oldValue != d10Tier{quality.invalidate();d9Bloom.invalidate()}
    }}
    private var d9Session=DisplayD9SessionGate()
    var d9BloomSummary:String{d9Bloom.summary}
    var displaySessionGeneration:UInt64{d9Session.generation}
    var d9AcceptingFrames:Bool{d9Session.accepting}
    // Host-only lifecycle; no waiting on the main thread. The caller must
    // stop producing guest frames and drain audio separately.
    func quiesceDisplaySession(){
        guard d9Session.accepting else{return}
        d9Session.quiesce();resetMotion()
    }
    var displaySessionDrained:Bool{!d9Session.accepting && inFlight==0}
    @discardableResult func reopenDisplaySession()->Bool{
        guard displaySessionDrained else{return false}
        // Never expose the previous game's raster to the new adapter.
        var black=Data(repeating:0,count:rgbaBytes)
        black.withUnsafeMutableBytes{raw in
            let bytes=raw.bindMemory(to:UInt8.self)
            for i in stride(from:3,to:bytes.count,by:4){bytes[i]=255}
        }
        guard publishDisplayFrame(black,sequence:nil) else{return false}
        resetMotion();textureHistory.reset();sourcePool.purgeIdle()
        d7Postprocess?.purgeIdleScratch()
        return d9Session.reopen(inFlight:inFlight)
    }
    @discardableResult func uploadSessionFrame(_ data:Data,sequence:UInt64?=nil,generation:UInt64)->Bool{
        guard d9Session.permits(generation) else{return false}
        return publishDisplayFrame(data,sequence:sequence)
    }
    var d7Settings=DisplayD7Settings() {didSet{
        if oldValue != d7Settings{d7Pacing.reset(fps:presentationFPS);quality.invalidate();d9Bloom.invalidate()}
    }}
    var d8Mask:DisplayD8MaskFile?{didSet{d8MaskCache=nil;quality.invalidate()}}
    var d8MaskRotated=false{didSet{if oldValue != d8MaskRotated{d8MaskCache=nil;quality.invalidate()}}}
    private var d8MaskCache:(resolution:Int,texture:MTLTexture)?
    private(set) var d8BloomBypasses=0
    var d8ScratchSummary:String{d7Postprocess?.poolSummary ?? "Scratch inactive"}
    private func d8MaskTexture(height:Int)->MTLTexture?{
        guard let mask=d8Mask?.variant(forHeight:height) else{return nil}
        if let c=d8MaskCache,c.resolution==mask.minimumHeight{return c.texture}
        guard let t=try? mask.texture(device:device,rotated:d8MaskRotated) else{return nil}
        d8MaskCache=(mask.minimumHeight,t);return t
    }
    var d7Headroom:Float=1
    private var d7Postprocess:DisplayD7Postprocess?
    private(set) var d7Pacing=DisplayD7Pacing()
    var d7Idle:Bool{inFlight==0}
    private(set) var d7LastOffscreenGPUms:Double?
    var d7PacingSummary:String{d7Pacing.summary}
    var displayOptions=DisplayEngineOptions.standard {
        didSet {
            if oldValue.optics != displayOptions.optics {phosphor.reset()}
            if !displayOptions.exactTextureReuse{textureHistory.reset()}
            sourcePool.setEnabled(displayOptions.texturePool)
            if oldValue != displayOptions{pacing.reset(fps:presentationFPS);quality.invalidate();d9Bloom.invalidate()}
        }
    }
    private let phosphor=CRTPhosphor()
    let spatial=MonicaSpatialScaler()
    private var textureHistory=DisplayTextureHistory()
    private(set) var displayCounters=DisplayEngineCounters()
    private var pacing=DisplayPacing()
    private var quality=DisplayAdaptiveQuality()
    var presentationFPS=60 {didSet{if oldValue != presentationFPS{pacing.reset(fps:presentationFPS);quality.invalidate();d7Pacing.reset(fps:presentationFPS);d9Bloom.invalidate()}}}
    var activeQueueDepth:Int{displayOptions.adaptiveQueue ? pacing.depth:displayOptions.queueDepth}
    var pacingSummary:String{"Queue \(activeQueueDepth) | " + pacing.summary + (displayOptions.adaptiveQuality ? " | "+quality.summary:"") + (displayOptions.texturePool ? " | "+texturePoolStats.summary:"") + (d7Settings.pacing ? " | "+d7Pacing.summary:"") + (d7Settings.reuseScratch ? " | "+d8ScratchSummary+" | bloom bypass "+String(d8BloomBypasses):"") + (d7Settings.adaptiveBloom ? " | "+d9Bloom.summary:"")}
    var canSubmit:Bool {d9Session.accepting && inFlight<activeQueueDepth}
    func noteBackpressure(){displayCounters.queueFull();if displayOptions.adaptiveQueue{pacing.queueFull()}}
    var mode:CRTMode = .arcade {didSet{if oldValue != mode{quality.invalidate()}}}
    var intensity:Float = 1.0 {didSet{if oldValue != intensity{quality.invalidate()}}}
    var shadowMask:CRTMask = .original {didSet{if oldValue != shadowMask{quality.invalidate()}}}
    var shadowStrength:Float=0.55 {didSet{if oldValue != shadowStrength{quality.invalidate()}}}
    var shadowPitch=0 {didSet{if oldValue != shadowPitch{quality.invalidate()}}}
    var shadowCompensation=true {didSet{if oldValue != shadowCompensation{quality.invalidate()}}}
    private let maskTiles:[MTLTexture]
    var aspect43=false {didSet{if oldValue != aspect43{quality.invalidate()}}}
    var softPicture=false {didSet{if oldValue != softPicture{quality.invalidate()}}}
    var smoothMotion=false {didSet{if oldValue != smoothMotion{resetMotion()}}}
    var enhancedMotion=false {didSet{if oldValue != enhancedMotion{resetMotion()}}}
    private let motionPipeline:MTLComputePipelineState
    private let emptyFlow:MTLTexture
    private struct Field {let sequence:UInt64,lease:DisplayResourceLease<MTLTexture>;var texture:MTLTexture{lease.resource}}
    private var timeline=AmigaPresentationTimeline()
    private var history=[Field]()
    private var flowCache:(older:UInt64,newer:UInt64,forward:MTLTexture,backward:MTLTexture)?
    private(set) var compensatedPairs=0
    private(set) var d10ReducedDraws=0,d10PolicyViolations=0
    private(set) var neoCounters=NEOFrameCounters()
    private var neoSequence:UInt64?,neoEpoch:UInt64=0
    private var previousLease:DisplayResourceLease<MTLTexture>?
    private var previous:MTLTexture?{previousLease?.resource}
    private var transitionStart:Double?
    private var lastSequence:UInt64?
    func resetMotion(){spatial.reset();phosphor.reset();d9Bloom.invalidate();d7Pacing.reset(fps:presentationFPS);transitionStart=nil;lastSequence=nil;previousLease=nil;timeline.reset();history.removeAll(keepingCapacity:true);flowCache=nil;neoSequence=nil;neoEpoch &+= 1;neoCounters.resetHistory();pacing.reset(fps:presentationFPS);quality.invalidate()}
    var motionInterval:Double=141648.0/7093790.0 {
        didSet{
            if motionInterval != oldValue{
                resetMotion();timeline=AmigaPresentationTimeline(interval:motionInterval)
            }
        }
    }
    static func motionPhase(elapsed:Double,interval:Double=0.020)->Float {Float(max(0,min(1,elapsed/max(0.001,interval))))}

    init() throws {
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else {throw PreviewError.metal}
        device=d;queue=q
        let md=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:CRTMask.tileSize,height:CRTMask.tileSize,mipmapped:false)
        md.storageMode = .shared;md.usage = .shaderRead
        var tiles=[MTLTexture]()
        for m in CRTMask.allCases{
            guard let t=d.makeTexture(descriptor:md) else{throw PreviewError.texture}
            let pixels=m.tileRGBA
            pixels.withUnsafeBytes{t.replace(region:MTLRegionMake2D(0,0,CRTMask.tileSize,CRTMask.tileSize),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:CRTMask.tileSize*4)}
            tiles.append(t)
        }
        maskTiles=tiles
        let lib=try d.makeLibrary(source:shader,options:nil)
        let desc=MTLRenderPipelineDescriptor()
        desc.vertexFunction=lib.makeFunction(name:"amiga_crt_vertex")
        desc.fragmentFunction=lib.makeFunction(name:"amiga_crt_fragment")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline=try d.makeRenderPipelineState(descriptor:desc)
        desc.fragmentFunction=lib.makeFunction(name:"amiga_crt_edr")
        desc.colorAttachments[0].pixelFormat = .rgba16Float
        directEDRPipeline=desc.fragmentFunction.flatMap{_ in try? d.makeRenderPipelineState(descriptor:desc)}
        guard let motion=lib.makeFunction(name:"lotus_motion_tiles") else{throw PreviewError.pipeline}
        motionPipeline=try d.makeComputePipelineState(function:motion)
        let flow=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:40,height:25,mipmapped:false)
        flow.usage=[.shaderRead,.shaderWrite];flow.storageMode = .private
        guard let zero=d.makeTexture(descriptor:flow) else{throw PreviewError.texture}
        emptyFlow=zero
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:false)
        td.storageMode = .shared;td.usage = .shaderRead
        guard let t=d.makeTexture(descriptor:td) else {throw PreviewError.texture}
        imageLease=DisplayResourceLease(t)
        guard upload(Data(repeating:0,count:rgbaBytes)) else{throw PreviewError.texture}
    }
    // A published source texture is immutable. Metal command buffers retain
    // their resources, so future uploads never overwrite pixels in flight.
    @discardableResult func upload(_ data:Data,sequence:UInt64?=nil)->Bool {
        guard d9Session.accepting else{return false}
        return publishDisplayFrame(data,sequence:sequence)
    }
    private func publishDisplayFrame(_ data:Data,sequence:UInt64?)->Bool {
        guard data.count==rgbaBytes else{return false}
        let reused=textureHistory.canReuse(data,enabled:displayOptions.exactTextureReuse,neon:displayOptions.neonCompare)
        let lease:DisplayResourceLease<MTLTexture>
        if reused {lease=imageLease} else {
            guard let acquired=sourcePool.checkout(key:RTGSurfaceLayout(width:w,height:h)!,bytes:rgbaBytes,allocate:{
                let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:w,height:h,mipmapped:false)
                td.storageMode = .shared;td.usage = .shaderRead
                return device.makeTexture(descriptor:td)
            }) else{return false}
            lease=acquired
            data.withUnsafeBytes{b in
                if let ptr=b.baseAddress{lease.resource.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:ptr,bytesPerRow:w*4)}
            }
        }
        textureHistory.publish(data,enabled:displayOptions.exactTextureReuse)
        displayCounters.upload(bytes:data.count,reused:reused)
        if smoothMotion,let seq=sequence,let last=lastSequence,last<UInt64.max,seq==last+1 {
            previousLease=imageLease;transitionStart=ProcessInfo.processInfo.systemUptime
        }else{previousLease=nil;transitionStart=nil}
        imageLease=lease;lastSequence=smoothMotion ? sequence:nil
        neoSequence=sequence
        if let seq=sequence{neoCounters.sourceFrame(sequence:seq,pixels:data)}else{neoCounters.resetHistory()}
        if enhancedMotion && smoothMotion,let seq=sequence{
            if let last=timeline.fields.last,seq != last && (last==UInt64.max || seq != last+1){flowCache=nil}
            timeline.push(seq,now:ProcessInfo.processInfo.systemUptime)
            if !history.contains(where:{$0.sequence==seq}){history.append(Field(sequence:seq,lease:lease))}
            history.removeAll{!timeline.fields.contains($0.sequence)}
        }else{timeline.reset();history.removeAll(keepingCapacity:true);flowCache=nil}
        return true
    }
    private func flow(for older:Field,newer:Field,command:MTLCommandBuffer)throws->(MTLTexture,MTLTexture){
        if let cached=flowCache,cached.older==older.sequence,cached.newer==newer.sequence{return(cached.forward,cached.backward)}
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:40,height:25,mipmapped:false)
        d.storageMode = .private;d.usage=[.shaderRead,.shaderWrite]
        guard let f=device.makeTexture(descriptor:d),let b=device.makeTexture(descriptor:d),
              let compute=command.makeComputeCommandEncoder() else{throw PreviewError.texture}
        compute.setComputePipelineState(motionPipeline)
        compute.setTexture(older.texture,index:0);compute.setTexture(newer.texture,index:1)
        compute.setTexture(f,index:2);compute.setTexture(b,index:3)
        compute.dispatchThreads(MTLSize(width:40,height:25,depth:1),threadsPerThreadgroup:MTLSize(width:8,height:4,depth:1))
        compute.endEncoding()
        flowCache=(older.sequence,newer.sequence,f,b);compensatedPairs+=1
        return(f,b)
    }
    @discardableResult func encode(_ pass:MTLRenderPassDescriptor,width:Int,height:Int,present:MTLDrawable?=nil,testPhase:Double?=nil,completion:((Bool)->Void)?=nil) throws->Bool {
        guard d9Session.accepting else{return false}
        if present != nil && !canSubmit{noteBackpressure();return false}
        guard let geometry=DisplayViewport.fit(width:width,height:height,sourceWidth:w,sourceHeight:h,aspect43:aspect43,integer:displayOptions.integerScaling),
              let cmd=queue.makeCommandBuffer() else {throw PreviewError.command}
        var currentLease=imageLease,priorLease=previousLease ?? imageLease,phase=transitionStart.map{Self.motionPhase(elapsed:ProcessInfo.processInfo.systemUptime-$0,interval:motionInterval)} ?? 1
        var motion=false,forward=emptyFlow,backward=emptyFlow
        var presentedSequence=neoSequence
        let hostTier=present != nil ? d10Tier:nil
        let blendAllowed=smoothMotion && (hostTier?.allowBlend ?? true)
        let compensateAllowed=hostTier?.allowCompensation ?? true
        if !blendAllowed{
            currentLease=imageLease;priorLease=imageLease;phase=1
        }
        if enhancedMotion && blendAllowed && compensateAllowed{
            phase=1
            if let selection=timeline.select(now:ProcessInfo.processInfo.systemUptime),
               let older=history.first(where:{$0.sequence==selection.older}),
               let newer=history.first(where:{$0.sequence==selection.newer}) {
                currentLease=newer.lease;priorLease=older.lease
                phase=Float(selection.phase);presentedSequence=phase==0 ? older.sequence:newer.sequence
                if let p=testPhase,history.count>=2{
                    let a=history[history.count-2],b=history[history.count-1]
                    currentLease=b.lease;priorLease=a.lease;phase=Float(max(0,min(1,p)))
                    if phase<1 && a.texture !== b.texture{(forward,backward)=try flow(for:a,newer:b,command:cmd);motion=true}
                }else if selection.older != selection.newer && phase<1 && older.texture !== newer.texture {
                    (forward,backward)=try flow(for:older,newer:newer,command:cmd);motion=true
                }
            }
        }
        var post:DisplayD7Postprocess?,scratch:DisplayD8Scratch?
        var scenePass=pass
        let wantsEDR=pass.colorAttachments[0].texture?.pixelFormat == .rgba16Float
        var requested=d7Settings
        if let tier=hostTier{
            // One governor owns optional quality while D10 is active.
            requested.adaptiveBloom=false
            if tier == .efficient{requested.halfBloom=true}
            if tier == .protect{requested.bloom=0}
        }
        var d7=d9Bloom.prepare(requested,width:width,height:height,fps:presentationFPS,edr:wantsEDR,live:present != nil)
        // Only use the direct path when no bloom is needed and the normal
        // opaque-black clear is equivalent to the encoded SDR intermediate.
        let clear=pass.colorAttachments[0].clearColor
        let directEDR=wantsEDR && d7.directEDR && d7.bloom==0 && directEDRPipeline != nil &&
            pass.colorAttachments[0].loadAction == .clear && clear.red==0 && clear.green==0 && clear.blue==0 && clear.alpha==1
        if !directEDR && (wantsEDR || d7.bloom>0) {
            if d7Postprocess==nil{
                do{d7Postprocess=try DisplayD7Postprocess(device:device)}
                catch{flowCache=nil;throw error}
            }
            post=d7Postprocess
            if let p=post {
                do{scratch=try p.borrow(width:width,height:height,bloom:d7.bloom>0,half:d7.halfBloom,reuse:d7.reuseScratch,command:cmd)}
                catch{
                    // D9 adaptive mode attempts the next smaller bloom tier
                    // before disabling the effect. No unbounded allocations.
                    if present != nil && d9Bloom.active && d7.bloom>0{
                        d9Bloom.scratchFailed(token:d9Bloom.generation)
                        d7=d9Bloom.effective(d7Settings)
                        if d7.bloom>0{
                            scratch=try? p.borrow(width:width,height:height,bloom:true,half:d7.halfBloom,reuse:d7.reuseScratch,command:cmd)
                            if scratch==nil{
                                d9Bloom.scratchFailed(token:d9Bloom.generation)
                                d7=d9Bloom.effective(d7Settings)
                            }
                        }
                    }
                    if scratch==nil{
                        if d7Settings.bloom>0{d8BloomBypasses+=1}
                        d7.bloom=0
                        if wantsEDR{
                            do{scratch=try p.borrow(width:width,height:height,bloom:false,half:false,reuse:d7.reuseScratch,command:cmd)}
                            catch{flowCache=nil;throw error}
                        }
                    }
                }
            }
            if let surfaces=scratch {
                let p=MTLRenderPassDescriptor()
                p.colorAttachments[0].texture=surfaces.source
                p.colorAttachments[0].clearColor=pass.colorAttachments[0].clearColor
                p.colorAttachments[0].loadAction = .clear
                p.colorAttachments[0].storeAction = .store
                scenePass=p
            }
        }
        let a16=displayOptions.optics
        var tube=a16?.shaderVector ?? .zero
        var surface=a16?.surfaceVector ?? .zero
        var committed=false
        defer {if !committed {phosphor.reset()}}
        let driven=try phosphor.encode(cmd,source:currentLease.resource,optics:a16,at:ProcessInfo.processInfo.systemUptime)
        let renderPhase:Float=displayOptions.exactTextureReuse && currentLease.resource === priorLease.resource ? 1:(blendAllowed ? phase:1)
        let enhanced=spatial.prepare(cmd,driven,viewport:geometry,enabled:displayOptions.metalFXSpatial == true && renderPhase==1 && !motion && (hostTier == nil || hostTier == .requested))
        let sampled=enhanced ?? driven
        if enhanced != nil {tube.y*=2;tube.z*=2;tube.w=2}
        guard let e=cmd.makeRenderCommandEncoder(descriptor:scenePass) else{flowCache=nil;throw PreviewError.command}
        let vw=geometry.width,vh=geometry.height
        e.setViewport(MTLViewport(originX:geometry.x,originY:geometry.y,width:vw,height:vh,znear:0,zfar:1))
        e.setRenderPipelineState(directEDR ? directEDRPipeline! : pipeline)
        if directEDR{
            var headroom=DisplayD7Postprocess.safeHeadroom(d7Headroom)
            e.setFragmentBytes(&headroom,length:4,index:7)
            d12DirectFrames+=1
        }
        e.setFragmentBytes(&tube,length:16,index:8)
        e.setFragmentBytes(&surface,length:16,index:9)
        e.setFragmentTexture(sampled,index:0);e.setFragmentTexture(priorLease.resource,index:1)
        e.setFragmentTexture(forward,index:2);e.setFragmentTexture(backward,index:3)
        var requestedFilter=displayOptions.scaleFilter.effective(sourceWidth:w,sourceHeight:h,viewport:geometry)
        if let tier=hostTier,requestedFilter.isAdvanced{
            if tier == .efficient && requestedFilter.rawValue>DisplayScaleFilter.bicubic.rawValue{requestedFilter = .bicubic}
            if tier == .protect{requestedFilter = .bilinear}
        }
        let filter=quality.prepare(requested:requestedFilter,fps:presentationFPS,viewport:geometry,enabled:hostTier==nil && displayOptions.adaptiveQuality && present != nil)
        // Exact identical source textures do not need a second filtered sample.
        // Keep the original phase for presentation diagnostics.
        var presentation=SIMD4<Float>(softPicture ? 1:0,renderPhase,motion ? (d7.motion ? 2:1):(d7.motion ? -1:0),Float((enhanced != nil ? DisplayScaleFilter.bilinear:filter).rawValue))
        e.setFragmentBytes(&presentation,length:MemoryLayout<SIMD4<Float>>.stride,index:3)
        var settings=mode.parameters(intensity)
        e.setFragmentBytes(&settings,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
        var viewport=geometry.shaderVector
        var style=mode.style
        e.setFragmentBytes(&viewport,length:MemoryLayout<SIMD4<Float>>.stride,index:1)
        e.setFragmentBytes(&style,length:MemoryLayout<UInt32>.stride,index:2)
        let scale=min(vw/Double(w),vh/Double(h))
        let fade=Float(max(0,min(1,(scale-0.75)/0.75)))
        let strength=max(0,min(1,shadowStrength))*fade*fade*(3-2*fade)
        let pitch=CRTMask.pitch(shadowPitch,scale:scale)
        let compensation:Float=shadowCompensation && shadowMask.rawValue>=2 ? min(1.2,1/max(0.01,1-strength*(1-shadowMask.average))):1
        var mask=SIMD4<Float>(Float(shadowMask.rawValue),strength,Float(pitch),compensation)
        if let imported=d8MaskTexture(height:height){
            // Imported gains already include on/off modulation; do not apply
            // the procedural-mask compensation a second time.
            mask=SIMD4<Float>(2,strength,Float(pitch),1)
            e.setFragmentTexture(imported,index:4)
        }else{e.setFragmentTexture(maskTiles[shadowMask.rawValue],index:4)}
        e.setFragmentBytes(&mask,length:MemoryLayout<SIMD4<Float>>.stride,index:4)
        var tone=displayOptions.tone.shaderParameters
        e.setFragmentBytes(&tone,length:MemoryLayout<SIMD4<Float>>.stride,index:5)
        var edges=displayOptions.edgeParameters
        e.setFragmentBytes(&edges,length:MemoryLayout<SIMD4<Float>>.stride,index:6)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        e.endEncoding()
        if let p=post,let surfaces=scratch{
            do{try p.encode(cmd,source:surfaces.source,temporary:surfaces.temporary,bright:surfaces.bright,output:pass,viewport:geometry.shaderVector,settings:d7,headroom:d7Headroom)}
            catch{flowCache=nil;throw error}
        }
        // The command retains textures but not pool leases. The asynchronous
        // completion handler pins the exact history/current pair until done.
        if let drawable=present{
            let pin=DisplayCompletionPin([currentLease,priorLease])
            let sequence=presentedSequence,generation=neoEpoch
            // Intermediate blend/motion submissions, not proven novel pixels.
            let synthetic=blendAllowed && phase>0 && phase<1
            // Validate the effective encoder choices, not merely the requested tier.
            let reduced=hostTier == .efficient || hostTier == .protect
            let policyOK:Bool
            switch hostTier {
            case .efficient:
                policyOK = !motion && filter.rawValue<=DisplayScaleFilter.bicubic.rawValue && (d7.bloom==0 || d7.halfBloom)
            case .protect:
                policyOK = !motion && !blendAllowed && renderPhase==1 && currentLease.resource === priorLease.resource && !wantsEDR && d7.bloom==0 && !filter.isAdvanced
            default: policyOK=true
            }

            let outputMode=wantsEDR ? (directEDR ? "EDR-direct":"EDR-reference"):"SDR"
            if d12LiveMode != outputMode{
                d12LiveMode=outputMode;d12ModeChanges+=1
                d7Pacing.reset(fps:presentationFPS)
            }
            inFlight+=1
            if d7.pacing{
                let generation=d7Pacing.generation
                d7Pacing.noteSubmission(token:generation)
                drawable.addPresentedHandler{[weak self] value in
                    let time=value.presentedTime
                    DispatchQueue.main.async{self?.d7Pacing.record(time:time,token:generation)}
                }
            }
            cmd.present(drawable)
            let measure=displayOptions.adaptiveQueue || displayOptions.telemetry || displayOptions.adaptiveQuality || d9Bloom.active
            let token=pacing.generation,qualityToken=quality.generation,bloomToken=d9Bloom.generation,sessionToken=d9Session.generation
            let submitted=measure ? ProcessInfo.processInfo.systemUptime:0
            cmd.addCompletedHandler{[weak self,pin] result in
                pin.release()
                let ok=result.status == .completed
                let wall=measure ? ProcessInfo.processInfo.systemUptime-submitted:0
                let start=measure ? result.gpuStartTime:0,end=measure ? result.gpuEndTime:0
                let gpu:Double?=start>0 && end>=start ? end-start:nil
                DispatchQueue.main.async{
                    if let self=self{
                        self.inFlight-=1
                        if measure{self.pacing.completed(wallSeconds:wall,gpuSeconds:gpu,ok:ok,generation:token)}
                        self.quality.completed(gpuSeconds:gpu,ok:ok,generation:qualityToken)
                        self.d9Bloom.completed(gpuSeconds:gpu,ok:ok,token:bloomToken)
                        if self.d9Session.permits(sessionToken){
                            if ok{
                                if outputMode=="EDR-direct"{self.d12DirectCompleted+=1}
                                else if outputMode=="EDR-reference"{self.d12EDRCompleted+=1}
                                else{self.d12SDRCompleted+=1}
                            }
                            if ok && reduced{
                                self.d10ReducedDraws+=1
                                if !policyOK{self.d10PolicyViolations+=1}
                            }
                            if !ok{self.flowCache=nil}else if self.neoEpoch==generation{self.neoCounters.presented(sequence:sequence,interpolated:synthetic)}
                        }
                    }
                    if self?.d9Session.permits(sessionToken)==true{completion?(ok)}
                }
            }
            cmd.commit();committed=true
        }else{
            // Readback tests remain synchronous and deterministic.
            cmd.commit();cmd.waitUntilCompleted()
            withExtendedLifetime(currentLease){};withExtendedLifetime(priorLease){}
            guard cmd.status == .completed else{throw PreviewError.command}
            committed=true
            let duration=cmd.gpuEndTime-cmd.gpuStartTime
            d7LastOffscreenGPUms=cmd.gpuStartTime>0 && duration>0 ? duration*1000:nil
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
        let savedInterval=motionInterval;motionInterval=1.0/60
        precondition(timeline.interval==1.0/60 && history.isEmpty)
        motionInterval=savedInterval;precondition(timeline.interval==savedInterval)
        print("PASS: optional Soft Picture edge interpolation, nearest rollback, experimental motion phase and discontinuity reset")
        mode = .pixel;aspect43=false;softPicture=false;enhancedMotion=true;smoothMotion=true
        var before=Data(count:rgbaBytes)
        before.withUnsafeMutableBytes{raw in
            let px=raw.bindMemory(to:UInt8.self)
            for y in 0..<h{for x in 0..<w{
                let i=(y*w+x)*4
                let seed=UInt32(x)&*73856093 ^ UInt32(y)&*19349663
                let v=seed ^ (seed>>11) ^ (seed>>19)
                px[i]=UInt8(truncatingIfNeeded:v);px[i+1]=UInt8(truncatingIfNeeded:v>>8)
                px[i+2]=UInt8(truncatingIfNeeded:v>>16);px[i+3]=255
            }}
        }
        var after=before
        for y in 0..<h{for x in 0..<w{
            let i=(y*w+x)*4,j=(y*w+max(0,x-4))*4
            after[i..<(i+4)]=before[j..<(j+4)]
        }}
        upload(before,sequence:1);upload(after,sequence:2)
        try encode(pass,width:640,height:480,testPhase:0.5)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        var equal=0,total=0
        for y in 16..<184{for x in 16..<304{
            let j=(y*w+x-2)*4
            let sample=rgb(x*2,y*2+40)
            if sample==[before[j+2],before[j+1],before[j]]{equal+=1}
            total+=1
        }}
        guard equal*100>=total*95 else{print("Motion midpoint match \(equal)/\(total)");throw PreviewError.mismatch}
        let pairs=compensatedPairs
        try encode(pass,width:640,height:480,testPhase:0.5)
        precondition(compensatedPairs==pairs)
        try encode(pass,width:640,height:480,testPhase:0)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        let j=(90*w+80)*4
        guard rgb(160,220)==[before[j+2],before[j+1],before[j]] else{throw PreviewError.mismatch}
        try encode(pass,width:640,height:480,testPhase:1)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(160,220)==[after[j+2],after[j+1],after[j]] else{throw PreviewError.mismatch}
        var black=Data(repeating:0,count:rgbaBytes),white=Data(repeating:255,count:rgbaBytes)
        for i in stride(from:3,to:rgbaBytes,by:4){black[i]=255;white[i]=255}
        upload(black,sequence:4);upload(white,sequence:5)
        try encode(pass,width:640,height:480,testPhase:0.5)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(160,220)==[255,255,255] else{throw PreviewError.mismatch}
        resetMotion();precondition(history.isEmpty && flowCache==nil)
        print("PASS: bidirectional tile motion midpoint \(equal)/\(total), exact endpoints, pair cache, scene-cut fallback and reset")
        // D7 must retain exact endpoints, scene cuts and the trusted midpoint.
        d7Settings.motion=true
        upload(before,sequence:10);upload(after,sequence:11)
        try encode(pass,width:640,height:480,testPhase:0.5)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        var d7Equal=0
        for y in 16..<184{for x in 16..<304{
            let j=(y*w+x-2)*4
            if rgb(x*2,y*2+40)==[before[j+2],before[j+1],before[j]]{d7Equal+=1}
        }}
        guard d7Equal==equal else{throw PreviewError.mismatch}
        for phase in [0.0,1.0]{
            try encode(pass,width:640,height:480,testPhase:phase)
            output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
            let data=phase==0 ? before:after
            guard rgb(160,220)==[data[j+2],data[j+1],data[j]] else{throw PreviewError.mismatch}
        }
        upload(black,sequence:13);upload(white,sequence:14)
        try encode(pass,width:640,height:480,testPhase:0.5)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(160,220)==[255,255,255] else{throw PreviewError.mismatch}
        resetMotion()
        print("PASS: D7 motion \(d7Equal)/\(total) midpoint, exact endpoints, scene cut fallback")
        // Alternate reference and deferred sampling for the same cached pair.
        upload(before,sequence:20);upload(after,sequence:21)
        for filter in [DisplayScaleFilter.bicubic,.lanczos2,.lanczos3] {
            displayOptions.scaleFilter=filter
            var times=[[Double](),[Double]()]
            for i in 0..<18{
                for path in (i%2==0 ? [0,1]:[1,0]){
                    d7Settings.motion=path==1
                    try encode(pass,width:640,height:480,testPhase:0.5)
                    if i>=3,let ms=d7LastOffscreenGPUms{times[path].append(ms)}
                }
            }
            guard times.allSatisfy({$0.count==15}) else{throw PreviewError.mismatch}
            for path in 0...1{
                let t=times[path].sorted()
                print("D7_MOTION_BENCH \(filter) \(path==0 ? "reference":"deferred") median_ms=\(String(format:"%.4f",t[7])) p90_ms=\(String(format:"%.4f",t[13]))")
            }
        }
        displayOptions.scaleFilter = .legacy
        d7Settings=DisplayD7Settings();resetMotion()

        smoothMotion=false;enhancedMotion=false;mode = .pixel;softPicture=false;aspect43=false
        upload(gray)
        var maskPixels=0
        for m in CRTMask.allCases where m.rawValue>=2{
            shadowMask=m
            for pitch in 1...3{
                shadowPitch=pitch;shadowStrength=0.72;shadowCompensation=(pitch%2==0)
                try encode(pass,width:640,height:480)
                output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
                // Independently computed modulation tile, reused over viewport.
                let period=CRTMask.tileSize*pitch
                let expected=(0..<period).map{y in (0..<period).map{x in m.modulation(x:x,y:y,pitch:pitch,strength:0.72,compensation:shadowCompensation)}}
                for y in 0..<480{for x in 0..<640{
                    let i=(y*640+x)*4
                    if y<40||y>=440{
                        guard bytes[i]==0,bytes[i+1]==0,bytes[i+2]==0,bytes[i+3]==255 else{throw PreviewError.mismatch}
                    }else{
                        let color=expected[(y-40)%period][x%period]
                        for k in 0..<3{guard abs(Int(bytes[i+2-k])-Int((min(1,128.0/255*color[k])*255).rounded()))<=1 else{throw PreviewError.mismatch}}
                        guard bytes[i+3]==255 else{throw PreviewError.mismatch}
                        maskPixels+=1
                    }
                }}
            }
        }
        // Off and zero custom strength must match the CRT beam without
        // applying the original built-in grille a second time.
        for crt in [CRTMode.pixel,.monitor,.arcade,.scanlines]{
            mode=crt;intensity=0.85;shadowMask = .off
            try encode(pass,width:640,height:480)
            output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
            let off=bytes
            shadowMask = .delta;shadowStrength=0
            try encode(pass,width:640,height:480)
            output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
            guard off==bytes else{throw PreviewError.mismatch}
        }
        shadowMask = .original;shadowStrength=0.55;shadowPitch=0;shadowCompensation=true
        print("PASS: \(CRTMask.allCases.count-2) custom masks x three physical pitches, \(maskPixels) GPU pixels, compensation, letterbox, zero strength and no double mask")
        // D1: optional color grade, exact reuse, integer scaling on odd
        // drawable dimensions. These readbacks are test-only, never live.
        mode = .pixel;shadowMask = .off;displayOptions = .standard
        upload(input)
        try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        let identity=bytes
        displayOptions.tone=DisplayTone(gain:1.15,contrast:1.1,saturation:0.6,gamma:1.4)
        try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        for y in 0..<480{for x in 0..<640{
            let i=(y*640+x)*4
            if y<40||y>=440{guard bytes[i...i+3].elementsEqual([0,0,0,255]) else{throw PreviewError.mismatch}}
            else{
                let j=((y-40)/2*w+x/2)*4
                let c=displayOptions.tone.reference(SIMD3<Float>(Float(input[j])/255,Float(input[j+1])/255,Float(input[j+2])/255))
                for k in 0..<3{guard abs(Int(bytes[i+2-k])-Int((c[k]*255).rounded()))<=1 else{throw PreviewError.mismatch}}
                guard bytes[i+3]==255 else{throw PreviewError.mismatch}
            }
        }}
        displayOptions.tone = .neutral
        displayOptions.vignette=0.45;displayOptions.cornerRadius=0.14
        try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        for y in 0..<480{for x in 0..<640{
            let i=(y*640+x)*4
            if y<40||y>=440{guard bytes[i...i+3].elementsEqual([0,0,0,255]) else{throw PreviewError.mismatch}}
            else{
                let j=((y-40)/2*w+x/2)*4
                let factor=DisplayEdgeFilter.factor(local:SIMD2(Float(x)+0.5,Float(y-40)+0.5),size:SIMD2(640,400),options:displayOptions)
                for k in 0..<3{guard abs(Int(bytes[i+2-k])-Int((Float(input[j+k])*factor).rounded()))<=1 else{throw PreviewError.mismatch}}
                guard bytes[i+3]==255 else{throw PreviewError.mismatch}
            }
        }}
        displayOptions.vignette=0;displayOptions.cornerRadius=0
        try encode(pass,width:640,height:480)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard bytes==identity else{throw PreviewError.mismatch}
        displayOptions.exactTextureReuse=true
        smoothMotion=true;enhancedMotion=true
        guard upload(input,sequence:100) else{throw PreviewError.texture}
        let originalTexture=image,counters=displayCounters,pairsBefore=compensatedPairs
        guard upload(input,sequence:101), image === originalTexture else{throw PreviewError.mismatch}
        guard displayCounters.allocations==counters.allocations, displayCounters.reused==counters.reused+1,
              displayCounters.uploadedBytes==counters.uploadedBytes,history.map({$0.sequence})==[100,101] else{throw PreviewError.mismatch}
        try encode(pass,width:640,height:480,testPhase:0.5)
        output.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard compensatedPairs==pairsBefore, bytes==identity else{throw PreviewError.mismatch}
        var altered=input;altered[altered.count-2] ^= 1
        guard upload(altered,sequence:102),image !== originalTexture else{throw PreviewError.mismatch}
        guard displayCounters.allocations==counters.allocations+1 else{throw PreviewError.mismatch}
        smoothMotion=false;enhancedMotion=false;displayOptions.integerScaling=true
        guard upload(input) else{throw PreviewError.texture}
        let ow=999,oh=701,geometry=DisplayViewport.fit(width:999,height:701,sourceWidth:w,sourceHeight:h,aspect43:false,integer:true)!
        let oddDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:ow,height:oh,mipmapped:false)
        oddDesc.storageMode = .shared;oddDesc.usage = .renderTarget
        guard let odd=device.makeTexture(descriptor:oddDesc) else{throw PreviewError.texture}
        pass.colorAttachments[0].texture=odd
        try encode(pass,width:ow,height:oh)
        var oddBytes=[UInt8](repeating:0,count:ow*oh*4)
        odd.getBytes(&oddBytes,bytesPerRow:ow*4,from:MTLRegionMake2D(0,0,ow,oh),mipmapLevel:0)
        let ox=Int(geometry.x),oy=Int(geometry.y),scale=geometry.integerRows!
        for y in 0..<oh{for x in 0..<ow{
            let i=(y*ow+x)*4
            if x<ox||x>=ox+w*scale||y<oy||y>=oy+h*scale{
                guard oddBytes[i...i+3].elementsEqual([0,0,0,255]) else{throw PreviewError.mismatch}
            }else{
                let j=((y-oy)/scale*w+(x-ox)/scale)*4
                guard oddBytes[i]==input[j+2],oddBytes[i+1]==input[j+1],oddBytes[i+2]==input[j],oddBytes[i+3]==input[j+3] else{throw PreviewError.mismatch}
            }
        }}
        displayOptions = .standard
        // D5 native pool smoke test: recycle only after the previous
        // frame/history releases. Distinct changing fixtures must not alias.
        let pooled=try Presenter();pooled.mode = .pixel;pooled.shadowMask = .off
        pooled.displayOptions.texturePool=true
        guard let poolOutput=pooled.device.makeTexture(descriptor:desc) else{throw PreviewError.texture}
        pass.colorAttachments[0].texture=poolOutput
        for i in 0..<24{
            var sample=gray;sample[0]=UInt8(i);sample[1]=UInt8(255-i)
            guard pooled.upload(sample) else{throw PreviewError.texture}
            try pooled.encode(pass,width:640,height:480)
            poolOutput.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
            guard rgb(0,40)==[128,UInt8(255-i),UInt8(i)] else{throw PreviewError.mismatch}
        }
        guard pooled.texturePoolStats.hits>=22 && pooled.texturePoolStats.created==2 else{throw PreviewError.mismatch}
        pooled.displayOptions.texturePool=false
        guard pooled.texturePoolStats.idle==0 else{throw PreviewError.mismatch}
        print("PASS: D5 OCS pool, 24 changing frames with two source allocations")
        // External pattern goes through the actual OCS shader. The
        // original mask, strength-zero bypass and letterbox remain intact.
        pooled.d8Mask=try DisplayD8MaskFile.parse("v2\n2,1\n40a,10a")
        pooled.shadowPitch=1;pooled.shadowStrength=1
        guard pooled.upload(gray) else{throw PreviewError.texture}
        try pooled.encode(pass,width:640,height:480)
        poolOutput.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(0,40)==[80,80,128],rgb(1,40)==[128,80,80],rgb(0,0)==[0,0,0] else{throw PreviewError.mismatch}
        pooled.shadowStrength=0
        try pooled.encode(pass,width:640,height:480)
        poolOutput.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(0,40)==[128,128,128],rgb(1,40)==[128,128,128] else{throw PreviewError.mismatch}
        pooled.d8Mask=nil
        // Actual Presenter: postprocess renders both SDR and floating EDR
        // targets using D8 pooled half-bloom, not only the isolated kernel.
        pooled.d7Settings=DisplayD7Settings(edrRequested:true,bloom:0.6,halfBloom:true,reuseScratch:true)
        try pooled.encode(pass,width:640,height:480)
        poolOutput.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(100,100)==[128,128,128],rgb(0,0)==[0,0,0] else{throw PreviewError.mismatch}
        let edrDesc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:640,height:480,mipmapped:false)
        edrDesc.storageMode = .shared;edrDesc.usage = .renderTarget
        guard let edrOut=pooled.device.makeTexture(descriptor:edrDesc) else{throw PreviewError.texture}
        pooled.d7Headroom=2
        pass.colorAttachments[0].texture=edrOut
        guard pooled.upload(white) else{throw PreviewError.texture}
        try pooled.encode(pass,width:640,height:480)
        var sample=[UInt16](repeating:0,count:4)
        sample.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:8,from:MTLRegionMake2D(320,240,1,1),mipmapLevel:0)}
        guard sample.prefix(3).allSatisfy({Float16(bitPattern:$0)>1 && Float16(bitPattern:$0)<=2}),Float16(bitPattern:sample[3])==1 else{throw PreviewError.mismatch}
        print("PASS: D8 imported mask in OCS shader, strength bypass, pooled half bloom and EDR Presenter")
        // Paired full-frame reference/direct EDR with identical scene and
        // opaque-black clear. Check all channels including letterbox and
        // intermediate quantization, for every spatial filter and CRT mode.
        pooled.d7Settings=DisplayD7Settings(edrRequested:true,reuseScratch:true)
        var directCount=0,maxDelta:Float=0
        let source=Data((0..<rgbaBytes).map{UInt8($0%4==3 ? 255:($0/4*13+$0%4*47)%256)})
        guard pooled.upload(source) else{throw PreviewError.texture}
        var reference16=[UInt16](repeating:0,count:640*480*4)
        var direct16=reference16
        for filter in DisplayScaleFilter.allCases{
            for mode in CRTMode.allCases{
                pooled.mode=mode;pooled.displayOptions.scaleFilter=filter
                pooled.d7Settings.directEDR=false
                try pooled.encode(pass,width:640,height:480)
                reference16.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:640*8,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)}
                pooled.d7Settings.directEDR=true
                try pooled.encode(pass,width:640,height:480)
                direct16.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:640*8,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)}
                for i in reference16.indices{
                    let a=Float(Float16(bitPattern:reference16[i])),b=Float(Float16(bitPattern:direct16[i]))
                    let error=abs(a-b)
                    maxDelta=max(maxDelta,error)
                    guard error<=0.012 else{throw PreviewError.mismatch}
                }
                directCount+=reference16.count
            }
        }
        guard pooled.d12DirectFrames==24 else{throw PreviewError.mismatch}
        // The direct flag cannot bypass the required bloom or nonblack clear.
        pooled.d7Settings.bloom=0.3
        try pooled.encode(pass,width:640,height:480)
        pooled.d7Settings.bloom=0
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0.1,0,0,1)
        try pooled.encode(pass,width:640,height:480)
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        guard pooled.d12DirectFrames==24 else{throw PreviewError.mismatch}

        print("PASS: D12 direct EDR \(directCount) channel comparisons / max linear error \(maxDelta); all 6 spatial filters and 4 CRT modes")
        // Exercise the same source, optics and 4:3 framing on both EDR routes.
        pooled.displayOptions.optics=CRTOptics(curvature:0.72,red:0.5,blue:-0.5,halfLifeMS:35,halo:0.65,glass:0.25,beamShape:0.5,maskSoftness:0.4)
        pooled.mode = .monitor;pooled.displayOptions.scaleFilter = .nearest
        pooled.d7Settings.directEDR=false
        try pooled.encode(pass,width:640,height:480)
        reference16.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:640*8,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)}
        pooled.d7Settings.directEDR=true
        try pooled.encode(pass,width:640,height:480)
        direct16.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:640*8,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)}
        guard pooled.d12DirectFrames==25,pooled.phosphor.surfaceCount==2 else{throw PreviewError.mismatch}
        var opticsDelta:Float=0
        for i in reference16.indices {
            let error=abs(Float(Float16(bitPattern:reference16[i]))-Float(Float16(bitPattern:direct16[i])))
            guard error<=0.012 else{throw PreviewError.mismatch}
            opticsDelta=max(opticsDelta,error)
        }
        let corner=4*(42*640+2),center=4*(240*640+320)
        guard direct16[corner..<(corner+3)].allSatisfy({$0==0}),
              direct16[center..<(center+3)].contains(where:{$0>0}) else{throw PreviewError.mismatch}
        pooled.displayOptions.optics=nil
        guard pooled.phosphor.surfaceCount==0 else{throw PreviewError.mismatch}
        print("PASS D17 OCS optics, direct and reference EDR \(direct16.count) channels, maximum error \(opticsDelta), history release")
        if MTLFXSpatialScalerDescriptor.supportsDevice(pooled.device){
            pooled.displayOptions.metalFXSpatial=true
            pooled.displayOptions.scaleFilter = .bilinear
            pooled.displayOptions.optics=CRTOptics(curvature:0.25,halo:0.4,glass:0.2,beamShape:0.5,maskSoftness:0.25)
            let count=pooled.spatial.encoded
            pooled.d7Settings.directEDR=false
            try pooled.encode(pass,width:640,height:480)
            reference16.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:640*8,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)}
            pooled.d7Settings.directEDR=true
            try pooled.encode(pass,width:640,height:480)
            direct16.withUnsafeMutableBytes{edrOut.getBytes($0.baseAddress!,bytesPerRow:640*8,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)}
            guard pooled.spatial.encoded==count+2 else{throw PreviewError.mismatch}
            var maxError:Float=0
            for i in reference16.indices{
                let error=abs(Float(Float16(bitPattern:reference16[i]))-Float(Float16(bitPattern:direct16[i])))
                guard error<=0.012 else{throw PreviewError.mismatch}
                maxError=max(maxError,error)
            }
            print("PASS D18 OCS MetalFX+CRT EDR \(direct16.count) channels, maximum error \(maxError)")
            // GPU timings on one offscreen drawable, alternating both modes.
            var timings=[[Double](),[Double]()]
            for i in 0..<18{
                for mode in (i%2==0 ? [0,1]:[1,0]){
                    pooled.displayOptions.metalFXSpatial=mode==1 ? true:nil
                    try pooled.encode(pass,width:640,height:480)
                    if i>=3,let ms=pooled.d7LastOffscreenGPUms{timings[mode].append(ms)}
                }
            }
            for mode in 0...1{
                let q=timings[mode].sorted();guard q.count==15 else{throw PreviewError.mismatch}
                print("D18_SPATIAL_BENCH 640x480 \(mode==0 ? "native":"MetalFX") median_ms=\(q[7]) p90_ms=\(q[13])")
            }
            pooled.displayOptions.metalFXSpatial=nil;pooled.displayOptions.optics=nil
        }
        // Benchmarks isolate the EDR path (not complete game or scanout).
        pooled.mode = .pixel;pooled.displayOptions.scaleFilter = .nearest
        for (dw,dh) in [(960,600),(1920,1200)]{
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:dw,height:dh,mipmapped:false)
            d.storageMode = .private;d.usage = .renderTarget
            guard let target=pooled.device.makeTexture(descriptor:d) else{throw PreviewError.texture}
            pass.colorAttachments[0].texture=target
            var times=[[Double](),[Double]()]
            for i in 0..<18{
                for path in (i%2==0 ? [0,1]:[1,0]){
                    pooled.d7Settings.directEDR=path==1
                    try pooled.encode(pass,width:dw,height:dh)
                    if i>=3,let ms=pooled.d7LastOffscreenGPUms{times[path].append(ms)}
                }
            }
            for path in 0...1{
                let a=times[path].sorted();guard a.count==15 else{throw PreviewError.mismatch}
                print("D12_EDR_BENCH \(dw)x\(dh) \(path==0 ? "reference":"direct") median_ms=\(String(format:"%.4f",a[7])) p90_ms=\(String(format:"%.4f",a[13]))")
            }
        }
        pooled.mode = .pixel;pooled.displayOptions = .standard
        pass.colorAttachments[0].texture=edrOut

        // The next game must not see a previous adapter's image or callback.
        let priorSession=pooled.displaySessionGeneration
        pooled.quiesceDisplaySession()
        guard pooled.displaySessionDrained,!pooled.d9AcceptingFrames,!pooled.upload(white),
              !pooled.uploadSessionFrame(white,sequence:1,generation:priorSession) else{throw PreviewError.mismatch}
        let blocked=try pooled.encode(pass,width:640,height:480)
        guard !blocked,pooled.reopenDisplaySession(),pooled.d9AcceptingFrames,
              pooled.displaySessionGeneration != priorSession,
              !pooled.uploadSessionFrame(white,sequence:2,generation:priorSession) else{throw PreviewError.mismatch}
        pooled.d7Settings=DisplayD7Settings()
        pass.colorAttachments[0].texture=poolOutput
        try pooled.encode(pass,width:640,height:480)
        poolOutput.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard bytes.enumerated().allSatisfy({$0.offset%4==3 ? $0.element==255:$0.element==0}) else{throw PreviewError.mismatch}
        let currentSession=pooled.displaySessionGeneration
        guard pooled.uploadSessionFrame(white,sequence:1,generation:currentSession) else{throw PreviewError.mismatch}
        try pooled.encode(pass,width:640,height:480)
        poolOutput.getBytes(&bytes,bytesPerRow:640*4,from:MTLRegionMake2D(0,0,640,480),mipmapLevel:0)
        guard rgb(320,240)==[255,255,255] else{throw PreviewError.mismatch}
        print("PASS: D9 OCS session boundary, black reset, old-generation rejection and fresh frame")

        print("PASS: D1 GPU SDR reference, neutral identity, exact texture reuse/sequence preservation, identical motion pair and odd integer viewport")
    }
}

// Size-aware RTG presenter. Explicit caller-owned command buffer allows SAGA
// decode/PIP and presentation on a single queue, without CPU readback. This is
// NOT connected to the Lotus OCS 320x200 path or guest mode switching.
// D18 opt-in spatial preparation. Serial encode calls per presenter; texture
// leases are command-pinned, so overlapping GPU submissions cannot alias.
final class MonicaSpatialScaler {
    private var scaler:MTLFXSpatialScaler?
    private var key:SIMD2<Int>?
    private let pool=DisplayLeasePool<SIMD2<Int>,MTLTexture>(limit:3,budget:48*1024*1024)
    private(set) var encoded=0
    var stats:DisplayPoolStats{pool.snapshot}
    func reset(){pool.setEnabled(false);scaler=nil;key=nil}
    func prepare(_ command:MTLCommandBuffer,_ source:MTLTexture,viewport:DisplayViewport,enabled:Bool)->MTLTexture? {
        guard enabled, source.pixelFormat == .rgba8Unorm,
              source.width<=1024,source.height<=1024,
              viewport.width>=Double(source.width*2),viewport.height>=Double(source.height*2),
              MTLFXSpatialScalerDescriptor.supportsDevice(command.device) else{
            if !enabled && scaler != nil {reset()}
            return nil
        }
        let size=SIMD2(source.width,source.height),out=SIMD2(source.width*2,source.height*2)
        if key != size || scaler == nil {
            let d=MTLFXSpatialScalerDescriptor()
            d.inputWidth=size.x;d.inputHeight=size.y;d.outputWidth=out.x;d.outputHeight=out.y
            d.colorTextureFormat = .rgba8Unorm;d.outputTextureFormat = .bgra8Unorm
            d.colorProcessingMode = .perceptual
            scaler=d.makeSpatialScaler(device:command.device);key=size
        }
        guard let fx=scaler,source.usage.contains(fx.colorTextureUsage) else{return nil}
        pool.setEnabled(true)
        let bytes=out.x*out.y*4
        // At most three active outputs; do not allocate an unbounded fallback.
        guard pool.snapshot.active<3,let lease=pool.checkout(key:out,bytes:bytes,allocate:{
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:out.x,height:out.y,mipmapped:false)
            d.storageMode = .private;d.usage=fx.outputTextureUsage.union(.shaderRead)
            return command.device.makeTexture(descriptor:d)
        }) else{return nil}
        fx.colorTexture=source;fx.outputTexture=lease.resource
        fx.encode(commandBuffer:command)
        let pin=DisplayCompletionPin([lease])
        command.addCompletedHandler{[pin] _ in pin.release()}
        encoded+=1
        return lease.resource
    }
}

final class RTGPresenter {
    let device:MTLDevice
    let spatial=MonicaSpatialScaler()
    private let pipeline:MTLRenderPipelineState,emptyFlow:MTLTexture,maskTiles:[MTLTexture]
    private let uploadPool=DisplayLeasePool<RTGSurfaceLayout,MTLTexture>(limit:6,budget:96*1024*1024)
    var texturePoolStats:DisplayPoolStats{uploadPool.snapshot}
    func purgeIdleTextures(){uploadPool.purgeIdle()}
    init(device d:MTLDevice)throws{
        device=d
        let lib=try d.makeLibrary(source:shader,options:nil),desc=MTLRenderPipelineDescriptor()
        desc.vertexFunction=lib.makeFunction(name:"amiga_crt_vertex");desc.fragmentFunction=lib.makeFunction(name:"amiga_crt_fragment")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline=try d.makeRenderPipelineState(descriptor:desc)
        let md=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:CRTMask.tileSize,height:CRTMask.tileSize,mipmapped:false)
        md.storageMode = .shared;md.usage = .shaderRead
        var tiles=[MTLTexture]()
        for m in CRTMask.allCases{
            guard let t=d.makeTexture(descriptor:md) else{throw PreviewError.texture}
            m.tileRGBA.withUnsafeBytes{t.replace(region:MTLRegionMake2D(0,0,CRTMask.tileSize,CRTMask.tileSize),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:CRTMask.tileSize*4)}
            tiles.append(t)
        };maskTiles=tiles
        let fd=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:1,height:1,mipmapped:false);fd.storageMode = .shared;fd.usage = .shaderRead
        guard let f=d.makeTexture(descriptor:fd) else{throw PreviewError.texture}
        var zero:UInt64=0;f.replace(region:MTLRegionMake2D(0,0,1,1),mipmapLevel:0,withBytes:&zero,bytesPerRow:8);emptyFlow=f
    }
    func upload(_ data:Data,layout:RTGSurfaceLayout)throws->MTLTexture{
        guard layout.accepts(data) else{throw PreviewError.mismatch}
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:layout.width,height:layout.height,mipmapped:false);d.storageMode = .shared;d.usage = .shaderRead
        guard let t=device.makeTexture(descriptor:d) else{throw PreviewError.texture}
        data.withUnsafeBytes{t.replace(region:MTLRegionMake2D(0,0,layout.width,layout.height),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:layout.rowBytes)}
        return t
    }
    // Opt-in pooled upload+render. Source never escapes to the caller. The
    // lease is pinned until the caller commits and Metal finishes this command.
    // Callers must commit or discard the buffer; never reuse it after failure.
    func encodeUploaded(_ command:MTLCommandBuffer,data:Data,layout:RTGSurfaceLayout,target:MTLTexture,profile:CRTProfile,pooled:Bool=false,optimizedSampling:Bool=false)throws{
        guard command.device === device,command.status == .notEnqueued,layout.accepts(data) else{throw PreviewError.mismatch}
        uploadPool.setEnabled(pooled)
        let key=RTGSurfaceLayout(width:layout.width,height:layout.height)!
        guard let lease=uploadPool.checkout(key:key,bytes:key.byteCount,allocate:{
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:layout.width,height:layout.height,mipmapped:false);d.storageMode = .shared;d.usage = .shaderRead
            return device.makeTexture(descriptor:d)
        }) else{throw PreviewError.texture}
        data.withUnsafeBytes{lease.resource.replace(region:MTLRegionMake2D(0,0,layout.width,layout.height),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:layout.rowBytes)}
        // Register before encoding: even a partially encoded/failed command
        // cannot allow premature recycling if it is later submitted.
        let pin=DisplayCompletionPin([lease])
        command.addCompletedHandler{[pin] _ in pin.release()}
        try encode(command,source:lease.resource,target:target,profile:profile,optimizedSampling:optimizedSampling)
    }
    // Distinct, nonaliasing textures, retained and immutable to the CPU until
    // completion; caller must order all producer writes before this encoder.
    func encode(_ command:MTLCommandBuffer,source:MTLTexture,target:MTLTexture,profile:CRTProfile,optimizedSampling:Bool=false,phosphor:CRTPhosphor?=nil,time:Double=0)throws{
        guard command.device === device,source.device === device,target.device === device,source !== target,
              source.parent==nil,target.parent==nil,source.buffer==nil,target.buffer==nil,
              source.textureType == .type2D,target.textureType == .type2D,source.sampleCount==1,target.sampleCount==1,
              source.mipmapLevelCount==1,target.mipmapLevelCount==1,source.pixelFormat == .rgba8Unorm,target.pixelFormat == .bgra8Unorm,
              source.usage.contains(.shaderRead),target.usage.contains(.renderTarget),
              let layout=RTGSurfaceLayout(width:source.width,height:source.height),
              let g=layout.viewport(targetWidth:target.width,targetHeight:target.height,profile:profile) else{throw PreviewError.mismatch}
        var p=profile;p.normalize();let mode=CRTMode(rawValue:p.mode) ?? .pixel,mask=CRTMask(rawValue:p.mask) ?? .off
        var tube=p.optics?.shaderVector ?? .zero
        var surface=p.optics?.surfaceVector ?? .zero
        let driven=try phosphor?.encode(command,source:source,optics:p.optics,at:time) ?? source
        let enhanced=spatial.prepare(command,driven,viewport:g,enabled:p.metalFXSpatial == true)
        let sampled=enhanced ?? driven
        if enhanced != nil {tube.y*=2;tube.z*=2;tube.w=2}
        let pass=MTLRenderPassDescriptor();pass.colorAttachments[0].texture=target;pass.colorAttachments[0].loadAction = .clear;pass.colorAttachments[0].storeAction = .store;pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        guard let e=command.makeRenderCommandEncoder(descriptor:pass) else{throw PreviewError.command};defer{e.endEncoding()}
        e.setRenderPipelineState(pipeline);e.setViewport(MTLViewport(originX:g.x,originY:g.y,width:g.width,height:g.height,znear:0,zfar:1))
        e.setFragmentBytes(&tube,length:16,index:8)
        e.setFragmentBytes(&surface,length:16,index:9)
        e.setFragmentTexture(sampled,index:0);e.setFragmentTexture(sampled,index:1);e.setFragmentTexture(emptyFlow,index:2);e.setFragmentTexture(emptyFlow,index:3);e.setFragmentTexture(maskTiles[mask.rawValue],index:4)
        var crt=mode.parameters(Float(p.intensity)),viewport=g.shaderVector,style=mode.style,presentation=SIMD4<Float>(p.softPicture ? 1:0,1,0,Float((enhanced != nil ? DisplayScaleFilter.bilinear:p.options.scaleFilter.effective(sourceWidth:source.width,sourceHeight:source.height,viewport:g)).rawValue))
        let scale=min(g.width/Double(source.width),g.height/Double(source.height)),fade=Float(max(0,min(1,(scale-0.75)/0.75)))
        let strength=Float(p.maskStrength)*fade*fade*(3-2*fade),pitch=CRTMask.pitch(p.maskPitch,scale:scale)
        let compensation:Float=p.maskCompensation && mask.rawValue>=2 ? min(1.2,1/max(0.01,1-strength*(1-mask.average))):1
        var ms=SIMD4<Float>(Float(mask.rawValue),strength,Float(pitch),compensation),tone=p.tone.shaderParameters,edge=p.options.edgeParameters
        edge.z=optimizedSampling ? 1:0
        e.setFragmentBytes(&crt,length:16,index:0);e.setFragmentBytes(&viewport,length:16,index:1);e.setFragmentBytes(&style,length:4,index:2);e.setFragmentBytes(&presentation,length:16,index:3);e.setFragmentBytes(&ms,length:16,index:4);e.setFragmentBytes(&tone,length:16,index:5);e.setFragmentBytes(&edge,length:16,index:6)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
    }
}
