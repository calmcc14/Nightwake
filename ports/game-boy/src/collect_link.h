/* Explicit two-player, read-only card showcase. The 0x38 packet type is
   distinct from legacy 0x34..0x37 versus traffic; no save or inventory writes. */
static void collect_port_step(void){
 if(press&J_SELECT)scene(COLLECT_MENU);
 else if(press&(J_A|J_B)){
  collection_link=1;collect_offer=0;peer_score=0;
  link_reset(press&J_A?LINK_HOST:LINK_JOIN);scene(COLLECT_LINK);
 }
}
static void collect_link_step(u16 now){
 if(press&J_B){
  link_reset(0);collection_link=0;peer_score=0;scene(COLLECT_MENU);return;
 }
 if(press&J_A){
  do{collect_offer=collect_offer==3?0:collect_offer+1;}
  while(collect_offer&&!(collect_owned&(1<<(collect_offer-1))));
  dirty=1;
 }
 link_poll(now);
}
