#!/usr/bin/env python3
"""Compile the actual pure GPA functions without Apple IOKit.
Does not emulate USB control transfers or test physical devices.
"""
from pathlib import Path
import argparse, re, subprocess, tempfile

HARNESS = r'''
int main(void) {
 unsigned cases=0;
 uint8_t out[16],before[16];
 const uint8_t expected[9]={0x12,4,0,0,2,64,40,0,0};
 for (unsigned port=0;port<6;port++) for(unsigned major=0;major<6;major++)
 for(unsigned marker=0;marker<10;marker++) for(unsigned type=0;type<256;type++)
 for(unsigned searching=0;searching<2;searching++) {
  uint32_t pid=0x0d03+port;
  uint8_t status[5]={(uint8_t)type,(uint8_t)searching,(uint8_t)major,(uint8_t)marker,86};
  int valid=port>=1&&port<=4&&marker==port+3&&major>=2&&major<=4;
  memset(out,0xa5,sizeof out);memcpy(before,out,sizeof out);
  assert(classic_hid_blissbox_parse(0x16d0,pid,status,5,out)==valid);
  if(valid){assert(!memcmp(out,status,5));assert(!memcmp(out+5,before+5,11));}
  else assert(!memcmp(out,before,sizeof out));
  uint8_t prefixed[6]={17};memcpy(prefixed+1,status,5);
  assert(classic_hid_blissbox_parse(0x16d0,pid,prefixed,6,out)==valid);
  memset(out,0xa5,sizeof out);
  int supported=type==9||type==19||type==83||type==115||type==119||type==121;
  int rumble=valid&&major==4&&!searching&&supported;
  assert(classic_hid_blissbox_rumble_packet(0x16d0,pid,status,out,9)==rumble);
  if(rumble){assert(!memcmp(out,expected,9));assert(!memcmp(out+9,before+9,7));}
  else assert(!memcmp(out,before,sizeof out));
  assert(!classic_hid_blissbox_rumble_packet(0x16d0,pid,status,out,8));
  assert(!classic_hid_blissbox_rumble_packet(0x1234,pid,status,out,9));
  cases++;
 }
 for(unsigned port=0;port<6;port++) for(unsigned marker=0;marker<10;marker++) {
  uint8_t p[13]={(uint8_t)marker,0,1,2,3,4,5,6,7,8,9,10,255};
  uint8_t prefixed[14]={21};memcpy(prefixed+1,p,13);
  int valid=port>=1&&port<=4&&marker==port+3;
  memset(out,0xa5,sizeof out);memcpy(before,out,sizeof out);
  assert(classic_hid_blissbox_pressure_parse(0x16d0,0x0d03+port,p,13,out)==valid);
  if(valid){assert(!memcmp(out,p+1,12));assert(!memcmp(out+12,before+12,4));}
  else assert(!memcmp(out,before,sizeof out));
  assert(classic_hid_blissbox_pressure_parse(0x16d0,0x0d03+port,prefixed,14,out)==valid);
  assert(!classic_hid_blissbox_pressure_parse(0x16d0,0x0d03+port,p,12,out));
  assert(!classic_hid_blissbox_pressure_parse(0x1234,0x0d03+port,p,13,out));
  cases++;
 }
 assert(!classic_hid_blissbox_parse(0x16d0,0x0d04,NULL,5,out));
 assert(!classic_hid_blissbox_pressure_parse(0x16d0,0x0d04,NULL,13,out));
 assert(!classic_hid_blissbox_rumble_packet(0x16d0,0x0d04,NULL,out,9));
 printf("PASS GPA pure status/pressure/rumble guards: %u scenarios, output canaries intact\n",cases);
 return 0;
}
'''

def function(src,name):
    start=re.search(r'(?m)^(?:static )?int '+re.escape(name)+r'\([^\n]*\)\{',src)
    if not start:raise ValueError(name)
    end=src.index('\n}',start.end())+2
    return src[start.start():end]

def main():
    p=argparse.ArgumentParser();p.add_argument('checkout',type=Path);a=p.parse_args()
    s=(a.checkout/'preview/classic_hid.c').read_text()
    names=['blissbox_port','classic_hid_blissbox_parse','classic_hid_blissbox_pressure_parse','classic_hid_blissbox_rumble_packet']
    body='#include <stdint.h>\n#include <assert.h>\n#include <string.h>\n#include <stdio.h>\n'+'\n'.join(function(s,n) for n in names)+HARNESS
    with tempfile.TemporaryDirectory() as d:
        f=Path(d)/'test.c';f.write_text(body)
        for flags in [['-O2'],['-O1','-g','-fsanitize=address,undefined','-fno-sanitize-recover=all','-fno-omit-frame-pointer']]:
            out=Path(d)/'test';subprocess.run(['clang','-std=c11','-Wall','-Wextra','-Werror',*flags,str(f),'-o',str(out)],check=True);subprocess.run([str(out)],check=True)
if __name__=='__main__':main()
