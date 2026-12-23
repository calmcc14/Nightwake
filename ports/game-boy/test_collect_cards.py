"""Real emulator campaign-stage awards and permanent collection journal."""
import shutil,sys,tempfile
from pathlib import Path

def run(tap,get,put,frame,block,row,read_sram,write_sram,reboot):
    # Legacy campaign and preset bytes survive collection edits.
    old=[78,87,4,0xa8,1,4^0xa8^1^0x5a,65,0x11,0,0x11^0xcf]
    for i,n in enumerate(old):write_sram(i,n)
    reboot();tap('up');tap('select');tap('b')
    preset=[read_sram(i) for i in range(16,36)]
    tap('down')
    assert get('state')==16 and 'CLEAR STAGE TO EARN' in row(3)
    assert 'MISSING' in row(5) and 'MISSING' in row(7)
    tap('a');tap('select');assert not get('collect_owned') and not get('collect_equipped') and not get('collect_badge')
    tap('b')
    def defeat_stage():
        tap('start')
        assert get('state')==1
        for wave in range(3):
            tap('start');assert get('state')==3
            block('foe',25,[80,87,2,2,3]+[0]*20)
            block('rail',72,[0]*72);block('bolts',40,[0]*40)
            for n,v in [('remaining',0),('px',80),('py',105),('facing',0),('intro',0),('gun',0),('invuln',70)]:put(n,v)
            kills=get('kills')
            tap('start');tap('a',15);assert get('kills')!=kills
        assert get('state')==2
    for ship in range(3):
        for _ in range(ship):tap('b')
        assert get('ship')==ship
        defeat_stage()
        assert get('collect_owned')==(1<<(ship+1))-1
        reboot()
        assert get('collect_owned')==(1<<(ship+1))-1
    tap('down')
    assert all('OWNED' in row(i) for i in (5,7,9))
    for i in range(3):
        tap('a');assert 'ON' in row(5+2*i)
        tap('down')
    assert get('collect_equipped')==7
    reboot();assert get('collect_equipped')==7
    tap('start')
    assert get('hull')==5 and block('stats',9)[1]==1 and block('stats',9)[8]==2
    tap('start');tap('b');tap('a');tap('start')
    assert get('route')==1 and get('hull')==4 and block('stats',9)[1]==0 and block('stats',9)[8]==0
    tap('start');tap('b');tap('a');tap('start');tap('start')
    assert get('score_trial')==1 and get('hull')==4 and block('stats',9)[1]==0
    reboot();tap('down');tap('select')
    assert get('collect_owned')==0 and not get('collect_equipped') and get('collect_badge')==1
    assert 'FOUNDER BADGE ON' in row(12)
    reboot();assert get('collect_badge')==1
    tap('start');assert get('hull')==4 and block('stats',9)[1]==0
    assert get('scrap')==5
    tap('start');tap('b');tap('a');tap('start');assert get('scrap')==0
    reboot();tap('down')
    # Corrupt newest marker, old copy still holds all three equipped.
    write_sram(40+get('collect_bank')*5,0)
    reboot();assert get('collect_owned')==7 and get('collect_equipped')==7 and not get('collect_badge')
    assert [read_sram(i) for i in range(16,36)]==preset
    assert [read_sram(i) for i in range(6)]==old[:6]
    print('PASS: native campaign awards, all three equipped perks, fixed mode isolation, badge exchange, cold reload, torn journal fallback, legacy preservation.')

if '--gba' in sys.argv:
    sys.argv.remove('--gba');import advance_test_api as a
    a.boot();a.frame(110)
    def row(y):return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
    reset=a.api('restart',None,a.U)
    def reboot():reset(0);reset(1);a.frame(120)
    run(lambda k,n=6:a.tap(0,{'a':a.A,'b':a.BTN_B,'up':a.UP,'down':a.DOWN,'select':a.SEL,'start':a.START}[k],n),lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),a.frame,lambda n,k,d=None:a.block(0,n,k,d),row,lambda i:a.read_save(0,i),lambda i,v:a.writeb(0,0x0e000000+i,v),reboot)
else:
    import test_gb as g
    with tempfile.TemporaryDirectory() as td:
        g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
        def reboot():g.gb.stop();g.run();g.frame(130)
        def rs(i):
            g.gb.memory[0]=10;n=g.gb.memory[0xa000+i];g.gb.memory[0]=0;return n
        def ws(i,v):
            g.gb.memory[0]=10;g.gb.memory[0xa000+i]=v;g.gb.memory[0]=0
        run(g.tap,g.read,g.write,g.frame,g.block,g.text,rs,ws,reboot);g.gb.stop()
