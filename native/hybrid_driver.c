/* Identical AV regression in baseline and hybrid build. */
#define main run_reference_regression
#include "../preview/preview_audio_test.c"
#undef main
void lotus_native_state_report(void);
#ifdef LOTUS_HYBRID
int lotus_dispatch_report(void);
#endif
int main(int argc,char **argv){
 int rc=run_reference_regression(argc,argv);
 lotus_native_state_report();
#ifdef LOTUS_HYBRID
 int nrc=lotus_dispatch_report();
 return rc?rc:nrc;
#else
 return rc;
#endif
}
