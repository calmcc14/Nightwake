"""Boot a digest-pinned Nightwake desktop artifact on this OS without installing it."""
import argparse
from hashlib import file_digest
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile
from package_release import verify
from release_preflight import archive_names
from runtime_identity import verify_identity

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("artifact",type=Path);ap.add_argument("--version",required=True);ap.add_argument("--sha256",required=True)
    ap.add_argument("--revision",help="Also verify embedded source SHA (4.9+)")
    args=ap.parse_args();path=args.artifact.resolve()
    target={"darwin":"macos","win32":"windows","linux":"linux"}.get(sys.platform)
    if not target:ap.error("requires native Windows, macOS or Linux")
    if not re.fullmatch("[0-9a-fA-F]{64}",args.sha256):ap.error("supply an independently obtained full SHA-256")
    with path.open("rb") as f:
        if file_digest(f,"sha256").hexdigest()!=args.sha256.lower():ap.error("artifact SHA-256 does not match")
    verify(target,path,args.version);identity=verify_identity(path,target,args.version,args.revision)
    with tempfile.TemporaryDirectory(prefix="nightwake-native-qa-") as d:
        qa=Path(d);home=qa/"home";home.mkdir();(home/"Library/Application Support").mkdir(parents=True)
        env=dict(os.environ,HOME=str(home),APPDATA=str(home/"roaming"),LOCALAPPDATA=str(home/"local"),CFFIXED_USER_HOME=str(home),
                 XDG_DATA_HOME=str(home/"data"),XDG_CONFIG_HOME=str(home/"config"),XDG_STATE_HOME=str(home/"state"),XDG_CACHE_HOME=str(home/"cache"))
        for name in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_CACHE_HOME"):Path(env[name]).mkdir()
        if target=="windows":exe=path
        elif target=="linux":
            exe=qa/"Nightwake-Linux-x86_64"
            with ZipFile(path) as z:
                archive_names(z)
                with z.open(exe.name) as src,exe.open("xb") as dst:shutil.copyfileobj(src,dst)
            exe.chmod(0o700)
        else:
            with ZipFile(path) as z:archive_names(z)
            subprocess.run(["/usr/bin/ditto","-x","-k",str(path),str(qa)],check=True)
            app=qa/"Nightwake.app";subprocess.run(["/usr/bin/codesign","--verify","--deep","--strict",str(app)],check=True)
            exe=app/"Contents/MacOS/Nightwake"
        run=subprocess.run([str(exe),"--headless","--audio-driver","Dummy","--fixed-fps","60","--quit-after","180",
            "--log-file",str(qa/"startup.log"),"--verbose"],cwd=qa,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=120)
        logpath=qa/"startup.log";out=run.stdout.decode(errors="replace")+(logpath.read_text(errors="replace") if logpath.is_file() else "")
        errors=[x for x in out.splitlines() if re.match(r"^(SCRIPT ERROR|ERROR):",x)]
        scenes=["FlightDeck","FlightGame"]
        loaded=all(re.search(r"Completed load.*res://"+s+r"\.tscn",out,re.I) for s in scenes)
        if run.returncode or errors or not loaded:
            print("\n".join(errors[:6]) or out[-3500:],file=sys.stderr);sys.exit(f"Native smoke failed (exit={run.returncode}, both scenes={loaded})")
        print(f"PASS: {target} (host: {platform.machine()}) | Nightwake {identity['application/config/version']} | {args.sha256.lower()}")
        if "nightwake_build/source_commit" in identity:print("Embedded source:",identity["nightwake_build/source_commit"])
        print("Headless native launch: FlightDeck + FlightGame loaded; quit after 180 fixed frames. Not a controller, audio, GPU or device playtest.")
if __name__=="__main__":main()
