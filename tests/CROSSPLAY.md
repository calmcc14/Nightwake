# Native crossplay smoke test

Run from the Nightwake source checkout after importing resources in Godot 4.7.2:

```
python tests/run_crossplay_process.py /path/to/native-godot
```

Two independent processes connect using real ENet UDP packets on port 55749
(change with `--port`). The launcher allocates disposable application data
directories for each process. A second compatible Godot executable on the same
machine may be supplied with `--guest-godot`.

To test two different native computers, use the same source revision and Godot
version on both. Use disposable application data (APPDATA on Windows,
XDG_DATA_HOME on Linux; a disposable home/profile on macOS) on test machines;
do not use installed game saves. Start the host on a private LAN:

```
godot --headless --path . --script res://tests/crossplay_process_regression.gd -- host <reachable-lan-ip> 55749
```

Copy the host's printed INVITE token to the other test machine and run before
the five-minute join timeout:

```
godot --headless --path . --script res://tests/crossplay_process_regression.gd -- guest "<invite-code>" -
```

A successful run must report CROSSPLAY PROCESS PASS on both computers and show
the actual OS, engine version and protocol. The test uses isolated fixture
inventories, an authenticated friend exchange, durable card reload, a traded
card equipped in co-op, and a deterministic host completion fixture with a
known score. It does not Play through a real campaign stage.

Passing two processes on one computer is not proof of compatibility on a
different operating system or physical hardware. Windows/macOS/Linux
pairing requires actually running the commands on those operating systems;
Android/iOS require a compatible exported build and a separate device test.
This test covers native ENet only, not browsers, legacy consoles or Internet
routing. It does not configure firewalls or expose a public service.
