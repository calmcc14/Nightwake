"""Test cartridge entry, shop purchases, HUD/sprites and the hot path on real mGBA cores."""
from advance_test_api import *
boot();frame(110);tap(0,START);frame(50);assert r(0,'state')==1
w(0,'state',2);w(0,'stage',1)
for i,k in enumerate((6,28,83,84,85,86,87)):
 w(0,'tab',0);w(0,'family',0 if k<8 else 1+(k-8)//5);w(0,'cursor',k if k<8 else (k-8)%5)
 word(0,'scrap',999);tap(0,A)
 assert r(0,'wing_mask')==(2<<i)-1
tap(0,START);frame(35);assert r(0,'wing_mask')==127
w(0,'intro',0);w(0,'remaining',4);w(0,'invuln',0);w(0,'spawn_clock',180)
tap(0,UP|RIGHT,4)
oam=0x07000000
def u16(a):return readb(0,a)|(readb(0,a+1)<<8)
tiles=[u16(oam+i*8+4)&1023 for i in range(40) if not (u16(oam+i*8)&0x200)]
assert all(k in tiles for k in range(44,52)),tiles
assert u16(oam+4)&0xf000==0x1000
screenshot('wingmates')
w(0,'wing_clock',36);w(0,'px',80);w(0,'py',86);w(0,'gun',0)
block(0,'foe',25,[80,52,30,2,1]+[0]*20);block(0,'rail',72,[0]*72)
frame(7);assert sum(bool(i) for i in block(0,'rail',72)[3::8])==3
w(0,'cooldown',4);w(0,'dash',0);press(0,BTN_B);frame(6)
assert r(0,'dash') and r(0,'cooldown')>30
frame(100);press(0,0);assert r(0,'dash')==0 and r(0,'cooldown')==0
print('PASS: all seven purchases and native GBA OBJ tiles, diagonal player OBJ/palette, autonomous three-shot spread, buffered dash and no auto-repeat.')
