# Nightwake

## What's new in 5.1.0 (current source)

The 5.1.0 source is available on `main`. Published downloads and the hosted browser build remain at their previously released versions until separately rebuilt and published.

- Ship Workshop adds pixel painting, achievement stamps, gear placement, selection tools and shareable designs.
- Collect seven Ship Cards, equip up to three, exchange complete sets for permanent badges, earn daily mission credits and trade cards with friends.
- More Challenge Cards, Flight Trials, shop gear, companions, contracts and improvements to co-op, flight controls and replay tools.
- Browser-to-native cross-play and card trading are supported through compatible WebSocket connections; physical console and mobile cross-play have not been verified.
- Annual Christmas, Halloween, Easter and Hanukkah themes, including falling snow, seasonal decorations and a scored 30-second Easter Egg Hunt. April Fools' Polish Nightmare remains available on its usual date.
- Separate Game Boy-family source improvements include new trials, persistent ship cards and read-only linked card comparisons; no 5.1.0 ROM release is implied.

## What's new in 5.0.0

- Loadout Locker remembers each local pilot's ordinary outfit and provides three named favorites per seat, with previews and overwrite confirmation.
- Flight Trials add timed Target Sweep and Gate Slalom in Test Range, with their own best scores and instant retry. Ordinary free practice remains available.
- Trial resets clear leftover projectiles and transient state, and practice boundaries no longer end a campaign.
- Online Locker actions stay private to each device and applying changed gear resets only that pilot's Ready status.


## What's new in 4.9.0

- Local Versus now supports optional computer rivals Cadet and Ace, using the same health, movement, and scoring rules as players. Human vs. human remains the default.
- Select and pin an achievement in Pilot Archive, view banked and current-flight progress, and see every new reward in your flight receipt.
- Online pilots receive their own live action progress without sharing their private profile history.
- Mobile Versus pauses safely when the app backgrounds; invulnerable ships stay visible under Reduced Motion.


## What's new in 4.8.0

- Wing Link unlocks a bonus ability for the equipped pet when you own two distinct matching pieces of gear. All 15 pet categories are supported, and the normal shop previews progress.
- Flight Recorder can save a recent highlight from Pause, with touch, keyboard and controller replay scrubbing, frame steps and playback speed. Safe clip saving retains previous recordings on a failed write.
- Shop gifting respects the recipient's unlock requirements; paid first-time pet adoptions count toward shop achievements.
- Online synchronization and reconnect fixes keep each device's recording and companion state correctly separated. Use matching 4.8.0 versions.


## What's new in 4.7.0

- Boss Circuit offers Classic, Breach and Crosswind four-fight routes, tactical tells, split times and course-specific bests.
- Local touchscreen co-op gives each pilot their own Dash and tools, including Fire, Brake, Beacon and Ping. Controls follow the crew when cameras split or rejoin.
- Network circuit timing survives rejoining, and Wi-Fi devices keep their own fullscreen views.
- Mobile previews now support either landscape direction.


## What's new in 4.6.0

- Route Map expeditions now offer meaningful destination, hazard, objective, and reward choices, including unlocked maps.
- Improved drone scheduling, Cinder Vault hazard behavior, and gameplay consistency when Reduced Motion is enabled.
- Companion field guide and clearer expedition cards.
- Faster online rejoin and more resilient out-of-order snapshot handling. Use matching 4.6.0 versions.
- Improved release verification: embedded game identity checks and accurate iOS architecture metadata.


## What's new in 4.5.0

- A rare optional encounter with a 12-phase boss, original visuals and an evolving soundtrack. Follow the signal to investigate.
- Local Versus now offers 30-, 60-, and 120-second matches, three arenas, series scores, and independent two-player touch controls.
- Checkpoint continuity fixes keep saved projectile contacts consistent when resuming a flight.
- More reliable release checks and browser controller compatibility. Network play requires matching 4.5.0 versions.


## What's new in 4.4.0

- Alternate wave contracts: select **Slipstream Circuit** or **Deep Survey** at eligible docks for a different objective and an opportunity to earn a module reroll.
- Co-op pilots who survive to the dock can recover a downed wingmate through Services.
- Tactical radar, clearer mission cues, and improved replay framing.
- Stronger checkpoint recovery; Test Range no longer clears campaign progress.
- Improved Wi-Fi lobby discovery and direct-address fallback (4.4.0 peers required).
- Local co-op now splits when pilots separate and rejoins when they regroup; Wi-Fi co-op remains fullscreen on each device.
- Local Versus returns: a split-screen score race with adaptive enemy pressure and rematches.

The full game uses the same source for Windows, macOS, Linux, Web, Android, and the iOS Xcode preview. See [platform build and testing instructions](docs/PLATFORM-BUILDS.md). Retro console releases use separate source and toolchains.

## Run Nightwake

Play in your browser for solo or local co-op. [Open Nightwake](https://calmcc14.github.io/Nightwake/)

### Download and run

Get the file for your platform from [GitHub Releases](https://github.com/calmcc14/Nightwake/releases/latest).

- **Windows x86-64.** Download and open `Nightwake.exe`.
- **macOS.** Extract `Nightwake-macOS.zip` and open `Nightwake.app` on an Apple silicon or Intel Mac. If macOS blocks the first launch, try opening the app, then choose **Open Anyway** in **System Settings → Privacy & Security**. [Apple launch instructions](https://support.apple.com/en-us/102445)
- **Linux x86-64.** Extract `Nightwake-Linux-x86_64.zip` and run `./Nightwake-Linux-x86_64` from the extracted folder.
- **Android ARM64.** Open `Nightwake-Android-Preview.apk` on your device and install it. Launch **Nightwake Preview**.
- **iPhone and iPad.** On a Mac, extract `Nightwake-iOS-Xcode-Unsigned.zip` and open `NightwakePreview.xcodeproj` in Xcode. Select your team under **Signing & Capabilities**, choose an iPhone or iPad as the run destination, and click **Run**.

## Run from source

Extract the source archive. In the Godot 4 Project Manager, choose **Import** and select `project.godot`. Open the project and press **F5**.

## Wi-Fi and online co-op

Use the same Nightwake version on every device. On macOS, allow local network access when prompted.

### Players on different networks

1. The host opens **Wi-Fi & online co-op**, selects **Host internet game**, and sends the code from **Copy invite code**.
2. Friends open **Wi-Fi & online co-op**, copy the code from the host's message, and select **Paste and join** on the **Invite** tab. They can also enter it under **Invite code** and select **Join by invite**.
3. Guests select **Ready for launch**, then the host launches the flight.

Automatic hosting needs a router that supports temporary UPnP port forwarding and has a public IPv4 address. If setup fails and you have a reachable public IP or hostname, use **Manual hosting**, enter the address and UDP port, and choose **Host private** or **Host public**. Allow inbound UDP on that port, `30741` by default, in your firewall and router. Guests can use an invite or join a public lobby from **By address**.

### Players on the same network

One player selects **Host Wi-Fi game**. Guests can use the host's invite or open the **Wi-Fi** tab, select **Find Wi-Fi games**, and join the host's lobby.

### Ship Workshop preview

Choose **Ship Workshop** from the hangar. Each local pilot can paint each
available hull separately. Left-drag to paint, right-click to erase, and use
the Fill tool, mirror switch or undo/redo as needed. Use Keyboard / controller
cursor for arrows or D-pad, then Space or A to apply. In Gear Mounts, filter and
select an item, then place or drag its visual on the preview. This does not buy,
equip, or change the item. Its selected location appears when you own it in a
local flight. Save Design stores the appearance separately from the campaign
and Loadout Locker. The preview does not synchronize custom art in online co-op
or apply it in local Versus or replay playback.

The **Stamps** shelf has four starter designs and ten tied to existing Pilot
Archive achievements. Previously earned achievements count immediately.
Select a locked stamp to see its requirement; its reward is also shown in the
archive. Stamps use the current paint color, rotate in 90° steps, have 1×/2×
sizes, respect Mirror, and can be undone as one action. The stamps become
ordinary cosmetic pixels when placed, so older Workshop designs still load.

The hangar puts **Ship Workshop** above **Settings**, with **Quit Game** at the
bottom in desktop builds. The Workshop has a **Grid** switch (saved locally),
Pencil, Round brush, Chisel pen, Eraser, Fill, Eyedropper, Line, and Rectangle.
Pen size cycles through one, three, and five pixels for brushes and the eraser.
Start a stroke on the hull and drag; leaving the canvas ends it. Shapes preview
while dragging and commit only on release in the canvas. Keyboard/controller
cursor mode uses two presses to set a shape's endpoints. Ctrl+Z and Ctrl+Y
(or Ctrl+Shift+Z) undo and redo. Drawing remains pixel-based with the grid hidden.

In Ship Workshop, the arrows browse unlocked ships for the selected pilot. **Fly this ship** equips the previewed hull for normal local flights without changing weapons or saving cosmetic edits. **Save design** keeps paint, stamps and item mounts separately for each pilot and hull.


### Annual holiday editions (Godot)
The local date sets seasonal visuals: Christmas December 24–26; Halloween
October 30–31; Easter Friday through Easter Monday (Gregorian computus);
and Hanukkah from its first evening's civil date through its eighth day's
civil date (Hebrew calendar). If Christmas and Hanukkah overlap, both
appear together. April 1 keeps the original Polish Nightmare edition.
These presentation-only themes do not change ordinary combat, shared flight
IDs or network rules.

On Easter, the hangar's Easter Egg Hunt opens a local 30-second Flight Trial
with replenishing eggs: green (one stripe) 10, pink (two stripes) 25,
and gold (three stripes) 50 points. A total of 24 eggs can be collected,
with distinct solo and local crew bests. The course never replaces an
ordinary campaign checkpoint or awards campaign points.

For desktop source testing, append one of these user arguments to Godot:
`-- --season=christmas`, `-- --season=halloween`, `-- --season=easter`,
`-- --season=hanukkah`, `-- --season=winter`, or `-- --season=none`.
Preview does not change the stored date or any settings.
