/* Test harness, not cartridge code. Pair two mGBA CPUs with a multiplayer
 * serial cable driver; no game state is shared between the two consoles. */
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <mgba/core/core.h>
#include <mgba/core/timing.h>
#include <mgba/gba/core.h>
#include <mgba/internal/gba/gba.h>
#include <mgba/internal/gba/io.h>

struct CablePort{struct GBASIODriver d;unsigned id;bool active;};
static struct CablePort ports[2];
static struct mCore *core[2];
static color_t screen[2][240*160];
static bool cable=true,pending;
static uint16_t data[2];
static uint64_t due,deadline;
static uint16_t chip_status(unsigned i){
 return (i?4:0)|(cable&&ports[0].active&&ports[1].active?8:0)|(i<<4)|(pending?0x80:0);
}
static void status(void){
 for(unsigned i=0;i<2;i++)if(ports[i].active)
  ports[i].d.p->siocnt=(ports[i].d.p->siocnt&0x6003)|chip_status(i);
}
static bool attached(struct GBASIODriver* d){
 ((struct CablePort*)d)->active=true;status();return true;
}
static bool detached(struct GBASIODriver* d){
 ((struct CablePort*)d)->active=false;pending=false;status();return true;
}
static uint16_t out(struct GBASIODriver* d,uint32_t addr,uint16_t value){
 unsigned i=((struct CablePort*)d)->id;
 if(addr!=REG_SIOCNT)return value;
 if(!i&&(value&0x80)&&cable&&ports[1].active&&!pending){
  for(unsigned n=0;n<2;n++)data[n]=ports[n].d.p->p->memory.io[REG_SIOMLT_SEND>>1];
  due=mTimingGlobalTime(core[0]->timing)+GBASIOCyclesPerTransfer[value&3][1];pending=true;status();
 }
 return (value&0x6003)|chip_status(i);
}
static void complete(void){
 pending=false;status();
 for(unsigned n=0;n<2;n++){
  struct GBA* g=ports[n].d.p->p;
  g->memory.io[REG_SIOMULTI0>>1]=data[0];g->memory.io[REG_SIOMULTI1>>1]=data[1];
  g->memory.io[REG_SIOMULTI2>>1]=g->memory.io[REG_SIOMULTI3>>1]=0xffff;
  if(g->sio.siocnt&0x4000)GBARaiseIRQ(g,GBA_IRQ_SIO,0);
 }
}
int boot_advance(const char* path){
 for(unsigned i=0;i<2;i++){
  core[i]=GBACoreCreate();if(!core[i]||!core[i]->init(core[i]))return 0;
  mCoreInitConfig(core[i],NULL);
  core[i]->opts.skipBios=true;
  core[i]->setVideoBuffer(core[i],screen[i],240);
  if(!mCoreLoadFile(core[i],path))return 0;
  core[i]->reset(core[i]);
  ports[i].id=i;ports[i].d.load=attached;ports[i].d.unload=detached;ports[i].d.writeRegister=out;
  GBASIOSetDriver(&((struct GBA*)core[i]->board)->sio,&ports[i].d,SIO_MULTI);
 }
 return 1;
}
void advance_pair(unsigned frames){
 deadline+=(uint64_t)280896*frames;
 uint64_t a[2];
 for(;;){
  for(unsigned i=0;i<2;i++)a[i]=mTimingGlobalTime(core[i]->timing);
  if(pending&&a[0]>=due&&a[1]>=due)complete();
  if(a[0]>=deadline&&a[1]>=deadline)break;
  unsigned i=a[1]<a[0];core[i]->runLoop(core[i]);
 }
}
void wire(int connected){cable=connected;if(!cable)pending=false;status();}
void press(unsigned i,unsigned keys){core[i]->setKeys(core[i],keys);}
uint8_t rb(unsigned i,uint32_t addr){return core[i]->rawRead8(core[i],addr,0);}
void wb(unsigned i,uint32_t addr,uint8_t value){core[i]->rawWrite8(core[i],addr,0,value);}
uint32_t read_save(unsigned i,unsigned offset){return core[i]->busRead8(core[i],0x0e000000+offset);}
void restart(unsigned i){
 core[i]->reset(core[i]);status();deadline=0;
}
uint32_t* video(unsigned i){return screen[i];}
