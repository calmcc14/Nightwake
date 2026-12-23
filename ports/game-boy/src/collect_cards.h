/* Separate collection journal, after legacy save and both loadout presets.
   Two alternating records. Commit marker last; older valid copy survives tears. */
static void collect_read(void){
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
static void collect_save(void){
 u8 val=collect_owned|(collect_equipped<<3)|(collect_badge<<6),seq=collect_seq+1;
 volatile u8 *p=(volatile u8*)SAVE_BASE+40+(collect_bank^1)*5;
 ENABLE_RAM;p[0]=0;p[1]=seq;p[2]=val;p[3]=val^255;p[4]=0xc4^seq^val^0x6c;p[0]=0xc4;DISABLE_RAM;
 collect_read();
}
static void collect_earn(void){
 u8 bit=1<<ship;
 if(!(collect_owned&bit)){collect_owned|=bit;collect_save();}
}
static void collect_step(void){
 u8 bit=1<<collect_cursor;
 if(press&J_B)scene(TITLE);
 else if(press&J_START)scene(COLLECT_PORT);
 else if(press&J_UP){collect_cursor=collect_cursor?collect_cursor-1:2;dirty=1;}
 else if(press&J_DOWN){collect_cursor=collect_cursor==2?0:collect_cursor+1;dirty=1;}
 else if((press&J_A)&&(collect_owned&bit)){collect_equipped^=bit;collect_save();dirty=1;sound(2);}
 else if((press&J_SELECT)&&collect_owned==7&&!collect_badge){collect_owned=collect_equipped=0;collect_badge=1;collect_save();dirty=1;sound(2);}
}
