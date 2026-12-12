#include "cia_input.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 FireInput in={0};
 assert(ciaa_fire_read(&in,0x15,0)==0xd5);
 in.fire[1]=true;assert(ciaa_fire_read(&in,0x15,0)==0x55);
 in.fire[0]=true;assert(ciaa_fire_read(&in,0x15,0)==0x15);
 in.fire[1]=false;assert(ciaa_fire_read(&in,0x15,0)==0x95);
 /* DDRA output bits are not overwritten. */
 assert(ciaa_fire_read(&in,0x15,0x80)==0x15);
 assert(ciaa_fire_read(&in,0xd5,0xc0)==0xd5);
 puts("PASS: fire active-low, independent ports, unrelated bits and DDRA preserved");
}
