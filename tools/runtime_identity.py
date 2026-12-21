"""Read Nightwake's actual project settings out of a Godot 4.7.2 exported game. No game code is run."""
import re
from pathlib import Path
from struct import unpack_from
from zipfile import ZipFile

def expect(ok, why):
    if not ok: raise ValueError(why)

def exact(f,n):
    b=f.read(n); expect(len(b)==n,"truncated game data"); return b

def u32(f): return int.from_bytes(exact(f,4),"little")

def read_settings(data):
    import io
    f=io.BytesIO(data); expect(exact(f,4)==b"ECFG","project.binary magic mismatch")
    count=u32(f); expect(0<count<=10000,"invalid project settings count"); found={}
    required={"application/config/name","application/config/version","application/run/main_scene"}
    for _ in range(count):
        n=u32(f);expect(0<n<=4096,"invalid setting key length");key=exact(f,n).decode("utf-8")
        n=u32(f);expect(n<=1024*1024,"oversized setting value");val=exact(f,n)
        if key in required or key=="nightwake_build/source_commit":
            expect(key not in found and len(val)>=8,"duplicate or truncated identity setting")
            kind,size=unpack_from("<II",val); expect(kind==4 and 0<size<=len(val)-8,"invalid identity setting")
            found[key]=val[8:8+size].decode("utf-8")
    expect(f.read(1)==b"","unexpected data after project settings")
    expect(required<=found.keys(),"missing runtime identity");return found

def settings_in_pack(f,embedded=False):
    f.seek(0,2); total=f.tell(); begin=0; length=total
    if embedded:
        expect(total>=12,"truncated executable")
        f.seek(total-12); tail=exact(f,12); length=int.from_bytes(tail[:8],"little")
        expect(tail[8:]==b"GDPC" and 44<=length<=total-12,"missing embedded game pack footer")
        begin=total-12-length
    f.seek(begin); hdr=exact(f,40)
    expect(hdr[:4]==b"GDPC" and unpack_from("<4I",hdr,4)==(4,4,7,2),"expected Godot 4.7.2 format-4 pack")
    flags,base,directory=unpack_from("<IQQ",hdr,20)
    expect(flags==2 and 40<=base<=directory<=length-4,"unsupported pack addressing or directory")
    f.seek(begin+directory); count=u32(f);expect(0<count<100000,"invalid PCK file count")
    project=None
    for _ in range(count):
        n=u32(f);expect(0<n<=8192 and n%4==0,"invalid PCK entry name length")
        name=exact(f,n).rstrip(b"\0");fields=exact(f,36);pos,size=unpack_from("<QQ",fields)
        expect(f.tell()<=begin+length and pos+base+size<=directory,"invalid PCK data range")
        if name==b"project.binary":
            expect(project is None and unpack_from("<I",fields,32)[0]==0 and 8<=size<=1048576,"invalid packed project.binary")
            project=begin+base+pos,size
    # Executables may align the appended pack before its length/magic footer. Standalone packs do not.
    remaining=begin+length-f.tell()
    expect(project and 0<=remaining<=(15 if embedded else 0) and exact(f,remaining)==bytes(remaining),
           "missing project.binary or malformed PCK directory")
    f.seek(project[0]);return read_settings(exact(f,project[1]))

def runtime_identity(path,target):
    if target=="windows":
        with path.open("rb") as f:return settings_in_pack(f,True)
    with ZipFile(path) as z:
        if target=="android":
            i=z.getinfo("assets/project.binary");expect(i.file_size<=1048576,"oversized Android project settings")
            return read_settings(z.read(i))
        if target=="linux":
            names=[i.filename for i in z.infolist() if i.filename=="Nightwake-Linux-x86_64"]
            expect(len(names)==1,"expected Nightwake Linux binary");name=names[0];embedded=True
        else:
            name={"macos":"Nightwake.app/Contents/Resources/Nightwake.pck","web":"index.pck","ios":"NightwakePreview.pck","switch":"switch/Nightwake/Nightwake.pck"}[target]
            embedded=False
        with z.open(name) as f:return settings_in_pack(f,embedded)

def verify_identity(artifact,target,version,expected_revision=None):
    found=runtime_identity(Path(artifact),target)
    expect(found["application/config/name"]=="Nightwake","unexpected game inside artifact")
    expect(found["application/config/version"]==version,f"{target}: embedded game is {found['application/config/version']}, expected {version}")
    expect(found["application/run/main_scene"]=="res://FlightDeck.tscn",f"{target}: embedded entry scene mismatch")
    stamp=found.get("nightwake_build/source_commit")
    if expected_revision is not None or stamp is not None or tuple(map(int,version.split(".")))>=(4,9,0):
        expect(isinstance(stamp,str) and re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}",stamp),f"{target}: missing or invalid embedded source commit")
        if expected_revision is not None:
            expect(stamp==expected_revision,f"{target}: embedded source commit {stamp} does not match requested {expected_revision}")
    return found
