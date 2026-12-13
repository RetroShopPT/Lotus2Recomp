#ifndef LOTUS_NATIVE_EA_FIXTURE_H
#define LOTUS_NATIVE_EA_FIXTURE_H
/* Included by synthetic test programs after their local RAM declaration. */
static int fixture_allow(void *ctx,uint32_t a,unsigned n){
 (void)ctx;return n&&a<=sizeof ram-n;
}
static uint32_t fixture_read(void *ctx,uint32_t a,unsigned n){
 (void)ctx;uint32_t v=0;for(unsigned i=0;i<n;i++)v=(v<<8)|ram[a+i];return v;
}
static void fixture_init(Native68kState *s,uint16_t op,unsigned j){
 s->allow=fixture_allow;s->read=fixture_read;
 unsigned kind=n68_kind(op);
 if(kind==N68_RTE){
  s->a[7]=0x41000;
  uint16_t sr=(uint16_t)(0x2000|(j&31)|((j%8)<<8));uint32_t target=0x50000+j*2;
  ram[0x41000]=sr>>8;ram[0x41001]=sr;
  for(unsigned k=0;k<4;k++)ram[0x41002+k]=(uint8_t)(target>>(24-8*k));
  return;
 }
 if(kind==N68_MOVEM||kind==N68_CMPM){
  for(unsigned k=0;k<8;k++)s->a[k]=0x40100+32*k+(j&3)*4;
  s->d[7]=8+(j&7)*2;
  for(unsigned k=0;k<1024;k++)ram[0x3ff80+k]=(uint8_t)(k*17+j*31);
  for(unsigned k=0;k<64;k++)ram[0x200+k]=(uint8_t)(k*13+j);
  return;
 }
 if(kind==N68_CONTROL){
  for(unsigned k=0;k<8;k++)s->a[k]=0x40020+32*k+(j&3)*4;
  s->d[7]=8+(j&7)*2;
  uint32_t addr=s->a[7],target=0x50000+j*2;
  for(unsigned k=0;k<4;k++)ram[addr+k]=(uint8_t)(target>>(24-8*k));
  return;
 }
 if(kind==N68_EXTEND&&(op&8)){
  /* Separate/aliased predecrement operands, aligned for word/long, including A7. */
  for(unsigned k=0;k<8;k++)s->a[k]=0x40020+32*k+(j&3)*4;
  for(unsigned k=0;k<512;k++)ram[0x3fff0+k]=(uint8_t)(k*17+j*31);
  /* Force zero, all-one and sign-boundary operand bytes in early cases. */
  if(j<32)for(unsigned k=0;k<512;k++)ram[0x3fff0+k]=(j&8)?0xff:0;
  return;
 }
 if(kind!=N68_TRANSFER&&kind!=N68_EA_ALU&&kind!=N68_IMMEDIATE&&kind!=N68_MEM_UNARY&&kind!=N68_ADDRESS&&kind!=N68_NEGX&&kind!=N68_BIT&&kind!=N68_MUL&&kind!=N68_MEM_SHIFT&&kind!=N68_CCR&&kind!=N68_DIV&&kind!=N68_SCC)return;
 unsigned sm=(op>>3)&7,dm=kind==N68_TRANSFER?(op>>6)&7:0;
 if(kind==N68_ADDRESS&&((op>>12)!=9&&(op>>12)!=11&&(op>>12)!=13))return;
 if(sm>=2||dm>=2){
  for(unsigned k=0;k<8;k++)s->a[k]=0x40000+32*k+(j&3)*4;
  if(sm==6||dm==6||(sm==7&&(op&7)==3))s->d[7]=8+(j&7)*2;
  for(unsigned k=0;k<512;k++)ram[0x3fff0+k]=(uint8_t)(k*17+j*31);
  for(unsigned k=0;k<8;k++)ram[0x200+k]=(uint8_t)(k*13+j);
 }
}
#endif
