#include <metal_stdlib>
using namespace metal;
/* Packed plane-major snapshots, not cycle-accurate DMA. */
kernel void ocs_bitplanes(device const uchar *planes [[buffer(0)]],
                          device const ushort *palette [[buffer(1)]],
                          constant uint4 &cfg [[buffer(2)]],
                          device uchar4 *pixels [[buffer(3)]],
                          uint id [[thread_position_in_grid]]) {
    uint w=cfg.x,h=cfg.y,count=cfg.z,rowBytes=cfg.w;
    if(id>=w*h)return;
    uint y=id/w,x=id%w;
    uint offset=y*rowBytes+x/8,mask=7-(x&7),index=0;
    for(uint p=0;p<count;p++)
        index|=((uint(planes[p*rowBytes*h+offset])>>mask)&1u)<<p;
    uint c=palette[index];
    pixels[id]=uchar4(uchar(((c>>8)&15u)*17u),uchar(((c>>4)&15u)*17u),uchar((c&15u)*17u),255);
}
