/* A wingmate belongs to a purchased item, never to the cabin save or VS.
   Fixed wings are deliberately staggered vertically for DMG's scanline limit. */
static const u8 wing_items[7]={6,28,83,84,85,86,87};
static const s8 wing_x[7]={-11,11,-15,16,-9,10,0};
static const s8 wing_y[7]={9,6,-4,-8,-12,-16,15};
static void wing_install(u8 item){
 u8 i;for(i=0;i<7;++i)if(wing_items[i]==item){wing_mask|=(1u<<i);break;}
}
static u8 wing_pos(u8 p,s8 d,u8 lo,u8 hi){return d<0?dec(p,(u8)-d,lo):inc(p,(u8)d,hi);}
static void wing_draw(void){
 u8 i;for(i=0;i<7;++i)if(wing_mask&(1u<<i))
  obj(wing_pos(px,wing_x[i],5,154),wing_pos(py,wing_y[i],14,124),44+i,S_PALETTE);
}
static void wing_update(void){
 u8 i,j,x,y,d;
 ++wing_clock;
 /* PATCH uses the existing flight maintenance clock, not a duplicate heal. */
 if((wing_mask&2)&&wing_clock==96&&hull<maxhull){++hull;}
 if((wing_mask&4)&&(wing_clock&31)==7){
  x=wing_pos(px,wing_x[2],5,154);y=wing_pos(py,wing_y[2],14,124);
  i=close_enemy(x,y,24,0);if(i<NFOE){fx=7;fx_x=foe[i].x;fx_y=foe[i].y;damage(i,3);}
 }
 if((wing_mask&8)&&(wing_clock&63)==22&&gun>2){gun=2;}
 if((wing_mask&16)&&wing_clock==192&&shield<45){shield=45;}
 if((wing_mask&32)&&(wing_clock&3)==1){
  for(j=0;j<NGEM;++j)if(gem[j].life&&diff(gem[j].x,px)+diff(gem[j].y,py)<64){
   if(gem[j].x<px)gem[j].x=inc(gem[j].x,2,px);else if(gem[j].x>px)gem[j].x=dec(gem[j].x,2,px);
   if(gem[j].y<py)gem[j].y=inc(gem[j].y,2,py);else if(gem[j].y>py)gem[j].y=dec(gem[j].y,2,py);
  }
 }
 if((wing_mask&64)&&(wing_clock&63)==40){
  x=px;y=wing_pos(py,wing_y[6],14,124);i=close_enemy(x,y,80,0);
  if(i<NFOE){d=aim(x,y,foe[i].x,foe[i].y);fire(x,y,d,2,0,0);fire(x,y,next_dir[d],1,0,0);fire(x,y,prev_dir[d],1,0,0);}
 }
}
