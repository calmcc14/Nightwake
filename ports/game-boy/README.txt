NIGHTWAKE: GAME BOY FAMILY
=================================

WHICH FILE DO I OPEN?

Original Game Boy, Game Boy Pocket, Game Boy Light
  Nightwake-GameBoy.gb           Monochrome build
Game Boy Color
  Nightwake-GameBoyColor.gbc     Custom color palettes for different sectors
Game Boy Advance, Advance SP, Game Boy Micro
  Nightwake-Advance.gba         Native Advance cartridge, widescreen frame
  The Micro cannot play .gb or .gbc cartridges.

Extract the ZIP and load the corresponding ROM in an emulator or on a
compatible flash cartridge. For solo play, mGBA supports all three ROM
formats: https://mgba.io/downloads.html
The cartridges contain the 10-stage solo campaign, 16-boss gauntlet,
148 Exchange items, 27 module entries, and 10 secondary weapons.
Each stores a solo high score and chapter unlocks; no mid-run save.
The GB and Color ROMs now use a 64 KiB MBC5 battery cartridge, with the
same SRAM bank and save layout as the previous 32 KiB builds. Use a
compatible MBC5 flash cartridge. Advance remains a 64 KiB native ROM.
Existing Pilot Cards are setup favorites; the main game's collectible
Ship Cards and badge system are not yet available on these cartridges.
On Advance and SP, the older cartridges are an alternative to the new
native Advance cartridge. Do not mix the older and native ROMs in a link match.

5.0 PILOT CARDS
At the Campaign or Gauntlet title, choose the ship and (for Gauntlet) boss
circuit you like, then press Up to open the two Pilot Cards. Left/Right
selects a card. Select saves the current setup. To replace a saved card,
confirm with A or cancel with B. A on a saved card recalls that setup to
the title but never launches it; B leaves without applying. These are
setup favorites, not level saves or free gear. Each cartridge stores two
validated copies per slot in a distinct area of battery RAM. Existing
high scores, campaign checkpoints and Ace stamps are not touched. Race
Modes (both cable Versus and Score Trial) keep their fair stock Rail ship.

4.9 SOLO SCORE TRIAL
At the title, press A twice to reach LINK VS / SOLO TRIAL. Press Start to
open Race Modes. Up/Down switches the solo duration between the default
60-second Score Trial and a 30-second Score Sprint. Start launches the
selected solo mode; A/B still host/join a 60-second two-system cable race.
Hold A for rail, B to dash.
Score 10, 15, 20 or 25 points per enemy. Losing your hull respawns your
ship after two seconds; points remain. There is no opponent/pressure in
solo. Start pauses the timer. While paused, Start resumes, A offers a
confirmed restart at the selected duration, or B leaves without recording
that attempt.
Race Modes labels the cable duration separately from your selected solo time.
Results report the first positive session best or the exact points gained
above (or still behind) your previous best for that duration.
Restarting resets the score and respawn timer, but retains your session best.
Beat your own session best; A rematches after time is up, Start returns to
Race Modes. Each duration has its own session best until power-off/reset;
no change to campaign saves.

4.8 WING LINK: COMPLEMENTARY FITTINGS
Your campaign ship has one paid-gear rebate per run. Rail pairs power
with fire rate, Swift pairs speed with dash recovery, and Bulwark pairs
hull with shield. The Exchange shows both categories and a 0/2, 1/2 or
2/2 readout on its normal gear tab. Buy a fitting in each category, in
either order, to receive 5 scrap immediately. Items keep their usual price
and effects. Matching-category duplicates, repairs, and free modules do not
advance or repeat a payout. Recognition lasts when continuing the same
loadout, including retry, but starts over with a fresh run or checkpoint.
This is the compact handheld adaptation, not the desktop pet-link attack
system. Seven existing drone fittings, freight and boss circuits remain.

4.7 BOSS CIRCUIT
At the title, press A to choose the boss gauntlet, then press Select to
cycle Classic, Reverse and Crosscut. Check the first two boss names before
pressing Start. Classic plays the 16 bosses in their original order; Reverse
opens with the Black Emperor; Crosscut alternates inward from both ends.
A route glyph, the current boss name and circuit appear in the pause menu.
The step stays 01/16 through 16/16, even when the bosses run in reverse.
Retry keeps the last boss and circuit. Returning to title remembers your
choice for this session; it does not replace your saved campaign checkpoint
or ace stamps. Campaign Select still opens checkpoints; link is unchanged.

4.6 FRAGILE FREIGHT
At campaign Exchanges after stages 1 to 8, press Select three times to reach
the Freight Desk. A loads a free parcel; press A again to unload it before
launch. Bring it intact to the next Exchange for 8 scrap. A real dash
jettisons it; a cooldown-rejected button press does not. Blocking shots,
taking damage, changing waves and pausing leave freight intact. Watch the
crate beside the dash light; the pause menu also says PARCEL ABOARD.
Retrying a lost stage or starting a new run always leaves the hold empty.
Freight stacks with the +5 clean bounty, up to the normal 999-scrap cap.
The final Exchange offers no parcel because there is no dock after the
final boss. This optional contract has no effect on Gauntlet or Link Versus.

4.5 CLEAN FLIGHT
Keep the four-point ace/star in the flight HUD by taking no hull damage
during all three waves of a campaign stage. Blocking a shot with a shield
or dashing through danger keeps it; healing later will not restore it.
A clean stage gives five extra scrap at the next dock and stamps your
checkpoint card. The final clean stage earns its stamp but has no dock.
Stamps last across runs: find ACES on the title and each stamp in Select's
checkpoint list. Old battery saves retain their chapter and high score.
Gauntlet and Link Versus do not award campaign bounties or stamps.

WINGMATE UPDATE
Seven existing Exchange fittings now fly in formation with the pilot. Each
adds a distinct silhouette readable even on the monochrome systems.
  Patch Drone   Existing periodic hull repair, now with a visible companion.
  Suture Bot    Repairs one missing hull on its own timer.
  Worker Drone  Cuts an enemy within reach of its wing position.
  Escort Drone  Resets a long gun cooldown to two ticks on an overclock pulse.
  Guardian      Provides a short shield on a recurring timer.
  Survey Drone  Pulls crystals from beyond the normal collection radius.
  Queen Uplink  Fires a three-rail fan at enemies near its tail mount.
Only purchased fittings deploy. New runs clear them; Link Versus retains
its identical empty ships. The chapter/high-score save format is unchanged.
Your bow now points diagonally when aiming diagonally. Friendly objects use
their intended cool palette on Color; original, Pocket and Light still show
four shades. Pressing dash within four ticks of cooldown completion queues
it rather than losing the input. Holding B does not repeatedly dash.

CONTROLS
D-pad moves and aims. Hold A to fire. B dashes. Start pauses the solo game.
Select fires the Scrap Cannon when equipped. At the title, A changes mode;
B picks the solo ship. At a dock, Select changes tabs; A picks or buys the
highlighted item. See README-GameBoy-Link.txt for the full flight controls.

LINK CABLE VERSUS
At both title screens, press A until Link Cable Versus appears, then Start.
On one machine, press A to Host; on the other, press B to Join.
When each says Rival Connected, the host presses Start to start the match.

Highest score after 60 seconds wins. The trailing side gets more enemies
immediately, with bigger bonuses at gaps of 40, 80 and 120 points.
Losing your ship costs time but does not reset your score. Ties are draws.
A disconnected match does not save a result or affect solo saves.

Two GB-family ROMs (.gb/.gbc) can link in old-style Game Link mode with a
cable that fits both systems. On a PC, RetroArch's SameBoy core is an option.
For two copies of one file, turn on Single cart dual mode, reload the ROM,
and enable Link cable emulation. For different GB and GBC ROMs, use a
dual-cart link session: https://docs.libretro.com/library/sameboy/#link

Two native Advance ROMs (.gba) can link with the Advance-style link cable
and ports. A Micro requires Micro-compatible link hardware; its port is
different. Nintendo's manual lists connection combinations on pp. 17-19:
https://csassets.nintendo.com/noaext/image/private/t_KA_PDF/micro_spanish?_a=DATAg1AAZAA0
GBA emulators must support local GBA cable emulation to play Versus.

VERIFIED
* SameBoy paired Pocket and Color models over the emulated Game Link port:
  scoring, catch-up spawns, respawn, timed win/draw, rematch and disconnect.
* PyBoy played the color cartridge with CGB color rendering and verified
  both endings, the 148 shop purchases, the secondaries and save recovery.
* Two mGBA Advance models ran the native ROM through the campaign ending,
  shop and SRAM checks. A virtual GBA serial cable verified both host roles,
  score sync, catch-up spawns, final results and disconnect.
* No physical hardware was tested. The Pocket emulator is the closest check
  for Light; the native Advance test covers the cartridge platform shared
  by Advance, SP, and Micro, not their screens or physical connectors.

SOURCE
Use GBDK-2020 4.5.0 for .gb/.gbc and ARM GNU Toolchain for the .gba.
Run make family GBDK_HOME=/path/to/gbdk ARM_PREFIX=/path/to/arm-none-eabi-
The included tests use PyBoy, SameBoy, and mGBA; see TESTING.txt.

SHIP CARDS (campaign collection)
Down from the campaign title opens Ship Cards, separate from Up for the two
Pilot Card loadout presets. Clear an ordinary campaign stage with Rail,
Swift or Bulwark to earn that hull's unique card. A toggles each owned
card; up to three can be equipped together. Rail reduces the normal shot
interval by one frame, Swift reduces dash recharge by eight frames (base
limits still apply), and Bulwark adds one starting hull. With all three
cards owned, Select exchanges the set for a permanent Founder Badge
(+5 starting campaign scrap); consumed cards are unequipped and can be
earned again. The badge and equipped ownership are visible on this menu.
The collection and badge persist in a separate battery journal. There is
no duplicate inventory, cable trading or daily-credit shop on this native
edition yet. Perks and awards apply to campaign only, never the fixed
Boss Circuit, Score Trial/Sprint or Link Versus.

CABLE CARD VIEW (read-only collection preview)
On both updated cartridges, open Ship Cards from the campaign title, then
Start for Cable Card View. Pick A/Host on one and B/Join on the other.
Each explicitly chooses to share their three card ownership flags and
Founder Badge. A cycles the highlighted card among owned cards or None;
the other screen shows the offer preview. B disconnects. No actual card
transfer, purchase or inventory mutation occurs, including on reconnect.
This uses the normal GB/GBC link protocol on those consoles (including
GB mode on compatible hardware) and the native GBA link protocol between
two GBA builds. Native GBA programs cannot link directly to GB/GBC ROMs
using the normal cable modes. An older build or Versus lobby is not a
Card View peer and won't show a connected collection. Neither side
displays stale ownership or offer data after the link times out.


NATIVE BANKING FOUNDATION
The 64 KiB GB/GBC ROM now runs the collection journal and selected
card preview cycling from ROM bank 3. Short protected calls restore
the ordinary gameplay bank before resuming serial and VBlank IRQs.
Cable Card View remains read-only. Actual card exchange still needs an
atomic two-console reservation, commit and recovery protocol; no card
ownership changes are sent across the cable yet.
