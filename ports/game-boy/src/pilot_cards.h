/* An independent battery area for two title presets, never wallet/checkpoint data.
   Each logical slot holds two small copies. Publish its marker last; a torn
   overwrite or failed checksum leaves the previous valid copy usable. */
#define CARD_EMPTY 255
static u8 packed_card(void){return ship|(route?4|(circuit<<3):0);}
static void card_read(u8 which){
 volatile u8 *p=(volatile u8*)SAVE_BASE+16+which*10;
 u8 b,seq,val,found=0,tag=0xb2+which;
 card_value[which]=CARD_EMPTY;card_gen[which]=0;card_bank[which]=0;
 ENABLE_RAM;
 for(b=0;b<2;++b,p+=5){
  seq=p[1];val=p[2];
  if(p[0]!=tag || (u8)(p[3]^val)!=255 || p[4]!=(u8)(tag^seq^val^0x59))continue;
  if(val>22 || (val&3)>2 || (!(val&4)&&(val>>3)) || (val>>3)>2)continue;
  if(!found || ((u8)(seq-card_gen[which])!=0 && (u8)(seq-card_gen[which])<128)){
   found=1;card_value[which]=val;card_gen[which]=seq;card_bank[which]=b;
  }
 }
 DISABLE_RAM;
}
static void card_store(void){
 u8 which=card_selected,val=packed_card(),seq=card_gen[which]+1,tag=0xb2+which;
 u8 b=card_value[which]==CARD_EMPTY?0:card_bank[which]^1;
 volatile u8 *p=(volatile u8*)SAVE_BASE+16+which*10+b*5;
 ENABLE_RAM;p[0]=0;p[1]=seq;p[2]=val;p[3]=val^255;p[4]=tag^seq^val^0x59;p[0]=tag;DISABLE_RAM;
 card_read(which);
 card_note=(card_value[which]==val && card_gen[which]==seq)?1:3;scene(CARD_MENU);sound(2);
}
static void card_step(void){
 u8 val=card_value[card_selected];
 if(state==CARD_CONFIRM){
  if(press&J_B){card_note=0;scene(CARD_MENU);}
  else if(press&J_A)card_store();
 }else if(press&J_B)scene(TITLE);
 else if(press&(J_LEFT|J_RIGHT)){card_selected^=1;card_note=0;dirty=1;}
 else if(press&J_SELECT){
  if(val==CARD_EMPTY)card_store();
  else scene(CARD_CONFIRM);
 }else if(press&J_A){
  if(val==CARD_EMPTY){card_note=2;dirty=1;return;}
  ship=val&3;route=(val>>2)&1;if(route)circuit=val>>3;
  scene(TITLE);sound(3);
 }
}
