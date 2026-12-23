"""Run the native 60-second offline race using real emulator frames, not a mocked clock."""
import shutil,sys,tempfile
from pathlib import Path
def run(get,put,word,block,tap,frame,row,picture):
 # Seed already earned campaign progress in memory. The trial must never touch it.
 word('record',987);put('unlocked',4);word('clean_medals',11)
 tap('a');tap('a');assert get('route')==2 and 'SOLO TRIAL' in row(8)
 tap('start');assert get('state')==7 and 'SOLO TRIAL' in row(12) and 'SOLO BEST ----' in row(16) and 'LINK: 60 SEC RACE' in row(5) and 'SOLO: 60 SEC' in row(6)
 tap('start');assert get('state')==1 and get('score_trial')==1 and get('link_role')==0 and get('seconds')==60
 assert 'DASH RDY' in row(17) and 'RIVAL' not in row(0) and 'BEST' in row(0)
 # Real weapon scoring against a repositioned encounter, never inject score.
 block('foe',25,[80,84,1,2,0]+[0]*20);put('px',80);put('py',105);put('facing',0);put('gun',0)
 tap('a');frame(7);assert word('score')==20,('scoring',word('score'))
 # Unlike an actual cable race an unrelated (stale) peer score cannot change pressure.
 word('peer_score',500);frame(66);assert get('handicap')==0 and 57<=get('seconds')<=59
 picture('score-trial-flight')
 # A lethal collision starts the normal two-second respawn; verify Pause freezes BOTH timers.
 for n,v in [('px',80),('py',85),('hull',1),('invuln',0),('shield',0),('dash',0)]:put(n,v)
 block('bolts',40,[80,84,2,70,0,0,0,0]+[0]*32);frame(8)
 assert get('respawn') and word('score')==20
 tap('start');sec=get('seconds');assert get('state')==3
 frame(250);assert get('seconds')==sec and get('respawn') and get('link_role')==0
 tap('start');frame(32);assert get('state')==1 and get('respawn')
 frame(130);assert not get('respawn') and get('hull')>0 and word('score')==20
 # Spend all remaining real frames. Timer continues to count during respawns.
 prev=get('seconds');assert prev>50
 frame((prev-1)*60);assert get('state')==1 and get('seconds') in (1,2),(get('state'),get('seconds'))
 frame(124);assert get('state')==13 and not get('seconds') and word('trial_best')==20
 assert 'NEW SESSION BEST' in row(5) and '0020' in row(8) and 'SESSION BEST 0020' in row(10) and 'FIRST SESSION BEST' in row(11)
 picture('score-trial-results')
 assert get('unlocked')==4 and word('clean_medals')==11 and word('record')==987
 tap('a');assert get('state')==1 and word('score')==0 and word('trial_best')==20
 # The first attempt above ran the full timer and scored a real hit.
 # Seed final scores and the last second to exercise both result comparisons.

 for score,hint in [(20,'MATCHED BEST'),(5,'0015 BEHIND BEST')]:
  word('score',score);put('seconds',1);frame(125)
  assert get('state')==13 and not get('trial_record') and word('trial_best')==20
  assert hint in row(11)
  tap('a');assert get('state')==1 and word('score')==0

 # Completing a better score uses the previous record, not its new value.
 word('score',35);put('seconds',1);frame(125)
 assert get('state')==13 and get('trial_record') and word('trial_best')==35
 assert '0015 ABOVE OLD BEST' in row(11),row(11)
 # Exercise a higher record after a normal real-time first attempt; return to
 # the original record for the existing rest of the isolation fixtures.
 word('trial_best',20);tap('a')
 # Guard restart from Pause with elapsed time, an active respawn and run score.
 frame(150);assert get('seconds')<60
 for n,v in [('px',80),('py',85),('hull',1),('invuln',0),('shield',0),('dash',0)]:put(n,v)
 word('score',15)
 block('bolts',40,[80,84,2,70,0,0,0,0]+[0]*32);frame(8)
 assert get('respawn')
 tap('start');assert get('state')==3 and 'A: RESTART TRIAL' in row(10)
 sec=get('seconds')
 tap('a');assert get('state')==3 and 'CONFIRM RESTART' in row(6)
 frame(180);assert get('seconds')==sec and get('respawn') and word('score')==15
 tap('b');assert get('state')==3 and 'A: RESTART TRIAL' in row(10)
 tap('a');tap('start');assert get('state')==3 and 'A: RESTART TRIAL' in row(10)
 tap('a');tap('a');assert get('state')==1 and get('seconds')==60 and not get('respawn')
 assert word('score')==0 and word('trial_best')==20 and not get('link_role')
 assert get('unlocked')==4 and word('clean_medals')==11 and word('record')==987
 # Real B input spends the ready dash; the HUD restores it only after recovery.
 assert row(17)[8:16]=='DASH RDY' and row(17)[16:19]=='HP '
 tap('b');assert get('cooldown')>0 and row(17)[8:16]=='DASH ---'
 for _ in range(240):
  if not get('cooldown'):break
  frame(1)
 frame(3)  # Allow the cartridge to finish the VRAM transfer.
 assert not get('cooldown') and not get('respawn') and row(17)[8:16]=='DASH RDY',(get('cooldown'),get('respawn'),row(17))
 tap('start');tap('b');assert get('state')==7 and not get('score_trial') and not get('link_role') and word('trial_best')==20
 assert 'SOLO BEST 0020' in row(16)
 # D-pad selects the independently scored 30-second Sprint without changing standard.
 tap('up');assert get('trial_short')==1 and '30S SPRINT' in row(12) and '30S BEST ----' in row(16) and 'LINK: 60 SEC RACE' in row(5) and 'SOLO: 30 SEC' in row(6)
 tap('start');assert get('state')==1 and get('seconds')==30 and get('score_trial') and not get('link_role')
 assert word('trial_best')==20 and word('sprint_best')==0 and 'BEST  0000' in row(0)
 block('foe',25,[80,84,1,1,0]+[0]*20);put('px',80);put('py',105);put('facing',0);put('gun',0)
 tap('a');frame(7);assert word('score')==15
 tap('start');assert 'SOLO SCORE SPRINT' in row(6);sec=get('seconds');frame(180);assert get('seconds')==sec
 tap('a');tap('a');assert get('state')==1 and get('seconds')==30 and word('score')==0
 block('foe',25,[80,84,1,1,0]+[0]*20);put('px',80);put('py',105);put('facing',0);put('gun',0)
 tap('a');frame(7);assert word('score')==15
 frame(30*60+125);assert get('state')==13 and word('sprint_best')==15 and word('trial_best')==20
 assert 'SCORE SPRINT' in row(3) and 'NEW SESSION BEST' in row(5) and 'FIRST SESSION BEST' in row(11)
 tap('a');word('score',30);put('seconds',1);frame(125);assert word('sprint_best')==30 and word('trial_best')==20 and '0015 ABOVE OLD BEST' in row(11)
 tap('start');assert get('state')==7 and '30S BEST 0030' in row(16)
 # Host/Join always retain the standard 60 second contest, even with Sprint selected.
 tap('a');assert get('state')==8 and get('link_role')==1 and get('seconds')==60
 tap('b');assert get('state')==7
 tap('down');assert not get('trial_short') and 'SOLO BEST 0020' in row(16)
 tap('a');assert get('state')==8 and get('link_role')==1,'Host is still a real cable handshake'
 tap('b');assert get('state')==7
 tap('b');assert get('state')==8 and get('link_role')==2,'Join still waits for a real peer'
 tap('b');tap('select');tap('a');assert get('state')==0 and get('route')==0
 print('PASS: real-time solo trial: 60 seconds of emulator VBlanks, actual rail points, no rival/serial/pressure, pause freezes countdown and respawn, scored results and session best, pause restart clears score/respawn without touching progress, rematch, clean abort, campaign progress untouched, 30s Sprint separate best, real timer and restart, original Host and Join available.')
if '--gba' in sys.argv:
 sys.argv.remove('--gba');import advance_test_api as a
 a.boot();a.frame(110)
 def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
 run(lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),lambda n,v=None:a.word(0,n,v),lambda n,size,data=None:a.block(0,n,size,data),
     lambda k:a.tap(0,{'start':a.START,'select':a.SEL,'a':a.A,'b':a.BTN_B,'up':a.UP,'down':a.DOWN}[k]),a.frame,row,a.screenshot)
else:
 import test_gb as g
 with tempfile.TemporaryDirectory() as td:
  g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
  run(g.read,g.write,g.word,g.block,g.tap,g.frame,g.text,g.pic);g.gb.stop()
