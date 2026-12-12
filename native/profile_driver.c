/* Reuse the existing real-game audio/video regression driver. */
#define main run_reference_regression
#include "../preview/preview_audio_test.c"
#undef main
int lotus_native_report(void);
int main(int argc,char **argv){
 int rc=run_reference_regression(argc,argv);
 int nrc=lotus_native_report();
 return rc?rc:nrc;
}
