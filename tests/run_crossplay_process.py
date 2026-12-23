"""Run the native crossplay fixture as independent Godot processes.
For a mixed-platform test manually use the printed invite on another machine.
"""
import argparse
import os
from pathlib import Path
import queue
import subprocess
import tempfile
import threading

ROOT = Path(__file__).resolve().parents[1]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("godot", help="Native Godot executable")
    ap.add_argument("--guest-godot", help="Second native Godot executable on this machine")
    ap.add_argument("--port", type=int, default=55749)
    args = ap.parse_args()
    cmd = ["--headless", "--max-fps", "60", "--path", str(ROOT), "--script", "res://tests/crossplay_process_regression.gd", "--"]
    processes = []
    lines = queue.Queue()
    with tempfile.TemporaryDirectory(prefix="nw-crossplay-") as tmp:
        try:
            def start(binary, role, parameters):
                profile = Path(tmp, role)
                profile.mkdir()
                env = dict(os.environ, APPDATA=str(profile), XDG_DATA_HOME=str(profile))
                p = subprocess.Popen([binary, *cmd, role, *parameters], env=env,
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                    encoding="utf8", errors="replace")
                processes.append(p)
                def read():
                    for line in p.stdout:
                        lines.put((role, line.rstrip()))
                    lines.put((role, None))
                threading.Thread(target=read, daemon=True).start()
            start(args.godot, "host", ["127.0.0.1", str(args.port)])
            ended = set()
            successes = set()
            while len(ended) < 2:
                role, line = lines.get(timeout=360)
                if line is None:
                    ended.add(role)
                    if role == "host" and len(processes) == 1:
                        raise RuntimeError("Host exited before publishing invite")
                    continue
                print(f"{role}: {line}", flush=True)
                if line.startswith("INVITE ") and role == "host":
                    start(args.guest_godot or args.godot, "guest", [line[7:], "-"])
                if line.startswith("CROSSPLAY PROCESS PASS "):
                    successes.add(role)
                if "SCRIPT ERROR" in line or "Parse Error" in line:
                    raise RuntimeError(line)
            if successes != {"host", "guest"} or any(p.wait(timeout=10) for p in processes):
                raise RuntimeError("Crossplay fixture failed")
            print("Both independent native processes passed")
        finally:
            for p in processes:
                if p.poll() is None:
                    p.terminate()
                    p.wait(timeout=10)

if __name__ == "__main__":
    main()
