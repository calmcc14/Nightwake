"""Verify a staged Nightwake release against an independently supplied source SHA and version."""
from __future__ import annotations
import argparse
from hashlib import sha256, file_digest
import json
import os
from pathlib import Path, PurePosixPath
import re
import struct
import sys
from tempfile import NamedTemporaryFile
from zipfile import ZipFile
from package_release import ROOT, EXPORT_INPUTS, TARGETS, require, verify
from runtime_identity import verify_identity

NAMES = {"windows":"Nightwake.exe","macos":"Nightwake-macOS.zip","linux":"Nightwake-Linux-x86_64.zip",
         "web":"Nightwake-Web.zip","android":"Nightwake-Android-Preview.apk","ios":"Nightwake-iOS-Xcode-Unsigned.zip"}
SWITCH = "Nightwake-Switch-Full-Homebrew-Preview.zip"
SUMS = "Nightwake-SHA256SUMS.txt"
WEB = {"index.html","index.js","index.wasm","index.pck","index.apple-touch-icon.png","index.audio.position.worklet.js",
       "index.audio.worklet.js","index.icon.png","index.png","nes-controller.js"}

def digest(path):
    with path.open("rb") as f:
        return file_digest(f,"sha256").hexdigest()

def archive_names(z):
    names=z.namelist()
    require(len(names)==len(set(names)), "duplicate ZIP members")
    for n in names:
        p=PurePosixPath(n)
        require(not p.is_absolute() and ".." not in p.parts and "\\" not in n and ":" not in n,
                "unexpected path in ZIP")
    return set(names)

def check_switch(path, revision, version):
    nro="switch/Nightwake/Nightwake.nro"; pck="switch/Nightwake/Nightwake.pck"
    with ZipFile(path) as z:
        names=archive_names(z)
        require({nro,pck,"README.txt","SHA256SUMS.txt","Third-party/Godot-LICENSE.txt"}<=names,"incomplete Switch archive")
        require(z.testzip() is None,"damaged Switch ZIP")
        readme=z.read("README.txt").decode()
        require(revision in readme and version in readme,"Switch source/version mismatch")
        hashes={}
        for line in z.read("SHA256SUMS.txt").decode().splitlines():
            h,n=line.split("  ",1)
            require(n not in hashes and re.fullmatch("[a-f0-9]{64}",h),"duplicate or invalid Switch digest")
            hashes[n]=h
        for n in (nro,pck):
            with z.open(n) as fp: require(file_digest(fp,"sha256").hexdigest()==hashes[n],"Switch member hash mismatch")
        with z.open(pck) as fp: require(fp.read(4)==b"GDPC","invalid Switch game pack")
        with z.open(nro) as fp:
            h=fp.read(32); require(h[16:20]==b"NRO0","missing NRO header")
            off=struct.unpack_from("<I",h,24)[0]; size=z.getinfo(nro).file_size
            require(32<=off<=size-56,"invalid NRO asset offset")
            fp.seek(off); assets=fp.read(56); require(assets[:4]==b"ASET","missing NRO asset table")
            for i in range(3):
                start,length=struct.unpack_from("<QQ",assets,8+16*i)
                require(start>=56 and length>0 and off+start+length<=size,"invalid NRO asset range")
                if i==1:
                    require(length>=0x3070,"truncated NACP"); fp.seek(off+start+0x3060)
                    require(fp.read(16).split(b"\0",1)[0].decode()==version,"stale Switch metadata")

def validate(folder, revision, version, targets, switch=False):
    require(re.fullmatch("[a-f0-9]{40}|[a-f0-9]{64}",revision),"supply a full source commit SHA")
    require(re.fullmatch(r"\d+\.\d{1,2}\.\d{1,2}",version),"invalid release version")
    targets=list(targets); require(targets and len(set(targets))==len(targets),"duplicate or empty target set")
    names={NAMES[t] for t in targets}; manifest=folder/"manifest.json"
    require(manifest.is_file() and not manifest.is_symlink(),"missing manifest")
    data=json.loads(manifest.read_text(encoding="utf-8")); require(data["version"]==version and data["git_commit"]==revision,"manifest is from another release/commit")
    require(str(data["godot"]).startswith("4.7.2.stable."),"unexpected Godot version")
    artifacts=data["artifacts"]; require(isinstance(artifacts,list) and len(artifacts)==len(names),"missing, duplicate or extra manifest entries")
    require({x["name"] for x in artifacts}==names,"artifact inventory does not match requested targets")
    allowed=names|{"manifest.json",SUMS}|({SWITCH} if switch else set())
    require(not any(p.name not in allowed or p.is_symlink() or not p.is_file() for p in folder.iterdir()),"unexpected file/directory in release; use a clean staging directory")
    hashes={"manifest.json":digest(manifest)}
    for target in targets:
        n=NAMES[target]; row=next(a for a in artifacts if a["name"]==n); path=folder/n
        require(path.is_file() and path.stat().st_size==row["bytes"],f"{n}: missing or wrong byte count")
        hashes[n]=digest(path); require(hashes[n]==row["sha256"],f"{n}: SHA-256 mismatch")
        if target!="windows":
            with ZipFile(path) as z: archive_names(z)
        verify(target,path,version)
        verify_identity(path,target,version,revision)
    if switch:
        require((folder/SWITCH).is_file(),"missing requested Switch preview")
        check_switch(folder/SWITCH,revision,version); verify_identity(folder/SWITCH,"switch",version,revision)
        hashes[SWITCH]=digest(folder/SWITCH)
    return hashes

def guard_web_mirror(repo, docs, folder, revision):
    """Protect a live checkout's Pages files from a superseded build or concurrent edits."""
    import subprocess
    repo=Path(repo).resolve();docs=Path(docs).resolve()
    require(docs==repo/"docs","Pages mirroring must target the tracked project docs directory")
    def git(*args):
        return subprocess.run(["git",*args],cwd=repo,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=True).stdout
    # Distinguish committed, indexed, unstaged and new/untracked inputs. Never modify Git to make a check pass.
    comparisons=([revision,"HEAD"],["--cached",revision],[revision])
    for scope in comparisons:
        require(not git("diff","--name-only","-z",*scope,"--",*EXPORT_INPUTS),
                "Pages mirror refused: game source differs from the requested build; rebuild the current commit")
    require(not git("ls-files","--others","--exclude-standard","-z","--",*EXPORT_INPUTS),
            "Pages mirror refused: project has uncommitted new game inputs")
    generated=sorted(WEB-{"nes-controller.js"}); paths=["docs/"+n for n in generated]
    status=git("status","--porcelain=v1","--no-renames","--untracked-files=all","-z","--",*paths)
    with ZipFile(folder/NAMES["web"]) as z:
        for record in status.split(b"\0"):
            if not record:continue
            path=record[3:].decode("utf-8");name=Path(path).name
            require(path in paths and record[:1]==b" ","Pages mirror refused: generated file is staged, untracked or conflicted: "+path)
            file=docs/name
            require(file.is_file() and not file.is_symlink(),"Pages mirror refused: generated file was removed: "+path)
            with z.open(name) as src:
                require(digest(file)==file_digest(src,"sha256").hexdigest(),"Pages mirror refused: generated file has local edits: "+path)

def sync_web(folder, docs):
    # Handwritten controller helper stays in source control; checkout EOLs may differ.
    with ZipFile(folder/NAMES["web"]) as z:
        require(archive_names(z)==WEB,"Web export file inventory changed; review before deploying")
        helper=docs/"nes-controller.js"
        require(helper.is_file() and not helper.is_symlink(),"missing controller source")
        require(z.read(helper.name).decode().splitlines()==helper.read_text(encoding="utf-8").splitlines(),"controller helper differs")
        for n in WEB-{helper.name}:
            out=docs/n; require(not out.is_symlink(),"unexpected symlink in docs")
        for n in sorted(WEB-{helper.name}):
            content=z.read(n); out=docs/n
            if out.exists() and digest(out)==sha256(content).hexdigest(): continue
            with NamedTemporaryFile(dir=docs,delete=False) as tmp: tmp.write(content); name=tmp.name
            os.replace(name,out)

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("directory",type=Path); ap.add_argument("--revision",required=True); ap.add_argument("--version",required=True)
    ap.add_argument("--targets",nargs="+",choices=sorted(TARGETS),default=list(TARGETS))
    ap.add_argument("--switch",action="store_true",help="Also require and validate a separately built original Switch homebrew preview")
    ap.add_argument("--write-checksums",action="store_true"); ap.add_argument("--sync-web",metavar="DOCS",type=Path)
    args=ap.parse_args()
    hashes=validate(args.directory,args.revision,args.version,args.targets,args.switch)
    if args.sync_web:
        require("web" in args.targets,"no verified Web artifact selected")
        guard_web_mirror(ROOT,args.sync_web,args.directory,args.revision)
        sync_web(args.directory,args.sync_web)
    sums="".join(f"{h}  {n}\n" for n,h in sorted(hashes.items()))
    if args.write_checksums: (args.directory/SUMS).write_bytes(sums.encode())
    elif (args.directory/SUMS).exists(): require((args.directory/SUMS).read_text()==sums,"existing checksum file does not match")
    print(f"Verified {len(hashes)-1} packages at {args.revision[:12]} (Nightwake {args.version}).")
    print(sums,end="")
if __name__=="__main__":
    try: main()
    except (ValueError,KeyError,OSError) as e: sys.exit(f"Preflight failed: {e}")
