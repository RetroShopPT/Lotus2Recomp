#ifndef LOTUS_SOAK_CONTROLS_H
#define LOTUS_SOAK_CONTROLS_H
#include "../../preview/lotus_preview.h"
/* One input script for the private headless and real-time runs. */
static inline unsigned lotus_soak_fields(int ntsc){return ntsc?9000:7800;}
static inline unsigned lotus_soak_controls(const LotusPreviewStatus *s,int ntsc){
    uint64_t f=s->frame;
    if((s->first_prompt!=UINT64_MAX&&f>=s->first_prompt+2&&f<s->first_prompt+5)||
       (s->menu_prompt!=UINT64_MAX&&f>=s->menu_prompt+2&&f<s->menu_prompt+5))return LOTUS_INPUT_FIRE;
    if(s->game_prompt==UINT64_MAX)return 0;
    uint64_t t=f-s->game_prompt;
    if(t>=150&&t<153)return LOTUS_INPUT_FIRE;
    if(t<(ntsc?1250u:1278u)||t>=(ntsc?4900u:4000u))return 0;
    unsigned keys=LOTUS_INPUT_FIRE|LOTUS_INPUT_UP;
    if(t>=1390&&t<1420)keys|=LOTUS_INPUT_LEFT;
    if(t>=1500&&t<1530)keys|=LOTUS_INPUT_RIGHT;
    if(t>=1750&&t<1800)keys=LOTUS_INPUT_DOWN;
    return keys;
}
#endif
