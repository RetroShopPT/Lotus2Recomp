#ifndef LOTUS_NATIVE_EA_H
#define LOTUS_NATIVE_EA_H
/* Restricted 68000 effective-address and MOVE/MOVEA foundation.
 * No host memory is directly addressed by generated functions. The caller
 * supplies a side-effect-free RAM eligibility check and read callback.
 * Writes are staged and committed only after all guards succeed.
 * One extension word maximum, 68000 brief index (no 020 scaling).
 */
static inline unsigned n68_ea_words(unsigned m,unsigned r,unsigned width,int source){
 if(m<=4)return 0;
 if(m<=6)return 1;
 if(r==0)return 1; /* absolute short */
 if(source&&(r==2||r==3||(r==4&&width!=32)))return 1;
 return 2; /* unsupported here (including absolute/immediate long) */
}
static inline int n68_move_valid(uint16_t op){
 unsigned top=op>>12,sm=(op>>3)&7,sr=op&7,dm=(op>>6)&7,dr=(op>>9)&7;
 if(top<1||top>3)return 0;
 unsigned w=top==1?8:top==2?32:16;
 if(w==8&&(sm==1||dm==1))return 0;
 return n68_ea_words(sm,sr,w,1)+n68_ea_words(dm,dr,w,0)<=1;
}
static inline int n68_addr_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7,top=op>>12,mode=(op>>6)&7;
 if((op&0xf038)==0x5008&&(mode&3)>=1&&(mode&3)<=2)return 1;
 if((op&0xf1c0)==0x41c0)return m==2||m==5||m==6||(m==7&&(r==0||r==2||r==3));
 return (top==9||top==11||top==13)&&(mode==3||mode==7)&&m<=1;
}
static inline uint32_t n68_sign16(uint32_t v){return (v&0x8000)?((v&0xffff)|0xffff0000u):(v&0xffff);}
static inline uint32_t n68_sign8(uint32_t v){return (v&0x80)?((v&255)|0xffffff00u):(v&255);}
static inline uint32_t n68_index(const Native68kState *s,uint16_t ext){
 unsigned r=(ext>>12)&7;
 uint32_t v=ext&0x8000?s->a[r]:s->d[r];
 return (ext&0x0800?v:n68_sign16(v))+n68_sign8(ext);
}
typedef struct {uint32_t addr;unsigned memory;} N68EA;
static inline N68EA n68_plan_ea(Native68kState *s,unsigned m,unsigned r,unsigned w,uint16_t ext){
 N68EA e={0,0};unsigned inc=(w==8&&r==7)?2:w/8;
 if(m<2||(m==7&&r==4))return e;
 e.memory=1;
 switch(m){
 case 2:e.addr=s->a[r];break;
 case 3:e.addr=s->a[r];s->a[r]+=inc;break;
 case 4:s->a[r]-=inc;e.addr=s->a[r];break;
 case 5:e.addr=s->a[r]+n68_sign16(ext);break;
 case 6:e.addr=s->a[r]+n68_index(s,ext);break;
 case 7:
  e.addr=r==0?n68_sign16(ext):s->pc+2+(r==2?n68_sign16(ext):n68_index(s,ext));break;
 }
 return e;
}
static inline int n68_allowed(const Native68kState *s,N68EA ea,unsigned w){
 return !ea.memory||(s->allow&&s->read&&(w==8||!(ea.addr&1))&&s->allow(s->ctx,ea.addr,w/8));
}
static inline int n68_fetch(Native68kState *s,uint16_t ext){
 return !s->fetch||s->fetch(s->ctx,ext);
}
static inline unsigned n68_src_cost(unsigned m,unsigned r,unsigned w){
 if(m<=1)return 0;
 if(m==2||m==3||(m==7&&r==4))return w==32?8:4;
 if(m==4)return w==32?10:6;
 if(m==6||(m==7&&r==3))return w==32?14:10;
 return w==32?12:8;
}
static inline unsigned n68_dst_cost(unsigned m,unsigned w){
 if(m<=1)return 0;
 if(m<=4)return w==32?8:4;
 if(m==6)return w==32?14:10;
 return w==32?12:8;
}
/* One-extension 68000 ALU memory operands. Only ordinary RAM is accessed.
 * TST and EA->Dn are read-only; Dn->EA stages exactly one write.
 * Other encodings (including ADDX/SUBX/ABCD/SBCD/CMPM) fall back. */
static inline int n68_ea_alu_valid(uint16_t op){
 unsigned top=op>>12,mode=(op>>6)&7,m=(op>>3)&7,r=op&7;
 if(m<2)return 0;
 if((op&0xff00)==0x4a00&&mode<=2)return m<7||r==0;
 if(top!=8&&top!=9&&top!=11&&top!=12&&top!=13)return 0;
 if(mode<=2)return m<7||r==0||r==2||r==3||(r==4&&mode!=2);
 if(mode>=4&&mode<=6)return m<7||r==0;
 return 0;
}
static inline unsigned n68_ea_alu(Native68kState *s,uint16_t op,uint16_t ext){
 if(!n68_ea_alu_valid(op))return 0;
 unsigned top=op>>12,mode=(op>>6)&7,m=(op>>3)&7,r=op&7,d=(op>>9)&7;
 unsigned tst=(op&0xff00)==0x4a00,to_mem=!tst&&mode>=4;
 unsigned w=8u<<(mode&3),ew=m>=5;
 N68EA e=n68_plan_ea(s,m,r,w,ext);
 if(!n68_allowed(s,e,w))return 0;
 if(ew&&!n68_fetch(s,ext))return 0;
 uint32_t v=e.memory?s->read(s->ctx,e.addr,w/8):ext&n68_mask(w);
 unsigned cost=n68_src_cost(m,r,w);
 if(tst){
  s->sr=(uint16_t)((s->sr&~15u)|n68_nz(v,w));
  s->pc+=2+2*ew;return 4+cost;
 }
 unsigned kind=top==8?N68_OR:top==9?N68_SUB:top==11?(to_mem?N68_EOR:N68_CMP):top==12?N68_AND:N68_ADD;
 uint32_t out=n68_alu_value(s,to_mem?v:s->d[d],to_mem?s->d[d]:v,w,kind);
 if(to_mem){
  s->store_size=w/8;s->store_addr=e.addr;s->store_value=out;
 }else if(kind!=N68_CMP)s->d[d]=(s->d[d]&~n68_mask(w))|out;
 s->pc+=2+2*ew;
 if(to_mem)return (w==32?12:8)+cost;
 if(m==7&&r==4)return kind==N68_CMP?8:10;
 return (w==32?6:4)+cost;
}
static inline unsigned n68_transfer(Native68kState *s,uint16_t op,uint16_t ext){
 unsigned top=op>>12,w=top==1?8:top==2?32:16;
 unsigned sm=(op>>3)&7,sr=op&7,dm=(op>>6)&7,dr=(op>>9)&7;
 if(!n68_move_valid(op))return 0;
 unsigned sw=n68_ea_words(sm,sr,w,1),dw=n68_ea_words(dm,dr,w,0);
 N68EA src=n68_plan_ea(s,sm,sr,w,ext);
 uint32_t value=sm==0?s->d[sr]:sm==1?s->a[sr]:ext;
 N68EA dst=n68_plan_ea(s,dm,dr,w,ext);
 if(!n68_allowed(s,src,w)||!n68_allowed(s,dst,w))return 0;
 if(sw&&!n68_fetch(s,ext))return 0;
 if(src.memory)value=s->read(s->ctx,src.addr,w/8);
 if(dw&&!n68_fetch(s,ext))return 0;
 uint32_t mask=n68_mask(w);value&=mask;
 if(dm==1)s->a[dr]=w==16?n68_sign16(value):value;
 else{
  if(dm==0)s->d[dr]=(s->d[dr]&~mask)|value;
  else{s->store_size=w/8;s->store_addr=dst.addr;s->store_value=value;s->store_pd=dm==4;}
  s->sr=(uint16_t)((s->sr&~15u)|n68_nz(value,w));
 }
 s->pc+=2+2*(sw+dw);
 return 4+n68_src_cost(sm,sr,w)+n68_dst_cost(dm,w);
}
static inline unsigned n68_address(Native68kState *s,uint16_t op,uint16_t ext){
 unsigned m=(op>>3)&7,r=op&7,dr=(op>>9)&7,mode=(op>>6)&7,top=op>>12;
 if((op&0xf038)==0x5008){
  unsigned v=dr?dr:8,sub=(op>>8)&1;
  s->a[r]=sub?s->a[r]-v:s->a[r]+v;s->pc+=2;
  return (sub||((mode&3)==2))?8:4;
 }
 if((op&0xf1c0)==0x41c0){
  unsigned ew=m!=2;
  N68EA e=n68_plan_ea(s,m,r,32,ext);
  if(ew&&!n68_fetch(s,ext))return 0;
  s->a[dr]=e.addr;s->pc+=2+2*ew;
  return m==2?4:(m==6||(m==7&&r==3))?12:8;
 }
 unsigned w=mode==3?16:32;
 uint32_t v=m?s->a[r]:s->d[r];
 if(w==16)v=n68_sign16(v);
 uint32_t a=s->a[dr],out=top==13?a+v:a-v;
 if(top==11){
  unsigned f=(a<v?1u:0u)|(((a^v)&(a^out)&0x80000000u)?2u:0u);
  s->sr=(uint16_t)((s->sr&~15u)|f|n68_nz(out,32));
 }else s->a[dr]=out;
 s->pc+=2;
 return top==11||w==32?6:8;
}
#endif
