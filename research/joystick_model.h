#ifndef LOTUS2_JOYSTICK_MODEL_H
#define LOTUS2_JOYSTICK_MODEL_H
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
typedef struct { unsigned directions; bool fire; } DriveInput;
/* Deterministic, bounded race diagnostic, not a game-state patch.
 * Hold fire to accelerate; left/right and down are separate input tests.
 * Both forward and back switches remain available to a real frontend.
 */
static inline DriveInput drive_test_input(uint64_t f) {
 DriveInput s={0};
 s.fire=f>=2260 && f<2720;
 if(f>=2370 && f<2400)s.directions=JOY_LEFT;
 if(f>=2490 && f<2520)s.directions=JOY_RIGHT;
 if(f>=2720 && f<2820)s.directions=JOY_DOWN;
 if(f>=2920 && f<3020)s.directions=JOY_UP;
 return s;
}
#endif
