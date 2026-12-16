/* D27 experimental offscreen caller: checked CPU conversion, Metal upload,
 * GPU texture blit and exact shared-buffer readback. No window or game data. */
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "monica_convert.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint8_t sample(size_t x,size_t y,size_t c) {
    return (uint8_t)(x*17+y*29+c*71+(x>>8)+(y>>8));
}

static void check(id<MTLDevice> device,id<MTLCommandQueue> queue,
                  size_t w,size_t h,int shortSource,
                  enum monica_convert_backend requested) {
    const size_t row=w*4, ss=row+12, ds=row+20;
    const size_t span=(h-1)*ss+row, sl=shortSource?span:h*ss, dl=h*ds;
    const size_t readStride=(row+255)&~(size_t)255;
    const size_t readLength=readStride*h;
    uint8_t *src=malloc(sl), *dst=malloc(dl);
    assert(src && dst);
    memset(src,0xB6,sl); memset(dst,0xA5,dl);
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++)
        for(size_t c=0;c<4;c++)src[y*ss+x*4+c]=sample(x,y,c);

    enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
    /* A rejected description must not upload or change destination/status. */
    assert(!monica_rgba_to_bgra_checked(dst,dl,src,span-1,w,h,ds,ss,requested,&actual));
    assert(actual==MONICA_CONVERT_AUTO);
    for(size_t i=0;i<dl;i++)assert(dst[i]==0xA5);
    assert(monica_rgba_to_bgra_checked(dst,dl,src,sl,w,h,ds,ss,requested,&actual));
    const enum monica_convert_backend expected=
        !shortSource && (requested==MONICA_CONVERT_VIMAGE ||
        (requested==MONICA_CONVERT_AUTO && w*h>=4194304))
        ? MONICA_CONVERT_VIMAGE:MONICA_CONVERT_NEON;
    assert(actual==expected);

    MTLTextureDescriptor *d=[MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
        width:w height:h mipmapped:NO];
    d.storageMode=MTLStorageModeShared;
    id<MTLTexture> upload=[device newTextureWithDescriptor:d];
    d.storageMode=MTLStorageModePrivate;
    id<MTLTexture> target=[device newTextureWithDescriptor:d];
    id<MTLBuffer> readback=[device newBufferWithLength:readLength
                                             options:MTLResourceStorageModeShared];
    assert(upload && target && readback);
    memset(readback.contents,0xCD,readLength);
    /* Upload only after checked conversion succeeds. Full destination
     * allocation is available to Metal, including its final row padding. */
    [upload replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0
                withBytes:dst bytesPerRow:ds];
    id<MTLCommandBuffer> cmd=[queue commandBuffer];
    assert(cmd);
    id<MTLBlitCommandEncoder> blit=[cmd blitCommandEncoder];
    assert(blit);
    [blit copyFromTexture:upload sourceSlice:0 sourceLevel:0
             sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(w,h,1)
                toTexture:target destinationSlice:0 destinationLevel:0
        destinationOrigin:MTLOriginMake(0,0,0)];
    [blit copyFromTexture:target sourceSlice:0 sourceLevel:0
             sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(w,h,1)
                 toBuffer:readback destinationOffset:0
     destinationBytesPerRow:readStride destinationBytesPerImage:readLength];
    [blit endEncoding]; [cmd commit]; [cmd waitUntilCompleted];
    if(cmd.status!=MTLCommandBufferStatusCompleted)
        fprintf(stderr,"Metal command failed: %s\n",cmd.error.description.UTF8String);
    assert(cmd.status==MTLCommandBufferStatusCompleted);

    const uint8_t *gpu=readback.contents;
    for(size_t y=0;y<h;y++){
        for(size_t x=0;x<w;x++)for(size_t c=0;c<4;c++){
            const size_t swapped=c==0?2:c==2?0:c;
            assert(src[y*ss+x*4+c]==sample(x,y,c));
            assert(dst[y*ds+x*4+c]==sample(x,y,swapped));
            assert(gpu[y*readStride+x*4+c]==sample(x,y,swapped));
        }
        for(size_t i=row;i<ds;i++)assert(dst[y*ds+i]==0xA5);
        for(size_t i=row;i<ss && y*ss+i<sl;i++)assert(src[y*ss+i]==0xB6);
        for(size_t i=row;i<readStride;i++)assert(gpu[y*readStride+i]==0xCD);
    }
    free(src);free(dst);
}

int main(void) {
    @autoreleasepool {
        id<MTLDevice> device=MTLCreateSystemDefaultDevice();
        id<MTLCommandQueue> queue=[device newCommandQueue];
        assert(device && queue);
        const size_t shapes[][2]={{1,1},{17,11},{320,200},{2048,2048}};
        unsigned cases=0;
        for(size_t i=0;i<sizeof shapes/sizeof shapes[0];i++)
            for(int shortSource=0;shortSource<2;shortSource++)
                for(int requested=0;requested<3;requested++)@autoreleasepool {
                    check(device,queue,shapes[i][0],shapes[i][1],shortSource,
                          (enum monica_convert_backend)requested);
                    cases++;
                }
        printf("PASS D27 %u offscreen GPU readbacks and %u rejected descriptions\n",cases,cases);
    }
    return 0;
}
