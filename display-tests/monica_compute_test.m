/* D28 experimental offscreen compute caller: checked CPU conversion,
 * Metal shader dispatch and exact shared-buffer readback. No window or game data. */
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "monica_convert.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double now_ms(void) {
    struct timespec t;
    assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);
    return t.tv_sec*1000.0+t.tv_nsec/1000000.0;
}

static NSString *const shaderSource = @"#include <metal_stdlib>\n"
    "using namespace metal;\n"
    "kernel void invert_rgb(texture2d<float, access::read> src [[texture(0)]], "
    "texture2d<float, access::write> dst [[texture(1)]], "
    "uint2 p [[thread_position_in_grid]]) {\n"
    "  if (p.x >= dst.get_width() || p.y >= dst.get_height()) return;\n"
    "  float4 v=src.read(p);\n"
    "  dst.write(float4(1.0-v.rgb,v.a),p);\n"
    "}\n";

static uint8_t sample(size_t x,size_t y,size_t c) {
    return (uint8_t)(x*17+y*29+c*71+(x>>8)+(y>>8));
}

static void check(id<MTLDevice> device,id<MTLCommandQueue> queue,
                  id<MTLComputePipelineState> pipeline, size_t w,size_t h,int shortSource,
                  enum monica_convert_backend requested) {
    const size_t row=w*4, ss=row+12, ds=row+20;
    const size_t span=(h-1)*ss+row, sl=shortSource?span:h*ss, dl=h*ds;
    const size_t readStride=(row+255)&~(size_t)255;
    const size_t readLength=readStride*h;
    double t0=now_ms();
    uint8_t *src=malloc(sl), *dst=malloc(dl);
    double cpuAlloc=now_ms()-t0;
    assert(src && dst);
    memset(src,0xB6,sl); memset(dst,0xA5,dl);
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++)
        for(size_t c=0;c<4;c++)src[y*ss+x*4+c]=sample(x,y,c);

    enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
    /* A rejected description must not upload or change destination/status. */
    assert(!monica_rgba_to_bgra_checked(dst,dl,src,span-1,w,h,ds,ss,requested,&actual));
    assert(actual==MONICA_CONVERT_AUTO);
    for(size_t i=0;i<dl;i++)assert(dst[i]==0xA5);
    t0=now_ms();
    assert(monica_rgba_to_bgra_checked(dst,dl,src,sl,w,h,ds,ss,requested,&actual));
    double convert=now_ms()-t0;
    const enum monica_convert_backend expected=
        !shortSource && (requested==MONICA_CONVERT_VIMAGE ||
        (requested==MONICA_CONVERT_AUTO && w*h>=4194304))
        ? MONICA_CONVERT_VIMAGE:MONICA_CONVERT_NEON;
    assert(actual==expected);

    t0=now_ms();
    MTLTextureDescriptor *d=[MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
        width:w height:h mipmapped:NO];
    d.storageMode=MTLStorageModeShared;
    d.usage=MTLTextureUsageShaderRead;
    id<MTLTexture> upload=[device newTextureWithDescriptor:d];
    d.storageMode=MTLStorageModePrivate;
    d.pixelFormat=MTLPixelFormatRGBA8Unorm;
    d.usage=MTLTextureUsageShaderWrite;
    id<MTLTexture> target=[device newTextureWithDescriptor:d];
    id<MTLBuffer> readback=[device newBufferWithLength:readLength
                                             options:MTLResourceStorageModeShared];
    assert(upload && target && readback);
    double metalAlloc=now_ms()-t0;
    memset(readback.contents,0xCD,readLength);
    /* Upload only after checked conversion succeeds. Full destination
     * allocation is available to Metal, including its final row padding. */
    t0=now_ms();
    [upload replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0
                withBytes:dst bytesPerRow:ds];
    double uploadMs=now_ms()-t0;
    t0=now_ms();
    id<MTLCommandBuffer> cmd=[queue commandBuffer];
    assert(cmd);
    id<MTLComputeCommandEncoder> compute=[cmd computeCommandEncoder];
    assert(compute);
    [compute setComputePipelineState:pipeline];
    [compute setTexture:upload atIndex:0];
    [compute setTexture:target atIndex:1];
    [compute dispatchThreadgroups:MTLSizeMake((w+7)/8,(h+7)/8,1)
          threadsPerThreadgroup:MTLSizeMake(8,8,1)];
    [compute endEncoding];
    id<MTLBlitCommandEncoder> blit=[cmd blitCommandEncoder];
    assert(blit);
    [blit copyFromTexture:target sourceSlice:0 sourceLevel:0
             sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(w,h,1)
                 toBuffer:readback destinationOffset:0
     destinationBytesPerRow:readStride destinationBytesPerImage:readLength];
    [blit endEncoding]; [cmd commit]; [cmd waitUntilCompleted];
    if(cmd.status!=MTLCommandBufferStatusCompleted)
        fprintf(stderr,"Metal command failed: %s\n",cmd.error.description.UTF8String);
    assert(cmd.status==MTLCommandBufferStatusCompleted);
    double commandMs=now_ms()-t0;
    if(getenv("MONICA_D28_TIMING"))
        printf("D28 timing %zux%zu short=%d requested=%d actual=%d cpu_alloc=%.3f convert=%.3f metal_alloc=%.3f upload=%.3f command_wait=%.3f ms\n",
            w,h,shortSource,requested,actual,cpuAlloc,convert,metalAlloc,uploadMs,commandMs);

    const uint8_t *gpu=readback.contents;
    for(size_t y=0;y<h;y++){
        for(size_t x=0;x<w;x++)for(size_t c=0;c<4;c++){
            const size_t swapped=c==0?2:c==2?0:c;
            assert(src[y*ss+x*4+c]==sample(x,y,c));
            assert(dst[y*ds+x*4+c]==sample(x,y,swapped));
            const uint8_t original=sample(x,y,c);
            assert(gpu[y*readStride+x*4+c]==(c==3?original:(uint8_t)(255-original)));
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
        NSError *error=nil;
        double t0=now_ms();
        id<MTLLibrary> lib=[device newLibraryWithSource:shaderSource options:nil error:&error];
        if(!lib)fprintf(stderr,"MSL compilation failed: %s\n",error.description.UTF8String);
        assert(lib);
        id<MTLFunction> fn=[lib newFunctionWithName:@"invert_rgb"];
        assert(fn);
        id<MTLComputePipelineState> pipeline=[device newComputePipelineStateWithFunction:fn error:&error];
        if(!pipeline)fprintf(stderr,"Pipeline failed: %s\n",error.description.UTF8String);
        assert(pipeline && pipeline.maxTotalThreadsPerThreadgroup>=64);
        if(getenv("MONICA_D28_TIMING"))printf("D28 pipeline=%.3f ms\n",now_ms()-t0);
        const size_t shapes[][2]={{1,1},{17,11},{320,200},{2048,2048}};
        unsigned cases=0;
        for(size_t i=0;i<sizeof shapes/sizeof shapes[0];i++)
            for(int shortSource=0;shortSource<2;shortSource++)
                for(int requested=0;requested<3;requested++)@autoreleasepool {
                    check(device,queue,pipeline,shapes[i][0],shapes[i][1],shortSource,
                          (enum monica_convert_backend)requested);
                    cases++;
                }
        printf("PASS D28 %u offscreen shader readbacks and %u rejected descriptions\n",cases,cases);
    }
    return 0;
}
