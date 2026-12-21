#include "platform.h"
typedef struct {uint16_t a,b,c,d;} Obj;
static Obj sprite[40];
static uint8_t props[40], tile[40];
uint16_t gba_frame;
#define BG_MAP ((volatile uint16_t*)0x0600f800)
#define BGPAL ((volatile uint16_t*)0x05000000)
#define OBJPAL ((volatile uint16_t*)0x05000200)
static const uint8_t spread[16]={0,1,16,17,0,1,16,17,0,1,16,17,0,1,16,17};
static void install(volatile uint16_t* dst,uint8_t count,const uint8_t* src){
 unsigned n=(unsigned)count*8;
 while(n--){
  unsigned a=*src++, b=*src++, j;
  for(j=0;j<2;j++){
   unsigned d=0, k;
   for(k=0;k<4;k++){
    d|=(((a&128)>>7)|((b&128)>>6))<<(4*k);
    a<<=1;b<<=1;
   }
   *dst++=d;
  }
 }
}
/* BG0 uses native GBA tile hardware. The arena sits within a themed status
   frame so the original zone geometry is preserved on the wider display. */
static void frame_tiles(void){
 volatile uint16_t* dest=(volatile uint16_t*)0x06001200;
 unsigned x,y,id;
 for(id=0;id<6;id++)for(y=0;y<8;y++)for(x=0;x<2;x++){
  uint16_t d=0;unsigned i;
  for(i=0;i<4;i++){
   unsigned p=x*4+i, c=0;
   if(id==0)c=((p+y)&7)==0?5:4;
   if(id==1||id==2)c=(p==(id==1?7:0))?7:(p==(id==1?5:2))?6:4;
   if(id==3||id==4)c=(y==(id==3?7:0))?7:(y==(id==3?5:2))?6:4;
   if(id==5)c=(p==y||p==7-y)?7:4;
   d|=c<<(i*4);
  }
  *dest++=d;
 }
 for(y=0;y<32;y++)for(x=0;x<32;x++){
  id=144;
  if(x==4)id=145;
  if(x==25)id=146;
  if(x>=5&&x<=24)id=y==0?147:y==19?148:32;
  if((x==1||x==28)&&(y==2||y==17))id=149;
  BG_MAP[y*32+x]=id;
 }
}
void set_bkg_data(uint8_t first,uint8_t count,const uint8_t* src){
 volatile Obj* oam=(volatile Obj*)0x07000000;
 unsigned i;
 HW16(0x04000008)=31<<8;
 HW16(0x04000082)=2;
 HW16(0x04000088)=0x200;
 HW16(0x04000204)=0; /* conservative SRAM wait state */
 for(i=0;i<128;i++)oam[i].a=0x0200;
 for(i=0;i<40;i++)sprite[i].a=0x0200;
 install((volatile uint16_t*)0x06000000+(unsigned)first*16,count,src);
 frame_tiles();
}
void set_sprite_data(uint8_t first,uint8_t count,const uint8_t* src){install((volatile uint16_t*)0x06010000+(unsigned)first*16,count,src);}
void set_bkg_tiles(uint8_t x,uint8_t y,uint8_t w,uint8_t h,const uint8_t* src){
 unsigned l,i;for(l=0;l<h;l++)for(i=0;i<w;i++)BG_MAP[(unsigned)(y+l+1)*32+x+i+5]=*src++;
}
void gba_palette(const uint16_t* b,const uint16_t* o0,const uint16_t* o1){
 for(unsigned i=0;i<4;i++){BGPAL[i]=b[i];OBJPAL[i]=o0[i];OBJPAL[16+i]=o1[i];}
 BGPAL[4]=0x1883;BGPAL[5]=0x2d48;BGPAL[6]=b[1];BGPAL[7]=b[2];
}
void set_sprite_tile(uint8_t i,uint8_t t){tile[i]=t;}
void set_sprite_prop(uint8_t i,uint8_t p){props[i]=p;}
void move_sprite(uint8_t i,uint8_t x,uint8_t y){
 if(!x&&!y){sprite[i].a=0x0200;return;}
 sprite[i].a=y-8;
 sprite[i].b=(x+32)|((props[i]&S_FLIPX)?0x1000:0);
 sprite[i].c=tile[i]|((props[i]&S_PALETTE)?0x1000:0);
}
void wait_vbl_done(void){
 volatile uint32_t* o=(volatile uint32_t*)0x07000000;
 while(VCOUNT>=160){}while(VCOUNT<160){}
 ++gba_frame;
 for(unsigned i=0;i<40;i++){
  o[i*2]=((uint32_t)sprite[i].b<<16)|sprite[i].a;
  o[i*2+1]=sprite[i].c;
 }
}
uint8_t joypad(void){unsigned k=(~HW16(0x04000130))&255;return (k>>4)|((k&15)<<4);}
void* memset(void* p,int c,size_t n){unsigned char*a=p;while(n--)*a++=c;return p;}
void* memcpy(void* p,const void* q,size_t n){unsigned char*a=p;const unsigned char*b=q;while(n--)*a++=*b++;return p;}
size_t strlen(const char*s){const char*b=s;while(*s)++s;return s-b;}
