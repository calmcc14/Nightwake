/* SDCC banked trampoline restores bank 1 before the critical wrapper
 * reenables serial/VBlank IRQs. Ordinary code across banks 0/1 is never
 * called from the bank 3 worker. GBA has no cartridge bank switch. */
#ifdef __GBA__
#define COLLECTION_BANKED
#define COLLECTION_CRITICAL
#else
#define COLLECTION_BANKED BANKED
#define COLLECTION_CRITICAL __critical
#endif
void collect_read_bank(void) COLLECTION_BANKED;
void collect_save_bank(void) COLLECTION_BANKED;
void collect_cycle_bank(void) COLLECTION_BANKED;
static void collect_read(void) COLLECTION_CRITICAL { collect_read_bank(); }
static void collect_save(void) COLLECTION_CRITICAL { collect_save_bank(); }
static void collect_cycle(void) COLLECTION_CRITICAL { collect_cycle_bank(); }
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
