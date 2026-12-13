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
/* Pure mapping functions, also used by synthetic tests. */
uint32_t classic_hid_axis(int64_t value,int64_t minimum,int64_t maximum,int vertical);
uint32_t classic_hid_hat(int64_t value,int64_t minimum,int64_t maximum);
int classic_hid_self_test(void);
#ifdef __cplusplus
}
#endif
#endif
