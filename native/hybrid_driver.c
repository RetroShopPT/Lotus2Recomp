 #include <string.h>
/* Identical AV regression in baseline and hybrid build. */
#define main run_reference_regression
#include "../preview/preview_audio_test.c"
#undef main
void lotus_native_state_report(void);
#ifdef LOTUS_HYBRID
int lotus_dispatch_report(void);
void lotus_native_set_enabled(int enabled);
void lotus_native_set_direct_step(int enabled);
#endif
int main(int argc,char **argv){
#ifdef LOTUS_HYBRID
 if(argc==4&&strcmp(argv[3],"--cpu-musashi")==0){lotus_native_set_enabled(0);argc--;}
 else if(argc==4&&strcmp(argv[3],"--legacy-step")==0){lotus_native_set_direct_step(0);argc--;}
#endif
 int rc=run_reference_regression(argc,argv);
 lotus_native_state_report();
#ifdef LOTUS_HYBRID
 int nrc=lotus_dispatch_report();
 return rc?rc:nrc;
#else
 return rc;
#endif
}
