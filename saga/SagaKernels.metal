#include <metal_stdlib>
using namespace metal;
// Host-only ABI. Explicit byte loads make packed formats endian independent.
static uint exp5(uint v) { return (v << 3) | (v >> 2); }
static uint exp6(uint v) { return (v << 2) | (v >> 4); }
kernel void saga_decode_rgba(device const uchar *src [[buffer(0)]],
    device const uchar *pal [[buffer(1)]], constant uint4 &p [[buffer(2)]],
    texture2d<float, access::write> dst [[texture(0)]], uint2 xy [[thread_position_in_grid]]) {
    if (xy.x >= p.x || xy.y >= p.y) return;
    uint f=p.w;
    uint bpp=f==0?1:(f<=4?2:(f==5?3:4));
    device const uchar *s=src+xy.y*p.z+xy.x*bpp;
    uint4 c=uint4(0,0,0,255);
    if (f==0) { uint i=uint(s[0])*4; c=uint4(pal[i],pal[i+1],pal[i+2],pal[i+3]); }
    else if (f<=4) {
        bool be=f==1||f==3, rgb565=f>=3;
        uint v=be?(uint(s[0])<<8)|s[1]:(uint(s[1])<<8)|s[0];
        c=uint4(exp5((v>>(rgb565?11:10))&31),rgb565?exp6((v>>5)&63):exp5((v>>5)&31),exp5(v&31),255);
    } else { c=uint4(s[f==7?2:0],s[1],s[f==7?0:2],f==5?255:s[3]); }
    dst.write(float4(c)*(1.0f/255.0f),xy);
}
kernel void saga_pip_rgba(texture2d<float, access::read> src [[texture(0)]],
    texture2d<float, access::write> dst [[texture(1)]], constant uint4 &origins [[buffer(0)]],
    constant uint2 &extent [[buffer(1)]], uint2 xy [[thread_position_in_grid]]) {
    if (any(xy>=extent)) return;
    dst.write(src.read(xy+origins.xy),xy+origins.zw);
}
kernel void saga_minterm_bytes(device const uchar *a [[buffer(0)]],device const uchar *b [[buffer(1)]],
    device const uchar *c [[buffer(2)]],device uchar *d [[buffer(3)]],
    constant uint2 &params [[buffer(4)]],uint x [[thread_position_in_grid]]) {
    if (x>=params.x) return;
    uint av=a[x],bv=b[x],cv=c[x],v=0;
    for (uint j=0;j<8;++j) if (params.y&(1u<<j)) v|=(j&4?av:~av)&(j&2?bv:~bv)&(j&1?cv:~cv);
    d[x]=uchar(v&255);
}
