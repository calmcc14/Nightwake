"""Two DMG machines joined at the serial bit callbacks of SameBoy 1.0.3.
Run: python3 test_link.py path/to/libsameboy.so
"""
import ctypes as C
import re
import os
import sys
from pathlib import Path
from PIL import Image
base=Path(__file__).resolve().parent
import ctypes.util
C.CDLL(ctypes.util.find_library("m") or "libm.so.6",mode=C.RTLD_GLOBAL)
if ctypes.util.find_library("mvec"): C.CDLL(ctypes.util.find_library("mvec"),mode=C.RTLD_GLOBAL)
lib=C.CDLL(sys.argv[1] if len(sys.argv)>1 else str(base/'toolchain/vs/SameBoy-1.0.3/build/lib/libsameboy.so'))
P, U, U8, B, I, Z = C.c_void_p,C.c_uint,C.c_uint8,C.c_bool,C.c_int,C.c_size_t
Start=C.CFUNCTYPE(None,P,B);End=C.CFUNCTYPE(B,P);Rgb=C.CFUNCTYPE(C.c_uint32,P,U8,U8,U8)
def api(name,ret,*args):
    f=getattr(lib,'GB_'+name);f.restype=ret;f.argtypes=args;return f
alloc=api('alloc',P);init=api('init',P,P,I);run=api('run',U,P);delgb=api('dealloc',None,P)
load=api('load_rom_from_buffer',None,P,P,Z);loadboot=api('load_boot_rom_from_buffer',None,P,P,Z)
turbo=api('set_turbo_mode',None,P,B,B)
key=api('set_key_state',None,P,I,B)
startcb=api('set_serial_transfer_bit_start_callback',None,P,Start)
endcb=api('set_serial_transfer_bit_end_callback',None,P,End)
serialget=api('serial_get_data_bit',B,P)
serialset=api('serial_set_data_bit',None,P,B)
rgbset=api('set_rgb_encode_callback',None,P,Rgb)
pixelset=api('set_pixels_output',None,P,P)
access=api('get_direct_access',P,P,I,C.POINTER(Z),C.POINTER(C.c_uint16))
labels={n:int(a,16) for n,a in re.findall(r'^DEF _(\w+) (0x[0-9A-Fa-f]+)$',(base/'Nightwake-GameBoy.noi').read_text(),re.M)}
names=os.environ.get('NW_LINK_ROMS','Nightwake-GameBoy.gb,Nightwake-GameBoy.gb').split(',')
models=[int(x,0) for x in os.environ.get('NW_LINK_MODELS','2,2').split(',')]
roms=[C.create_string_buffer((base/n).read_bytes()) for n in names]
maps=[{n:int(a,16) for n,a in re.findall(r'^DEF _(\w+) (0x[0-9A-Fa-f]+)$',(base/Path(f).with_suffix('.noi')).read_text(),re.M)} for f in names]
# Test-only boot shim. Set the CGB CPU signature before entry for color models.
boots=[C.create_string_buffer(bytes([0x3e,0x11 if m&0x200 else 1,0xc3,0xfe,0])+bytes(249)+bytes([0xe0,0x50])) for m in models]
gbs=[init(alloc(),m) for m in models]
pix=[(C.c_uint32*(160*144))() for _ in gbs]
bits=[True,True];cable=True
@Rgb
def rgb(g,r,gc,b):return 0xff000000|(r<<16)|(gc<<8)|b
@Start
def start(g,b):bits[gbs.index(g)]=bool(b)
@End
def end(g):
    i=gbs.index(g); other=gbs[i^1]
    if not cable:return True
    b=serialget(other);serialset(other,bits[i]);return b
for i,g in enumerate(gbs):
    load(g,roms[i],len(roms[i])-1);loadboot(g,boots[i],256);turbo(g,True,True)
    startcb(g,start);endcb(g,end);rgbset(g,rgb);pixelset(g,pix[i])
mem=[(U8*8192).from_address(access(g,1,None,None)) for g in gbs]
vram=[(U8*8192).from_address(access(g,3,None,None)) for g in gbs]
cycles=(C.c_uint64*2)()
clock=C.CDLL(str(base/'toolchain/vs/link_clock.so'))
clock.advance_pair.argtypes=[P,P,P,C.POINTER(C.c_uint64),C.c_uint64]
clock.advance_pair.restype=None
deadline=0
def frame(n=1):
    global deadline
    deadline+=140448*n
    clock.advance_pair(C.cast(run,P),gbs[0],gbs[1],cycles,deadline)
def tap(i,k,n=5):
    key(gbs[i],k,True);frame(n);key(gbs[i],k,False);frame(5)
def read(i,n):return mem[i][maps[i][n]-0xc000]
def write(i,n,v):mem[i][maps[i][n]-0xc000]=v
def word(i,n,v=None):
    a=maps[i][n]-0xc000
    if v is None:return mem[i][a]|(mem[i][a+1]<<8)
    mem[i][a]=v&255;mem[i][a+1]=v>>8
def state():return tuple(read(i,'state') for i in range(2))
def row(i,n):return bytes(vram[i][0x1800+32*n:0x1814+32*n]).decode('ascii','replace')
def capture(name):
    a=Image.new('RGB',(960,432))
    for i in range(2):
        p=Image.frombytes('RGB',(160,144),bytes(pix[i]),'raw','BGRX')
        a.paste(p.resize((480,432),Image.Resampling.NEAREST),(480*i,0))
    a.save(base/f'{os.environ.get("NW_LINK_PREFIX","")}{name}.png')
RIGHT,LEFT,UP,DOWN,A,BTN_B,SEL,START=range(8)
def lobby(host=0):
    join=host^1
    tap(host,A);frame(28)
    assert read(host,'state')==8 and not read(host,'peer_ready')
    tap(join,BTN_B);frame(90)
    assert state()==(8,8),state()
    assert all(read(i,'peer_ready') for i in range(2)),[(read(i,'link_seq'),read(i,'peer_ready')) for i in range(2)]
    assert 'RIVAL CONNECTED' in row(host,8)
    assert 'START: BEGIN MATCH' in row(host,11)
    assert 'HOST STARTS MATCH' in row(join,11)
    tap(join,START);assert state()==(8,8),state()
    tap(host,START)
    for _ in range(100):
        if state()==(1,1):break
        frame(3)
    assert state()==(1,1),(state(),[read(i,'link_phase') for i in range(2)],[read(i,'peer_phase') for i in range(2)])
    assert all(not read(i,'parcel') and not read(i,'freight_paid') for i in range(2))
    assert all(read(i,'seconds')>=59 for i in range(2))
    assert [word(i,'score') for i in range(2)]==[0,0]
def make_menus():
    for i in range(2):
        tap(i,A);tap(i,A);tap(i,START)
    assert state()==(7,7),state()
if __name__=="__main__":
    frame(45);assert state()==(0,0),state()
    make_menus();capture('link-menu')
    # Verify the linked-arena reset even with an abandoned manifest in volatile RAM.
    for i in range(2):write(i,'parcel',1);write(i,'freight_paid',1)
    lobby()
    # Use normal controller input to earn real points and receive them across the cable.
    key(gbs[0],A,True)
    for _ in range(150):
        if word(0,'score'):break
        x,y=read(0,'px'),read(0,'py')
        a=maps[0]['foe']-0xc000
        targets=[mem[0][a+n:a+n+3] for n in range(0,25,5) if mem[0][a+n+2]]
        keys=[]
        if targets:
            tx,ty,_=min(targets,key=lambda f:abs(x-f[0])+abs(y-f[1]))
            if abs(x-tx)*2>=abs(y-ty):keys.append(RIGHT if tx>x else LEFT)
            if abs(y-ty)*2>=abs(x-tx):keys.append(DOWN if ty>y else UP)
        for k in keys:key(gbs[0],k,True)
        frame(3)
        for k in keys:key(gbs[0],k,False)
        frame(3)
    key(gbs[0],A,False);frame(24)
    assert word(0,'score')>0 and word(1,'peer_score')==word(0,'score')
    # Exercise exact boundaries through the same emulated serial port.
    for points,tier in ((1,1),(39,1),(40,2),(79,2),(80,3),(119,3),(120,4),(160,4)):
        word(0,'score',points);frame(20)
        assert word(1,'peer_score')==points and read(1,'handicap')==tier
        assert read(0,'handicap')==0
    assert '0160' in row(1,0) and 'SURGE 4' in row(1,17)
    # Leave both ships parked under invulnerability to inspect target count.
    for _ in range(5):
        for i in range(2):write(i,'invuln',120)
        frame(32)
    def count(i):
        a=maps[i]['foe']-0xc000
        return sum(bool(mem[i][a+2+5*k]) for k in range(5))
    assert [count(i) for i in range(2)]==[2,5],[count(i) for i in range(2)]
    capture('link-surge')
    print('Link handshake via DMG serial bits; tested thresholds and real extra spawns (2 vs 5).',flush=True)
    # Counter switches sides when the lead swaps, then no help when tied.
    word(1,'score',240);frame(24)
    assert [read(i,'handicap') for i in range(2)]==[3,0]
    word(1,'score',160);frame(24)
    assert [read(i,'handicap') for i in range(2)]==[0,0]
    # If a pilot is down, score is kept and the ship returns after two seconds.
    write(1,'hull',0);frame(5);assert read(1,'respawn') and word(1,'score')==160
    frame(132);assert not read(1,'respawn') and read(1,'hull')==4
    # Both machines time the round and agree the higher score won.
    word(0,'score',200);frame(3560)
    assert state()==(11,11),state()
    assert [read(i,'vs_result') for i in range(2)]==[1,2]
    assert word(1,'peer_score')==200 and word(0,'peer_score')==160
    assert all(read(i,"clean_flight")==0 and word(i,"clean_medals")==0 for i in range(2)), "Link Versus must not award campaign stamps"
    capture('link-results')
    print('Respawn preserves score; both peers agree on winner after full timer.',flush=True)
    # Swap roles and check ties; no stale data from prior round.
    tap(0,START);tap(1,START);assert state()==(7,7)
    lobby(1);frame(3650)
    assert state()==(11,11) and [read(i,'vs_result') for i in range(2)]==[0,0]
    tap(0,START);tap(1,START);lobby()
    cable=False;frame(150)
    assert state()==(12,12),state()
    capture('link-disconnect')
    for g in gbs:delgb(g)
    print('Role reversal, rematch, draw and mid-match cable disconnect passed.')
