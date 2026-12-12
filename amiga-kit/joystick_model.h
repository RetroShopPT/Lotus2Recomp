#ifndef AMIGA_JOYSTICK_MODEL_H
#define AMIGA_JOYSTICK_MODEL_H
#include <stdint.h>
#include <stdbool.h>
/* Digital switches only. The Amiga JOYxDAT low two bits of each counter
 * represent quadrature inputs; other counter bits are outside this model.
 * HRM, Reading Digital Joystick Controllers:
 * https://amigadev.elowar.com/read/ADCD_2.1/Hardware_Manual_guide/node0183.html
 */
enum { JOY_LEFT=1, JOY_RIGHT=2, JOY_UP=4, JOY_DOWN=8 };
static inline uint16_t joydat_encode(unsigned flags) {
 unsigned l=!!(flags&JOY_LEFT),r=!!(flags&JOY_RIGHT);
 unsigned u=!!(flags&JOY_UP),d=!!(flags&JOY_DOWN);
 return (uint16_t)((l<<9)|((l^u)<<8)|(r<<1)|(r^d));
}
static inline unsigned joydat_decode(uint16_t word) {
 return ((word>>9)&1)*JOY_LEFT | ((word>>1)&1)*JOY_RIGHT |
 (((word>>9)^(word>>8))&1)*JOY_UP | (((word>>1)^word)&1)*JOY_DOWN;
}
#endif
