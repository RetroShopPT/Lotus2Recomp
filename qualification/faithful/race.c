/* Local single-owner soak. Keep comparison rows and the user's disk private.
 * A field count alone is not proof of a finish. Check the result screen. */
#include "lotus_preview.h"
#include <assert.h>
#include <inttypes.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#include "controls.h"
static double seconds(void){
    struct timespec t;
    assert(clock_gettime(CLOCK_MONOTONIC,&t)==0);
    return (double)t.tv_sec+1e-9*t.tv_nsec;
}
int main(int argc,char **argv){
    if(argc!=4||(strcmp(argv[2],"pal")&&strcmp(argv[2],"ntsc")))return 2;
    int ntsc=!strcmp(argv[2],"ntsc"),faithful=!strcmp(argv[3],"faithful");
    int c14=!strcmp(argv[3],"t3"),compat=!strcmp(argv[3],"musashi");
    if(!faithful&&!c14&&!compat)return 2;
    assert(lotus_preview_set_ntsc(ntsc));
    if(faithful)assert(lotus_preview_select_faithful());
    if(c14)assert(lotus_preview_select_t3());
    assert(!lotus_preview_open(argv[1])&&lotus_preview_audio_enable());
    assert(lotus_preview_faithful_active()==faithful&&lotus_preview_t3_active()==c14);
    assert(!lotus_preview_select_t3()&&!lotus_preview_select_rc1()&&!lotus_preview_select_faithful());
    if(compat)assert(lotus_preview_musashi_model()==68000);
    static uint8_t rgba[LOTUS_RGBA_BYTES];
    uint8_t digest[32];
    int16_t samples[8192];
    uint64_t pcm=UINT64_C(1469598103934665603),pixels=pcm,total=0;
    LotusPreviewStatus s={0};
    lotus_preview_status(&s);
    unsigned inputs=0,fields=lotus_soak_fields(ntsc);
    double start=seconds();
    for(unsigned field=1;field<=fields;field++){
        unsigned input=lotus_soak_controls(&s,ntsc);
        inputs|=input;
        if(lotus_preview_step(0,input,1)){
            fprintf(stderr,"stopped at %u: %s\n",field,lotus_preview_fault());
            return 3;
        }
        lotus_preview_status(&s);
        assert(!s.fault&&s.frame==field);
        size_t n;
        while((n=lotus_preview_audio_drain(samples,4096))){
            total+=n;
            for(size_t i=0;i<2*n;i++)pcm=(pcm^(uint16_t)samples[i])*UINT64_C(1099511628211);
        }
        if(lotus_preview_copy_rgba(rgba,sizeof rgba))
            for(size_t i=0;i<sizeof rgba;i++)pixels=(pixels^rgba[i])*UINT64_C(1099511628211);
        if(field%60==0){
            lotus_preview_ram_digest(digest);
            printf("%u %"PRIu64" %"PRIu64" %"PRIu64" %u %u %"PRIu64" %"PRIx64" %"PRIx64" ",
                field,s.cycles,s.steps,s.blits,s.pc,(unsigned)s.valid_frames,lotus_preview_neo68k_retired(),pcm,pixels);
            for(unsigned i=0;i<32;i++)printf("%02x",digest[i]);
            puts("");
        }
    }
    LotusAudioStatus a={0};
    lotus_preview_audio_status(&a);
    assert(s.game_prompt<fields&&s.valid_frames>4000&&inputs==31);
    assert(!a.dropped_frames&&a.nonzero_frames&&total==a.frames);
    assert((lotus_preview_neo68k_retired()!=0)==!compat);
    assert(lotus_preview_audio_finish());
    fprintf(stderr,"%s %s fields=%u valid=%u dropped=0 inputs=%u retired=%"PRIu64" headless_seconds=%.3f\n",
            argv[3],argv[2],fields,(unsigned)s.valid_frames,inputs,lotus_preview_neo68k_retired(),seconds()-start);
}
