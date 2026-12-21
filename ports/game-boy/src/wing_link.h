/* One shared rebate per fresh loadout. A successful paid item can
 * complete only one side; modules, already-owned goods and repairs never count. */
static const u8 wing_left[3]={EF_POWER,EF_SPEED,EF_HULL};
static const u8 wing_right[3]={EF_RATE,EF_RECOVERY,EF_SHIELD};
static const char *const wing_pair[3]={"LINK PWR RATE 0/2 +5","LINK SPD DASH 0/2 +5","LINK HUL SHLD 0/2 +5"};
static u8 wing_link_purchase(u8 stat){
 if(winglink==3)return 0;
 if(stat==wing_left[ship])winglink|=1;
 if(stat==wing_right[ship])winglink|=2;
 return winglink==3;
}
/* Exactly 20 tiles: fits the smallest native panel without scrolling. */
static void wing_line(u8 *dst){
 u8 i;const char *t=wing_pair[ship];
 for(i=0;i<20;++i)dst[i]=t[i];
 if(winglink&1)dst[4]='+';
 if(winglink&2)dst[8]='+';
 dst[14]='0'+((winglink&1)!=0)+((winglink&2)!=0);
 if(winglink==3){dst[18]='O';dst[19]='K';}
}
