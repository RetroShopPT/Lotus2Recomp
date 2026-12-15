/* Controller Engine diagnostic-only: normalize one logical HID axis. */
static int engine_axis_value(int64_t value,int64_t minimum,int64_t maximum,double *out){
 if(!out||maximum<=minimum||value<minimum||value>maximum)return 0;
 double lo=(double)minimum,hi=(double)maximum;
 if(hi<=lo)return 0;
 double v=2.0*((double)value-lo)/(hi-lo)-1.0;
 *out=v < -1.0 ? -1.0 : v > 1.0 ? 1.0 : v;
 return 1;
}
