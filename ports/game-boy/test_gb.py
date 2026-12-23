"""Native DMG smoke/regression tests. Install PyBoy and Pillow before running."""
from pathlib import Path
from PIL import Image
from pyboy import PyBoy
import re, tempfile, shutil, os
BASE=Path(__file__).resolve().parent
rom=BASE/os.environ.get('NW_GB_ROM','Nightwake-GameBoy.gb')
b=rom.read_bytes()
assert len(b)==65536 and b[0x143] in (0,0x80) and b[0x147]==0x1b and b[0x148]==1 and b[0x149] in (2,3)
assert ((-sum(b[0x134:0x14d])-25)&255)==b[0x14d]
assert (sum(b[:0x14e])+sum(b[0x150:]))&65535==int.from_bytes(b[0x14e:0x150],'big')
labels={n:int(a,16) for n,a in re.findall(r'^DEF _(\w+) (0x[0-9A-Fa-f]+)$',rom.with_suffix('.noi').read_text(),re.M)}
def run():
    global gb
    gb=PyBoy(str(testrom),window='null',sound_emulated=True,log_level='ERROR')
    gb.set_emulation_speed(0)
def read(n):return gb.memory[labels[n]]
def write(n,v):gb.memory[labels[n]]=v
def word(n,v=None):
    a=labels[n]
    if v is None:return gb.memory[a]|gb.memory[a+1]<<8
    gb.memory[a]=v&255;gb.memory[a+1]=v>>8
def block(n,length,data=None):
    a=labels[n]
    if data is None:return list(gb.memory[a:a+length])
    gb.memory[a:a+length]=data
def frame(n=1):gb.tick(n,render=True,sound=True)
def tap(key,n=6):
    gb.button_press(key);frame(n);gb.button_release(key);frame(5)
def shot(key):
    gb.button_press(key);frame(22);gb.button_release(key)
def pic(name):
    gb.screen.image.resize((480,432),Image.Resampling.NEAREST).save(BASE/f'{os.environ.get("NW_GB_PREFIX","")}{name}.png')
def text(row):
    return bytes(gb.memory[0x9800+row*32:0x9800+row*32+20]).decode('ascii','replace')
if __name__=='__main__':
    temp=tempfile.TemporaryDirectory();testrom=Path(temp.name)/rom.name;shutil.copy(rom,testrom)
    run();frame(130);pic('title')
    print('Title:',read('state'),text(6),text(8),flush=True)
    tap('start');frame(60);pic('flight')
    print('Flight:',read('state'),read('hull'),read('stage'),text(17),flush=True)
    assert read('state')==1
    x=read('px');tap('left',15);assert read('px')<x-8
    x=read('px');tap('b');assert read('px')<x-18 and read('cooldown')>0
    tap('right',7);tap('a',4);assert any(block('rail',72)[3::8])
    tap('start');assert read('state')==3;tap('start');assert read('state')==1
    print('Movement, dash, fire, pause and resume.')
    # Real combat: spread of shots, real spawn/pathing and hit detection.
    gb.button_press('a')
    for _ in range(150):
        if read('kills') or read('state')!=1:break
        data=block('foe',25)
        foes=[data[i:i+5] for i in range(0,25,5) if data[i+2]]
        if foes:
            x,y=read('px'),read('py')
            tx,ty,_,_,_=min(foes,key=lambda f:abs(x-f[0])+abs(y-f[1]))
            keys=['right' if tx>x else 'left'] if abs(x-tx)*2>=abs(y-ty) else []
            if abs(y-ty)*2>=abs(x-tx):keys+=['down' if ty>y else 'up']
            for k in keys:gb.button_press(k)
            frame(3)
            for k in keys:gb.button_release(k)
            frame(3)
        else:frame(5)
    gb.button_release('a')
    assert read('kills')>0 and read('state')==1
    # The kill frame may be quiet between pulses; sample a complete phrase.
    signal=False
    for _ in range(32):
        frame()
        signal |= bool(gb.sound.ndarray.any())
    assert signal, 'no audio in a 32-frame window'

    pic('combat')
    print('Real enemy spawned and defeated by input; emulator captured sound.',flush=True)

    def clear_wave():
        assert read('state')==1
        tap('start');assert read('state')==3
        # Set up a deterministic last-enemy encounter; clear using normal A shots.
        block('foe',25,[80,87,2,2,3]+[0]*20)
        block('rail',72,[0]*72)
        block('bolts',40,[0]*40)
        write('remaining',0);write('px',80);write('py',105);write('facing',0)
        write('intro',0);write('gun',0);write('invuln',70)
        kills=read('kills')
        tap('start');assert read('state')==1
        tap('a',15)
        assert read('kills')!=kills,(read('route'),read('stage'),read('state'),read('hull'),read('gun'),block('foe',5),block('rail',72))
    for w in range(3):
        assert read('wave')==w
        clear_wave()
    assert read('state')==2 and read('stage')==1 and read('unlocked')==1
    pic('exchange')
    assert 'EXCHANGE' in text(0)
    catalog=(BASE/'CATALOG.tsv').read_text().splitlines()[1:]
    assert len(catalog)==148
    for f in range(29):
        for i in range(8 if f==0 else 5):
            k=i if f==0 else 8+(f-1)*5+i
            name,group,cost,rule=catalog[k].split('\t')
            assert name.upper() in text(6),(k,name,text(6))
            word('scrap',999)
            tap('a')
            assert block('owned',148)[k]==1 and word('scrap')==999-int(cost)+(5 if k==9 else 0),(k,name)  # Rail's first rate follows Glass Lens in catalogue order.
            if i+1<(5 if f else 8):tap('down')
        if f<28:tap('right')
    assert block('complete',28)==[1]*28
    tap('select');assert read('tab')==1
    seen=set()
    for i in range(27):
        seen.add(text(6).strip())
        if i<26:tap('down')
    assert len(seen)==27,seen
    tap('a');assert block('ranks',27)[26]==1 and read('weapon')==10
    tap('select');assert read('tab')==2;tap('down')
    for i in range(1,11):
        tap('down');tap('a');assert read('weapon')==i
    pic('hardpoints')
    print('All 148 items purchased; all 28 set links and 27 module names; all ten hardpoints equip.',flush=True)
    tap('start')
    for stage in range(1,10):
        assert read('stage')==stage
        for w in range(3):
            assert read('wave')==w
            clear_wave()
        if stage<9:
            assert read('state')==2;tap('start')
    assert read('state')==5
    pic('clear')
    assert word('record')>0
    print('All ten stages lead to the ending.',flush=True)

    gb.stop()
    run();frame(130)
    assert read('unlocked')==9 and word('record')>0
    tap('select');assert read('state')==6 and read('code_choice')==9
    tap('up');tap('a');assert read('state')==1 and read('stage')==8
    print('Cartridge SRAM survived reboot and resumed at selected checkpoint.',flush=True)
    tap('start');tap('b');assert read('state')==0
    tap('a');tap('start');assert read('route')==1 and read('state')==1
    for stage in range(16):
        assert read('stage')==stage
        frame(80)
        assert block('foe',5)[3]==4,'real boss spawns'
        if stage==8:pic('gauntlet')
        clear_wave()
    assert read('state')==5
    print('All sixteen real boss spawns and gauntlet completion verified.',flush=True)
    tap('start');tap('start');frame(65)
    for w in range(1,11):
        tap('start');assert read('state')==3
        block('foe',25,[80,85,30,2,0,89,85,30,2,0]+[0]*15)
        block('rail',72,[0]*72)
        block('bolts',40,([104,105,3,80,0,0,0,0]+[0]*32) if w==10 else [0]*40)
        word('scrap',20);write('remaining',0);write('px',80);write('py',105)
        write('facing',0);write('intro',0);write('invuln',120);write('weapon',w);write('charge',0)
        tap('start')
        if w==9:tap('select')
        assert read('charge')>0,('secondary did not fire',w)
        if w in (1,3,7):assert block('foe',25)[2]<30
        if w in (4,5):assert any(block('rail',72)[3::8])
        if w==9:assert word('scrap')==19
        if w==10:assert block('bolts',40)[7]>0
        # New stage resets any active secondary projectile before next test.
        tap('start');tap('b');tap('start');frame(65)
    gb.stop()
    print('All ten secondaries triggered in the released ROM.')
