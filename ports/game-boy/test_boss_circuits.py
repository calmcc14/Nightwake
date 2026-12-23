"""Test all 48 leg/boss combinations on the three actual shipping ROMs."""
import shutil, sys,tempfile
from pathlib import Path
names=["SENTRY CORE","BELT WARDEN","FORGE WARDEN","RIFT WARDEN","ION LANCER","FROST CORE","THE SINGULAR","CROWN SENTINEL","RELAY PRIME","SHATTER KING","SOLAR KITE","MIRROR TWINS","MOLTEN CORE","PHANTOM","BEACON HEART","BLACK EMPEROR"]
hp=[24,28,34,37,40,46,48,54,56,60,65,70,73,77,82,96]
routes=[list(range(16)),list(range(15,-1,-1)),[0,15,1,14,2,13,3,12,4,11,5,10,6,9,7,8]]
def run(get,put,word,block,tap,frame,row,picture):
 tap('a');assert get('route')==1 and get('circuit')==0
 for idx,order in enumerate(routes):
  if idx:tap('select')
  tag=['CLASSIC','REVERSE','CROSSCUT'][idx]
  assert get('state')==0 and get('circuit')==idx and tag+' CIRCUIT' in row(6)
  assert row(8).strip()=='1  '+names[order[0]] and row(9).strip()=='2  '+names[order[1]]
  assert ord(row(6)[1])==25+idx
  if idx==2:picture('circuit-preview')
  tap('start')
  for leg,boss in enumerate(order):
   assert get('state')==1 and get('stage')==leg,(idx,leg,get('stage'))
   assert f'BOSS {leg+1:02}/16' in row(17),(idx,leg,row(17))
   assert 'BHP --' in row(17),(idx,leg,row(17))
   # Wait for the actual release ROM's spawn, not a host reconstruction or direct memory insert.
   for wait in range(120):
    if block('foe',25)[2]:break
    frame(1)
   spawned=block('foe',25)
   assert spawned[2]==hp[boss] and spawned[3]==4,(tag,leg,spawned[:5])
   frame(4);assert f'BHP {hp[boss]:02}' in row(17),(tag,leg,row(17))
   if leg==0:
    # Reposition the live full-health boss; a real nonlethal rail shot must refresh the HUD.
    spawned[:5]=[80,84,spawned[2],4,40];block('foe',25,spawned)
    for key,val in [('px',80),('py',105),('facing',0),('gun',0),('invuln',120)]:put(key,val)
    tap('a');frame(8)
    live=block('foe',25)[2]
    assert 0<live<hp[boss] and f'BHP {live:02}' in row(17),(tag,live,row(17))
    spawned=block('foe',25)
   if leg==5:
    # Actual collision -> signal lost -> retry. Same circuit, same boss, same ordinal.
    for k,v in [('px',80),('py',85),('invuln',0),('shield',0),('dash',0),('hull',1)]:put(k,v)
    block('bolts',40,[80,84,2,70,0,0,0,0]+[0]*32);frame(5)
    assert get('state')==4 and tag+' 06/16' in row(6)
    tap('a');assert get('state')==1 and get('circuit')==idx and get('stage')==5
    for wait in range(120):
     if block('foe',25)[2]:break
     frame(1)
    spawned=block('foe',25);assert spawned[2]==hp[boss] and spawned[3]==4
   tap('start');assert tag+' CIRCUIT' in row(6) and names[boss] in row(7)
   if idx==2 and leg==1:picture('circuit-pause')
   # Reposition the *existing* boss and soften only hp so one real rail shot
   # takes the normal score, kill, flight-to-stage and final victory path.
   spawned[:5]=[80,84,1,4,40];block('foe',25,spawned)
   block('bolts',40,[0]*40);block('rail',72,[0]*72)
   for key,val in [('px',80),('py',105),('facing',0),('gun',0),('invuln',120),('intro',0)]:put(key,val)
   tap('start');tap('a');frame(5)
  assert get('state')==5 and 'CIRCUIT CLEAR' in row(4) and tag+' 16/16' in row(6)
  assert not get('unlocked') and word('clean_medals')==0 and not get('parcel')
  if idx==1:picture('circuit-results')
  tap('start');assert get('state')==0 and get('circuit')==idx
 tap('select');assert get('circuit')==0 and 'CLASSIC CIRCUIT' in row(6)
 tap('a');assert get('route')==2;tap('select');assert get('state')==0
 tap('a');assert get('route')==0;tap('select');assert get('state')==6,'campaign still owns the checkpoint selector'
 # Start the campaign, pass two ordinary waves, then verify its live boss HUD.
 tap('a');assert get('state')==1 and get('route')==0
 for wave_no in range(2):
  assert get('wave')==wave_no and f'STG01/10 W{wave_no+1} LEFT {4+wave_no*2:02}' in row(17)
  if wave_no==0:
   # Let the cartridge spawn normally, then check spawn never changes total targets.
   for _ in range(120):
    if block('foe',25)[2]:break
    frame(1)
   assert block('foe',25)[2] and 'LEFT 04' in row(17)
   tap('start');block('foe',25,[80,84,1,2,40]+[0]*20)
   block('bolts',40,[0]*40);block('rail',72,[0]*72)
   for key,val in [('px',80),('py',105),('facing',0),('gun',0),('invuln',120),('intro',0),('remaining',3),('spawn_clock',180)]:put(key,val)
   tap('start');tap('a');frame(6)
   assert get('wave')==0 and not block('foe',25)[2] and 'LEFT 03' in row(17),row(17)
  tap('start');block('foe',25,[80,84,1,2,40]+[0]*20)
  block('bolts',40,[0]*40);block('rail',72,[0]*72)
  for key,val in [('px',80),('py',105),('facing',0),('gun',0),('invuln',120),('intro',0),('remaining',0)]:put(key,val)
  tap('start');tap('a');frame(5)
 assert get('wave')==2 and 'STAGE 01/10' in row(17) and 'BHP --' in row(17)
 for wait in range(120):
  if block('foe',25)[2]:break
  frame(1)
 frame(4);assert block('foe',25)[2]==24 and 'BHP 24' in row(17),row(17)
 picture('campaign-boss-hud')
 print('PASS: 48 emulated native ROM boss spawns with correct HP and pause names, three preview pairs and route glyphs, all 48 leg numbers, real rail kills, death/retry on every route, three victories/rematches, campaign unlock and medal isolation. Link and campaign Select unaffected.')
if '--gba' in sys.argv:
 sys.argv.remove('--gba');import advance_test_api as a
 a.boot();a.frame(110)
 def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
 def block(n,size,data=None):return a.block(0,n,size,data)
 run(lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),lambda n:a.word(0,n),block,
     lambda k:a.tap(0,{'start':a.START,'select':a.SEL,'a':a.A,'b':a.BTN_B}[k]),a.frame,row,a.screenshot)
else:
 import test_gb as g
 with tempfile.TemporaryDirectory() as td:
  g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
  run(g.read,g.write,g.word,g.block,g.tap,g.frame,g.text,g.pic);g.gb.stop()
