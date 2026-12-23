"""Build Nightwake previews from a single git commit on Windows; Python 3.12+, Godot 4.7.2."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import struct
import subprocess
import tarfile
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED
from apple_slices import correct_export, verify_xcode
from install_identity import verify_apple_network_prompt, verify_android, verify_ios, ios_build_version, MAC_ID
from runtime_identity import verify_identity

ROOT = Path(__file__).resolve().parents[1]
EXPORT_INPUTS = ("project.godot", "export_presets.cfg", "*.tscn", "assets", "scripts", "docs/nes-controller.js")
TARGETS = {
    "windows": ("Windows Desktop", "Nightwake.exe", ["windows_release_x86_64.exe"]),
    "macos": ("macOS", "Nightwake-macOS.zip", ["macos.zip"]),
    "linux": ("Linux", "Nightwake-Linux-x86_64.zip", ["linux_release.x86_64"]),
    "web": ("Web", "web/index.html", ["web_nothreads_release.zip"]),
    "android": ("Android Preview", "Nightwake-Android-Preview.apk", ["android_debug.apk"]),
    "ios": ("iOS Preview", "xcode/NightwakePreview.ipa", ["ios.zip"]),
}

def run(cmd, **kw):
    return subprocess.run([str(x) for x in cmd], check=True, **kw)

def stamp_source(src, revision):
    """Write nonsecret provenance only into the commit's isolated export copy."""
    if not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}",revision):
        raise ValueError("expected an immutable full git commit")
    path=src/"project.godot"; data=path.read_text(encoding="utf-8")
    if re.search(r"^\[nightwake_build\]\s*$",data,re.M):
        raise ValueError("nightwake_build is reserved for release provenance")
    path.write_bytes((data.rstrip()+"\n\n[nightwake_build]\nsource_commit=\""+revision+"\"\n").encode("utf-8"))

def version_check(src):
    def field(data, key):
        m = re.search(r"^" + re.escape(key) + r'="([^"]+)"\s*$', data, re.M)
        if not m:
            raise ValueError(f"Missing {key}")
        return m[1]
    version = field((src / "project.godot").read_text(encoding="utf-8"), "config/version")
    if not re.fullmatch(r"\d+\.\d{1,2}\.\d{1,2}", version):
        raise ValueError(f"Expected major.minor.patch, got {version}")
    major, minor, patch = map(int, version.split("."))
    cfg = (src / "export_presets.cfg").read_text(encoding="utf-8")
    for key in ["application/short_version", "version/name"]:
        vals = re.findall(r"^" + re.escape(key) + r'="([^"]*)"', cfg, re.M)
        if not vals or set(vals) != {version}:
            raise ValueError(f"{key} metadata {vals} does not match {version}")
    if f"version/code={major*10000+minor*100+patch}\n" not in cfg:
        raise ValueError("Stale Android build number")
    if (major,minor,patch)>=(5,0,0):
        apple_builds=re.findall(r'^application/version="([^"]*)"$',cfg,re.M)
        if sorted(apple_builds)!=sorted([version,ios_build_version(version)]):
            raise ValueError("Stale Apple build numbers")
    for preset, _, _ in TARGETS.values():
        if f'name="{preset}"' not in cfg:
            raise ValueError(f"Missing preset {preset}")
    return version

def checked_zip(folder, target):
    with ZipFile(target, "x", ZIP_DEFLATED, compresslevel=5) as archive:
        for f in sorted(folder.rglob("*")):
            if f.is_file():
                archive.write(f, f.relative_to(folder).as_posix())
    return target

def require(condition, message):
    if not condition:
        raise ValueError(message)

def verify(target, artifact, version):
    require(artifact.stat().st_size > 1024, f"{artifact.name}: empty or missing")
    if target == "windows":
        with artifact.open("rb") as f:
            head = f.read(64)
            require(head[:2] == b"MZ", "missing Windows header")
            f.seek(struct.unpack_from("<I", head, 60)[0])
            require(f.read(6) == b"PE\0\0\x64\x86", "not an x86-64 Windows executable")
        return
    with ZipFile(artifact) as z:
        require(z.testzip() is None, f"{artifact}: damaged ZIP entry")
        names = z.namelist()
        if target == "macos":
            p = next(n for n in names if n.endswith("/Contents/Info.plist"))
            info = plistlib.loads(z.read(p))
            verify_apple_network_prompt(info,version)
            require(info["CFBundleShortVersionString"] == version and info["CFBundleVersion"] == version, "stale Mac version")
            require(info["CFBundleIdentifier"] == MAC_ID, "unexpected macOS bundle ID")
            with z.open(p.replace("Info.plist", "MacOS/" + info["CFBundleExecutable"])) as f:
                magic, count = struct.unpack(">II", f.read(8))
                require(magic == 0xCAFEBABE and count == 2, "not a universal app")
                require({struct.unpack(">5I", f.read(20))[0] for _ in range(count)} ==
                        {0x01000007, 0x0100000c}, "wrong Mac architectures")
        elif target == "linux":
            for i in z.infolist():
                with z.open(i) as f:
                    h = f.read(20)
                if h[:6] == b"\x7fELF\x02\x01" and h[18:20] == b"\x3e\x00" and (i.external_attr >> 16) & 0o111:
                    break
            else:
                raise ValueError("missing Linux x86-64 executable with execute bit")
        elif target == "android":
            verify_android(z,version)
        elif target == "ios":
            verify_xcode(z)
            verify_ios(z,version)
            require(any(n.endswith("NightwakePreview.pck") for n in names), "missing iOS game pack")
        elif target == "web":
            require({"index.html","nes-controller.js","index.pck","index.wasm","index.js"} <= set(names), "missing Web files")
            require(b"nes-controller.js" in z.read("index.html"), "controller bootstrap not linked")
            with z.open("index.wasm") as f:
                require(f.read(4) == b"\0asm", "invalid WebAssembly")

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot", default=os.environ.get("GODOT4", "godot"))
    ap.add_argument("--revision", default="HEAD", help="Committed source; uncommitted edits are never included")
    ap.add_argument("--targets", nargs="+", default=list(TARGETS), choices=TARGETS)
    ap.add_argument("--out", type=Path, help="New empty destination for verified distributable files only")
    ap.add_argument("--check", action="store_true", help="Validate working-copy metadata only; no export")
    ap.add_argument("--android-settings", type=Path, help="Local Godot editor settings with JDK/SDK and preview keystore; never included in artifacts")
    args = ap.parse_args()
    if args.check:
        print("Preset metadata OK:", version_check(ROOT)); return
    require(os.name == "nt", "This wrapper is for a Windows export host")
    engine = shutil.which(args.godot)
    require(engine, "Set GODOT4 or pass --godot pointing to Godot's console executable")
    gdver = run([engine, "--version"], capture_output=True, text=True).stdout.strip()
    require(gdver.startswith("4.7.2.stable"), f"Expected 4.7.2.stable; got {gdver}")
    commit = run(["git","rev-parse","--verify","--end-of-options",args.revision+"^{commit}"], cwd=ROOT,capture_output=True,text=True).stdout.strip()
    require(re.fullmatch(r"[0-9a-f]{40,64}", commit), "invalid Git revision")
    base = ROOT / ".build"
    base.mkdir(exist_ok=True)
    release = Path(tempfile.mkdtemp(prefix=f"nightwake-{commit[:8]}-",dir=base))
    print("Output:", release, flush=True)
    src = release / "source"; src.mkdir()
    tar = release / "source.tar"
    run(["git","archive","--format=tar",f"--output={tar}",commit,"--",*EXPORT_INPUTS], cwd=ROOT)
    with tarfile.open(tar) as a:
        a.extractall(src, filter="data")
    version = version_check(src)
    stamp_source(src,commit)
    cfg = src/"export_presets.cfg"
    # Valid placeholder required for project-only export; Xcode users select their own team.
    cfg.write_text(cfg.read_text(encoding="utf-8").replace('application/app_store_team_id=""',
                   'application/app_store_team_id="0000000000"'),encoding="utf-8")
    profile = release/"private-profile"
    local_godot = Path(os.environ["APPDATA"])/"Godot"
    sub = Path("export_templates")/"4.7.2.stable"
    dst = profile/"Godot"/sub; dst.mkdir(parents=True)
    for name in sorted({"icudt_godot.dat", *(n for t in args.targets for n in TARGETS[t][2])}):
        origin = local_godot/sub/name
        try: os.link(origin,dst/name)
        except OSError: shutil.copyfile(origin,dst/name)
    settings = args.android_settings or local_godot/"editor_settings-4.7.tres"
    if "android" in args.targets:
        require(settings.is_file(), "Pass --android-settings for local preview signing")
        shutil.copyfile(settings, profile/"Godot"/"editor_settings-4.7.tres")
    env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile))
    def godot(label, *arguments, exe=engine, cwd=src):
        log = release/(label+".log")
        with log.open("wb") as output:
            run([exe, "--headless","--audio-driver","Dummy",*arguments],env=env,stdout=output,stderr=subprocess.STDOUT,timeout=900,cwd=cwd)
        for line in log.read_text(errors="replace").splitlines():
            if re.match(r"^(SCRIPT ERROR|ERROR):",line):
                raise RuntimeError(f"{label} failed; see {log.name}: {line[:160]}")
    godot("import","--path",src,"--editor","--import")
    manifest = {"version":version,"git_commit":commit,"godot":gdver,"artifacts":[]}
    # Only explicitly listed files under artifacts are distributable; never upload the staging/profile/logs.
    out = args.out.resolve() if args.out else release/"artifacts"
    out.mkdir(parents=True, exist_ok=True)
    require(not any(out.iterdir()), f"Refusing nonempty artifact directory: {out}")
    for target in dict.fromkeys(args.targets):
        preset, name, _ = TARGETS[target]
        file = release/name; file.parent.mkdir(exist_ok=True)
        print("Building",target,flush=True)
        godot(target,"--path",src, "--export-debug" if target=="android" else "--export-release",preset,file)
        if target=="web":
            shutil.copyfile(src/"docs/nes-controller.js",file.parent/"nes-controller.js")
            file=checked_zip(file.parent,out/"Nightwake-Web.zip")
        elif target=="ios":
            actual = dict(correct_export(file.parent))
            ios_note = "Actual Godot runtime slices: device=" + ",".join(actual["device"]) + "; simulator=" + ",".join(actual["simulator"]) + ". Check simulator architecture before building.\n"
            (file.parent/"START-HERE-Xcode.txt").write_text(ios_note + "Unsigned project only. Open NightwakePreview.xcodeproj on a Mac, choose your signing team, then build for an authorized device. To preserve an existing installation, verify the team and bundle ID first. Do not uninstall the game or override device-management restrictions.\n")
            file=checked_zip(file.parent,out/"Nightwake-iOS-Xcode-Unsigned.zip")
        else:
            file=file.rename(out/file.name)
        verify(target,file,version)
        verify_identity(file,target,version,commit)
        if target=="windows":
            smoke = release/"runtime-smoke"; smoke.mkdir()
            godot("windows-smoke","--quit-after","120",exe=file,cwd=smoke)
        with file.open("rb") as f:
            digest=hashlib.file_digest(f,"sha256").hexdigest()
        manifest["artifacts"].append({"name":file.name,"bytes":file.stat().st_size,"sha256":digest,
                "validation":"headless startup and PE header" if target=="windows" else "archive structure; not device playtested"})
    (out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
    print("Verified. Publish only:", out)
if __name__=="__main__":
    main()
