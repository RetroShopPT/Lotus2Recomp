// Original synthetic precise-clock IRQ experiment; no game data.
#include "Moira.h"
#include <array>
#include <cstdio>
#include <cstdlib>
using namespace moira;
class Probe final : public Moira {
public:
 mutable std::array<unsigned char,65536> ram{};
 long long target=-1, actual=-1;
 void put(unsigned a,unsigned v) const{ram[a&65535]=v>>8;ram[(a+1)&65535]=v;}
 u8 read8(u32 a) const override{return ram[a&65535];}
 u16 read16(u32 a) const override{return (read8(a)<<8)|read8(a+1);}
 u32 read32(u32 a) const override{return (u32(read16(a))<<16)|read16(a+2);}
 void write8(u32 a,u8 v) const override{ram[a&65535]=v;}
 void write16(u32 a,u16 v) const override{put(a,v);}
 void write32(u32 a,u32 v) const override{put(a,v>>16);put(a+2,v);}
 void sync(int n) override{
  for(int i=0;i<n;i++){setClock(getClock()+1);
   if(target>=0 && actual<0 && getClock()>=target){actual=getClock();setIPL(3);}
  }
 }
};
int main(){
 for(int t=1;t<=16;t++){
  Probe p;p.setModel(CPUModel::M68000);
  p.put(0,0);p.put(2,0x8000);p.put(4,0);p.put(6,0x1000);
  p.put(108,0);p.put(110,0x1100);
  for(unsigned a=0x1000;a<0x1040;a+=2)p.put(a,0x4e71);
  p.put(0x1100,0x4e73);p.reset();p.setSR(0x2000);
  auto base=p.getClock();p.target=base+t;
  bool entered=false;
  for(int i=0;i<20;i++){
   if(p.execute()<=0)return 1;
   if(p.getPC0()==0x1100){
    if(p.getSP()!=0x7ffa||p.actual!=p.target)return 2;
    std::printf("threshold=%d asserted=%lld entry=%lld savedpc=%04x\n",t,p.actual-base,(long long)(p.getClock()-base),p.read16(0x7ffe));
    entered=true;break;
   }
  }
  if(!entered)return 3;
 }
}
