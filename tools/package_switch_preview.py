"""Build the full original-Switch homebrew preview using the known Nightwake 4.4.0 open runtime."""
import argparse
from hashlib import sha256
import os
from pathlib import Path
import re
import shutil
import struct
import sys
import tarfile
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED
from package_release import ROOT, require, run, version_check, stamp_source
from release_preflight import archive_names, check_switch, digest
from runtime_identity import verify_identity

BASE_SHA256 = "afe9a8fd599fa147c2d115976e6dbe9e1506f3eb2d2739a0d763e5580172ab1b"
PRESET = """[preset.0]
name="Switch Game Data"
platform="Linux"
runnable=false
custom_features="switch,console,arm64,astc"
export_filter="all_resources"
include_filter=""
exclude_filter="docs/*,tests/*,server/*,build/*,toolchain/*,release/*"

[preset.0.options]
binary_format/architecture="arm64"
"""
def stamp(nro, version):
    data=bytearray(nro); require(data[16:20]==b"NRO0","bad NRO")
    off=struct.unpack_from("<I",data,24)[0];require(data[off:off+4]==b"ASET","bad ASET")
    loc,sz=struct.unpack_from("<QQ",data,off+24)
    require(sz==0x4000 and off+loc+sz<=len(data),"bad NACP range")
    pos=off+loc+0x3060;v=version.encode("ascii")
    require(len(v)<16 and data[pos:pos+16].split(b"\0",1)[0]==b"4.4.0","unexpected version field")
    # Only the 16-byte display version in our own metadata is replaced; never edit executable code.
    data[pos:pos+16]=v.ljust(16,b"\0"); return data

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot",default=os.environ.get("GODOT4","godot"));ap.add_argument("--revision",required=True)
    ap.add_argument("--base-4-4",type=Path,required=True,help="Previously published original-Switch preview ZIP")
    ap.add_argument("--out",type=Path,required=True,help="New output ZIP; existing files will not be overwritten")
    args=ap.parse_args(); require(os.name=="nt" or sys.platform.startswith("linux"),"use Windows or Linux")
    require(digest(args.base_4_4)==BASE_SHA256,"expected the published 4.4.0 homebrew preview (no retail SDK)")
    require(not args.out.exists(),"output already exists")
    gd=shutil.which(args.godot);require(gd and run([gd,"--version"],capture_output=True,text=True).stdout.startswith("4.7.2.stable."),"Godot 4.7.2 required")
    revision=run(["git","rev-parse","--verify","--end-of-options",args.revision+"^{commit}"],cwd=ROOT,capture_output=True,text=True).stdout.strip()
    require(re.fullmatch("[a-f0-9]{40,64}",revision),"invalid source commit")
    base=ROOT/".build";base.mkdir(exist_ok=True)
    work=Path(tempfile.mkdtemp(prefix="switch-"+revision[:8]+"-",dir=base));print("Staging:",work,flush=True)
    src=work/"source";src.mkdir();arc=work/"source.tar"
    run(["git","archive","--output="+str(arc),revision,"--","project.godot","export_presets.cfg","*.tscn","assets","scripts"],cwd=ROOT)
    with tarfile.open(arc) as a:a.extractall(src,filter="data")
    version=version_check(src);stamp_source(src,revision);(src/"export_presets.cfg").write_text(PRESET,encoding="utf-8")
    home=work/"private-profile";home.mkdir()
    env=dict(os.environ,APPDATA=str(home),LOCALAPPDATA=str(home),XDG_DATA_HOME=str(home/"data"),XDG_CONFIG_HOME=str(home/"cfg"),XDG_CACHE_HOME=str(home/"cache"))
    def engine(label,*commands,cwd=src):
        path=work/(label+".log")
        with path.open("wb") as f: run([gd,"--headless","--audio-driver","Dummy",*commands],cwd=cwd,env=env,stdout=f,stderr=-2,timeout=600)
        for line in path.read_text(errors="replace").splitlines(): require(not line.startswith(("SCRIPT ERROR:","ERROR:")),f"{label}: {line[:160]}")
    pck=work/"Nightwake.pck"
    engine("import","--path",src,"--editor","--import")
    engine("export","--path",src,"--export-pack","Switch Game Data",pck)
    engine("exact-desktop-smoke","--main-pack",pck,"--quit-after","180",cwd=work)
    with ZipFile(args.base_4_4) as old:
        names=archive_names(old); require(old.testzip() is None,"damaged original archive")
        files={n:old.read(n) for n in names if n.startswith("Third-party/") and not n.endswith("/")}
        name="switch/Nightwake/Nightwake.nro"; files[name]=stamp(old.read(name),version)
        prior=old.read("README.txt").decode(); common=prior[prior.index("For an original Nintendo"):]
    files["README.txt"]=(f"NIGHTWAKE {version} | ORIGINAL SWITCH HOMEBREW PREVIEW\n\nFull Nightwake game from commit {revision}.\n\n"+common).replace("embedded 4.4.0 metadata",f"embedded {version} metadata").encode()
    files["switch/Nightwake/Nightwake.pck"]=pck.read_bytes()
    files["Build/REBUILD.txt"]=b"See tools/package_switch_preview.py in the game source commit identified in README.txt. Supply the published 4.4.0 Switch preview as the known, licensed runtime. No official Nintendo tools, retail install, physical device or emulator test are implied.\n"
    files["SHA256SUMS.txt"]="".join(sha256(b).hexdigest()+"  "+n+"\n" for n,b in sorted(files.items())).encode()
    temp=work/"package.zip"
    with ZipFile(temp,"x",ZIP_DEFLATED,compresslevel=6) as z:
        for n,b in sorted(files.items()):z.writestr(n,b)
    check_switch(temp,revision,version)
    verify_identity(temp,"switch",version,revision)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    with temp.open("rb") as srcfile,args.out.open("xb") as outfile:shutil.copyfileobj(srcfile,outfile)
    print("Desktop game-data smoke and Switch archive verification passed; native boot untested.")
    print(args.out,args.out.stat().st_size,digest(args.out))
if __name__=="__main__":main()
