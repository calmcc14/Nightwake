NIGHTWAKE: HANDHELD LINK EDITION
==========================

PLAY
Unzip this package. Open Nightwake-GameBoy.gb in a Game Boy emulator.
On Mac, mGBA supports Game Boy ROMs: https://mgba.io/downloads.html
On a handheld, use a compatible flash cartridge with MBC5 and save RAM support.
This is a native monochrome Game Boy (DMG) ROM. Physical hardware is untested.

FLIGHT CONTROLS
D-pad         Move and aim the rail in eight directions
A             Fire the main rail; hold to keep firing
B             Dash. The dot in the HUD fills when dash is ready
Start         Pause/resume
Select        Fire the Scrap Cannon when equipped (costs 1 scrap)
Other equipped secondaries fire automatically in range

TITLE AND DOCK
At title: A cycles Campaign, Gauntlet and Link Cable Versus; B picks a solo ship.
Start launches. In Campaign, Select opens the unlocked checkpoint list.
In Gauntlet, Select cycles Classic, Reverse, and Crosscut boss circuits.
Between campaign stages: Left/Right changes set; Up/Down browses.
A buys an item, claims a module rank, or equips a hardpoint.
Select cycles Exchange, Modules, Hardpoints, Freight Desk. Start departs.
At the Freight Desk, A loads/unloads next-dock cargo: +8 if you never dash.
B repairs one hull for four scrap. Each dock grants one free module rank.

TWO-PLAYER LINK CABLE VERSUS
Use the same updated ROM on both Game Boys. Connect a compatible Game Link
Cable before starting. In emulators, use a paired Game Boy link session, not
two unrelated windows. RetroArch's SameBoy core supports this under the
2 Player Game Boy Link subsystem:
https://docs.libretro.com/library/sameboy/

On each title screen, press A until LINK CABLE VERSUS appears, then Start.
On one Game Boy press A to HOST. On the other press B to JOIN.
When both see RIVAL CONNECTED, the host presses Start.

Both players get the same Rail ship and a 60-second round. Shoot enemies
to score; the highest score wins and a tie is a draw. Falling behind even
one point activates Surge. A lead of 40, 80, or 120 points increases the
trailing pilot's Surge tier further. Surge makes enemies spawn faster and
raises the number that can be on screen from two to up to five. If you
lose your hull, you respawn after two seconds and keep your score.
The VS round does not change solo saves. An unplugged cable ends a round
without declaring a winner. Press Start on the result screen to rematch.

CONTENT AND SAVES
The solo campaign has 10 stages with two enemy waves and a boss each.
The separate 16-boss gauntlet reuses four attack families with tougher variants.
Three ships, 148 Exchange items, 28 item sets, 27 module entries, 10 secondaries.
Module/item effects and combat are adapted for the handheld, not identical
to the SNES or Godot versions. The campaign is still single-player.
Save RAM stores the high score and the furthest campaign chapter unlocked.
Continuing starts that chapter with fresh equipment and a scrap allowance;
it does not restore a mid-stage run or inventory. A retry within the current
run keeps your gear. Keep the emulator's battery-save file with the ROM.

BUILD FROM SOURCE
Requires GBDK-2020 4.5.0 and make. Art can be regenerated with Python 3.
    make GBDK_HOME=/absolute/path/to/gbdk
    python3 -m pip install pyboy pillow
    make test GBDK_HOME=/absolute/path/to/gbdk
The test boots the release ROM in PyBoy in original Game Boy mode. It defeats
a normally spawned enemy with input, exercises the progression using controlled
combat setups, buys all 148 items, checks 28 sets and all ten secondaries,
and reloads the cartridge save to verify checkpoint restoration.

LINK REGRESSION
The included test_link.py connects two emulated original Game Boys at
their serial bit callbacks, checks real controller scoring and catch-up
spawns, then tests timed results, ties, role changes and unplugging.
Tested using SameBoy 1.0.3 (Linux). A physical cable was not tested.

With the SameBoy shared library built locally, also build the small
host-side test helper:
    mkdir -p toolchain/vs
    cc -O2 -shared -fPIC -o toolchain/vs/link_clock.so test_link_clock.c
    python3 test_link.py /absolute/path/to/libsameboy.so
