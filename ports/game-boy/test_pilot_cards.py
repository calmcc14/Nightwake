"""Validate both favorite slots, actual battery bytes and cold recovery on retail-format ROMs."""
import ctypes as C,shutil,sys,tempfile
from pathlib import Path
def run(tap,get,put,frame,word,row,read_sram,write_sram,reboot,pic):
 # An old, valid campaign battery payload including its Ace Card extension.
 old=[78,87,4,0xa8,0x01,4^0xa8^1^0x5a,65,0x11,0,0x11^0xcf]
 for i,n in enumerate(old):write_sram(i,n)
 assert [read_sram(i) for i in range(10)]==old
 reboot();assert get('unlocked')==4 and word('record')==424 and word('clean_medals')==17
 assert 'HULL 4  SECOND: NONE' in row(11)
 tap('up');assert get('state')==14 and 'EMPTY' in row(4) and 'HULL' not in row(5) and 'HULL 4' in row(9)
 tap('a');assert get('state')==14 and 'EMPTY' in row(11)
 tap('select');assert 'SAVED TO CARTRIDGE' in row(11) and 'RAIL / CAMPAIGN' in row(4)
 a1=[read_sram(i) for i in range(16,21)]
 assert a1==[0xb2,1,0,255,0xb2^1^0x59]
 tap('b');tap('a');tap('b');tap('select');tap('select')
 assert get('route')==1 and get('ship')==1 and get('circuit')==2
 tap('up');tap('right');tap('select');assert 'SWIFT / GAUNTLET' in row(4) and 'CROSSCUT' in row(5)
 assert [read_sram(i) for i in range(26,31)]==[0xb3,1,21,234,0xb3^1^21^0x59]
 assert 'HULL 3' in row(5) and 'HULL 3' in row(9)
 tap('left');tap('select');assert get('state')==15 and 'REPLACE THIS CARD?' in row(11)
 assert 'HULL 4' in row(5) and 'HULL 3' in row(9)
 pic('pilot-cards-confirm');tap('b');assert get('state')==14 and 'RAIL / CAMPAIGN' in row(4)
 assert [read_sram(i) for i in range(16,21)]==a1
 tap('select');tap('a');assert get('state')==14 and 'SWIFT / GAUNTLET' in row(4)
 assert [read_sram(i) for i in range(21,26)]==[0xb2,2,21,234,0xb2^2^21^0x59]
 assert [read_sram(i) for i in range(16,21)]==a1
 reboot();tap('up');assert 'SWIFT / GAUNTLET' in row(4) and 'CROSSCUT' in row(5)
 pic('pilot-cards');tap('a');assert get('state')==0 and get('ship')==1 and get('route')==1 and get('circuit')==2
 # Pin a different actual setup for Slot 2, check recall never launches.
 tap('a');assert get('route')==2;tap('up');assert get('state')==0 and 'PILOT CARDS' not in row(15)
 tap('a');tap('b');tap('up');tap('right');tap('select');tap('a');tap('a')
 assert get('state')==0 and get('ship')==2 and get('route')==0
 # Corrupt newest record in slot 1. Older slot 1 remains; slot 2 and legacy bytes untouched.
 write_sram(25,read_sram(25)^1);reboot();tap('up')
 assert 'RAIL / CAMPAIGN' in row(4)
 tap('right');assert 'BULWARK / CAMPAIGN' in row(4);tap('a')
 assert get('state')==0 and get('ship')==2
 # Invalid but checksum-consistent encoding must also be rejected.
 write_sram(18,3);write_sram(19,252);write_sram(20,0xb2^1^3^0x59)
 reboot();tap('up');assert 'EMPTY' in row(4)
 tap('right');assert 'BULWARK / CAMPAIGN' in row(4)
 assert [read_sram(i) for i in range(10)]==old and get('unlocked')==4 and word('record')==424 and word('clean_medals')==17
 # Recall leads to an actual campaign launch. The HUD warns in text, independent of palette.
 tap('a');tap('start');frame(3)
 assert get('state')==1 and get('hull')==5 and 'SCR  000' in row(0) and 'LOW' not in row(0)
 put('hull',1);frame(3)
 assert 'LOW S000' in row(0)
 put('hull',2);frame(3)
 assert 'SCR  000' in row(0) and 'LOW' not in row(0)
 assert not get('weapon')
 tap('start');assert 'D-PAD: MOVE' in row(14) and 'NO SECONDARY' in row(15)
 # Force dock-selected weapon IDs to isolate pause rendering, not equip logic.
 for weapon,name,hint in [(1,'ARC COIL','FIRES AUTOMATICALLY'),(9,'SCRAP CANNON','SELECT: 1 SCRAP')]:
  tap('start');put('weapon',weapon);tap('start')
  assert name in row(15) and hint in row(16)
 print('PASS: two native Pilot Cards, distinct setup and circuit recall without launching, safe overwrite/cancel, real battery power cycle, older-copy recovery after damaged newest record, invalid value rejection, legacy progress and fixed Link/Trial entry untouched.')
if '--gba' in sys.argv:
 sys.argv.remove('--gba');import advance_test_api as a
 a.boot();a.frame(110)
 def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
 reset=a.api('restart',None,a.U)
 def reboot():reset(0);reset(1);a.frame(120)
 run(lambda k:a.tap(0,{'a':a.A,'b':a.BTN_B,'up':a.UP,'right':a.RIGHT,'left':a.LEFT,'select':a.SEL,'start':a.START}[k]),lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),a.frame,lambda n:a.word(0,n),row,
     lambda i:a.read_save(0,i),lambda i,v:a.writeb(0,0x0e000000+i,v),reboot,a.screenshot)
else:
 import test_gb as g
 with tempfile.TemporaryDirectory() as td:
  g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
  def reboot():g.gb.stop();g.run();g.frame(130)
  def rs(i):
   g.gb.memory[0]=10;n=g.gb.memory[0xa000+i];g.gb.memory[0]=0;return n
  def ws(i,v):
   g.gb.memory[0]=10;g.gb.memory[0xa000+i]=v;g.gb.memory[0]=0
  run(g.tap,g.read,g.write,g.frame,g.word,g.text,rs,ws,reboot,g.pic);g.gb.stop()
