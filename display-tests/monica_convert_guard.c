#define _DARWIN_C_SOURCE 1
#include "monica_convert.h"
#include "display_compare.h"
#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#if defined(__APPLE__)
#include <sys/mman.h>
#include <unistd.h>
typedef struct { uint8_t *base,*bytes;size_t pages,maplen,span; } Protected;
static Protected guarded(size_t span){
    const size_t page=(size_t)sysconf(_SC_PAGESIZE);
    assert(span && page);
    size_t pages=(span+page-1)/page;
    assert(pages<10000);
    size_t maplen=(pages+1)*page;
    uint8_t *p=mmap(NULL,maplen,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANON,-1,0);
    assert(p!=MAP_FAILED);
    assert(mprotect(p+pages*page,page,PROT_NONE)==0);
    Protected result={p,p+pages*page-span,pages*page,maplen,span};
    return result;
}
static void release(Protected p){assert(munmap(p.base,p.maplen)==0);}
static unsigned long cases=0,byMode[3]={0,0,0};
static void check(size_t w,size_t h,size_t pad,int fullStride){
    const size_t row=w*4,stride=row+pad;
    const size_t span=(h-1)*stride+row;
    const size_t length=fullStride?h*stride:span;
    Protected s=guarded(length),d=guarded(length),inplace=guarded(length);
    uint8_t *ref=malloc(length),*original=malloc(length);assert(ref&&original);
    memset(s.bytes,0xCC,length);memset(ref,0x52,length);
    for(size_t y=0;y<h;y++)for(size_t x=0;x<row;x++)
        s.bytes[y*stride+x]=(uint8_t)(x*17+y*43+w*3+h*9);
    memcpy(original,s.bytes,length);
    for(size_t y=0;y<h;y++)assert(display_rgba_to_bgra_scalar(ref+y*stride,s.bytes+y*stride,w));
    assert(mprotect(s.base,s.pages,PROT_READ)==0);
    for(int m=0;m<3;m++){
        enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
        memset(d.bytes,0x52,length);
        assert(monica_rgba_to_bgra_checked(d.bytes,length,s.bytes,length,w,h,stride,stride,
                                           (enum monica_convert_backend)m,&actual));
        assert(memcmp(d.bytes,ref,length)==0);
        if(!fullStride && pad>0 && m==MONICA_CONVERT_VIMAGE)
            assert(actual==MONICA_CONVERT_NEON);
        ++byMode[m];++cases;
        /* The next page is unmapped: an invalid one-byte-short declaration
         * must fail without writing a single destination byte. */
        memset(d.bytes,0x52,length);
        actual=MONICA_CONVERT_AUTO;
        assert(!monica_rgba_to_bgra_checked(d.bytes,span-1,s.bytes,length,w,h,stride,stride,
                                            (enum monica_convert_backend)m,&actual));
        assert(actual==MONICA_CONVERT_AUTO);
        for(size_t i=0;i<length;i++)assert(d.bytes[i]==0x52);
        ++cases;
    }
    memcpy(inplace.bytes,original,length);
    enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
    assert(monica_rgba_to_bgra_checked(inplace.bytes,length,inplace.bytes,length,w,h,stride,stride,
                                       MONICA_CONVERT_AUTO,&actual));
    assert(actual==MONICA_CONVERT_NEON);
    for(size_t y=0;y<h;y++)for(size_t x=0;x<row;x++)assert(inplace.bytes[y*stride+x]==ref[y*stride+x]);
    for(size_t y=0;y<h;y++)for(size_t x=row;x<stride && y<h-1;x++)
        assert(inplace.bytes[y*stride+x]==original[y*stride+x]);
    ++cases;
    assert(memcmp(s.bytes,original,length)==0);
    free(original);free(ref);release(s);release(d);release(inplace);
}
/* D25: independently vary source/destination strides and final-row extents.
 * Both allocations terminate at a protected page, even when only one
 * exposes its final padding. No game data or live renderer is involved. */
static unsigned long asymmetric_checks;
static void check_asymmetric(size_t w,size_t h,size_t sp,size_t dp,int sf,int df){
    const size_t row=w*4,ss=row+sp,ds=row+dp;
    const size_t sn=(h-1)*ss+row,dn=(h-1)*ds+row;
    const size_t sl=sf?h*ss:sn,dl=df?h*ds:dn;
    Protected src=guarded(sl),dst=guarded(dl);
    uint8_t *original=malloc(sl),*ref=malloc(dl);
    assert(original&&ref);
    memset(src.bytes,0xC3,sl);
    memset(ref,0x59,dl);
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++){
        size_t a=y*ss+x*4,b=y*ds+x*4;
        for(size_t c=0;c<4;c++)
            src.bytes[a+c]=(uint8_t)(x*17+y*43+c*61+w*3);
        ref[b]=src.bytes[a+2];ref[b+1]=src.bytes[a+1];
        ref[b+2]=src.bytes[a];ref[b+3]=src.bytes[a+3];
    }
    memcpy(original,src.bytes,sl);
    assert(mprotect(src.base,src.pages,PROT_READ)==0);
    for(int m=0;m<3;m++){
        enum monica_convert_backend actual=MONICA_CONVERT_AUTO;
        memset(dst.bytes,0x59,dl);
        assert(monica_rgba_to_bgra_checked(dst.bytes,dl,src.bytes,sl,w,h,ds,ss,
                                          (enum monica_convert_backend)m,&actual));
        assert(memcmp(dst.bytes,ref,dl)==0);
        assert(memcmp(src.bytes,original,sl)==0);
        if(m==MONICA_CONVERT_NEON || sl<h*ss || dl<h*ds)
            assert(actual==MONICA_CONVERT_NEON);
        else assert(actual==MONICA_CONVERT_NEON || actual==MONICA_CONVERT_VIMAGE);
        ++asymmetric_checks;
        /* One byte less than the active span must reject without writes
         * to either the destination allocation or the backend status. */
        for(int shortsrc=0;shortsrc<2;shortsrc++){
            memset(dst.bytes,0x59,dl);
            actual=MONICA_CONVERT_AUTO;
            assert(!monica_rgba_to_bgra_checked(dst.bytes,shortsrc?dl:dn-1,
                       src.bytes,shortsrc?sn-1:sl,w,h,ds,ss,
                       (enum monica_convert_backend)m,&actual));
            assert(actual==MONICA_CONVERT_AUTO);
            for(size_t i=0;i<dl;i++)assert(dst.bytes[i]==0x59);
            assert(memcmp(src.bytes,original,sl)==0);
            ++asymmetric_checks;
        }
    }
    free(original);free(ref);release(src);release(dst);
}
int main(void){
    const size_t widths[]={1,3,7,15,16,17,31,32,33,64,127,320};
    const size_t heights[]={1,2,3};
    const size_t pads[]={0,5,16};
    for(size_t i=0;i<sizeof widths/sizeof widths[0];i++)
      for(size_t j=0;j<sizeof heights/sizeof heights[0];j++)
        for(size_t k=0;k<sizeof pads/sizeof pads[0];k++)
          for(int full=0;full<2;full++)check(widths[i],heights[j],pads[k],full);
    for(size_t i=0;i<sizeof widths/sizeof widths[0];i++)
      for(size_t j=0;j<sizeof heights/sizeof heights[0];j++)
        for(size_t a=0;a<sizeof pads/sizeof pads[0];a++)
          for(size_t b=0;b<sizeof pads/sizeof pads[0];b++)if(a!=b)
            for(int sf=0;sf<2;sf++)for(int df=0;df<2;df++)
              check_asymmetric(widths[i],heights[j],pads[a],pads[b],sf,df);
    assert(asymmetric_checks==7776);
    printf("PASS D25 864 asymmetric guarded layouts, %lu calls (source/destination short, parity, backend status)\n",asymmetric_checks);
    check(3840,2160,0,1); /* Auto selects vImage for a genuine 4K frame. */
    printf("PASS D23 %lu protected-page checks including 4K, normal/forced backends, source read-only and no-invalid-write (mode calls %lu/%lu/%lu)\n",
           cases,byMode[0],byMode[1],byMode[2]);
#else
    puts("SKIP D23 protected-page test requires macOS");
#endif
    return 0;
}
