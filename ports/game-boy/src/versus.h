#define VS_SECONDS 60
#define VS_GAP 40
static void vs_drop(void){link_reset(0);scene(LINK_ERROR);}
static void vs_enter(u8 role){
 score=0;peer_score=0;seconds=VS_SECONDS;handicap=0;respawn=0;
 link_reset(role);scene(LINK_WAIT);
}
static void vs_prepare(void){
 /* Arena starts with identical Rail ships and original seed for both pilots. */
 u8 oldship=ship;
 ship=0;new_run(0);ship=oldship;
 route=2;maxhull=hull=4;seconds=VS_SECONDS;vs_rng=97;respawn=0;
 handicap=0;remaining=0;intro=0;spawn_clock=25;link_phase=LP_READY;
 vs_ready_at=0;scene(LINK_READY);
}
static void vs_start(u16 now){
 link_phase=LP_LIVE;vs_next_second=now+60;seconds=VS_SECONDS;
 invuln=80;intro=0;scene(FLIGHT);sound(3);
}
static void vs_finish(void){
 if(score_trial){
  trial_previous=trial_high();trial_record=score>trial_previous;
  if(trial_record){if(trial_short)sprint_best=score;else trial_best=score;}
  scene(TRIAL_RESULT);sound(3);return;
 }
 link_phase=LP_FINAL;
 memset(foe,0,sizeof(foe));memset(rail,0,sizeof(rail));memset(bolts,0,sizeof(bolts));fx=0;
 scene(LINK_FINISH);sound(3);
}
static u8 vs_random(void){vs_rng=(vs_rng<<1)^((vs_rng&128)?29:0);return vs_rng;}
static void vs_spawn(void){
 u8 i,j,n,edge,live=0;
 for(i=0;i<NFOE;++i)live+=foe[i].hp!=0;
 if(live>=2+(handicap>3?3:handicap))return;
 if(spawn_clock){--spawn_clock;return;}
 for(i=0;i<NFOE&&foe[i].hp;++i){}
 if(i==NFOE)return;
 n=vs_random();edge=(n>>3)&3;
 j=vs_random();
 foe[i].x=edge==0?8:edge==1?151:18+(n&63)*2;
 foe[i].y=edge<=1?25+(j&63):edge==2?16:123;
 foe[i].kind=(n>>5)&3;foe[i].hp=2+foe[i].kind*2;foe[i].t=j&7;
 spawn_clock=50-8*handicap;
}
static void vs_update(u16 now){
 u16 gap;
 u8 tier=0, keep;
 if((u16)(now-vs_next_second)<0x8000){
  vs_next_second+=60;if(seconds)--seconds;dirty=1;
  if(!seconds){vs_finish();return;}
 }
 if(!score_trial&&peer_score>score){
  gap=peer_score-score;
  tier=1;
  while(gap>=VS_GAP&&tier<4){gap-=VS_GAP;++tier;}
 }
 if(tier!=handicap){if(tier>handicap&&spawn_clock>50-8*tier)spawn_clock=50-8*tier;handicap=tier;dirty=1;}
 if(respawn){
  if((u16)(now-vs_respawn_at)>=0x8000)return;
  respawn=0;px=80;py=108;facing=0;invuln=95;hull=maxhull;
  dash_queue=0;dash=0;cooldown=0;gun=0;spawn_clock=20;dirty=2;
  return;
 }
 /* Use one stock ship for the whole contest, regardless of title selection. */
 keep=ship;ship=0;
 if(fx)--fx;
 steer();vs_spawn();enemies();
 if(hull)projectiles();
 ship=keep;
 if(!hull){
  vs_respawn_at=now+120;respawn=1;
  memset(foe,0,sizeof(foe));memset(rail,0,sizeof(rail));memset(bolts,0,sizeof(bolts));
  fx=0;dirty=2;
 }
}
static void vs_service(u16 now){
 link_poll(now);
 if(state==LINK_WAIT){
  if(press&J_B){link_reset(0);scene(LINK_MENU);return;}
  if(link_role==LINK_HOST&&peer_ready&&peer_phase==LP_LOBBY&&(press&J_START))vs_prepare();
  if(link_role==LINK_JOIN&&peer_ready&&peer_phase==LP_READY)vs_prepare();
 }else if(state==LINK_READY){
  if(!peer_ready){vs_drop();return;}
  if(link_role==LINK_HOST&&peer_phase==LP_READY){
   if(!vs_ready_at)vs_ready_at=now?now:1;
   if((u16)(now-vs_ready_at)>=90)vs_start(now);
  }else if(link_role==LINK_JOIN&&peer_phase==LP_LIVE)vs_start(now);
 }else if(state==FLIGHT){
  if(!peer_ready){vs_drop();return;}
  vs_update(now);
 }else if(state==LINK_FINISH){
  if(!peer_ready){vs_drop();return;}
  if(peer_phase==LP_FINAL){
   vs_result=score==peer_score?0:score>peer_score?1:2;
   vs_shown_at=now;scene(LINK_RESULT);
  }
 }else if(state==LINK_RESULT&&(press&J_START)&&(u16)(now-vs_shown_at)>=30){
  link_reset(0);scene(LINK_MENU);
 }
}

/* Reuse the actual link arena simulation; never open a serial connection or
   synthesize a rival score. Keep trial records in RAM, separate from SRAM. */
static void trial_begin(u16 now){
 score_trial=1;trial_record=0;trial_restart_confirm=0;peer_score=0;vs_prepare();vs_start(now);if(trial_short)seconds=30;link_phase=LP_LOBBY;
}
static void trial_step(u16 now){
 if(state==TRIAL_RESULT){
  if(press&J_START){score_trial=0;scene(LINK_MENU);}
  else if(press&J_A)trial_begin(now);
 }else if(state==PAUSE){
  if(trial_restart_confirm){
   if(press&(J_B|J_START)){trial_restart_confirm=0;dirty=1;}
   else if(press&J_A)trial_begin(now);
  }else if(press&J_B){score_trial=0;scene(LINK_MENU);}
  else if(press&J_START){
   vs_next_second+=(u16)(now-trial_paused_at);
   if(respawn)vs_respawn_at+=(u16)(now-trial_paused_at);
   scene(FLIGHT);
  }else if(press&J_A){trial_restart_confirm=1;dirty=1;}
 }else if(state==FLIGHT){
  if(press&J_START){trial_paused_at=now;scene(PAUSE);}
  else vs_update(now);
 }
}
