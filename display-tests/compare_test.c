#define _POSIX_C_SOURCE 200809L
#include "display_compare.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static int libc_equal(const uint8_t *a,const uint8_t *b,size_t n){return memcmp(a,b,n)==0;}
static double ns(void){struct timespec t;assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);return (double)t.tv_sec*1e9+t.tv_nsec;}
static int order(const void *a,const void *b){double x=*(const double*)a,y=*(const double*)b;return (x>y)-(x<y);}
static volatile unsigned long sink;
static void benchmark(void){
    const size_t lengths[]={64,4096,256000,3686400};
    printf("D5 comparison benchmark, compiled NEON=%d; batch median/p90 ns per comparison, not frame timing\n",display_equal_has_neon());
    for(size_t j=0;j<sizeof lengths/sizeof lengths[0];++j){
        size_t n=lengths[j],reps=1048576/n;if(reps<8)reps=8;if(reps>4096)reps=4096;
        uint8_t *a=malloc(n),*b=malloc(n);assert(a&&b);memset(a,0x52,n);memset(b,0x52,n);
        for(int scenario=0;scenario<3;++scenario){
            if(scenario==1)b[0]^=1;
            if(scenario==2){b[0]^=1;b[n-1]^=1;}
            double samples[2][11];
            for(int sample=-2;sample<11;++sample)for(int turn=0;turn<2;++turn){
                int method=(turn+(sample+2))%2;
                int (*volatile compare)(const uint8_t*,const uint8_t*,size_t)=method?display_equal_bytes:libc_equal;
                unsigned long acc=0;double start=ns();for(size_t i=0;i<reps;++i)acc+=(unsigned long)compare(a,b,n);
                double elapsed=(ns()-start)/(double)reps;sink+=acc;
                assert(acc==(scenario==0?reps:0));if(sample>=0)samples[method][sample]=elapsed;
            }
            for(int method=0;method<2;++method){qsort(samples[method],11,sizeof(double),order);printf("bytes=%zu case=%s backend=%s median_ns=%.2f p90_ns=%.2f\n",n,scenario==0?"equal":scenario==1?"first_difference":"last_difference",method?"compiled_kernel":"libc_memcmp",samples[method][5],samples[method][9]);}
        }
        free(a);free(b);
    }
}
int main(int argc,char **argv) {
    unsigned long cases=0;
    assert(display_equal_bytes(NULL,NULL,0));
    assert(!display_equal_bytes(NULL,(const uint8_t*)"x",1));
    for(size_t n=1;n<=513;++n) for(size_t aoff=0;aoff<16;++aoff) {
        size_t boff=(aoff*7+3)%16;
        uint8_t *a=malloc(n+aoff),*b=malloc(n+boff);assert(a&&b);
        for(size_t i=0;i<n;++i) a[aoff+i]=b[boff+i]=(uint8_t)(i*13+n*7);
        assert(display_equal_bytes(a+aoff,b+boff,n));++cases;
        for(size_t j=0;j<5;++j){size_t pos=j==0?0:j==1?n-1:j==2?n/2:j==3?(n-1)/3:(n-1)*2/3;
            b[boff+pos]^=0x81;
            assert(!display_equal_bytes(a+aoff,b+boff,n));assert(!display_equal_scalar(a+aoff,b+boff,n));
            b[boff+pos]^=0x81;++cases;
        }
        assert(display_equal_bytes(a+aoff,a+aoff,n));free(a);free(b);
    }
    size_t n=320*200*4;uint8_t *a=calloc(n,1),*b=calloc(n,1);assert(a&&b);
    assert(display_equal_bytes(a,b,n));b[n-1]=1;assert(!display_equal_bytes(a,b,n));free(a);free(b);
    printf("PASS: %lu exact comparison cases, unaligned ranges, tails and mismatch locations (NEON=%d)\n",cases,display_equal_has_neon());
    if(argc==2 && strcmp(argv[1],"--benchmark")==0)benchmark();
    return 0;
}
