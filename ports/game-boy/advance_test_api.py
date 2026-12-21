"""Advance smoke/regression, including two mGBA machines on a virtual cable."""
import ctypes as C
import re
import sys
from pathlib import Path
from PIL import Image

base=Path(__file__).resolve().parent
rom=base/'Nightwake-Advance.gba'
data=rom.read_bytes()
assert data[0xb2]==0x96 and data[0xac:0xb0]==b'NWAE'
assert data[0xbd]==(-sum(data[0xa0:0xbd])-25)&255
assert b'SRAM_V113' in data
lib=C.CDLL(sys.argv[1] if len(sys.argv)>1 else str(base/'toolchain/family/advance_test.so'))
I,U,B=C.c_int,C.c_uint,C.c_uint8
def api(name,ret,*args):
    fn=getattr(lib,name);fn.restype=ret;fn.argtypes=args;return fn
def boot():
    assert api('boot_advance',I,C.c_char_p)(bytes(rom))
frame=api('advance_pair',None,U)
press=api('press',None,U,U)
readb=api('rb',B,U,U)
writeb=api('wb',None,U,U,B)
read_save=api('read_save',U,U,U)
video=api('video',C.POINTER(C.c_uint32),U)
wire=api('wire',None,I)
labels={n:int(a,16) for a,n in re.findall(r'^([0-9a-f]+) [bBdD] (\w+)$',(base/'Nightwake-Advance.sym').read_text(),re.M)}
def r(i,n):return readb(i,labels[n])
def w(i,n,v):writeb(i,labels[n],v)
def word(i,n,v=None):
    a=labels[n]
    if v is None:return readb(i,a)|(readb(i,a+1)<<8)
    writeb(i,a,v&255);writeb(i,a+1,v>>8)
def block(i,n,size,data=None):
    a=labels[n]
    if data is None:return [readb(i,a+j) for j in range(size)]
    for j,x in enumerate(data):writeb(i,a+j,x)
A,BTN_B,SEL,START,RIGHT,LEFT,UP,DOWN=[1<<i for i in range(8)]
def tap(i,k,n=6):
    press(i,k);frame(n);press(i,0);frame(5)
def state():return tuple(r(i,'state') for i in range(2))
def screenshot(name,two=False):
    a=Image.new('RGB',(480 if two else 240,160))
    for i in range(2 if two else 1):
        raw=C.string_at(video(i),240*160*4)
        a.paste(Image.frombytes('RGB',(240,160),raw,'raw','RGBX'),(240*i,0))
    a.resize((a.width*2,a.height*2),Image.Resampling.NEAREST).save(base/f'advance-{name}.png')
