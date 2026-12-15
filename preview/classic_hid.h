#ifndef AMIGA_CLASSIC_HID_H
#define AMIGA_CLASSIC_HID_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Non-exclusive USB HID joystick/gamepad backend, on the main run loop.
   Port indices 0/1 are the first two connected matching devices. */
int classic_hid_open(void);
void classic_hid_close(void);
unsigned classic_hid_count(void);
uint32_t classic_hid_read(unsigned index);
void classic_hid_fire_button(unsigned index,unsigned usage);
const char *classic_hid_name(unsigned index);
uint64_t classic_hid_buttons(unsigned index);
uint32_t classic_hid_directions(unsigned index);
uint32_t classic_hid_vendor_id(unsigned index);
uint32_t classic_hid_product_id(unsigned index);
uint64_t classic_hid_connection_id(unsigned index);
/* Return a matching live X/Y pair and only physical D-pad/hat directions. */
int classic_hid_stick(unsigned index,uint64_t token,double *x,double *y,uint32_t *discrete);
/* Dev 12. Serial main-run-loop diagnostics per live connection. */
typedef struct {
    double x,y,median_ms,p95_ms,maximum_ms;
    uint64_t superseded,discarded;
    uint32_t axes,count;
} ClassicHIDSnapshot;
void classic_hid_trace_frame(uint64_t first,uint64_t second);
void classic_hid_trace_reset(void);
int classic_hid_trace_read(uint64_t token,ClassicHIDSnapshot *out);

/* Report 17 read-only; 5 normalized bytes: type, flags, major, port+3, minor.
   No EEPROM, flash or reset. Call only while paused.
   Returns 1 for a validated reply, 0 otherwise. */
int classic_hid_blissbox_status(unsigned index,uint8_t *out,unsigned capacity);
int classic_hid_blissbox_parse(uint32_t vendor,uint32_t product,const uint8_t *report,unsigned length,uint8_t *out);
/* Feature report 21: twelve pressure bytes. Only request on a freshly
   identified pressure-capable controller. All API calls are main-thread,
   paused diagnostics; normal gameplay remains non-exclusive HID. */
int classic_hid_blissbox_pressure_parse(uint32_t vendor,uint32_t product,const uint8_t *report,unsigned length,uint8_t *out);
int classic_hid_blissbox_pressure(unsigned index,uint8_t *out,unsigned capacity);
/* One finite, firmware-managed pulse. No arbitrary vendor command access.
   Returns 1 if accepted by IOKit, not proof of physical motor response. */
int classic_hid_blissbox_rumble_packet(uint32_t vendor,uint32_t product,const uint8_t *status,uint8_t *out,unsigned capacity);
int classic_hid_blissbox_rumble_test(unsigned index);


/* Pure mapping functions, also used by synthetic tests. */
uint32_t classic_hid_axis(int64_t value,int64_t minimum,int64_t maximum,int vertical);
uint32_t classic_hid_hat(int64_t value,int64_t minimum,int64_t maximum);
int classic_hid_self_test(void);
#ifdef __cplusplus
}
#endif
#endif
