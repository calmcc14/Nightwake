"""Test identical official-input interactions in the compiled DMG, Color and GBA images.
Enemy and cooldown states are seeded for bounded, reproducible encounters."""
import shutil, sys, tempfile
from pathlib import Path

def run(get,put,word,block,tap,frame,row,picture):
 def clear(w=2):
  for k,v in [('wave',w),('remaining',0),('intro',0)]:put(k,v)
  for k,n in [('foe',25),('rail',72),('bolts',40),('gem',12)]:block(k,n,[0]*n)
  frame(7)
 def counter():
  for _ in range(3):tap('select')
  assert get('tab')==3 and 'FREIGHT DESK' in row(0)
 def leave():
  tap('start');frame(45)
  assert get('state')==1
 def strike():
  for k,v in [('px',80),('py',85),('intro',0),('invuln',0),('dash',0),('shield',0),('remaining',3),('spawn_clock',150)]:put(k,v)
  block('foe',25,[0]*25);block('bolts',40,[80,84,2,70,0,0,0,0]+[0]*32)
  frame(5)
 tap('start');frame(50);clear()
 assert get('stage')==1 and not get('parcel')
 counter();balance=word('scrap')
 assert 'A: LOAD FREE PARCEL' in row(9)
 tap('a');assert get('parcel')==1 and 'PARCEL ABOARD' in row(10)
 picture('freight-desk');tap('a');assert not get('parcel')
 tap('a');assert get('parcel') and word('scrap')==balance
 leave();assert ord(row(0)[10])==28
 tap('start');assert get('state')==3 and 'PARCEL ABOARD' in row(7)
 tap('start');clear(0);assert get('wave')==1 and get('parcel')
 put('intro',0);put('cooldown',90);tap('b');assert get('parcel') and get('dash')==0
 balance=word('scrap');clear()
 assert word('scrap')==balance+18+1+8+5 and not get('parcel')
 assert 'FREIGHT +8  CLEAN +5' in row(12)
 picture('freight-receipt');frame(20);assert word('scrap')==balance+32
 # Actual hull damage leaves shipment intact, even when the ace reward is lost.
 counter();tap('a');leave();strike();assert get('parcel') and not get('clean_flight')
 balance=word('scrap');clear();assert word('scrap')==balance+18+2+8 and 'FREIGHT DELIVERED +8' in row(12)
 # A later buffered dash counts when it FIRES. Early/rejected presses above did not.
 counter();tap('a');leave();put('cooldown',4);tap('b');assert get('cooldown')>16 and not get('parcel')
 assert ord(row(0)[10])!=28
 balance=word('scrap');clear();assert word('scrap')==balance+18+3+5 and not get('freight_paid')
 # A failed stage and subsequent retry never recreate a jettisoned manifest.
 counter();tap('a');leave();put('hull',1);strike();assert get('state')==4 and not get('parcel')
 tap('a');frame(50);assert get('state')==1 and not get('parcel');clear()
 counter();tap('a');leave();put('stage',8);word('scrap',994);clear()
 assert get('stage')==9 and word('scrap')==999
 counter();tap('a');assert not get('parcel') and 'NO FREIGHT OFFER' in row(8)
 leave();clear();assert get('state')==5 and word('scrap')==999
 tap('start');tap('a');tap('start');frame(40);assert get('route')==1 and not get('parcel') and not get('freight_paid')
 print('PASS: optional manifest; free load/unload; crate and pause; wave and blocked dash retain; clean stack +13; damage still pays +8 once; buffered real dash forfeits; death retry clears; last dock refuses; cap 999; gauntlet isolation.')

if '--gba' in sys.argv:
 sys.argv.remove('--gba');import advance_test_api as a
 a.boot();a.frame(110)
 def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
 run(lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),lambda n,v=None:a.word(0,n,v),lambda n,s,d:a.block(0,n,s,d),
     lambda k:a.tap(0,{'start':a.START,'select':a.SEL,'a':a.A,'b':a.BTN_B}[k]),a.frame,row,a.screenshot)
else:
 import test_gb as g
 with tempfile.TemporaryDirectory() as td:
  g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
  run(g.read,g.write,g.word,g.block,g.tap,g.frame,g.text,g.pic);g.gb.stop()
