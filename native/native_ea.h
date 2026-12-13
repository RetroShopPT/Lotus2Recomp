#ifndef LOTUS_NATIVE_EA_H
#define LOTUS_NATIVE_EA_H
/* Restricted 68000 effective-address and MOVE/MOVEA foundation.
 * No host memory is directly addressed by generated functions. The caller
 * supplies a side-effect-free RAM eligibility check and read callback.
 * Writes are staged and committed only after all guards succeed.
 * Up to four extension words, 68000 brief index (no 020 scaling).
 */
static inline unsigned n68_ea_words(unsigned m,unsigned r,unsigned width,int source){
 if(m<=4)return 0;
 if(m<=6)return 1;
 if(r==0)return 1; /* absolute short */
 if(r==1)return 2; /* absolute long */
 if(source&&(r==2||r==3))return 1;
 if(source&&r==4)return width==32?2:1;
 return 5; /* illegal effective address */
}
static inline int n68_move_valid(uint16_t op){
 unsigned top=op>>12,sm=(op>>3)&7,sr=op&7,dm=(op>>6)&7,dr=(op>>9)&7;
 if(top<1||top>3)return 0;
 unsigned w=top==1?8:top==2?32:16;
 if(w==8&&(sm==1||dm==1))return 0;
 return n68_ea_words(sm,sr,w,1)+n68_ea_words(dm,dr,w,0)<=4;
}
static inline int n68_addr_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7,top=op>>12,mode=(op>>6)&7;
 if((op&0xf038)==0x5008&&(mode&3)>=1&&(mode&3)<=2)return 1;
 if((op&0xf1c0)==0x41c0)return m==2||m==5||m==6||(m==7&&(r<=3));
 return (top==9||top==11||top==13)&&(mode==3||mode==7)&&(m<7||r<=4);
}
static inline uint32_t n68_sign16(uint32_t v){return (v&0x8000)?((v&0xffff)|0xffff0000u):(v&0xffff);}
static inline uint32_t n68_sign8(uint32_t v){return (v&0x80)?((v&255)|0xffffff00u):(v&255);}
static inline uint32_t n68_index(const Native68kState *s,uint16_t ext){
 unsigned r=(ext>>12)&7;
 uint32_t v=ext&0x8000?s->a[r]:s->d[r];
 return (ext&0x0800?v:n68_sign16(v))+n68_sign8(ext);
}
typedef struct {uint32_t addr;unsigned memory;} N68EA;
static inline N68EA n68_plan_ea(Native68kState *s,unsigned m,unsigned r,unsigned w,uint32_t ext){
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
  e.addr=r==0?n68_sign16(ext):r==1?ext:s->pc+2+(r==2?n68_sign16(ext):n68_index(s,ext));break;
 }
 return e;
}
static inline int n68_allowed(const Native68kState *s,N68EA ea,unsigned w){
 return !ea.memory||(s->allow&&s->read&&(w==8||!(ea.addr&1))&&s->allow(s->ctx,ea.addr,w/8));
}
static inline int n68_fetch(Native68kState *s,uint32_t ext,unsigned words){
 return !words||!s->fetch||s->fetch(s->ctx,ext,words);
}
static inline uint32_t n68_ext_part(uint64_t ext,unsigned words,unsigned trailing){
 if(!words)return 0;
 return (uint32_t)(ext>>(16*trailing))&(words==1?0xffffu:UINT32_MAX);
}
static inline unsigned n68_src_cost(unsigned m,unsigned r,unsigned w){
 if(m<=1)return 0;
 if(m==2||m==3||(m==7&&r==4))return w==32?8:4;
 if(m==4)return w==32?10:6;
 if(m==7&&r==1)return w==32?16:12;
 if(m==6||(m==7&&r==3))return w==32?14:10;
 return w==32?12:8;
}
static inline unsigned n68_dst_cost(unsigned m,unsigned r,unsigned w){
 if(m<=1)return 0;
 if(m<=4)return w==32?8:4;
 if(m==7&&r==1)return w==32?16:12;
 if(m==6)return w==32?14:10;
 return w==32?12:8;
}
/* Guarded 68000 ALU memory operands. Only ordinary RAM is accessed.
 * TST and EA->Dn are read-only; Dn->EA stages exactly one write.
 * Other encodings (including ABCD/SBCD/CMPM) fall back. */
static inline int n68_ea_alu_valid(uint16_t op){
 unsigned top=op>>12,mode=(op>>6)&7,m=(op>>3)&7,r=op&7;
 if(m<2)return 0;
 if((op&0xff00)==0x4a00&&mode<=2)return m<7||r<=1;
 if(top!=8&&top!=9&&top!=11&&top!=12&&top!=13)return 0;
 if(mode<=2)return m<7||r<=4;
 if(mode>=4&&mode<=6)return m<7||r<=1;
 return 0;
}
static inline unsigned n68_ea_alu(Native68kState *s,uint16_t op,uint32_t ext){
 if(!n68_ea_alu_valid(op))return 0;
 unsigned top=op>>12,mode=(op>>6)&7,m=(op>>3)&7,r=op&7,d=(op>>9)&7;
 unsigned tst=(op&0xff00)==0x4a00,to_mem=!tst&&mode>=4;
 unsigned w=8u<<(mode&3),ew=n68_ea_words(m,r,w,!to_mem&&!tst);
 N68EA e=n68_plan_ea(s,m,r,w,ext);
 if(!n68_allowed(s,e,w))return 0;
 if(!n68_fetch(s,ext,ew))return 0;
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
 if(m==7&&r==4)return (kind==N68_CMP?8:10)+(w==32?6:0);
 return (w==32?6:4)+cost;
}
static inline unsigned n68_transfer(Native68kState *s,uint16_t op,uint64_t ext){
 unsigned top=op>>12,w=top==1?8:top==2?32:16;
 unsigned sm=(op>>3)&7,sr=op&7,dm=(op>>6)&7,dr=(op>>9)&7;
 if(!n68_move_valid(op))return 0;
 unsigned sw=n68_ea_words(sm,sr,w,1),dw=n68_ea_words(dm,dr,w,0);
 uint32_t se=n68_ext_part(ext,sw,dw),de=n68_ext_part(ext,dw,0);
 N68EA src=n68_plan_ea(s,sm,sr,w,se);
 uint32_t value=sm==0?s->d[sr]:sm==1?s->a[sr]:se;
 N68EA dst=n68_plan_ea(s,dm,dr,w,de);
 /* A side-effecting source may be read only after every possible
  * rejection has been resolved. Restrict this path to destinations with
  * no extension fetch remaining, and never permit two bus operands.
  * Ordinary RAM semantics and all other instruction families are unchanged. */
 int src_ram=n68_allowed(s,src,w),dst_ram=n68_allowed(s,dst,w);
 int src_bus=!src_ram&&src.memory&&s->read&&s->allow_move_bus&&
             (w==8||!(src.addr&1))&&!dw&&dst_ram&&
             s->allow_move_bus(s->ctx,src.addr,w/8,0);
 int dst_bus=!dst_ram&&dst.memory&&s->allow_move_bus&&
             (w==8||!(dst.addr&1))&&src_ram&&
             s->allow_move_bus(s->ctx,dst.addr,w/8,1);
 if((!src_ram&&!src_bus)||(!dst_ram&&!dst_bus))return 0;
 if(!n68_fetch(s,se,sw))return 0;
 if(src.memory)value=s->read(s->ctx,src.addr,w/8);
 if(!n68_fetch(s,de,dw))return 0;
 s->used_move_bus=(unsigned)(src_bus||dst_bus);
 uint32_t mask=n68_mask(w);value&=mask;
 if(dm==1)s->a[dr]=w==16?n68_sign16(value):value;
 else{
  if(dm==0)s->d[dr]=(s->d[dr]&~mask)|value;
  else{s->store_size=w/8;s->store_addr=dst.addr;s->store_value=value;s->store_pd=dm==4;}
  s->sr=(uint16_t)((s->sr&~15u)|n68_nz(value,w));
 }
 s->pc+=2+2*(sw+dw);
 return 4+n68_src_cost(sm,sr,w)+n68_dst_cost(dm,dr,w);
}
static inline unsigned n68_address(Native68kState *s,uint16_t op,uint32_t ext){
 unsigned m=(op>>3)&7,r=op&7,dr=(op>>9)&7,mode=(op>>6)&7,top=op>>12;
 if((op&0xf038)==0x5008){
  unsigned v=dr?dr:8,sub=(op>>8)&1;
  s->a[r]=sub?s->a[r]-v:s->a[r]+v;s->pc+=2;
  return (sub||((mode&3)==2))?8:4;
 }
 if((op&0xf1c0)==0x41c0){
  unsigned ew=n68_ea_words(m,r,32,1);
  N68EA e=n68_plan_ea(s,m,r,32,ext);
  if(!n68_fetch(s,ext,ew))return 0;
  s->a[dr]=e.addr;s->pc+=2+2*ew;
  return m==2?4:(m==6||(m==7&&(r==1||r==3)))?12:8;
 }
 unsigned w=mode==3?16:32,ew=n68_ea_words(m,r,w,1);
 N68EA e=n68_plan_ea(s,m,r,w,ext);
 if(!n68_allowed(s,e,w)||!n68_fetch(s,ext,ew))return 0;
 uint32_t v=m==0?s->d[r]:m==1?s->a[r]:e.memory?s->read(s->ctx,e.addr,w/8):ext;
 if(w==16)v=n68_sign16(v);
 uint32_t a=s->a[dr],out=top==13?a+v:a-v;
 if(top==11){
  unsigned f=(a<v?1u:0u)|(((a^v)&(a^out)&0x80000000u)?2u:0u);
  s->sr=(uint16_t)((s->sr&~15u)|f|n68_nz(out,32));
 }else s->a[dr]=out;
 s->pc+=2+2*ew;
 if(m==7&&r==4)return (top==11?10:14)+(w==32?(top==11?4:2):0);
 return (top==11||w==32?6:8)+n68_src_cost(m,r,w);
}
/* Immediate arithmetic and logical instructions, excluding CCR/SR special
 * encodings. Fetch the immediate before the destination extensions and
 * stage a single ordinary-RAM write; CMPI is read-only. */
static inline int n68_immediate_valid(uint16_t op){
 unsigned base=op&0xff00,m=(op>>3)&7,r=op&7,sz=(op>>6)&3;
 return (base==0||base==0x200||base==0x400||base==0x600||base==0xa00||base==0xc00)
   &&sz<3&&m!=1&&(m<7||r<=1);
}
static inline unsigned n68_immediate(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_immediate_valid(op))return 0;
 unsigned base=op&0xff00,m=(op>>3)&7,r=op&7,w=8u<<((op>>6)&3);
 unsigned iw=w==32?2:1,dw=n68_ea_words(m,r,w,0);
 uint32_t imm=n68_ext_part(ext,iw,dw),de=n68_ext_part(ext,dw,0);
 N68EA e=n68_plan_ea(s,m,r,w,de);
 if(!n68_allowed(s,e,w)||!n68_fetch(s,imm,iw)||!n68_fetch(s,de,dw))return 0;
 uint32_t v=e.memory?s->read(s->ctx,e.addr,w/8):s->d[r];
 unsigned kind=base==0?N68_OR:base==0x200?N68_AND:base==0x400?N68_SUB:base==0x600?N68_ADD:base==0xa00?N68_EOR:N68_CMP;
 uint32_t out=n68_alu_value(s,v,imm,w,kind);
 if(kind!=N68_CMP){
  if(e.memory){s->store_size=w/8;s->store_addr=e.addr;s->store_value=out;}
  else s->d[r]=(s->d[r]&~n68_mask(w))|out;
 }
 s->pc+=2+2*(iw+dw);
 if(m==0)return w==32?(kind==N68_CMP||kind==N68_AND?14:16):8;
 return (kind==N68_CMP?(w==32?12:8):(w==32?20:12))+n68_src_cost(m,r,w);
}
/* Pinned Musashi CLR performs a write without a data read; NEG, NOT and
 * quick arithmetic read-modify-write ordinary RAM once. */
static inline int n68_mem_unary_valid(uint16_t op){
 unsigned base=op&0xff00,m=(op>>3)&7,r=op&7,sz=(op>>6)&3;
 return sz<3&&m>=2&&(m<7||r<=1)&&
  (base==0x4200||base==0x4400||base==0x4600||(op>>12)==5);
}
static inline unsigned n68_mem_unary(Native68kState *s,uint16_t op,uint32_t ext){
 if(!n68_mem_unary_valid(op))return 0;
 unsigned base=op&0xff00,m=(op>>3)&7,r=op&7,w=8u<<((op>>6)&3);
 unsigned ew=n68_ea_words(m,r,w,0);
 N68EA e=n68_plan_ea(s,m,r,w,ext);
 int ordinary=n68_allowed(s,e,w);
 int bus=!ordinary&&base==0x4200&&e.memory&&s->allow_clr_bus&&
         (w==8||!(e.addr&1))&&s->allow_clr_bus(s->ctx,e.addr,w/8);
 if((!ordinary&&!bus)||!n68_fetch(s,ext,ew))return 0;
 s->used_clr_bus=(unsigned)bus;
 uint32_t out=0,v=base==0x4200?0:s->read(s->ctx,e.addr,w/8);
 if(base==0x4200)s->sr=(uint16_t)((s->sr&~15u)|4u);
 else if(base==0x4400)out=n68_alu_value(s,0,v,w,N68_SUB);
 else if(base==0x4600)out=n68_alu_value(s,v,n68_mask(w),w,N68_EOR);
 else {unsigned imm=(op>>9)&7;out=n68_alu_value(s,v,imm?imm:8,w,op&0x100?N68_SUB:N68_ADD);}
 s->store_size=w/8;s->store_addr=e.addr;s->store_value=out;
 s->pc+=2+2*ew;
 return (w==32?12:8)+n68_src_cost(m,r,w);
}
/* Both predecrements are staged source-first, including the same An and
 * byte accesses through A7. No ordinary-RAM reads occur before both guards.
 * The pinned Musashi ADDX/SUBX long memory form writes a normal longword,
 * not MOVE.L's special reversed predecrement word order. */
static inline unsigned n68_extend(Native68kState *s,uint16_t op,uint64_t ext){
 (void)ext;
 unsigned src=op&7,dst=(op>>9)&7,w=8u<<((op>>6)&3),sub=(op>>12)==9;
 uint32_t a,b,out,mask=n68_mask(w);
 if(op&8){
  N68EA se=n68_plan_ea(s,4,src,w,0),de=n68_plan_ea(s,4,dst,w,0);
  if(!n68_allowed(s,se,w)||!n68_allowed(s,de,w))return 0;
  b=s->read(s->ctx,se.addr,w/8);a=s->read(s->ctx,de.addr,w/8);
  out=n68_extend_value(s,a,b,w,sub);
  s->store_addr=de.addr;s->store_size=w/8;s->store_value=out;
  s->pc+=2;return w==32?30:18;
 }
 out=n68_extend_value(s,s->d[dst],s->d[src],w,sub);
 s->d[dst]=(s->d[dst]&~mask)|out;
 s->pc+=2;return w==32?8:4;
}
static inline int n68_negx_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7;
 return (op&0xff00)==0x4000&&((op>>6)&3)!=3&&m!=1&&(m<7||r<=1);
}
static inline unsigned n68_negx(Native68kState *s,uint16_t op,uint64_t ext){
 unsigned m=(op>>3)&7,r=op&7,w=8u<<((op>>6)&3),ew=n68_ea_words(m,r,w,0);
 N68EA e=n68_plan_ea(s,m,r,w,(uint32_t)ext);
 if(!n68_allowed(s,e,w)||!n68_fetch(s,(uint32_t)ext,ew))return 0;
 uint32_t v=e.memory?s->read(s->ctx,e.addr,w/8):s->d[r];
 uint32_t out=n68_extend_value(s,0,v,w,1),mask=n68_mask(w);
 if(e.memory){s->store_addr=e.addr;s->store_size=w/8;s->store_value=out;}
 else s->d[r]=(s->d[r]&~mask)|out;
 s->pc+=2+2*ew;
 return m==0?(w==32?6:4):(w==32?12:8)+n68_src_cost(m,r,w);
}
/* Control transfers with guarded stack and even, mapped destinations.
 * JMP to self uses the interpreter's special cycle-budget semantics. */
static inline int n68_control_valid(uint16_t op){
 if(op==0x4e75)return 1;
 if((op&0xff00)==0x6100)return !(op&1);
 unsigned m=(op>>3)&7,r=op&7;
 return ((op&0xffc0)==0x4e80||(op&0xffc0)==0x4ec0)&&
        (m==2||m==5||m==6||(m==7&&r<=3));
}
static inline unsigned n68_control(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_control_valid(op))return 0;
 uint32_t target,ret=s->pc+2,sp=s->a[7];
 unsigned push=0,ew=0,cycles=0;
 if(op==0x4e75){
  if(!n68_allowed(s,(N68EA){sp,1},32))return 0;
  target=s->read(s->ctx,sp,4);
  if(!n68_allowed(s,(N68EA){target,1},16))return 0;
  s->a[7]=sp+4;s->pc=target;return 16;
 }
 if((op&0xff00)==0x6100){
  ew=(op&255)==0;
  target=ret+(ew?n68_sign16((uint32_t)ext):n68_sign8(op));
  ret+=2*ew;push=1;cycles=18;
 }else{
  unsigned m=(op>>3)&7,r=op&7;
  ew=n68_ea_words(m,r,32,1);
  target=n68_plan_ea(s,m,r,32,(uint32_t)ext).addr;
  ret+=2*ew;push=(op&0xffc0)==0x4e80;
  cycles=m==2?8:(m==6||(m==7&&r==3))?14:(m==7&&r==1)?12:10;
  if(push)cycles+=8;
  else if(target==s->pc)return 0;
 }
 if(!n68_allowed(s,(N68EA){target,1},16))return 0;
 if(push&&!n68_allowed(s,(N68EA){sp-4,1},32))return 0;
 if(!n68_fetch(s,(uint32_t)ext,ew))return 0;
 if(push){s->a[7]=sp-4;s->store_addr=sp-4;s->store_size=4;s->store_value=ret;}
 s->pc=target;return cycles;
}
/* Bit operations: static bit number precedes the EA extension.
 * A static PC-relative BTST uses the PC after that first word. */
static inline int n68_bit_valid(uint16_t op){
 unsigned st=(op&0xff00)==0x0800,m=(op>>3)&7,r=op&7,k=(op>>6)&3;
 return (st||(op&0xf100)==0x0100)&&m!=1&&
        (m<7||r<=1||(!k&&(r<=3||(!st&&r==4))));
}
static inline unsigned n68_bit(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_bit_valid(op))return 0;
 unsigned st=(op&0xff00)==0x0800,m=(op>>3)&7,r=op&7,k=(op>>6)&3;
 unsigned w=m==0?32:8,ew=n68_ea_words(m,r,w,!k);
 uint32_t be=n68_ext_part(ext,st,ew),de=n68_ext_part(ext,ew,0);
 unsigned bit=(st?be:s->d[(op>>9)&7])&(w-1);
 uint32_t oldpc=s->pc;
 s->pc+=2*st;
 N68EA e=n68_plan_ea(s,m,r,w,de);
 s->pc=oldpc;
 int ordinary=n68_allowed(s,e,w);
 int bus=!ordinary&&!k&&e.memory&&s->read&&s->allow_btst_bus&&s->allow_btst_bus(s->ctx,e.addr);
 if((!ordinary&&!bus)||!n68_fetch(s,be,st)||!n68_fetch(s,de,ew))return 0;
 /* All guards and instruction fetches have completed before this read. */
 uint32_t v=m==0?s->d[r]:e.memory?s->read(s->ctx,e.addr,1):de&255u;
 s->used_btst_bus=(unsigned)bus;
 uint32_t mask=UINT32_C(1)<<bit;
 s->sr=(uint16_t)((s->sr&~4u)|((v&mask)?0u:4u));
 if(k){
  uint32_t out=k==1?v^mask:k==2?v&~mask:v|mask;
  if(e.memory){s->store_addr=e.addr;s->store_size=1;s->store_value=out;}
  else s->d[r]=out;
 }
 s->pc+=2+2*(st+ew);
 if(m==0)return (k==0?6:k==2?10:8)+4*st;
 return (k==0?4:8)+n68_src_cost(m,r,8)+4*st;
}
/* 68000 multiply timing: unsigned popcount or signed Booth transitions
 * over the sixteen source bits, matching the pinned interpreter. */
static inline int n68_mul_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7;
 return (op&0xf0c0)==0xc0c0&&m!=1&&(m<7||r<=4);
}
static inline unsigned n68_mul(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_mul_valid(op))return 0;
 unsigned m=(op>>3)&7,r=op&7,d=(op>>9)&7,sign=(op>>8)&1,ew=n68_ea_words(m,r,16,1);
 N68EA e=n68_plan_ea(s,m,r,16,(uint32_t)ext);
 if(!n68_allowed(s,e,16)||!n68_fetch(s,(uint32_t)ext,ew))return 0;
 uint32_t x=(m==0?s->d[r]:e.memory?s->read(s->ctx,e.addr,2):(uint32_t)ext)&0xffffu;
 uint32_t y=s->d[d]&0xffffu;
 uint32_t bits=sign?(x^(x<<1))&0xffffu:x;
 unsigned count=0;while(bits){bits&=bits-1;count++;}
 /* The pinned MULS timing loop stops after the highest set bit.
  * It does not count the trailing transition to zero for positive x. */
 if(sign&&x&&!(x&0x8000u))count--;
 uint32_t out=sign?n68_sign16(x)*n68_sign16(y):x*y;
 s->d[d]=out;s->sr=(uint16_t)((s->sr&~15u)|n68_nz(out,32));
 s->pc+=2+2*ew;return 38+2*count+n68_src_cost(m,r,16);
}
/* All eight word-sized memory shift/rotate forms shift one bit. */
static inline int n68_mem_shift_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7;
 return (op&0xf8c0)==0xe0c0&&m>=2&&(m<7||r<=1);
}
static inline unsigned n68_mem_shift(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_mem_shift_valid(op))return 0;
 unsigned m=(op>>3)&7,r=op&7,ew=n68_ea_words(m,r,16,0);
 N68EA e=n68_plan_ea(s,m,r,16,(uint32_t)ext);
 if(!n68_allowed(s,e,16)||!n68_fetch(s,(uint32_t)ext,ew))return 0;
 uint32_t v=s->read(s->ctx,e.addr,2);
 s->store_addr=e.addr;s->store_size=2;s->store_value=n68_shift_value(s,v,16,(op>>9)&3,(op>>8)&1,1);
 s->pc+=2+2*ew;return 8+n68_src_cost(m,r,16);
}
/* Only user-accessible CCR bits; no writes to the privileged SR,
 * supervisor stack selection, trace state or interrupt mask. */
static inline int n68_ccr_valid(uint16_t op){
 if(op==0x003c||op==0x023c||op==0x0a3c)return 1;
 unsigned m=(op>>3)&7,r=op&7;
 return (op&0xffc0)==0x44c0&&m!=1&&(m<7||r<=4);
}
static inline unsigned n68_ccr(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_ccr_valid(op))return 0;
 if(op==0x003c||op==0x023c||op==0x0a3c){
  if(!n68_fetch(s,(uint32_t)ext,1))return 0;
  unsigned v=s->sr&31u,imm=(unsigned)ext&31u;
  v=op==0x003c?v|imm:op==0x023c?v&imm:v^imm;
  s->sr=(uint16_t)((s->sr&~31u)|v);s->pc+=4;return 20;
 }
 unsigned m=(op>>3)&7,r=op&7,ew=n68_ea_words(m,r,16,1);
 N68EA e=n68_plan_ea(s,m,r,16,(uint32_t)ext);
 if(!n68_allowed(s,e,16)||!n68_fetch(s,(uint32_t)ext,ew))return 0;
 unsigned v=m==0?s->d[r]:e.memory?s->read(s->ctx,e.addr,2):(uint32_t)ext;
 s->sr=(uint16_t)((s->sr&~31u)|(v&31u));s->pc+=2+2*ew;
 return 12+n68_src_cost(m,r,16);
}
/* MOVEM stages a bounded ordered write list. Guard every transfer before
 * fetching operands or committing any store. On 68000 predecrement the
 * base register value in the mask is the original, not decremented, value. */
static inline int n68_movem_valid(uint16_t op){
 if((op&0xfb80)!=0x4880)return 0;
 unsigned m=(op>>3)&7,r=op&7,load=(op>>10)&1;
 return m==2||m==5||m==6||m==(load?3:4)||(m==7&&r<=(load?3:1));
}
static inline uint32_t *n68_reg(Native68kState *s,unsigned r){return r<8?&s->d[r]:&s->a[r-8];}
static inline unsigned n68_movem(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_movem_valid(op))return 0;
 unsigned m=(op>>3)&7,r=op&7,load=(op>>10)&1,w=(op&64)?32:16,b=w/8;
 unsigned ew=n68_ea_words(m,r,w,load);
 uint32_t mask=n68_ext_part(ext,1,ew),de=n68_ext_part(ext,ew,0);
 unsigned count=0;for(uint32_t v=mask;v;v&=v-1)count++;
 uint32_t oldpc=s->pc,ea;
 s->pc+=2;
 if(m==3||m==4)ea=s->a[r];else ea=n68_plan_ea(s,m,r,w,de).addr;
 s->pc=oldpc;
 if(!load&&count&&!s->stores)return 0;
 uint32_t start=m==4?ea-b*count:ea;
 for(unsigned i=0;i<count;i++)if(!n68_allowed(s,(N68EA){start+b*i,1},w))return 0;
 if(!n68_fetch(s,mask,1)||!n68_fetch(s,de,ew))return 0;
 for(unsigned i=0;i<16;i++)if(mask&(1u<<i)){
  unsigned reg=m==4?15-i:i;
  if(m==4)ea-=b;
  if(load){uint32_t v=s->read(s->ctx,ea,b);*n68_reg(s,reg)=w==16?n68_sign16(v):v;}
  else{s->stores[s->store_count++]=(N68Store){ea,*n68_reg(s,reg)&n68_mask(w),b,m==4};}
  if(m!=4)ea+=b;
 }
 if(m==3||m==4)s->a[r]=ea;
 unsigned extra=m==2||m==3||m==4?0:(m==6||(m==7&&r==3))?6:(m==7&&r==1)?8:4;
 s->pc+=4+2*ew;return (load?12:8)+extra+count*b*2;
}
static inline int n68_div_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7;return (op&0xf0c0)==0x80c0&&m!=1&&(m<7||r<=4);
}
static inline unsigned n68_div(Native68kState *s,uint16_t op,uint64_t ext){
 if(!n68_div_valid(op))return 0;
 unsigned m=(op>>3)&7,r=op&7,d=(op>>9)&7,sign=(op>>8)&1,ew=n68_ea_words(m,r,16,1);
 N68EA e=n68_plan_ea(s,m,r,16,(uint32_t)ext);
 if(!n68_allowed(s,e,16)||!n68_fetch(s,(uint32_t)ext,ew))return 0;
 uint32_t x=(m==0?s->d[r]:e.memory?s->read(s->ctx,e.addr,2):(uint32_t)ext)&0xffffu,y=s->d[d];
 /* Zero divide invokes the original exception path (no staged state commit).
  * This pinned interpreter has fixed DIV cycle tables, not hardware timing. */
 if(!x)return 0;
 if(sign&&y==0x80000000u&&x==0xffffu){s->d[d]=0;s->sr=(uint16_t)((s->sr&~15u)|4u);}
 else if(sign){
  int64_t v=(int64_t)(int32_t)y,divisor=(int64_t)(int32_t)n68_sign16(x);
  int64_t q=v/divisor,rem=v%divisor;
  if(q<-32768||q>32767)s->sr|=2u;
  else{s->d[d]=((uint32_t)rem<<16)|((uint32_t)q&0xffffu);s->sr=(uint16_t)((s->sr&~15u)|n68_nz((uint32_t)q&0xffffu,16));}
 }else{
  uint32_t q=y/x,rem=y%x;
  if(q>65535)s->sr|=2u;
  else{s->d[d]=(rem<<16)|q;s->sr=(uint16_t)((s->sr&~15u)|n68_nz(q,16));}
 }
 s->pc+=2+2*ew;return (sign?158:140)+n68_src_cost(m,r,16);
}
static inline int n68_exg_valid(uint16_t op){unsigned k=op&0xf1f8;return k==0xc140||k==0xc148||k==0xc188;}
static inline unsigned n68_exg(Native68kState *s,uint16_t op,uint64_t ext){
 (void)ext;
 unsigned k=op&0xf1f8,d=(op>>9)&7,r=op&7;
 uint32_t *a=k==0xc148?&s->a[d]:&s->d[d],*b=k==0xc140?&s->d[r]:&s->a[r];
 uint32_t t=*a;*a=*b;*b=t;s->pc+=2;return 6;
}
static inline int n68_cmpm_valid(uint16_t op){return (op&0xf138)==0xb108&&((op>>6)&3)!=3;}
static inline unsigned n68_cmpm(Native68kState *s,uint16_t op,uint64_t ext){
 (void)ext;unsigned w=8u<<((op>>6)&3),src=op&7,dst=(op>>9)&7;
 N68EA a=n68_plan_ea(s,3,src,w,0),b=n68_plan_ea(s,3,dst,w,0);
 if(!n68_allowed(s,a,w)||!n68_allowed(s,b,w))return 0;
 uint32_t v=s->read(s->ctx,a.addr,w/8),u=s->read(s->ctx,b.addr,w/8);
 (void)n68_alu_value(s,u,v,w,N68_CMP);s->pc+=2;return w==32?20:12;
}
static inline int n68_scc_valid(uint16_t op){
 unsigned m=(op>>3)&7,r=op&7;return (op&0xf0c0)==0x50c0&&m!=1&&(m<7||r<=1);
}
static inline unsigned n68_scc(Native68kState *s,uint16_t op,uint64_t ext){
 unsigned m=(op>>3)&7,r=op&7,ew=n68_ea_words(m,r,8,0);
 N68EA e=n68_plan_ea(s,m,r,8,(uint32_t)ext);
 if(!n68_allowed(s,e,8)||!n68_fetch(s,(uint32_t)ext,ew))return 0;
 unsigned v=n68_condition(s->sr,(op>>8)&15)?255:0;
 if(m==0)s->d[r]=(s->d[r]&~255u)|v;
 else{s->store_addr=e.addr;s->store_size=1;s->store_value=v;}
 s->pc+=2+2*ew;return m==0?(v?6:4):8+n68_src_cost(m,r,8);
}
/* RTE only for the pinned 68000 normal supervisor frame. User and trace
 * returns remain interpreter paths. Newly unmasked IRQs require explicit
 * host capability: the host restores the frame then services the pending
 * interrupt using the original exception machinery, in the same order. */
static inline unsigned n68_rte(Native68kState *s,uint16_t op,uint64_t ext){
 (void)op;(void)ext;uint32_t sp=s->a[7];
 if(!(s->sr&0x2000)||!n68_allowed(s,(N68EA){sp,1},16)||!n68_allowed(s,(N68EA){sp+2,1},32))return 0;
 unsigned sr=s->read(s->ctx,sp,2)&0xa71fu;
 unsigned irq_transition=s->irq>((sr>>8)&7);
 if(!(sr&0x2000)||(sr&0x8000)||(irq_transition&&!s->rte_irq_commit))return 0;
 uint32_t pc=s->read(s->ctx,sp+2,4);
 if(!n68_allowed(s,(N68EA){pc,1},16))return 0;
 s->rte_irq_transition=irq_transition;
 s->a[7]=sp+6;s->pc=pc;s->sr=(uint16_t)sr;return 20;
}
static inline int n68_an_alu_valid(uint16_t op){
 unsigned top=op>>12,mode=(op>>6)&7;
 return (top==9||top==11||top==13)&&(mode==1||mode==2)&&(op&0x38)==8;
}
static inline unsigned n68_an_alu(Native68kState *s,uint16_t op,uint64_t ext){
 (void)ext;unsigned top=op>>12,w=8u<<((op>>6)&3),d=(op>>9)&7,r=op&7;
 unsigned k=top==9?N68_SUB:top==11?N68_CMP:N68_ADD;
 uint32_t v=n68_alu_value(s,s->d[d],s->a[r],w,k);
 if(k!=N68_CMP)s->d[d]=(s->d[d]&~n68_mask(w))|v;
 s->pc+=2;return w==32?6:4;
}
static inline unsigned n68_extension_count(uint16_t op,unsigned kind){
 unsigned m=(op>>3)&7,r=op&7,mode=(op>>6)&7,top=op>>12;
 if(kind==N68_MOVEM)return 1+n68_ea_words(m,r,(op&64)?32:16,(op>>10)&1);
 if(kind==N68_DIV)return n68_ea_words(m,r,16,1);
 if(kind==N68_SCC)return n68_ea_words(m,r,8,0);
 if(kind==N68_MUL)return n68_ea_words(m,r,16,1);
 if(kind==N68_MEM_SHIFT)return n68_ea_words(m,r,16,0);
 if(kind==N68_CCR)return op==0x003c||op==0x023c||op==0x0a3c?1:n68_ea_words(m,r,16,1);
 if(kind==N68_CONTROL){if(op==0x4e75)return 0;if((op&0xff00)==0x6100)return (op&255)==0;return n68_ea_words(m,r,32,1);}
 if(kind==N68_BIT)return ((op&0xff00)==0x0800)+n68_ea_words(m,r,m==0?32:8,((op>>6)&3)==0);
 if(kind==N68_TRANSFER){
  unsigned w=top==1?8:top==2?32:16;
  return n68_ea_words(m,r,w,1)+n68_ea_words(mode,(op>>9)&7,w,0);
 }
 if(kind==N68_EA_ALU)return n68_ea_words(m,r,8u<<(mode&3),mode<=2&&(op&0xff00)!=0x4a00);
 if(kind==N68_ADDRESS){
  if((op&0xf1c0)==0x41c0)return n68_ea_words(m,r,32,1);
  if(top==9||top==11||top==13)return n68_ea_words(m,r,mode==3?16:32,1);
 }
 if(kind==N68_IMMEDIATE){unsigned w=8u<<(mode&3);return (w==32?2:1)+n68_ea_words(m,r,w,0);}
 if(kind==N68_MEM_UNARY||kind==N68_NEGX)return n68_ea_words(m,r,8u<<(mode&3),0);
 return kind==N68_DBRA||(kind==N68_BRANCH&&(op&255)==0);
}
#endif
