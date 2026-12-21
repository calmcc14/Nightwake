"""Exercise the Wingmate Edition on its shipping GB/CGB ROM, never a native mock.
Controlled WRAM fixtures set up an affordable dock and deterministic encounters;
purchases, artwork, actions and the dash buffer execute on the emulated machine."""
import os,shutil,tempfile
from pathlib import Path
import test_gb as g
with tempfile.TemporaryDirectory() as td:
 g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run()
 read,write,block,frame,tap=g.read,g.write,g.block,g.frame,g.tap
 frame(130);tap('start');frame(45)
 assert read('state')==1
 write('state',2);write('stage',1)
 for idx,k in enumerate([6,28,83,84,85,86,87]):
    write('tab',0);write('family',0 if k<8 else 1+(k-8)//5)
    write('cursor',k if k<8 else (k-8)%5);g.word('scrap',999)
    tap('a')
    assert read('wing_mask')==(2<<idx)-1
 tap('start');frame(50)
 assert read('wing_mask')==127 and read('state')==1
 write('intro',0);write('invuln',80);write('remaining',5);write('spawn_clock',220)
 def fixed():
    write('px',80);write('py',86);write('invuln',100);write('spawn_clock',220)
    block('foe',25,[0]*25);block('bolts',40,[0]*40);block('rail',72,[0]*72)
    block('gem',12,[0]*12);write('remaining',5);write('intro',0)
 def to_clock(wanted):
    for _ in range(12):
        if read('wing_clock')==wanted:return
        frame()
    raise AssertionError(('clock',wanted,read('wing_clock')))
 fixed();write('wing_clock',90);write('hull',1);to_clock(97)
 assert read('hull')==2,'suture repair'
 # Outside the hull's periodic blade radius, inside the worker's own radius.
 fixed();write('wing_clock',4);block('foe',5,[56,80,12,2,2]);to_clock(9)
 assert block('foe',5)[2]==9,'worker close cut'
 fixed();write('wing_clock',19);write('gun',15);to_clock(23)
 assert read('gun')<=2,'escort cooldown'
 fixed();write('wing_clock',189);write('shield',0);to_clock(193)
 assert read('shield')>=43,'guardian shield'
 fixed();write('wing_clock',62);block('gem',3,[117,86,100]);to_clock(66)
 assert block('gem',3)[0]<117,'survey pulls beyond unassisted pickup range'
 fixed();write('wing_clock',36);block('foe',5,[80,55,18,2,1]);to_clock(42)
 assert sum(bool(x) for x in block('rail',72)[3::8])==3,'queen fires three rails'
 fixed();write('wing_mask',1);write('hull',1)
 for _ in range(3):
    write('tick',254);frame(6)
 write('wing_mask',127)
 assert read('hull')==2,'patch field repair'
 # Diagonal bow attitude and all individual wing silhouettes reach OAM.
 fixed();write('invuln',0);tap('up',2)
 g.gb.button_press('right');g.gb.button_press('up');frame(5)
 g.gb.button_release('right');g.gb.button_release('up');frame(4)
 assert read('facing')==4
 oam=list(g.gb.memory[0xfe00:0xfea0])
 tiles=[oam[i+2] for i in range(0,len(oam),4) if 0<oam[i]<160]
 assert all(i in tiles for i in range(44,52)),tiles
 assert oam[3]&0x11==0x11,'CGB and DMG friendly sprite palette selectors'
 g.pic('wingmates')
 # Fresh B pressed just before recovery is not lost; keeping it held does not chain.
 write('cooldown',4);write('dash',0);g.gb.button_press('b')
 for _ in range(18):
    frame()
    if read('dash'):break
 assert read('dash')>0 and read('cooldown')>30
 frame(150);assert read('cooldown')==0 and read('dash')==0
 assert g.gb.memory[0x9800+9]==30,'ready lamp tracks expiry, not cooldown/12'
 g.gb.button_release('b');frame(3)
 tap('start');tap('b');tap('start');assert read('wing_mask')==0
 g.gb.stop()
 print('PASS: seven real Exchange purchases, seven wing behaviors and sprites, diagonal bow, palette selectors, buffered dash/no held auto-repeat, HUD ready lamp, new-run reset.')
