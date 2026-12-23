#ifdef __GBA__
#include "advance/platform.h"
#else
#include <gb/gb.h>
#include <gb/hardware.h>
#include <gb/cgb.h>
#endif
#include <stdint.h>
#include <string.h>
typedef uint8_t u8;
typedef uint16_t u16;
typedef int8_t s8;
#include "items.h"
#include "armory.h"
#ifdef __GBA__
#include "art.h"
#else
void load_cart_art(void) BANKED;
#endif

#define TITLE 0
#define FLIGHT 1
#define DOCK 2
#define PAUSE 3
#define LOST 4
#define WON 5
#define CODE 6
#define LINK_MENU 7
#define LINK_WAIT 8
#define LINK_READY 9
#define LINK_FINISH 10
#define LINK_RESULT 11
#define LINK_ERROR 12
#define TRIAL_RESULT 13
#define CARD_MENU 14
#define CARD_CONFIRM 15
#define COLLECT_MENU 16
#define COLLECT_PORT 17
#define COLLECT_LINK 18
#define NFOE 5
#define NSHOT 9
#define NBOLT 5
#define NGEM 4
typedef struct{u8 x,y,hp,kind,t;} Enemy;
typedef struct{u8 x,y,dir,life,power,pierce,hit,kind;} Shot;
typedef struct{u8 x,y,life;} Gem;
Enemy foe[NFOE];
Shot rail[NSHOT], bolts[NBOLT];
Gem gem[NGEM];
u8 state, route, stage, ship, wave, remaining, spawn_clock, px, py, facing, hull, maxhull;
u8 invuln, cooldown, dash, gun, shield, tick, intro, kills, weapon, charge, fx, fx_x, fx_y;
u8 owned[ITEM_COUNT], ranks[MOD_COUNT], stats[EFFECT_COUNT], complete[28];
u8 tab, family, cursor, stockitem, dockmsg, claimed, step, gem_step, code_choice, unlocked;
u16 scrap, score, record;
u8 wing_mask, wing_clock, dash_queue, clean_flight;
u16 clean_medals;
volatile u8 collection_link;
u8 collect_offer;
u8 collect_owned,collect_equipped,collect_badge,collect_seq,collect_bank,collect_cursor;
u8 card_value[2],card_gen[2],card_bank[2],card_selected,card_note;
/* A disconnected score attack. No peer, no campaign save, no cable I/O. */
u8 score_trial,trial_record,trial_restart_confirm;
u16 trial_best,trial_paused_at,sprint_best,trial_previous;
u8 trial_short;
static u16 trial_high(void){return trial_short?sprint_best:trial_best;}
/* Volatile and opt-in: never stored in the player's battery save. */
u8 parcel, freight_paid, circuit, winglink;
#include "wing_link.h"
static const char * const circuit_label[]={"CLASSIC","REVERSE","CROSSCUT"};
static u8 rnd=89, keys, press, prev, spr, previous, dirty, vent, heal, music, effect_time;
static u8 aux, ax, ay, aux_dir, aux_age, aux_hit, drift, decoy, decoy_x, decoy_y;
static u8 line[20], panel[360], pos;
static const char * const names[16]={
 "NEON OUTPOST","ASTEROID BELT","EMBER REFINERY","THE RIFT","ION DOCKS","CRYO GRAVE",
 "GRAVITY WELL","CROWN VAULT","RELAY RUN","SHATTERFIELD","SOLAR SAIL","MIRROR LANE",
 "RED FOUNDRY","GHOST SIGNAL","LAST BEACON","BLACK CROWN"};
static const u8 course[]={0,1,2,4,5,6,10,12,13,15};
static const char * const bosses[]={
 "SENTRY CORE","BELT WARDEN","FORGE WARDEN","RIFT WARDEN","ION LANCER","FROST CORE",
 "THE SINGULAR","CROWN SENTINEL","RELAY PRIME","SHATTER KING","SOLAR KITE","MIRROR TWINS",
 "MOLTEN CORE","PHANTOM","BEACON HEART","BLACK EMPEROR"};
static const u8 bossStyle[]={0,2,1,3,1,2,3,0,1,2,0,3,1,3,2,3};
static const u8 bossHP[]={24,28,34,37,40,46,48,54,56,60,65,70,73,77,82,96};
static const char * const ships[]={"RAIL","SWIFT","BULWARK"};
static const u8 hp_ship[]={4,3,5}, dash_ship[]={70,52,86};
static const s8 dx[]={0,1,0,-1,1,1,-1,-1},dy[]={-1,0,1,0,-1,1,1,-1};
#ifdef __GBA__
#include "advance/link.h"
#else
#include "link.h"
#endif
#include "color.h"
static const u8 dirsprite[]={28,29,30,31,51,52,53,54};
static const u8 dirprop[]={0,0,0,0,0,0,0,0};
static const char * const codes[]={"WAKE","BELT","EMBER","ION","FROST","GRAV","SOLAR","FORGE","GHOST","CROWN"};
static const u16 tune[]={1046,1312,1464,1576,1664,1729,1777,1822};
static const u8 theme[]={0,3,2,4,1,3,6,4,0,3,2,4,1,5,7,5};
static u8 inc(u8 n,u8 by,u8 limit){return n+by>limit?limit:n+by;}
static u8 dec(u8 n,u8 by,u8 limit){return n<limit+by?limit:n-by;}
static u8 diff(u8 a,u8 b){return a>b?a-b:b-a;}
static u8 rng(void){rnd=(rnd<<1)^((rnd&128)?29:0);return rnd;}
/* Never substitute the route lookup for the sequential progress counter. */
static u8 circuit_boss(u8 step_no){
 if(circuit==1)return 15-step_no;
 if(circuit==2)return (step_no&1)?15-(step_no>>1):(step_no>>1);
 return step_no;
}
static u8 sec(void){return route==1?circuit_boss(stage):route==2?0:course[stage];}
static void str(const char *s){while(*s&&pos<20)line[pos++]=*s++;}
static void num(u16 n,u8 len){u16 p=1; u8 digit;for(digit=1;digit<len;++digit)p*=10;
 while(p&&pos<20){digit=0;while(n>=p&&digit<9){n-=p;++digit;}line[pos++]='0'+digit;p/=10;}}
static void row(u8 y){memcpy(panel+(u16)y*20,line,20);memset(line,32,20);pos=0;}
static void text(u8 y,u8 x,const char*s){pos=x;str(s);row(y);}
static void detail(const char*s){
 u8 n=0,i=0;
 while(s[n]&&n<20){if(s[n]==' ')i=n;++n;}
 if(n==20&&s[n]&&s[n]!=' '&&i)n=i;
 memcpy(line,s,n);row(7);
 if(s[n]==' ')++n;
 if(s[n])text(8,0,s+n);
}
static void sound(u8 n){
 NR21_REG=0x80;NR22_REG=n==1?0x93:0x51;NR23_REG=n==1?0x15:n==2?0xce:0x6e;
 NR24_REG=n==1?0x85:0x87;effect_time=6;
}
static void melody(void){
 u16 note;
 if(effect_time)--effect_time;
 if((tick&15)==0){
  note=tune[theme[music++&15]];
  NR10_REG=0;NR11_REG=0x40;NR12_REG=state==FLIGHT?0x42:0x32;
  NR13_REG=(u8)note; NR14_REG=0x80|(note>>8);
 }
}
static void obj(u8 x,u8 y,u8 tile,u8 prop){
 if(spr==40)return;
 /* Bit 4 selects DMG OBJ1; CGB uses palette index in bits 0..2. */
 if(prop&S_PALETTE)prop|=1;
 set_sprite_tile(spr,tile);set_sprite_prop(spr,prop);move_sprite(spr++,x+4,y+12);
}
static void end_objs(void){while(previous>spr)move_sprite(--previous,0,0);previous=spr;spr=0;}
static u8 ace_count(void){u8 i,total=0;for(i=0;i<10;++i)if(clean_medals&((u16)1<<i))++total;return total;}
static void hp_line(u8 live){
 u8 i;
 str("H");for(i=0;i<maxhull&&i<8;++i)line[pos++]=i<live?30:31;
 pos=9;line[pos++]=cooldown?31:30;if(parcel&&!route)line[10]=28;if(!route&&clean_flight)line[11]=29;pos=12;str(live==1?"LOW S":"SCR  ");num(scrap,3);row(0);
}
static void stage_line(void){
 u8 i,left;
 if(!route&&wave<2){
  left=remaining;
  for(i=0;i<NFOE;++i)if(foe[i].hp)++left;
  str("STG");num(stage+1,2);str("/10 W");num(wave+1,1);str(" LEFT ");num(left,2);row(17);return;
 }
 str(route?"BOSS ":"STAGE ");num(stage+1,2);str(route?"/16":"/10");pos=13;if(route||wave==2){str("BHP ");if(remaining)str("--");else num(foe[0].hp,2);}else{str("WAVE ");num(wave+1,1);}row(17);
}
static void draw(void){
 u8 x,y,n,i;
 uint16_t p;
 memset(line,32,20);pos=0;
 if(state==FLIGHT){
  if(route==2){
   str(score_trial?"PTS ":"YOU ");num(score,4);pos=10;str(score_trial?"BEST  ":"RIVAL ");num(score_trial?trial_high():peer_score,4);row(0);
   str("TIME ");num(seconds,2);pos=8;if(score_trial)str(cooldown||respawn?"DASH ---":"DASH RDY");else{str("SURGE ");num(handicap,1);}pos=16;str("HP ");num(hull,1);row(17);
  }else {hp_line(hull);stage_line();}
  if(dirty==2){
   tint(sec()&3);
   memset(panel+20,0,320);
   for(y=1;y<17;++y)for(x=0;x<20;++x){
    n=rng();p=(u16)y*20+x;
    if((n&31)==0)panel[p]=1+(n>>6)%3;
    else if((sec()&3)==1&&(n&63)==7)panel[p]=8;
    else if((sec()&3)==2&&x==0&&(y&3)==0)panel[p]=7;
   }
   set_bkg_tiles(0,1,20,16,panel+20);
  }
  if(route==2&&respawn&&dirty==2) {text(8,5,"RESPAWNING");set_bkg_tiles(0,8,20,1,panel+160);}
  if(intro&&dirty==2){
   const char * label=route||wave==2?bosses[sec()]:names[sec()];
   pos=(20-strlen(label))>>1;str(label);row(8);set_bkg_tiles(0,8,20,1,panel+160);
  }
  set_bkg_tiles(0,0,20,1,panel);set_bkg_tiles(0,17,20,1,panel+340);return;
 }
 tint(state==DOCK?3:state>=LINK_MENU?1:0);
 memset(panel,32,sizeof(panel));
 if(state==TITLE){
  for(x=0;x<40;++x){n=rng();if((n&7)==0)panel[x]=1+(n>>6)%3;panel[359-x]=1+(n>>6)%3;}
  for(x=0;x<9;++x){
   panel[61+x*2]=96+x*4;panel[62+x*2]=97+x*4;
   panel[81+x*2]=98+x*4;panel[82+x*2]=99+x*4;
  }
  panel[79]=panel[99]=32;
  if(route==1){
   pos=1;line[pos++]=25+circuit;str(" ");str(circuit_label[circuit]);str(" CIRCUIT");row(6);
  }else text(6,2,"PILOT CARD EDITION");
  if(route==1){
   str("1  ");str(bosses[circuit_boss(0)]);row(8);
   str("2  ");str(bosses[circuit_boss(1)]);row(9);
  }else if(route==2)text(8,0,"LINK VS / SOLO TRIAL");else text(8,2,"10 STAGE CAMPAIGN");
  pos=2;str("PILOT: ");str(route==2?ships[0]:ships[ship]);row(10);
  if(route!=2){str("HULL ");num(hp_ship[ship],1);str("  SECOND: NONE");row(11);}
  text(12,2,route==2?"START: LINK MENU":"START: LAUNCH");
  text(13,2,route==2?"A: CHANGE MODE":"A: MODE   B: SHIP");
  if(route!=2)text(14,2,route?"SELECT: CIRCUIT":"SELECT: CONTINUE");
  if(route!=2)text(15,2,"UP: PILOT CARDS");
  if(!route)text(17,1,"DOWN: SHIP CARDS");
  pos=1;str("BEST ");num(record,4);pos=12;str("ACES ");num(ace_count(),2);row(16);
 }else if(state==COLLECT_MENU){
  text(1,4,"SHIP CARDS");
  text(3,1,"CLEAR STAGE TO EARN");
  for(x=0;x<3;++x){
   pos=1;str(collect_cursor==x?">":" ");str(ships[x]);pos=11;
   str(collect_equipped&(1<<x)?"ON":collect_owned&(1<<x)?"OWNED":"MISSING");row(5+x*2);
   text(6+x*2,3,x==0?"FASTER FIRE":x==1?"FASTER DASH":"+1 START HULL");
  }
  text(12,1,collect_badge?"FOUNDER BADGE ON":"BADGE: +5 SCRAP");
  text(13,1,collect_badge?"BADGE COLLECTED":collect_owned==7?"SELECT: EXCHANGE ALL":"COLLECT ALL 3 FIRST");
  text(15,1,"UP/DOWN: PICK CARD");
  text(16,1,"A: TOGGLE   B: BACK");
  text(17,1,"START: CABLE VIEW");
 }else if(state==COLLECT_PORT){
  text(2,1,"CABLE CARD VIEW");
  text(5,1,"A: HOST    B: JOIN");
  text(7,1,"BOTH SHARE CARDS");
  text(9,1,"NO CARDS WILL MOVE");
  text(13,1,"SELECT: BACK");
 }else if(state==COLLECT_LINK){
  text(1,1,"CABLE CARD VIEW");
  text(3,1,peer_ready?"CONNECTED":"WAITING FOR PEER");
  text(5,1,"SHIP      YOU  PEER");
  for(x=0;x<3;++x){
   pos=1;str(ships[x]);pos=11;str(collect_owned&(1<<x)?"YES":"NO");pos=16;
   str(peer_ready?(peer_score&(1<<x)?"YES":"NO"):"--");row(6+x);
  }
  pos=1;str("BADGE");pos=11;str(collect_badge?"YES":"NO");pos=16;
  str(peer_ready?(peer_score&64?"YES":"NO"):"--");row(9);
  pos=1;str("SHOW: ");str(collect_offer?ships[collect_offer-1]:"NONE");row(11);
  pos=1;str("PEER: ");str(!peer_ready?"--":(peer_score>>7)?ships[(peer_score>>7)-1]:"NONE");row(12);
  text(14,1,"PREVIEW ONLY");
  text(15,1,"A: CHOOSE OWN CARD");
  text(16,1,"B: DISCONNECT");
 }else if(state==CARD_MENU||state==CARD_CONFIRM){
  u8 val=card_value[card_selected];
  pos=2;str("PILOT CARD ");num(card_selected+1,1);str("/2");row(1);
  text(3,1,"STORED SETUP");
  if(val==255)text(4,2,"EMPTY");else{
   pos=2;str(ships[val&3]);str(" / ");str(val&4?"GAUNTLET":"CAMPAIGN");row(4);
   if(val&4){pos=2;str(circuit_label[val>>3]);}
   pos=13;str("HULL ");num(hp_ship[val&3],1);row(5);
  }
  text(7,1,"CURRENT SETUP");pos=2;str(ships[ship]);str(" / ");str(route?"GAUNTLET":"CAMPAIGN");row(8);
  if(route){pos=2;str(circuit_label[circuit]);}
  pos=13;str("HULL ");num(hp_ship[ship],1);row(9);
  if(state==CARD_CONFIRM){text(11,1,"REPLACE THIS CARD?");text(13,1,"B: KEEP OLD CARD");text(15,1,"A: CONFIRM REPLACE");}
  else{
   text(11,1,card_note==1?"SAVED TO CARTRIDGE":card_note==2?"CARD IS EMPTY":card_note==3?"SAVE FAILED":"L/R: SELECT CARD");
   text(13,1,"A: RECALL TO TITLE");text(14,1,"SELECT: SAVE SETUP");text(16,1,"B: BACK");
  }
 }else if(state==TRIAL_RESULT){
  text(3,4,trial_short?"SCORE SPRINT":"SCORE TRIAL");
  text(5,2,trial_record?"NEW SESSION BEST":"TIME IS UP");
  pos=3;str("POINTS   ");num(score,4);row(8);
  pos=1;str("SESSION BEST ");num(trial_high(),4);row(10);
  if(trial_record){
   if(!trial_previous)text(11,1,"FIRST SESSION BEST");
   else{pos=1;num(score-trial_previous,4);str(" ABOVE OLD BEST");row(11);}
  }else if(trial_high()){
   if(score==trial_high())text(11,1,"MATCHED BEST");
   else {pos=1;num(trial_high()-score,4);str(" BEHIND BEST");row(11);}
  }
  text(13,1,"A: TRY AGAIN");
  text(15,1,"START: MODE MENU");
 }else if(state>=LINK_MENU){
  text(2,2,state==LINK_MENU?"RACE MODES":"LINK CABLE VERSUS");
  if(state==LINK_MENU){
   text(5,0,"LINK: 60 SEC RACE");
   text(6,0,trial_short?"SOLO: 30 SEC":"SOLO: 60 SEC");
   text(7,0,"LINK: FALL BEHIND");
   text(8,0,"FOR MORE TARGETS");
   text(10,1,"UP/DOWN: SOLO TIME");text(11,2,"A: HOST  B: JOIN");text(12,1,trial_short?"START: 30S SPRINT":"START: SOLO TRIAL");
   text(14,2,"SELECT: TITLE");
   pos=1;str(trial_short?"30S BEST ":"SOLO BEST ");if(trial_high())num(trial_high(),4);else str("----");row(16);
  }else if(state==LINK_WAIT){
   text(5,2,link_role==LINK_HOST?"HOST PILOT":"GUEST PILOT");
   text(8,0,peer_ready?"RIVAL CONNECTED":"WAITING FOR RIVAL");
   text(11,0,peer_ready?(link_role==LINK_HOST?"START: BEGIN MATCH":"HOST STARTS MATCH"):"ONE HOST + ONE JOIN");
   text(14,0,"B: BACK");
  }else if(state==LINK_READY){
   text(7,5,"GET READY");
   text(10,2,"A: FIRE  B: DASH");
  }else if(state==LINK_FINISH){
   text(7,3,"TIME IS UP");
   text(10,0,"SYNCING FINAL SCORE");
  }else if(state==LINK_RESULT){
   text(6,3,vs_result==1?"YOU WIN":vs_result==2?"RIVAL WINS":"DRAW");
   pos=2;str("YOU   ");num(score,4);row(9);
   pos=2;str("RIVAL ");num(peer_score,4);row(10);
   text(14,2,"START: LINK MENU");
  }else{
   text(7,3,"LINK LOST");
   text(10,2,"NO RESULT SAVED");
   text(14,2,"START: LINK MENU");
  }
 }else if(state==DOCK){
  text(0,2,tab==0?"NIGHTWAKE EXCHANGE":tab==1?"FLIGHT MODULES":tab==2?"HARDPOINT BAY":"FREIGHT DESK");
  pos=1;str("SCRAP ");num(scrap,3);pos=11;str("HULL ");num(hull,1);str("/");num(maxhull,1);row(2);
  if(!tab){
   text(4,0,family_names[family]);
   stockitem=family?(8+(family-1)*5+cursor):cursor;
   text(6,0,stock[stockitem].name);
   detail(descriptions[stock[stockitem].stat]);
   pos=0;str("COST ");num(stock[stockitem].price,2);pos=9;str(owned[stockitem]?"INSTALLED":"A: BUY");row(9);
   wing_line(line);row(10);
   if(family){n=0;for(i=0;i<5;++i)n+=owned[8+(family-1)*5+i];str("SET ");num(n,1);str("/5");if(n==5)str(" LINKED");row(11);}
  }else if(tab==1){
   text(6,0,modules[cursor]);detail(cursor<17?mdesc[cursor]:hdesc[cursor-16]);
   str("RANK ");num(ranks[cursor],1);row(9);
   text(11,0,claimed?"CLAIMED THIS DOCK":"A: CLAIM FREE RANK");
  }else if(tab==2){
   text(6,0,cursor?modules[cursor+16]:"NONE");detail(hdesc[cursor]);
   str(cursor==weapon?"EQUIPPED":"A: EQUIP FREE");row(9);
  }
  if(tab==3){
   text(4,1,"FRAGILE FREIGHT");
   if(stage>=9){text(6,1,"LAST DOCK ON ROUTE");text(8,1,"NO FREIGHT OFFER");}
   else{
    text(6,1,"NEXT DOCK: +8 SCRAP");text(7,1,"DASH DROPS PARCEL");
    text(9,1,parcel?"A: UNLOAD PARCEL":"A: LOAD FREE PARCEL");
    pos=1;if(parcel)line[pos++]=28;str(parcel?" PARCEL ABOARD":"HOLD EMPTY");row(10);
   }
  }
  if(!dockmsg)text(12,0,freight_paid?(clean_flight?"FREIGHT +8  CLEAN +5":"FREIGHT DELIVERED +8"):(clean_flight?"CLEAN: EARNED 5 SCR":"NEXT: NO HITS FOR 5"));
  else text(12,0,dockmsg==9?"WING LINK +5 SCRAP":dockmsg==1?"INSTALLED":dockmsg==2?"NOT ENOUGH SCRAP":dockmsg==3?"REPAIRED":"NOT AVAILABLE");
  if(tab!=3)text(13,0,tab?"UP/DOWN: BROWSE":"L/R: SET  U/D: ITEM");
  text(14,0,"B: REPAIR - 4 SCRAP");
  text(15,0,"SELECT: CHANGE TAB");
  text(16,0,"START: DEPART");
  pos=0;str("CHECKPOINT ");str(codes[stage]);row(17);
 }else if(state==PAUSE){
  text(4,7,"PAUSED");
  if(score_trial&&trial_restart_confirm){
   text(6,3,"CONFIRM RESTART");
   text(8,1,"LOSE CURRENT SCORE");
   text(10,2,"A: RESTART");
   text(12,2,"B/START: CANCEL");
  }else {
  if(score_trial){text(6,3,trial_short?"SOLO SCORE SPRINT":"SOLO SCORE TRIAL");pos=3;str("TIME ");num(seconds,2);row(7);}
  if(route==1){pos=1;line[pos++]=25+circuit;str(" ");str(circuit_label[circuit]);str(" CIRCUIT");row(6);pos=1;str(bosses[sec()]);row(7);}
  if(!route)text(6,1,clean_flight?"ACE BOUNTY: ACTIVE":"ACE BOUNTY: MISSED");if(parcel&&!route)text(7,1,"PARCEL ABOARD");text(8,2,"START: RESUME");text(10,2,score_trial?"A: RESTART TRIAL":"A: FIRE  B: DASH");
  text(12,2,score_trial?"B: LEAVE TRIAL":"B: ABORT TO TITLE");text(14,1,"D-PAD: MOVE");
  text(15,1,weapon?modules[weapon+16]:"NO SECONDARY");
  if(weapon){
   text(16,1,weapon==9?"SELECT: 1 SCRAP":"FIRES AUTOMATICALLY");
   text(17,1,aux?"DEPLOYED":charge?"RECHARGING":weapon==9&&!scrap?"NEEDS SCRAP":"READY");
  }
  }
 }else if(state==CODE){
  text(4,3,"FLIGHT CHECKPOINT");pos=6;str(codes[code_choice]);row(7);
  pos=5;str("STAGE ");num(code_choice+1,2);row(9);
  text(10,3,(clean_medals&((u16)1<<code_choice))?"ACE STAMP EARNED":"NO ACE STAMP YET");
  text(11,1,"FRESH GEAR ON RESUME");text(12,1,"UP/DOWN: CHECKPOINT");text(14,1,"A: LAUNCH  B: BACK");
 }else{
  text(4,3,state==WON?(route==1?"CIRCUIT CLEAR":"NIGHTWAKE CLEAR"):"SIGNAL LOST");
  if(route==1){pos=2;line[pos++]=25+circuit;str(" ");str(circuit_label[circuit]);str(" ");num(stage+1,2);str("/16");row(6);}pos=4;str("SCORE ");num(score,4);row(8);
  if(state==LOST){text(11,2,"A: RETRY STAGE");}
  text(13,2,"START: TITLE");
  if(state==WON&&!route){str("ACE STAMPS ");num(ace_count(),2);str("/10");row(15);}
 }
 set_bkg_tiles(0,0,20,18,panel);
}
static void scene(u8 next){if(next==LOST||next==TITLE)parcel=0;state=next;dirty=2;end_objs();}
#ifndef SAVE_BASE
#define SAVE_BASE 0xa000
#endif
#include "pilot_cards.h"
#include "collect_cards.h"
static void save(void){
 volatile u8 * s=(volatile u8*)SAVE_BASE;
 ENABLE_RAM;
 s[0]='N';s[1]='W';s[2]=unlocked;s[3]=record;s[4]=record>>8;
 s[5]=s[2]^s[3]^s[4]^0x5a;
 s[6]='A';s[7]=(u8)clean_medals;s[8]=(u8)(clean_medals>>8);s[9]=s[7]^s[8]^0xcf;DISABLE_RAM;
}
static void restore(void){
 volatile u8 * s=(volatile u8*)SAVE_BASE;
 ENABLE_RAM;
 if(s[0]=='N'&&s[1]=='W'&&s[2]<10&&s[5]==(s[2]^s[3]^s[4]^0x5a)){
  unlocked=s[2];record=s[3]|((u16)s[4]<<8);
  /* Old battery files have no atlas. Never reject their score or chapters. */
  if(s[6]=='A'&&s[8]<4&&s[9]==(s[7]^s[8]^0xcf))clean_medals=s[7]|((u16)s[8]<<8);
 }
 DISABLE_RAM;
}
static void finish_score(void){if(score>record){record=score;save();}}
static void earn(u8 n){scrap+=n;if(scrap>999)scrap=999;}
static void add_stat(u8 i,u8 n){
 stats[i]=inc(stats[i],n,15);
 if(i==EF_HULL&&maxhull<8){++maxhull;++hull;}
}
static void wave_setup(void){
 u8 s=sec();
 remaining=route||wave==2?1:4+(stage>>1)+wave*2;
 spawn_clock=27;intro=26;
 memset(foe,0,sizeof(foe));memset(rail,0,sizeof(rail));memset(bolts,0,sizeof(bolts));
 aux=0;charge=0;
}
static void start_stage(void){
 clean_flight=route==0;px=80;py=108;facing=0;wave=0;dash_queue=0;dash=0;cooldown=0;gun=0;invuln=55;decoy=0;fx=0;
 memset(gem,0,sizeof(gem));wave_setup();scene(FLIGHT);
}
static void new_run(u8 chapter){
 winglink=0;parcel=0;freight_paid=0;stage=chapter;maxhull=hull=hp_ship[ship];scrap=chapter*11;score=0;kills=0;
 memset(owned,0,sizeof(owned));memset(ranks,0,sizeof(ranks));memset(stats,0,sizeof(stats));memset(complete,0,sizeof(complete));
 if(!route){
  if(collect_equipped&1)stats[EF_RATE]=1;
  if(collect_equipped&2)stats[EF_RECOVERY]=2;
  if(collect_equipped&4){++maxhull;++hull;}
  if(collect_badge)scrap+=5;
 }
 wing_mask=0;wing_clock=0;weapon=0;gem_step=0;step=0;heal=0;vent=0;drift=0;shield=0;start_stage();
}
static u8 aim(u8 x,u8 y,u8 tx,u8 ty){
 u8 a=diff(x,tx),b=diff(y,ty);
 if(a>(b<<1))return tx>x?1:3;
 if(b>(a<<1))return ty>y?2:0;
 if(tx>x)return ty>y?5:4;
 return ty>y?6:7;
}
static u8 close_enemy(u8 x,u8 y,u8 radius,u8 mask){
 u8 i,d,b=NFOE;
 for(i=0;i<NFOE;++i)if(foe[i].hp&&!(mask&(1<<i))){
  d=diff(x,foe[i].x)+diff(y,foe[i].y);
  if(d<radius){b=i;radius=d;}
 }
 return b;
}
static void damage(u8 i,u8 n){
 u8 j;
 if(!foe[i].hp)return;
 if(n<foe[i].hp){foe[i].hp-=n;if(foe[i].kind==4&&!dirty)dirty=1;return;}
 foe[i].hp=0;++kills;if(!dirty)dirty=1;
 score+=foe[i].kind==4?160:10+foe[i].kind*5;
 if(score>9999)score=9999;
 if(route==2){dirty=1;fx=9;fx_x=foe[i].x;fx_y=foe[i].y;sound(2);return;}
 for(j=0;j<NGEM;++j)if(!gem[j].life){gem[j].x=foe[i].x;gem[j].y=foe[i].y;gem[j].life=185;break;}
 if(j==NGEM)earn(1);
 fx=9;fx_x=foe[i].x;fx_y=foe[i].y;sound(2);
}
static void area(u8 x,u8 y,u8 r,u8 power){
 u8 i;for(i=0;i<NFOE;++i)if(diff(x,foe[i].x)<r&&diff(y,foe[i].y)<r)damage(i,power);
 fx=10;fx_x=x;fx_y=y;
}
static void fire(u8 x,u8 y,u8 dir,u8 pow,u8 pierce,u8 kind){
 u8 i;for(i=0;i<NSHOT;++i)if(!rail[i].life){
  rail[i].x=x;rail[i].y=y;rail[i].dir=dir;rail[i].life=kind==1?41:22+stats[EF_REACH]*2;
  rail[i].power=pow;rail[i].pierce=pierce;rail[i].hit=0;rail[i].kind=kind;return;
 }
}
static void blast(u8 x,u8 y,u8 dir){
 u8 i;for(i=0;i<NBOLT;++i)if(!bolts[i].life){
  bolts[i].x=x;bolts[i].y=y;bolts[i].dir=dir;bolts[i].life=89;bolts[i].kind=0;return;
 }
}
static const u8 next_dir[]={4,5,6,7,1,2,3,0}, prev_dir[]={7,4,5,6,0,1,2,3};
static void hurt(void){
 u8 i;
 if(invuln||dash||shield)return;
 clean_flight=0;--hull;invuln=74;sound(3);
 if(ranks[M_GUARD])shield=20+ranks[M_GUARD]*8;
 i=stats[EF_REPRISAL]+stats[EF_REPRISAL_EVOLUTION]*2;
 if(i){fire(px,py,0,i,2,1);fire(px,py,1,i,2,1);fire(px,py,2,i,2,1);fire(px,py,3,i,2,1);}
 if(!hull&&route!=2){finish_score();scene(LOST);}
}
static u8 active(void){u8 i;for(i=0;i<NFOE;++i)if(foe[i].hp)return 1;return 0;}
static void spawn(void){
 u8 i,n,edge,s;
 if(spawn_clock){--spawn_clock;return;}
 if(!remaining)return;
 for(i=0;i<NFOE&&foe[i].hp;++i){}
 if(i==NFOE)return;
 --remaining;n=rng();s=sec();
 if(route||wave==2){
  foe[i].x=80;foe[i].y=32;foe[i].kind=4;foe[i].hp=bossHP[s];foe[i].t=0;if(!dirty)dirty=1;
 }else{
  edge=n&3;
  foe[i].x=edge==0?8:edge==1?151:18+(n&63)*2;
  foe[i].y=edge<=1?25+(rng()&63):edge==2?16:123;
  foe[i].kind=(wave+(s&3)+(n&1))&3;
  foe[i].hp=2+foe[i].kind*2+(stage>>1);foe[i].t=n&7;
 }
 spawn_clock=32-(stage&7)*2;
}
static void end_wave(void){
 u8 i;
 for(i=0;i<NGEM;++i)if(gem[i].life){earn(1);gem[i].life=0;}
 if(route){
  if(stage==15){finish_score();scene(WON);return;}
  ++stage;if(hull<maxhull)++hull;start_stage();return;
 }
 if(wave<2){++wave;wave_setup();dirty=2;return;}
 if(clean_flight&&!(clean_medals&((u16)1<<stage))){
  clean_medals|=((u16)1<<stage);save();
 }
 collect_earn();
 if(stage==9){finish_score();scene(WON);return;}
 freight_paid=parcel;parcel=0;
 earn(18+stage+(clean_flight?5:0)+(freight_paid?8:0));
 ++stage;if(unlocked<stage){unlocked=stage;save();}
 tab=0;family=0;cursor=0;claimed=0;dockmsg=0;
 if(hull<maxhull)++hull;
 scene(DOCK);
}
static void steer(void){
 u8 dir=facing,speed,power,h,v,hold;
 if(invuln)--invuln;if(shield)--shield;if(cooldown)--cooldown;if(gun)--gun;if(decoy)--decoy;
 if(!(keys&J_A)){if(vent<60)++vent;}
 h=keys&(J_LEFT|J_RIGHT);v=keys&(J_UP|J_DOWN);hold=h||v;
 if(h==J_LEFT)dir=v==J_UP?7:v==J_DOWN?6:3;
 else if(h==J_RIGHT)dir=v==J_UP?4:v==J_DOWN?5:1;
 else if(v==J_UP)dir=0;else if(v==J_DOWN)dir=2;
 if(!dash&&hold&&facing!=dir){if(ranks[M_DRIFT])drift=18;facing=dir;}
 /* Four-frame late press grace: holding B never chains another dash. */
 if((press&J_B)&&cooldown<=4)dash_queue=5;
 if(dash_queue&&!cooldown){
  if(parcel){parcel=0;dirty=1;}
  dash_queue=0;
  cooldown=dec(dash_ship[ship],stats[EF_RECOVERY]*4,23);
  dash=8+inc(stats[EF_SHIELD],0,8);sound(3);
  if(ranks[M_DECOY]){decoy=30+ranks[M_DECOY]*5;decoy_x=px;decoy_y=py;}
  if(stats[EF_DASH_LANCE]||stats[EF_DASH_LANCE_EVOLUTION])fire(px,py,facing,3+stats[EF_DASH_LANCE]+stats[EF_DASH_LANCE_EVOLUTION]*3,8,1);
 }
 if(dash_queue)--dash_queue;
 if(hold||dash){
  speed=dash?4+inc(ranks[M_REDLINE],0,2):1+((tick&1)==0||ship==1)+(stats[EF_SPEED]>=3);
  if(dx[facing]>0)px=inc(px,speed,154);if(dx[facing]<0)px=dec(px,speed,5);
  if(dy[facing]>0)py=inc(py,speed,121);if(dy[facing]<0)py=dec(py,speed,15);
 }
 if(dash)--dash;
 if((keys&J_A)&&!gun){
  power=2+stats[EF_POWER];if(stats[EF_STATIC]&&(tick&3)==0)power+=stats[EF_STATIC];
  if(drift){power+=ranks[M_DRIFT];drift=0;}
  if(vent>22&&ranks[M_HEAT])power+=ranks[M_HEAT]*2;
  vent=0;
  fire(px,py,facing,power,stats[EF_PIERCE],0);
  if(stats[EF_SPREAD])fire(px,py,next_dir[facing],power>2?power-1:1,stats[EF_PIERCE],0);
  if(stats[EF_SPREAD]>1)fire(px,py,prev_dir[facing],power>2?power-1:1,0,0);
  gun=dec(ship==2?12:ship==1?10:8,stats[EF_RATE],3);
  if(stats[EF_SPREAD]&&gun<12)gun+=2;
  sound(1);
 }
}
static void salvage(void){
 u8 i,d,r;
 for(i=0;i<NGEM;++i)if(gem[i].life){
  --gem[i].life;r=12+stats[EF_PULL]*3;
  d=diff(px,gem[i].x)+diff(py,gem[i].y);
  if(d<r){
   if(gem[i].x<px)++gem[i].x;else if(gem[i].x>px)--gem[i].x;
   if(gem[i].y<py)++gem[i].y;else if(gem[i].y>py)--gem[i].y;
  }
  if(d<8){
   gem[i].life=0;earn(2+((tick&3)==0?stats[EF_INCOME]:0));
   if(ranks[M_SALVAGE])area(px,py,20,ranks[M_SALVAGE]);
   if(++gem_step==4){gem_step=0;if(stats[EF_CRYSTAL_BURST]||stats[EF_CRYSTAL_BURST_EVOLUTION])
    area(px,py,42,4+stats[EF_CRYSTAL_BURST]+stats[EF_CRYSTAL_BURST_EVOLUTION]*3);}
   if(ranks[M_RESCUE]&&!(kills&3)){if(hull<maxhull)++hull;earn(ranks[M_RESCUE]);}
  }
 }
}
static void projectiles(void){
 u8 i,j,r,x,y,k;
 s8 vel;
 Shot *s;
 for(k=0;k<2;++k)for(i=0;i<(k?NBOLT:NSHOT);++i){
  s=k?&bolts[i]:&rail[i];if(!s->life)continue;
  --s->life;
  if(k&&s->kind){--s->kind;continue;}
  vel=k?1:4;
  x=s->x+dx[s->dir]*vel;y=s->y+dy[s->dir]*vel;
  if(x>155||x<3||y<12||y>128){s->life=0;continue;}
  s->x=x;s->y=y;
  if(k){if(diff(px,x)<6&&diff(py,y)<6){s->life=0;hurt();if(state!=FLIGHT||!hull)return;}continue;}
  for(j=0;j<NFOE;++j)if(foe[j].hp&&!(s->hit&(1<<j))){
   r=foe[j].kind==4?10:6;
   if(diff(x,foe[j].x)<r&&diff(y,foe[j].y)<r){s->hit|=1<<j;
    if(foe[j].kind==0&&ranks[M_SHARD]&&s->kind==0){
     fire(x,y,next_dir[s->dir],ranks[M_SHARD]+1,0,2);
     fire(x,y,prev_dir[s->dir],ranks[M_SHARD]+1,0,2);
    }
    damage(j,s->power);if(!s->pierce){s->life=0;break;}--s->pierce;}
  }
 }
}
static void enemies(void){
 u8 i,d,x,y,t,k,style,tx=decoy?decoy_x:px,ty=decoy?decoy_y:py;
 Enemy *e;
 for(i=0;i<NFOE;++i)if(foe[i].hp){
  e=&foe[i];t=++e->t;k=e->kind;x=e->x;y=e->y;d=aim(x,y,tx,ty);
  if(k==4){
   style=bossStyle[sec()];
   if(style==0){
    if((t&1)==0)e->x=(t&64)?dec(x,1,23):inc(x,1,137);
    if((t&63)==30||((t&63)==46&&stage>4)){blast(x,y,d);blast(x,y,next_dir[d]);blast(x,y,prev_dir[d]);}
   }else if(style==1){
    if((t&63)<27)e->x=x<tx?inc(x,2,140):dec(x,2,19);
    if((t&31)==29){blast(x,y,2);blast(x-8,y,2);blast(x+8,y,2);}
    if((t&127)==92){blast(x,y,3);blast(x,y,1);}
   }else if(style==2){
    if((t&1)==0)e->x=(t&64)?dec(x,1,25):inc(x,1,134);
    if((t&3)==0)e->y=(t&128)?dec(y,1,24):inc(y,1,94);
    if((t&31)==18)blast(x,y,d);
    if((t&127)==86){blast(x,y,4);blast(x,y,5);blast(x,y,6);blast(x,y,7);}
   }else{
    if((t&63)==8){e->x=24+(rng()&111);e->y=25+(rng()&31);}
    if((t&63)==30){blast(x,y,d);blast(x,y,next_dir[d]);blast(x,y,prev_dir[d]);}
    if((t&127)==87){blast(x,y,0);blast(x,y,1);blast(x,y,2);blast(x,y,3);}
   }
  }else if(k==2){
   if((t&7)==0&&diff(tx,x)+diff(ty,y)>42){e->x+=dx[d];e->y+=dy[d];}
   if((t&63)==22)blast(x,y,d);
  }else if((t&(k==3?1:3))==0){e->x+=dx[d];e->y+=dy[d];}
  x=e->x;y=e->y;
  if(stats[EF_BLADE]&&(tick&15)==0&&diff(px,x)<17&&diff(py,y)<17)damage(i,stats[EF_BLADE]);
  if(e->hp&&diff(px,x)<(k==4?11:7)&&diff(py,y)<(k==4?11:7)){
   if(dash){damage(i,4+ranks[M_REDLINE]);}
   else{hurt();if(state!=FLIGHT||!hull)return;}
  }
 }
}
static void secondary(void){
 u8 i,j,d,n,p,r;
 if(!weapon)return;
 r=ranks[16+weapon];p=4+r*2;
 if(aux){
  ++aux_age;
  if(aux==2){i=close_enemy(ax,ay,160,0);if(i<NFOE){d=aim(ax,ay,foe[i].x,foe[i].y);ax+=dx[d]*2;ay+=dy[d]*2;
    if(diff(ax,foe[i].x)+diff(ay,foe[i].y)<8){area(ax,ay,15+r,p);aux=0;}}}
  else if(aux==6){if(aux_age>13&&close_enemy(ax,ay,19,0)<NFOE){area(ax,ay,24+r,p+2);aux=0;}}
  else if(aux==8||aux==9){
   if(aux==8&&aux_age>=18){if(aux_age==18)aux_hit=0;aux_dir=aim(ax,ay,px,py);}
   ax=inc(dec(ax,dx[aux_dir]<0?3:0,5),dx[aux_dir]>0?3:0,153);
   ay=inc(dec(ay,dy[aux_dir]<0?3:0,14),dy[aux_dir]>0?3:0,124);
   i=close_enemy(ax,ay,10,aux_hit);
   if(i<NFOE){if(aux==8){damage(i,p);aux_hit|=1<<i;}else{area(ax,ay,21+r,p+6);aux=0;}}
   if(aux==9&&aux_age==22){area(ax,ay,21+r,p+6);aux=0;}
   if(aux==8&&aux_age>19&&diff(ax,px)+diff(ay,py)<7)aux=0;
  }
  if(aux_age==95)aux=0;
 }
 if(charge){--charge;return;}
 if((weapon==2||weapon==6||weapon==8||weapon==9)&&aux)return;
 if(weapon==9){
  if((press&J_SELECT)&&scrap){--scrap;aux=9;ax=px;ay=py;aux_dir=facing;aux_age=0;charge=35;sound(3);}
  return;
 }
 if(weapon==10){
  for(i=0,j=0;i<NBOLT;++i)if(bolts[i].life&&diff(px,bolts[i].x)+diff(py,bolts[i].y)<38+r*4){
   bolts[i].kind=26+r*8;j=1;
  }
  if(j){charge=81;fx=12;fx_x=px;fx_y=py;sound(3);}return;
 }
 i=close_enemy(px,py,weapon==3?35:weapon==6?36:82,0);if(i==NFOE)return;
 d=aim(px,py,foe[i].x,foe[i].y);charge=70+weapon*3;
 if(weapon==1){
  n=0;for(j=0;j<2+r&&i<NFOE;++j){n|=1<<i;damage(i,p);i=close_enemy(foe[i].x,foe[i].y,38,n);}
 }else if(weapon==2||weapon==6||weapon==8){aux=weapon;ax=px;ay=py;aux_dir=d;aux_age=0;aux_hit=0;}
 else if(weapon==3)area(px,py,32+r*5,p);
 else if(weapon==4)fire(px,py,d,p+2,8,1);
 else if(weapon==5){fire(px,py,d,p,0,0);fire(px,py,next_dir[d],p,0,0);fire(px,py,prev_dir[d],p,0,0);}
 else if(weapon==7){
  j=close_enemy(foe[i].x,foe[i].y,44,1<<i);
  if(j<NFOE){foe[j].x=(foe[i].x+foe[j].x)>>1;foe[j].y=(foe[i].y+foe[j].y)>>1;damage(j,p);}
  damage(i,p);
 }
 sound(3);
}
#include "wingmates.h"
static void flight(void){
 if(intro){--intro;if(!intro)dirty=2;return;}
 if(fx)--fx;
 steer();spawn();enemies();if(state!=FLIGHT)return;
 projectiles();if(state!=FLIGHT)return;
 secondary();if(wing_mask)wing_update();salvage();
 if(stats[EF_PATCH]&&tick==0){if(++heal>=3){heal=0;if(hull<maxhull)++hull;}}
 if(!remaining&&!active())end_wave();
}
static void flight_art(void){
 u8 i,d,x,y;
 if(state!=FLIGHT||(route==2&&respawn)){end_objs();return;}
 if(!invuln||(tick&4)||dash){obj(px,py,dirsprite[facing],dirprop[facing]|(dash?0:S_PALETTE));}
 if(dash&&((tick&1)==0))obj(dec(px,8,6),py,8,0);
 if(decoy)obj(decoy_x,decoy_y,0,0);
 for(i=0;i<NBOLT;++i)if(bolts[i].life)obj(bolts[i].x,bolts[i].y,bolts[i].kind?8:14,0);
 for(i=0;i<NFOE;++i)if(foe[i].hp){
  x=foe[i].x;y=foe[i].y;d=foe[i].kind;
  if(d==4){
   d=bossStyle[sec()];if(d)d=28+d*4;else d=10;
   obj(x-4,y-4,d,0);obj(x+4,y-4,d+1,0);obj(x-4,y+4,d+2,0);obj(x+4,y+4,d+3,0);
  }
  else obj(x,y,d==0?6:d==1?7:d==2?8:6,d==3?S_PALETTE:0);
 }
 for(i=0;i<NSHOT;++i)if(rail[i].life)obj(rail[i].x,rail[i].y,(rail[i].dir&1)?5:4,rail[i].kind?0:S_PALETTE);
 for(i=0;i<NGEM;++i)if(gem[i].life&&(gem[i].life>40||(tick&4)))obj(gem[i].x,gem[i].y,7,S_PALETTE);
 if(wing_mask&&route!=2)wing_draw();
 if(fx)obj(fx_x,fx_y,8,S_PALETTE);if(aux)obj(ax,ay,aux==8?14:7,0);
 end_objs();
}
static void dock_input(void){
 u8 k,i,n,lim;
 if(!press)return;
 dirty=1;dockmsg=0;
 if(press&J_START){start_stage();return;}
 if(press&J_SELECT){tab=tab==3?0:tab+1;cursor=tab==2?weapon:0;return;}
 if(press&J_B){
  if(hull==maxhull)dockmsg=4;else if(scrap<4)dockmsg=2;else{scrap-=4;++hull;dockmsg=3;}return;
 }
 if(tab==3){
  if((press&J_A)&&!route&&stage<9){parcel=!parcel;sound(3);}
  return;
 }
 if(!tab&&(press&(J_LEFT|J_RIGHT))){
  if(press&J_RIGHT)family=family==FAMILY_COUNT-1?0:family+1;else family=family?family-1:FAMILY_COUNT-1;
  cursor=0;return;
 }
 lim=!tab?(family?5:8):tab==1?MOD_COUNT:HP_COUNT;
 if(press&J_DOWN)cursor=cursor==lim-1?0:cursor+1;
 if(press&J_UP)cursor=cursor?cursor-1:lim-1;
 if(!(press&J_A))return;
 if(tab==2){weapon=cursor;dockmsg=1;sound(3);return;}
 if(tab==1){
  if(claimed||ranks[cursor]>=3){dockmsg=4;return;}
  ++ranks[cursor];claimed=1;dockmsg=1;
  if(cursor<9)add_stat(modStat[cursor],1);
  if(cursor>16)weapon=cursor-16;
  sound(3);return;
 }
 k=family?(8+(family-1)*5+cursor):cursor;
 if(owned[k]){dockmsg=4;return;}if(scrap<stock[k].price){dockmsg=2;return;}
 scrap-=stock[k].price;owned[k]=1;wing_install(k);add_stat(stock[k].stat,stock[k].rank);dockmsg=1;sound(3);
 if(wing_link_purchase(stock[k].stat)){earn(5);dockmsg=9;}
 if(family){
  n=0;for(i=0;i<5;++i)n+=owned[8+(family-1)*5+i];
  if(n==2)add_stat(links[family-1][0],1);
  if(n==3)add_stat(links[family-1][1],1);
  if(n==5){complete[family-1]=1;add_stat(links[family-1][2],1);}
 }
}
#include "versus.h"
#include "collect_link.h"

#ifdef __GBA__
void gba_main(void){
#else
void main(void){
#endif
 u8 shown_hull=0, shown_shield=0;u16 shown_scrap=0;
 DISPLAY_OFF;
#ifndef __GBA__
 BGP_REG=0xe4;OBP0_REG=0xe4;OBP1_REG=0xd0;
 if(_cpu==CGB_TYPE){VBK_REG=1;fill_bkg_rect(0,0,32,32,0);VBK_REG=0;}
#endif
#ifdef __GBA__
 set_bkg_data(0,132,bg_art);set_sprite_data(0,55,sprite_art);
#else
 load_cart_art();
#endif
 NR52_REG=0x80;NR50_REG=0x55;NR51_REG=0x33;
 restore();card_read(0);card_read(1);collect_read();
#ifndef __GBA__
 add_SIO(serial_done);set_interrupts(VBL_IFLAG|SIO_IFLAG);
#endif
 SHOW_BKG;SHOW_SPRITES;scene(TITLE);draw();dirty=0;DISPLAY_ON;
 while(1){
  wait_vbl_done();
  ++tick;melody();
  keys=joypad();press=keys&~prev;prev=keys;
  if(score_trial){trial_step(frame_clock());}
  else if(collection_link){collect_link_step(frame_clock());}
  else if(link_role){vs_service(frame_clock());}
  else if(state==CARD_MENU||state==CARD_CONFIRM)card_step();
  else if(state==COLLECT_PORT)collect_port_step();
  else if(state==COLLECT_MENU)collect_step();
  else if(state==TITLE){
   if((press&J_DOWN)&&!route){collect_cursor=0;scene(COLLECT_MENU);}
   else if((press&J_UP)&&route!=2){card_selected=0;card_note=0;scene(CARD_MENU);}
   else if(press&J_A){route=route==2?0:route+1;dirty=1;}
   if((press&J_B)&&route!=2){ship=ship==2?0:ship+1;dirty=1;}
   if(state!=TITLE){}
   else if(press&J_START){if(route==2)scene(LINK_MENU);else new_run(0);}
   else if(press&J_SELECT){
    if(route==1){circuit=circuit==2?0:circuit+1;dirty=1;sound(2);}
    else if(!route){code_choice=unlocked;scene(CODE);}
   }
  }else if(state==LINK_MENU){
   if(press&(J_UP|J_DOWN)){trial_short^=1;dirty=1;}
   else if(press&J_START)trial_begin(frame_clock());
   else if(press&J_A)vs_enter(LINK_HOST);
   else if(press&J_B)vs_enter(LINK_JOIN);
   else if(press&J_SELECT)scene(TITLE);
  }else if(state==LINK_ERROR){
   if(press&J_START)scene(LINK_MENU);
  }else if(state==CODE){
   if((press&J_DOWN)&&code_choice<unlocked){++code_choice;dirty=1;}
   if((press&J_UP)&&code_choice){--code_choice;dirty=1;}
   if(press&J_A){route=0;new_run(code_choice);}
   else if(press&J_B)scene(TITLE);
  }else if(state==FLIGHT){
   if(press&J_START)scene(PAUSE);
   else flight();
  }else if(state==PAUSE){
   if(press&J_START)scene(FLIGHT);
   else if(press&J_B)scene(TITLE);
  }else if(state==DOCK)dock_input();
  else if(press&J_START)scene(TITLE);
  else if(state==LOST&&(press&J_A)){hull=maxhull;start_stage();}
  flight_art();
  if(dirty==2){
   /* LCD stays on. GBDK's tile copy waits for accessible VRAM. */
   draw();dirty=0;
  }else if(dirty||(state==FLIGHT&&(shown_hull!=hull||shown_scrap!=scrap||shown_shield!=(cooldown!=0)))){draw();dirty=0;}
  shown_hull=hull;shown_scrap=scrap;shown_shield=(cooldown!=0);
 }
}
