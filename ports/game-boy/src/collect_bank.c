/* Bank 3 is visible only inside bounded critical wrappers. No calls into
 * game.c or bank 1 from this translation unit; no waits or interrupt changes. */
#ifdef __GBA__
#include "advance/platform.h"
#define CART_BANKED
#else
#pragma bank 3
#include <gb/gb.h>
#define SAVE_BASE 0xa000
#define CART_BANKED BANKED
#endif
#include <stdint.h>
typedef uint8_t u8;
extern u8 collect_owned,collect_equipped,collect_badge,collect_seq,collect_bank,collect_offer;
/* Separate collection journal, after legacy save and both loadout presets.
   Two alternating records. Commit marker last; older valid copy survives tears. */
static void read_journal(void){
 volatile u8 *p=(volatile u8*)SAVE_BASE+40;
 u8 b,tag,seq,val,found=0;
 collect_owned=collect_equipped=collect_badge=collect_seq=collect_bank=0;
 ENABLE_RAM;
 for(b=0;b<2;++b,p+=5){
  tag=p[0];seq=p[1];val=p[2];
  if(tag!=0xc4||val&128||((val>>3)&7)&~val||p[3]!=(u8)(val^255)||p[4]!=(u8)(tag^seq^val^0x6c))continue;
  if(!found||((u8)(seq-collect_seq)!=0&&(u8)(seq-collect_seq)<128)){
   found=1;collect_seq=seq;collect_bank=b;collect_owned=val&7;collect_equipped=(val>>3)&7;collect_badge=(val>>6)&1;
  }
 }
 DISABLE_RAM;
}
void collect_save_bank(void) CART_BANKED{
 u8 val=collect_owned|(collect_equipped<<3)|(collect_badge<<6),seq=collect_seq+1;
 volatile u8 *p=(volatile u8*)SAVE_BASE+40+(collect_bank^1)*5;
 ENABLE_RAM;p[0]=0;p[1]=seq;p[2]=val;p[3]=val^255;p[4]=0xc4^seq^val^0x6c;p[0]=0xc4;DISABLE_RAM;
 read_journal();
}

void collect_read_bank(void) CART_BANKED { read_journal(); }
void collect_cycle_bank(void) CART_BANKED {
 do { collect_offer=collect_offer==3?0:collect_offer+1; }
 while(collect_offer&&!(collect_owned&(1<<(collect_offer-1))));
}
