"""Check pause status against real campaign Hardpoint Bay equip and Scrap Cannon inputs."""
import shutil,sys,tempfile
from pathlib import Path

def run(get,put,word,block,tap,frame,row):
    tap('start');frame(60)
    assert get('state')==1 and not get('weapon')
    tap('start');assert 'NO SECONDARY' in row(15) and not row(17).strip()
    tap('start')
    for w in range(3):
        assert get('wave')==w
        tap('start')
        block('foe',25,[80,84,1,2,40]+[0]*20)
        block('rail',72,[0]*72);block('bolts',40,[0]*40)
        for k,v in [('remaining',0),('px',80),('py',105),('facing',0),('intro',0),('gun',0),('invuln',120)]:put(k,v)
        tap('start');tap('a');frame(5)
    assert get('state')==2
    tap('select');tap('select')
    assert 'HARDPOINT BAY' in row(0)
    tap('up');tap('up');tap('a')
    assert get('weapon')==9
    tap('start');frame(60)
    # Start a clear area, leaving remaining enemies pending.
    tap('start')
    block('foe',25,[0]*25);block('rail',72,[0]*72);block('bolts',40,[0]*40);block('gem',12,[0]*12)
    for k,v in [('px',80),('py',105),('facing',0),('intro',0),('invuln',120),('remaining',1),('spawn_clock',180)]:put(k,v)
    word('scrap',1)
    tap('start');tap('start')
    assert 'SCRAP CANNON' in row(15) and 'SELECT: 1 SCRAP' in row(16) and row(17).strip()=='READY'
    tap('start');tap('select')
    assert word('scrap')==0 and get('charge')>0
    tap('start');assert row(17).strip()=='DEPLOYED',row(17)
    frozen=get('charge');frame(30);assert get('charge')==frozen
    tap('start');frame(10);tap('start')
    assert 0<get('charge') and row(17).strip()=='RECHARGING',(get('charge'),row(17))
    tap('start');frame(40);tap('start')
    assert get('charge')==0 and row(17).strip()=='NEEDS SCRAP'
    print('PASS: real dock-equip, manual input, deployed/recharging/no scrap states, pause freeze, and no-secondary display.')

if '--gba' in sys.argv:
    sys.argv.remove('--gba');import advance_test_api as a
    a.boot();a.frame(110)
    def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
    run(lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),lambda n,v=None:a.word(0,n,v),
        lambda n,s,d=None:a.block(0,n,s,d),
        lambda k:a.tap(0,{'start':a.START,'select':a.SEL,'a':a.A,'up':a.UP}[k]),a.frame,row)
else:
    import test_gb as g
    with tempfile.TemporaryDirectory() as td:
        g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
        run(g.read,g.write,g.word,g.block,g.tap,g.frame,g.text);g.gb.stop()
