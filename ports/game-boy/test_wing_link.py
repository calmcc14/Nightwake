"""Test the common Wing Link shop path on real cartridge ROMs (deterministic encounters)."""
import re,shutil,sys,tempfile
from pathlib import Path
goods=[(name,stat,int(cost)) for name,stat,cost in re.findall(r'\{"([^"]+)",(EF_\w+),(\d+),\d+\}',Path(__file__).with_name('items.h').read_text())]
pairs=[['EF_POWER','EF_RATE'],['EF_SPEED','EF_RECOVERY'],['EF_HULL','EF_SHIELD']]
def run(get,put,word,block,tap,frame,row,picture):
 def dock():
  put('intro',0);put('wave',2);put('remaining',0)
  for key,n in [('foe',25),('gem',12),('rail',72),('bolts',40)]:block(key,n,[0]*n)
  frame(8);assert get('state')==2
 def select(k):
  put('tab',0);put('family',0 if k<8 else 1+(k-8)//5);put('cursor',k if k<8 else (k-8)%5)
 def purchase(k):
  select(k);tap('a')
 for seat,(a,b) in enumerate(pairs):
  if seat:tap('b')
  for reverse in [False,True]:
   tap('start');frame(50);assert get('state')==1 and get('ship')==seat and get('winglink')==0
   dock();assert '0/2 +5' in row(10)
   # A free module of a required category, and an actual repair, never qualify.
   word('scrap',100);put('tab',1);put('cursor',[2,6,8][seat]);tap('a')
   assert get('claimed') and not get('winglink') and word('scrap')==100
   put('hull',1);tap('b');assert word('scrap')==96 and not get('winglink')
   first,second=(b,a) if reverse else (a,b)
   f=[i for i,g in enumerate(goods) if g[1]==first]
   s=[i for i,g in enumerate(goods) if g[1]==second]
   assert len(f)>=2 and s
   word('scrap',0);purchase(f[0]);assert not get('winglink') and get('dockmsg')==2
   word('scrap',140);original=word('scrap')
   purchase(f[0]);line=row(10);assert '1/2 +5' in line and get('winglink')==(2 if reverse else 1) and word('scrap')==original-goods[f[0]][2],line
   once=word('scrap');purchase(f[0]);assert word('scrap')==once and get('dockmsg')==4
   purchase(f[1]);assert '1/2 +5' in row(10) and word('scrap')==once-goods[f[1]][2]
   before=word('scrap');purchase(s[0])
   assert get('winglink')==3 and '2/2 OK' in row(10) and row(12).strip()=='WING LINK +5 SCRAP'
   assert word('scrap')==before-goods[s[0]][2]+5
   if not reverse and seat==0:picture('wing-link-receipt')
   # Another qualifying *new* fitting still costs full price after activation.
   before=word('scrap');purchase(s[1]);assert word('scrap')==before-goods[s[1]][2] and get('dockmsg')==1
   tap('start');frame(40);assert get('winglink')==3
   put('hull',1);put('invuln',0);put('shield',0);put('dash',0);put('intro',0)
   put('px',80);put('py',85);put('remaining',4);put('spawn_clock',200)
   block('bolts',40,[80,84,2,70,0,0,0,0]+[0]*32);frame(6)
   assert get('state')==4
   tap('a');frame(40);assert get('winglink')==3 and get('state')==1
   tap('start');tap('b');assert get('state')==0
 print('PASS: all three ship rebates in either order, paid keys versus grant/repair/duplicate/failed purchase, one +5 receipt, source prices unchanged, fresh loadout reset and stage-retry retention.')
if '--gba' in sys.argv:
 sys.argv.remove('--gba');import advance_test_api as a
 a.boot();a.frame(110)
 def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
 run(lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),lambda n,v=None:a.word(0,n,v),lambda n,s,d:a.block(0,n,s,d),lambda k:a.tap(0,{'start':a.START,'b':a.BTN_B,'a':a.A}[k]),a.frame,row,a.screenshot)
else:
 import test_gb as g
 with tempfile.TemporaryDirectory() as td:
  g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
  run(g.read,g.write,g.word,g.block,g.tap,g.frame,g.text,g.pic);g.gb.stop()
