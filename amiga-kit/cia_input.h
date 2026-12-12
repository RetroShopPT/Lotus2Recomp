#ifndef LOTUS2_CIA_INPUT_H
#define LOTUS2_CIA_INPUT_H
#include <stdint.h>
#include <stdbool.h>
/* Minimal CIA-A port-A fire input. Does NOT model CIA timers, serial, or disk. */
typedef struct { bool fire[2]; } FireInput;
static inline uint8_t ciaa_fire_read(const FireInput *in,uint8_t previous,uint8_t ddra){
 uint8_t external=(uint8_t)((in->fire[0]?0:0x40)|(in->fire[1]?0:0x80));
 uint8_t input_mask=(uint8_t)(~ddra&0xc0);
 return (uint8_t)((previous&~input_mask)|(external&input_mask));
}
#endif
