#import "PaulaAppleEngine.h"
#include "paula_studio.hpp"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

// Private, in-memory qualification only. No PCM, asset or game state is written.
extern "C" int lotus_ark_apple_probe(const float *raw4,size_t frames){
 @autoreleasepool {
  if(!raw4||frames!=8192)return 0;
  try {
   using namespace amigark::paula::studio;
   Audio raw; raw.rate=48000; raw.channels=4;
   raw.samples.assign(raw4,raw4+frames*4);
   const auto stereo=mixPaula4(raw);
   const auto cd=resample(stereo,44100);
   const auto hd=resample(stereo,96000);
   const auto stats=measure(cd);
   if(cd.channels!=2||cd.frames()!=7526||hd.channels!=2||hd.frames()!=16384||
      !std::isfinite(stats.peak)||!std::isfinite(stats.rms)||stats.rms<=0)return 0;
   PaulaAppleEngine* engine=[[PaulaAppleEngine alloc] initWithVoices:4 sampleRate:48000 queueFrames:16384];
   if(!engine)return 0;
   const float xs[]={-.6f,.6f,.6f,-.6f},zs[]={.8f,.8f,-.8f,-.8f};
   std::vector<float> mono(frames+4096,0.f);
   for(unsigned c=0;c<4;++c){
    if(![engine setVoice:c x:xs[c] y:0 z:zs[c] gain:.125f])return 0;
    for(size_t i=0;i<frames;++i)mono[i]=raw4[i*4+c];
    if([engine submitVoice:c samples:mono.data() frames:mono.size()]!=mono.size())return 0;
   }
   NSError* error=nil;
   if(![engine startOfflineForHeadphones:YES maximumFrames:512 error:&error]){
    std::fprintf(stderr,"Apple graph: %s\n",error.localizedDescription.UTF8String);return 0;
   }
   AVAudioFormat* format=[[AVAudioFormat alloc] initStandardFormatWithSampleRate:48000 channels:2];
   AVAudioPCMBuffer* b=[[AVAudioPCMBuffer alloc] initWithPCMFormat:format frameCapacity:512];
   if(!b){[engine stop];return 0;}
   double energy=0,peak=0;
   for(size_t off=0;off<frames;off+=512){
    if([engine renderOfflineFrames:512 intoBuffer:b error:&error]!=AVAudioEngineManualRenderingStatusSuccess||
       b.frameLength!=512||!b.floatChannelData){[engine stop];return 0;}
    for(unsigned c=0;c<2;++c)for(unsigned j=0;j<512;++j){
     double v=b.floatChannelData[c][j];if(!std::isfinite(v)){[engine stop];return 0;}
     energy+=v*v;peak=std::max(peak,std::abs(v));
    }
   }
   const auto mode=engine.activeRenderer;
   for(unsigned c=0;c<4;++c){
    auto q=[engine statsForVoice:c];if(q.rendered!=frames||q.missing){[engine stop];return 0;}
   }
   [engine stop];
   if(mode!=PAULA_RENDER_HRTF_HQ||!std::isfinite(energy)||energy<=0||peak>1)return 0;
   std::printf("PASS: real chip PCM window %zu frames -> CD %zu / Hi-Res %zu stereo frames; HRTF HQ 4 sources -> %zu stereo frames, no underruns or clipping\n",frames,cd.frames(),hd.frames(),frames);
   return 1;
  }catch(...){return 0;}
 }
}
