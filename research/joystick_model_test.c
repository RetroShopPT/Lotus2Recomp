#include "joystick_model.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
 for(unsigned i=0;i<16;i++)assert(joydat_decode(joydat_encode(i))==i);
 assert(joydat_encode(0)==0);
 assert(joydat_encode(JOY_LEFT)==0x0300);
 assert(joydat_encode(JOY_RIGHT)==0x0003);
 assert(joydat_encode(JOY_UP)==0x0100);
 assert(joydat_encode(JOY_DOWN)==0x0001);
 assert(joydat_encode(JOY_UP|JOY_LEFT)==0x0200);
 assert(joydat_encode(JOY_DOWN|JOY_RIGHT)==0x0002);
 assert(!drive_test_input(2259).fire);
 assert(drive_test_input(2260).fire);
 assert(drive_test_input(2370).directions==JOY_LEFT);
 assert(drive_test_input(2400).directions==0);
 assert(drive_test_input(2490).directions==JOY_RIGHT);
 assert(drive_test_input(2720).directions==JOY_DOWN&&!drive_test_input(2720).fire);
 assert(drive_test_input(2920).directions==JOY_UP);
 assert(drive_test_input(3020).directions==0);
 puts("PASS: JOY0DAT/JOY1DAT all 16 switch combinations, diagonals and scripted input boundaries");
}
