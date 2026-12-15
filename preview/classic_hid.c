#include "classic_hid.h"
#include <time.h>
#include "../controller-engine/ControllerEngineInputTrace.h"
#include "../controller-engine/HIDAxisValue.inc"
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/hid/IOHIDManager.h>
#include <IOKit/hid/IOHIDKeys.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <assert.h>
enum {LEFT=1,RIGHT=2,UP=4,DOWN=8,FIRE=16,MAX_DEVICES=16};
typedef struct {
 IOHIDDeviceRef ref;
 uint32_t x,y,hat,dpad;
 uint64_t buttons,connection;
 uint32_t vendor,product;
 unsigned fire;
 char name[192];
 CEInputTrace trace;
 double axis_values[2];
 uint32_t axis_mask;
} ClassicDevice;
static ClassicDevice devices[MAX_DEVICES];
static unsigned count;
static uint64_t next_connection;
static IOHIDManagerRef manager;
uint32_t classic_hid_axis(int64_t value,int64_t minimum,int64_t maximum,int vertical){
 if(maximum<=minimum)return 0;
 double v=2.0*((double)value-(double)minimum)/((double)maximum-(double)minimum)-1.0;
 return v< -0.40?(vertical?UP:LEFT):v>0.40?(vertical?DOWN:RIGHT):0;
}
uint32_t classic_hid_hat(int64_t value,int64_t minimum,int64_t maximum){
 static const uint32_t eight[8]={UP,UP|RIGHT,RIGHT,DOWN|RIGHT,DOWN,DOWN|LEFT,LEFT,UP|LEFT};
 static const uint32_t four[4]={UP,RIGHT,DOWN,LEFT};
 if(value<minimum||value>maximum)return 0;
 if(maximum-minimum==7)return eight[value-minimum];
 if(maximum-minimum==3)return four[value-minimum];
 return 0;
}
static uint32_t normalized(uint32_t v){
 if((v&3)==3)v&=~3u;
 if((v&12)==12)v&=~12u;
 return v;
}
static int index_of(IOHIDDeviceRef ref){
 for(unsigned i=0;i<count;i++)if(devices[i].ref==ref)return (int)i;
 return -1;
}
static uint32_t number_property(IOHIDDeviceRef ref,CFStringRef key){
 CFTypeRef p=IOHIDDeviceGetProperty(ref,key);int value=0;
 if(p&&CFGetTypeID(p)==CFNumberGetTypeID())CFNumberGetValue((CFNumberRef)p,kCFNumberIntType,&value);
 return (uint32_t)value;
}
static void attached(void *ctx,IOReturn result,void *sender,IOHIDDeviceRef ref){
 (void)ctx;(void)sender;
 if(result!=kIOReturnSuccess||count>=MAX_DEVICES||index_of(ref)>=0)return;
 ClassicDevice *d=&devices[count++];memset(d,0,sizeof *d);
 d->ref=(IOHIDDeviceRef)CFRetain(ref);d->fire=0;
 d->vendor=number_property(ref,CFSTR(kIOHIDVendorIDKey));d->product=number_property(ref,CFSTR(kIOHIDProductIDKey));d->connection=++next_connection;
 CFTypeRef product=IOHIDDeviceGetProperty(ref,CFSTR(kIOHIDProductKey));
 if(product&&CFGetTypeID(product)==CFStringGetTypeID()&&CFStringGetCString((CFStringRef)product,d->name,sizeof d->name,kCFStringEncodingUTF8))return;
 snprintf(d->name,sizeof d->name,"USB HID joystick %u",count);
}
static void detached(void *ctx,IOReturn result,void *sender,IOHIDDeviceRef ref){
 (void)ctx;(void)result;(void)sender;
 int n=index_of(ref);if(n<0)return;
 CFRelease(devices[n].ref);
 if((unsigned)n+1<count)memmove(devices+n,devices+n+1,(count-(unsigned)n-1)*sizeof devices[0]);
 memset(&devices[--count],0,sizeof devices[0]);
}
// Buttons and the discrete D-pad have no logical range to decode. Keep
// those events out of the more expensive axis and hat paths.
static void digital_event(ClassicDevice *d,uint32_t page,uint32_t use,int64_t v){
 if(page==9 && use>=1 && use<=64){
  const uint64_t bit=UINT64_C(1)<<(use-1);
  if(v)d->buttons|=bit;else d->buttons&=~bit;
 }else if(page==1 && use>=0x90 && use<=0x93){
  static const uint32_t directions[]={UP,DOWN,RIGHT,LEFT};
  const uint32_t bit=directions[use-0x90];
  if(v)d->dpad|=bit;else d->dpad&=~bit;
 }
}
static uint32_t raw_directions(const ClassicDevice *d){
 return d->x|d->y|d->hat|d->dpad;
}

static void analog_event(ClassicDevice *d,uint32_t use,int64_t v,int64_t lo,int64_t hi){
 if(use==0x39){d->hat=classic_hid_hat(v,lo,hi);return;}
 const unsigned axis=use==0x31;
 double normalized_value;
 if(engine_axis_value(v,lo,hi,&normalized_value)){
  /* Positive Y is up in the diagnostic plot. Gameplay keeps its existing mapping. */
  d->axis_values[axis]=axis ? -normalized_value : normalized_value;
  d->axis_mask|=1u<<axis;
 }else{
  d->axis_mask&=~(1u<<axis);
  d->axis_values[axis]=0;
 }
 if(axis)d->y=classic_hid_axis(v,lo,hi,1);
 else d->x=classic_hid_axis(v,lo,hi,0);
}

static void trace_frame(ClassicDevice *d,uint64_t first,uint64_t second,uint64_t now){
 if(d->connection && (d->connection==first || d->connection==second))
  ce_trace_sample(&d->trace,d->buttons,raw_directions(d),now);
 else ce_trace_interrupt(&d->trace);
}
void classic_hid_trace_frame(uint64_t first,uint64_t second){
 if(!count)return;
 const uint64_t now=(first||second)?clock_gettime_nsec_np(CLOCK_UPTIME_RAW):0;
 for(unsigned i=0;i<count;i++)trace_frame(&devices[i],first,second,now);
}
void classic_hid_trace_reset(void){
 for(unsigned i=0;i<count;i++)ce_trace_clear(&devices[i].trace);
}
static void trace_snapshot(const ClassicDevice *d,ClassicHIDSnapshot *out){
 CEInputStats stats=ce_trace_read(&d->trace);
 *out=(ClassicHIDSnapshot){
  .x=d->axis_values[0],.y=d->axis_values[1],.axes=d->axis_mask,
  .count=stats.count,.median_ms=stats.median_ms,.p95_ms=stats.p95_ms,.maximum_ms=stats.maximum_ms,
  .superseded=stats.superseded,.discarded=stats.discarded
 };
}
static int read_stick(const ClassicDevice *d,uint64_t token,double *x,double *y,uint32_t *discrete){
 if(!token || d->connection!=token || d->axis_mask!=3 || !x || !y || !discrete) return 0;
 *x=d->axis_values[0]; *y=d->axis_values[1]; *discrete=d->hat|d->dpad;
 return 1;
}
int classic_hid_stick(unsigned index,uint64_t token,double *x,double *y,uint32_t *discrete){
 return index<count && read_stick(&devices[index],token,x,y,discrete);
}
int classic_hid_trace_read(uint64_t token,ClassicHIDSnapshot *out){
 if(!out)return 0;
 *out=(ClassicHIDSnapshot){0};
 if(!token)return 0;
 for(unsigned i=0;i<count;i++)if(devices[i].connection==token){
  trace_snapshot(&devices[i],out);
  return 1;
 }
 return 0;
}
static void changed(void *ctx,IOReturn result,void *sender,IOHIDValueRef value){
 (void)ctx;(void)sender;
 if(result!=kIOReturnSuccess)return;
 IOHIDElementRef e=IOHIDValueGetElement(value);
 uint32_t page=IOHIDElementGetUsagePage(e),use=IOHIDElementGetUsage(e);
 int analog=page==1 && (use==0x30 || use==0x31 || use==0x39);
 if(!analog && !(page==9 && use>=1 && use<=64) && !(page==1 && use>=0x90 && use<=0x93))return;
 int n=index_of(IOHIDElementGetDevice(e));if(n<0)return;
 ClassicDevice *d=&devices[n];
 int64_t v=IOHIDValueGetIntegerValue(value);
 if(analog)analog_event(d,use,v,IOHIDElementGetLogicalMin(e),IOHIDElementGetLogicalMax(e));
 else digital_event(d,page,use,v);
 /* Timestamp only digital changes. Repeated analog/HID chatter is ignored. */
 if(d->trace.armed && (d->trace.current_buttons!=d->buttons || d->trace.current_dpad!=raw_directions(d)))
  ce_trace_change(&d->trace,d->buttons,raw_directions(d),clock_gettime_nsec_np(CLOCK_UPTIME_RAW));
}
int classic_hid_open(void){
 if(manager)return 1;
 manager=IOHIDManagerCreate(kCFAllocatorDefault,kIOHIDOptionsTypeNone);
 if(!manager)return 0;
 CFMutableArrayRef match=CFArrayCreateMutable(kCFAllocatorDefault,0,&kCFTypeArrayCallBacks);
 for(int usage=4;usage<=5;usage++){
  int page=1;
  CFNumberRef p=CFNumberCreate(NULL,kCFNumberIntType,&page),u=CFNumberCreate(NULL,kCFNumberIntType,&usage);
  const void *keys[]={CFSTR(kIOHIDDeviceUsagePageKey),CFSTR(kIOHIDDeviceUsageKey)};
  const void *values[]={p,u};
  CFDictionaryRef dict=CFDictionaryCreate(NULL,keys,values,2,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
  CFArrayAppendValue(match,dict);CFRelease(dict);CFRelease(p);CFRelease(u);
 }
 IOHIDManagerSetDeviceMatchingMultiple(manager,match);CFRelease(match);
 IOHIDManagerRegisterDeviceMatchingCallback(manager,attached,NULL);
 IOHIDManagerRegisterDeviceRemovalCallback(manager,detached,NULL);
 IOHIDManagerRegisterInputValueCallback(manager,changed,NULL);
 IOHIDManagerScheduleWithRunLoop(manager,CFRunLoopGetMain(),kCFRunLoopCommonModes);
 if(IOHIDManagerOpen(manager,kIOHIDOptionsTypeNone)!=kIOReturnSuccess){classic_hid_close();return 0;}
 return 1;
}
void classic_hid_close(void){
 if(manager){IOHIDManagerUnscheduleFromRunLoop(manager,CFRunLoopGetMain(),kCFRunLoopCommonModes);IOHIDManagerClose(manager,kIOHIDOptionsTypeNone);CFRelease(manager);manager=NULL;}
 for(unsigned i=0;i<count;i++)CFRelease(devices[i].ref);
 count=0;memset(devices,0,sizeof devices);
}
unsigned classic_hid_count(void){return count;}
const char *classic_hid_name(unsigned index){return index<count?devices[index].name:"";}
uint64_t classic_hid_buttons(unsigned index){return index<count?devices[index].buttons:0;}
uint32_t classic_hid_directions(unsigned index){return index<count?devices[index].x|devices[index].y|devices[index].hat|devices[index].dpad:0;}
uint32_t classic_hid_vendor_id(unsigned index){return index<count?devices[index].vendor:0;}
uint32_t classic_hid_product_id(unsigned index){return index<count?devices[index].product:0;}
uint64_t classic_hid_connection_id(unsigned index){return index<count?devices[index].connection:0;}
static int blissbox_port(uint32_t vendor,uint32_t product){
 return vendor==0x16d0&&product>=0x0d04&&product<=0x0d07?(int)(product-0x0d03):0;
}
int classic_hid_blissbox_parse(uint32_t vendor,uint32_t product,const uint8_t *report,unsigned length,uint8_t *out){
 int port=blissbox_port(vendor,product);
 if(!port||!report||!out)return 0;
 /* Some host APIs preserve the report ID prefix, others return payload. */
 if(length==6&&report[0]==17){report++;length--;}
 if(length!=5||report[3]!=(uint8_t)(port+3)||report[2]<2||report[2]>4)return 0;
 memcpy(out,report,5);return 1;
}
int classic_hid_blissbox_status(unsigned index,uint8_t *out,unsigned capacity){
 if(index>=count||!out||capacity<5)return 0;
 ClassicDevice *d=&devices[index];
 if(!blissbox_port(d->vendor,d->product))return 0;
 uint8_t bytes[64]={0};CFIndex length=sizeof bytes;
 IOReturn result=IOHIDDeviceGetReport(d->ref,kIOHIDReportTypeFeature,17,bytes,&length);
 if(result!=kIOReturnSuccess||length<0||length>(CFIndex)sizeof bytes)return 0;
 return classic_hid_blissbox_parse(d->vendor,d->product,bytes,(unsigned)length,out);
}
int classic_hid_blissbox_pressure_parse(uint32_t vendor,uint32_t product,const uint8_t *report,unsigned length,uint8_t *out){
 int port=blissbox_port(vendor,product);
 if(!port||!report||!out)return 0;
 if(length==14&&report[0]==21){report++;length--;}
 if(length!=13||report[0]!=(uint8_t)(port+3))return 0;
 memcpy(out,report+1,12);return 1;
}
int classic_hid_blissbox_pressure(unsigned index,uint8_t *out,unsigned capacity){
 if(index>=count||!out||capacity<12)return 0;
 uint8_t status[5];
 if(!classic_hid_blissbox_status(index,status,5)||status[2]!=4||status[0]!=121||(status[1]&1))return 0;
 ClassicDevice *d=&devices[index];
 uint8_t bytes[64]={0};CFIndex length=sizeof bytes;
 IOReturn result=IOHIDDeviceGetReport(d->ref,kIOHIDReportTypeFeature,21,bytes,&length);
 if(result!=kIOReturnSuccess||length<0||length>(CFIndex)sizeof bytes)return 0;
 return classic_hid_blissbox_pressure_parse(d->vendor,d->product,bytes,(unsigned)length,out);
}
int classic_hid_blissbox_rumble_packet(uint32_t vendor,uint32_t product,const uint8_t *status,uint8_t *out,unsigned capacity){
 int port=blissbox_port(vendor,product);
 if(!port||!status||!out||capacity<9||status[2]!=4||status[3]!=(uint8_t)(port+3)||(status[1]&1))return 0;
 /* Conservative set of known rumble-capable controller families.
    Actual motor/pak availability cannot be inferred from type alone. */
 switch(status[0]){
 case 9:case 19:case 83:case 115:case 119:case 121:break;
 default:return 0;
 }
 /* Vendor example uses finite loop count 200; use a shorter and weaker
    pulse, never continuous mode (0xff loop count). IOKit needs report ID. */
 const uint8_t packet[9]={0x12,0x04,0,0,2,64,40,0,0};
 memcpy(out,packet,sizeof packet);return 1;
}
int classic_hid_blissbox_rumble_test(unsigned index){
 if(index>=count)return 0;
 uint8_t status[5],packet[9];
 if(!classic_hid_blissbox_status(index,status,5))return 0;
 ClassicDevice *d=&devices[index];
 if(!classic_hid_blissbox_rumble_packet(d->vendor,d->product,status,packet,sizeof packet))return 0;
 return IOHIDDeviceSetReport(d->ref,kIOHIDReportTypeFeature,0x12,packet,sizeof packet)==kIOReturnSuccess;
}
void classic_hid_fire_button(unsigned index,unsigned usage){if(index<count)devices[index].fire=usage<=64?usage:0;}
uint32_t classic_hid_read(unsigned index){
 if(index>=count)return 0;
 ClassicDevice *d=&devices[index];
 bool fire=d->fire?((d->buttons>>(d->fire-1))&1u)!=0:d->buttons!=0;
 return normalized(d->x|d->y|d->hat|d->dpad)|(fire?FIRE:0);
}
static void trace_test(void){
 ClassicDevice d={0};d.connection=21;
 ClassicHIDSnapshot s={0};
 assert(!classic_hid_trace_read(0,&s) && !classic_hid_trace_read(21,NULL));
 trace_frame(&d,21,0,10);
 digital_event(&d,9,64,1);
 ce_trace_change(&d.trace,d.buttons,raw_directions(&d),20);
 trace_frame(&d,0,21,2000020);
 trace_snapshot(&d,&s);
 assert(s.count==1 && s.median_ms==2.0 && !s.axes);
 analog_event(&d,0x30,255,0,255);
 analog_event(&d,0x31,-100,-100,100);
 trace_snapshot(&d,&s);
 assert(s.axes==3 && s.x==1 && s.y==1 && raw_directions(&d)==(RIGHT|UP));
 double x=0,y=0;
 uint32_t discrete=0;
 d.hat=LEFT;d.dpad=DOWN;
 assert(!read_stick(&d,20,&x,&y,&discrete) && !read_stick(&d,21,NULL,&y,&discrete));
 assert(read_stick(&d,21,&x,&y,&discrete) && x==1 && y==1 && discrete==(LEFT|DOWN));
 d.hat=d.dpad=0;
 assert(!classic_hid_stick(count,21,&x,&y,&discrete));
 analog_event(&d,0x30,5,0,0);
 analog_event(&d,0x31,101,-100,100);
 trace_snapshot(&d,&s);
 assert(s.axes==0);
 assert(!read_stick(&d,21,&x,&y,&discrete));
 puts("PASS: Dev13 HID stick token, axes and independent D-pad/hat input");
 ce_trace_change(&d.trace,0,0,2000021);
 trace_frame(&d,0,0,0);
 trace_snapshot(&d,&s);
 assert(s.count==1 && s.discarded==1 && !d.trace.armed);
 ce_trace_clear(&d.trace);
 trace_snapshot(&d,&s);
 assert(!s.count && !s.superseded && !s.discarded);
 puts("PASS: Dev12 Classic HID token routing, raw axes, invalid ranges, paused timing and reset");
}
int classic_hid_self_test(void){
 trace_test();
 ClassicDevice fake={0};
 digital_event(&fake,9,1,1);digital_event(&fake,9,64,1);digital_event(&fake,9,64,1);
 digital_event(&fake,9,0,1);digital_event(&fake,9,65,1);
 assert(fake.buttons==((UINT64_C(1)<<63)|1));
 digital_event(&fake,9,64,0);assert(fake.buttons==1);
 digital_event(&fake,1,0x90,1);digital_event(&fake,1,0x93,1);
 digital_event(&fake,1,0x91,1);assert(normalized(fake.dpad)==LEFT);
 digital_event(&fake,1,0x91,0);assert(fake.dpad==(UP|LEFT));
 digital_event(&fake,1,0x93,0);digital_event(&fake,1,0x92,1);
 assert(fake.dpad==(UP|RIGHT) && fake.buttons==1);
 assert(classic_hid_axis(0,0,255,0)==LEFT);
 assert(classic_hid_axis(255,0,255,0)==RIGHT);
 assert(classic_hid_axis(127,0,255,0)==0);
 assert(classic_hid_axis(-32768,-32768,32767,1)==UP);
 assert(classic_hid_axis(32767,-32768,32767,1)==DOWN);
 assert(classic_hid_axis(0,-32768,32767,1)==0);
 assert(classic_hid_axis(0,0,0,1)==0);
 assert(classic_hid_hat(0,0,7)==UP&&classic_hid_hat(1,0,7)==(UP|RIGHT));
 assert(classic_hid_hat(7,0,7)==(UP|LEFT)&&classic_hid_hat(8,0,7)==0);
 assert(classic_hid_hat(1,1,8)==UP&&classic_hid_hat(8,1,8)==(UP|LEFT));
 assert(classic_hid_hat(3,0,3)==LEFT&&classic_hid_hat(4,0,3)==0);
 assert(normalized(LEFT|RIGHT|UP)==UP&&normalized(UP|DOWN)==0);
 assert(classic_hid_read(999)==0);
 assert(!classic_hid_buttons(999)&&!classic_hid_directions(999)&&!classic_hid_vendor_id(999)&&!classic_hid_product_id(999)&&!classic_hid_connection_id(999));
 uint8_t info[5],raw[]={7,0x10,4,4,86},prefixed[]={17,7,0x10,4,4,86};
 assert(classic_hid_blissbox_parse(0x16d0,0x0d04,raw,5,info)&&!memcmp(info,raw,5));
 assert(classic_hid_blissbox_parse(0x16d0,0x0d04,prefixed,6,info)&&!memcmp(info,raw,5));
 assert(!classic_hid_blissbox_parse(0x16d0,0x0d05,raw,5,info));
 assert(!classic_hid_blissbox_parse(0x16d0,0x04fb,raw,5,info)); // bootloader
 assert(!classic_hid_blissbox_parse(0x1234,0x0d04,raw,5,info));
 assert(!classic_hid_blissbox_parse(0x16d0,0x0d04,raw,4,info));
 raw[2]=0xff;assert(!classic_hid_blissbox_parse(0x16d0,0x0d04,raw,5,info));
 assert(!classic_hid_blissbox_status(999,info,5));
 uint8_t pressure[12],praw[13]={4,0,1,2,3,4,5,6,7,8,9,10,255},pframe[14]={21};
 memcpy(pframe+1,praw,13);
 assert(classic_hid_blissbox_pressure_parse(0x16d0,0x0d04,praw,13,pressure)&&!memcmp(pressure,praw+1,12));
 assert(classic_hid_blissbox_pressure_parse(0x16d0,0x0d04,pframe,14,pressure)&&pressure[11]==255);
 assert(!classic_hid_blissbox_pressure_parse(0x16d0,0x0d05,praw,13,pressure));
 assert(!classic_hid_blissbox_pressure_parse(0x16d0,0x0d04,praw,12,pressure));
 assert(!classic_hid_blissbox_pressure_parse(0x1234,0x0d04,praw,13,pressure));
 assert(!classic_hid_blissbox_pressure(999,pressure,12));
 uint8_t status[5]={121,0,4,4,86},rumble[9],expected[9]={0x12,4,0,0,2,64,40,0,0};
 assert(classic_hid_blissbox_rumble_packet(0x16d0,0x0d04,status,rumble,9)&&!memcmp(rumble,expected,9));
 assert(!classic_hid_blissbox_rumble_packet(0x16d0,0x0d04,status,rumble,8));
 assert(!classic_hid_blissbox_rumble_packet(0x16d0,0x0d05,status,rumble,9));
 assert(!classic_hid_blissbox_rumble_packet(0x1234,0x0d04,status,rumble,9));
 status[1]=1;assert(!classic_hid_blissbox_rumble_packet(0x16d0,0x0d04,status,rumble,9));
 status[1]=0;status[0]=27;assert(!classic_hid_blissbox_rumble_packet(0x16d0,0x0d04,status,rumble,9));
 status[0]=121;status[2]=3;assert(!classic_hid_blissbox_rumble_packet(0x16d0,0x0d04,status,rumble,9));
 assert(!classic_hid_blissbox_rumble_test(999));
 puts("PASS: Bliss-Box pressure parser and guarded finite rumble packet; no physical device required");
 puts("PASS: Bliss-Box read-only report parser, port and VID/PID checks, short/foreign/bootloader reply rejection");
 puts("PASS: classic HID signed/unsigned axes, hats (4/8 positions), diagonals, neutral and opposite-direction handling");
 return 1;
}
