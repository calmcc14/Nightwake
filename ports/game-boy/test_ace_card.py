"""Exercise the shipped DMG, CGB or Advance ROM. Controlled encounter setups;
the game runs damage, docking, payouts, title menus and real SRAM writes."""
import os, sys, shutil, tempfile
from pathlib import Path
def run(get,put,word,block,tap,frame,title_row,picture=None):
    tap('start');frame(50)
    assert get('state')==1 and get('clean_flight')==1 and word('clean_medals')==0
    assert ord(title_row(0)[11])==29,'flight ace icon'
    def clean_exit(stage,route=0):
        put('stage',stage);put('route',route);put('wave',2);put('remaining',0);put('intro',0)
        block('foe',25,[0]*25);block('rail',72,[0]*72);block('bolts',40,[0]*40);block('gem',12,[0]*12)
        frame(7)
    def strike(shielded):
        for n,x in [('px',80),('py',85),('invuln',0),('dash',0),('shield',30 if shielded else 0),
                  ('intro',0),('remaining',3),('spawn_clock',180)]:put(n,x)
        block('foe',25,[0]*25);block('bolts',40,[80,84,2,70,0,0,0,0]+[0]*32)
        frame(5)
    strike(True);assert get('clean_flight')==1 and get('hull')==4
    word('scrap',10);clean_exit(0)
    assert get('state')==2 and word('scrap')==33 and word('clean_medals')==1
    assert 'CLEAN: EARNED 5 SCR' in title_row(12)
    if picture: picture('ace-bounty')
    frame(90);assert word('scrap')==33
    tap('start');frame(45);assert get('clean_flight')==1
    strike(False);assert get('hull')==3 and get('clean_flight')==0 and ord(title_row(0)[11])!=29
    put('hull',4);word('scrap',10);clean_exit(1)
    assert get('state')==2 and word('scrap')==29 and word('clean_medals')==1
    assert 'NEXT: NO HITS FOR 5' in title_row(12)
    tap('start');frame(45);word('scrap',55);clean_exit(9)
    assert get('state')==5 and word('scrap')==55 and word('clean_medals')==513
    tap('start');assert 'ACES 02' in title_row(16)
    tap('select')
    # Checkpoint UI for an unstamped and a stamped chapter.
    assert 'NO ACE STAMP YET' in title_row(10)
    while get('code_choice'):tap('up')
    assert 'ACE STAMP EARNED' in title_row(10)
    tap('b');tap('a');tap('start');frame(45);assert get('route')==1 and get('clean_flight')==0
    word('scrap',14);clean_exit(15,1)
    assert get('state')==5 and word('scrap')==14 and word('clean_medals')==513
    print('PASS: shielded vs real hull hit; healing does not restore payout; one +5 dock credit; clean/dirty checkpoint labels; ten-bit medal incl. final; no finale/gauntlet payout.')
if __name__=='__main__' and '--gba' in sys.argv:
    # The shared mGBA test API's first optional positional arg is the harness path.
    sys.argv.remove('--gba')
    import advance_test_api as a
    a.boot();a.frame(110)
    def row(y):
        return ''.join(chr(a.readb(0,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
    def word(n,v=None):return a.word(0,n,v)
    run(lambda n:a.r(0,n),lambda n,v:a.w(0,n,v),word,lambda n,s,d:a.block(0,n,s,d),
        lambda k:a.tap(0,{'start':a.START,'select':a.SEL,'up':a.UP,'a':a.A,'b':a.BTN_B}[k]),a.frame,row,a.screenshot)
    assert [a.read_save(0,i) for i in [6,7,8,9]]==[65,1,2,1^2^0xcf]
    print('PASS: GBA native SRAM contains signed ten-stage stamp extension.')
elif __name__=='__main__':
    import test_gb as g
    with tempfile.TemporaryDirectory() as td:
        g.testrom=Path(td)/g.rom.name;shutil.copy(g.rom,g.testrom);g.run();g.frame(130)
        run(g.read,g.write,g.word,g.block,g.tap,g.frame,g.text,g.pic)
        g.gb.stop();g.run();g.frame(130)
        assert g.word('clean_medals')==513 and 'ACES 02' in g.text(16)
        # A legacy cartridge save without an atlas must retain its original high score and chapter.
        g.gb.memory[0]=10;g.gb.memory[0xa000:0xa00a]=[78,87,6,167,2,6^167^2^0x5a,255,255,255,255];g.gb.memory[0]=0;g.gb.stop()
        g.run();g.frame(130)
        assert g.read('unlocked')==6 and g.word('record')==679 and g.word('clean_medals')==0
        g.gb.stop()
        print('PASS: new atlas survives emulator reboot; legacy six-byte save retains progress without inventing stamps.')
