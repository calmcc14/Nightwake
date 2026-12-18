"""Validate the real architectures in Godot's iOS runtime before advertising an XCFramework slice."""
from pathlib import Path
import plistlib
import re
import struct

CPU={0x01000007:"x86_64",0x0100000C:"arm64"}
def need(ok,reason):
    if not ok:raise ValueError(reason)
def get(f,n):
    s=f.read(n);need(len(s)==n,"truncated Apple runtime");return s

def arches(f,size):
    need(size>=8,"truncated Apple static library")
    head=get(f,8)
    fat={b"\xca\xfe\xba\xbe":(">IIIII",20),b"\xca\xfe\xba\xbf":(">IIQQII",32)}
    if head[:4] in fat:
        layout,n=fat[head[:4]];count=int.from_bytes(head[4:],"big");need(0<count<=8,"invalid fat architecture table")
        result=set()
        for _ in range(count):
            cpu,_,off,length,*_=struct.unpack(layout,get(f,n))
            need(cpu in CPU and off>=8+count*n and length>0 and off+length<=size,"bad fat architecture range")
            result.add(CPU[cpu])
        need(len(result)==count,"duplicate or unknown fat architectures");return result
    need(head==b"!<arch>\n","expected an Apple static archive")
    result=set()
    while f.tell()<size:
        h=get(f,60);need(h[-2:]==b"`\n","bad ar member header");n=int(h[48:58]);after=f.tell()+n
        need(0<=n and after<=size,"bad ar member size")
        name=h[:16].decode("ascii").strip().rstrip("/")
        if name.startswith("#1/"):
            k=int(name[3:]);need(0<k<=n and k<=16384,"invalid ar name");name=get(f,k).rstrip(b"\0").decode()
        remaining=after-f.tell()
        if name.endswith(".o"):
            need(remaining>=12,"short Mach-O object");m=get(f,12)
            need(m[:4]==b"\xcf\xfa\xed\xfe","unexpected Mach-O object type")
            cpu=int.from_bytes(m[4:8],"little");need(cpu in CPU,"unknown Mach-O architecture");result.add(CPU[cpu])
        f.seek(after+(n%2))
    need(f.tell()==size and len(result)==1,"missing or inconsistent thin static-library architecture")
    return result

def check_metadata(records,read_lib,repair=False):
    results=[];seen=set();updates=[]
    for rec in records:
        if rec["SupportedPlatform"]!="ios":continue
        variant=rec.get("SupportedPlatformVariant","device");need(variant in {"device","simulator"} and variant not in seen,"invalid iOS variants");seen.add(variant)
        old=rec["LibraryIdentifier"];name=rec["LibraryPath"]
        need(re.fullmatch(r"ios-[A-Za-z0-9_-]+",old) and name=="libgodot.a","unexpected Godot XCFramework path")
        f,size=read_lib(old,name)
        with f:actual=sorted(arches(f,size))
        need(variant!="device" or "arm64" in actual,"device runtime lacks arm64")
        new="ios-"+"_".join(actual)+("-simulator" if variant=="simulator" else "")
        if (set(rec["SupportedArchitectures"])!=set(actual)) or new!=old:
            need(repair,f"iOS {variant}: runtime is {','.join(actual)} but metadata says {rec['SupportedArchitectures']} ({old})")
            updates.append((old,new));rec["SupportedArchitectures"]=actual;rec["LibraryIdentifier"]=new
        results.append((variant,actual))
    need(seen=={"device","simulator"},"incomplete Godot iOS runtime");return results,updates

def correct_export(xcode):
    frame=xcode/"NightwakePreview.xcframework";p=frame/"Info.plist";raw=p.read_bytes();plist=plistlib.loads(raw)
    def reader(ident,name):
        path=frame/ident/name;return path.open("rb"),path.stat().st_size
    results,updates=check_metadata(plist["AvailableLibraries"],reader,repair=True)
    for old,new in updates:
        if old!=new:
            target=frame/new;need(not target.exists(),"duplicate XCFramework slice directory");(frame/old).rename(target)
    if updates:p.write_bytes(plistlib.dumps(plist,fmt=plistlib.FMT_BINARY if raw.startswith(b"bplist") else plistlib.FMT_XML,sort_keys=False))
    return results

def verify_xcode(z):
    prefix="NightwakePreview.xcframework/"
    rows=plistlib.loads(z.read(prefix+"Info.plist"))["AvailableLibraries"]
    def reader(ident,name):
        info=z.getinfo(prefix+ident+"/"+name);return z.open(info),info.file_size
    return check_metadata(rows,reader)[0]
