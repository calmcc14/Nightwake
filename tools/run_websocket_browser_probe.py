"""Export and run the isolated native/WebSocket Chromium integration probe.

Run only inside an isolated checkout/worktree, with Godot export templates,
Node 22+ and Chromium installed. Set GODOT and CHROME to executable paths
if the default names are not appropriate:
    python tools/run_websocket_browser_probe.py --isolated-worktree
No release files or personal browser profiles are touched.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
if sys.argv[1:] != ["--isolated-worktree"] or not (root / ".git").is_file():
    raise SystemExit("Run in a disposable Git worktree with --isolated-worktree.")
godot = os.environ.get("GODOT", "godot")
out = root / ".build-web-probe"
out.mkdir(exist_ok=True)
(out / ".gdignore").touch()
project = root / "project.godot"
presets = root / "export_presets.cfg"
original_project = project.read_bytes()
original_presets = presets.read_bytes()
old_main = b'run/main_scene="res://FlightDeck.tscn"'
old_exclude = b'exclude_filter="docs/*,tests/*,server/*"'
assert old_main in original_project and old_exclude in original_presets
try:
    project.write_bytes(original_project.replace(old_main, b'run/main_scene="res://tests/websocket_browser_probe.tscn"'))
    presets.write_bytes(original_presets.replace(old_exclude, b'exclude_filter="docs/*,server/*"'))
    subprocess.run([godot, "--headless", "--path", str(root), "--export-debug", "Web", str(out / "index.html")], check=True)
finally:
    project.write_bytes(original_project)
    presets.write_bytes(original_presets)
shutil.copyfile(root / "docs/nes-controller.js", out / "nes-controller.js")
subprocess.run(["node", str(root / "tools/smoke_websocket_browser.mjs"), str(out)], cwd=root, env={**os.environ, "GODOT": godot}, check=True)
