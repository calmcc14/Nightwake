# Nightwake
A native Godot 4 arcade survival game with solo play and co-op for up to four pilots, locally or online. Windows defaults to Direct3D 12 with Godot's Mobile renderer. Other platforms use the Compatibility renderer.

## Play

- [Play in your browser](https://calmcc14.github.io/Nightwake/) for solo and local co-op.
- [Download Nightwake](https://github.com/calmcc14/Nightwake/releases/latest) for Windows, macOS, Linux, and Android, or get the iOS Xcode preview project.

### Loadouts & Achievements (4.3.0)

- Shop gear adds visible fittings to your ship. Sell the gear to remove the fitting.
- Drone equipment deploys a companion for each copy. Check the item's tooltip for its flight behavior.
- In **Pilot archive → Achievements**, see 36 goals and their rewards. Progress is recorded on the result screen. Rewards include Firefly and Bastion, Frostline and Cinder Vault, shop gear, pets, paint, and trails.
- In **Pilot archive → Pets**, select a pilot and equip one earned pet. There is one pet per equipment effect category. Pets and earned shop gear sit out Daily, Seeded, and preset Bounty flights. Existing saves and gear still work.
- Achievement-unlocked pets can roll beside the regular gear at the Salvage Exchange. Buy one to equip it for this flight, or re-equip a previously owned pet free if it comes up again.
- Use 4.3.2 on both machines for Wi-Fi and online play.

### macOS

Nightwake builds as a universal app for Apple silicon and Intel Macs. Extract `Nightwake-macOS.zip` and open `Nightwake.app`. The export preset uses ad-hoc signing for local testing. Public downloads should be signed with a Developer ID and notarized for Gatekeeper. [Godot macOS export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html)

If macOS blocks this local test build on first launch, use **System Settings → Privacy & Security → Open Anyway** after trying to open the app. [Apple launch instructions](https://support.apple.com/en-us/102445)

If your Mac uses the function row for media controls, hold **Fn** for **F8** or **F11**. You can also save a replay from the results screen and toggle fullscreen in Settings.

### Linux

Extract `Nightwake-Linux-x86_64.zip` on a 64-bit Intel or AMD Linux computer and launch `Nightwake-Linux-x86_64`. Use matching game builds for online co-op with other desktop platforms.

### Android preview

The **Android Preview** Godot export preset creates a signed test APK for 64-bit ARM Android devices. It runs in landscape and installs as **Nightwake Preview**, separately from any future store release. This is not a Google Play build.

Touch and drag to steer. In solo and online flight, tap the right-side buttons for dash, secondary fire, brake/tow, beacon recall, or ping; Pause is available in every flight. Local touch co-op still assigns movement by each pilot's area and does not add individual touch action buttons. Gamepads still use the standard controls.

### iOS preview

Extract `Nightwake-iOS-Xcode-Unsigned.zip` on a Mac and open `NightwakePreview.xcodeproj` in Xcode. Select your team under **Signing & Capabilities**, then choose an iPhone or iPad as the run destination. The ZIP contains an unsigned Xcode project.

### Run from source

Extract the archive, open the Godot Project Manager, choose **Import**, select **project.godot**, and open the project. Press **F6** with FlightDeck.tscn open or **F5** from anywhere in the editor. The standard Godot editor is sufficient.

| Input | Move | Rail aim | Dash | Pause |
| --- | --- | --- | --- | --- |
| Player 1 | WASD | Automatic | Space | Esc |
| Player 2 | Arrow keys | Automatic | Enter | Esc |
| Controller | Left stick or D-pad | Right stick | A / bottom face button | Start |

On a touchscreen, touch and drag to steer. In local co-op, Player 1 uses the lower-left corner and Player 2 the lower-right. Players 3 and 4 use the upper-left and upper-right corners, and their personal menus and flight stats face that side of the screen. Set the crew size under **Launch local co-op → Local pilots**. **Settings → Virtual joystick** enables or disables touch steering.

| Action | Player 1 | Player 2 | Controller |
| --- | --- | --- | --- |
| Brake or tow a downed wingmate | Q | Comma | B / Circle |
| Place or recall to a beacon | E | Period | X / Square |
| Fire the Scrap Cannon, if equipped | F | Slash | Right bumper |
| Ping a target or send a distress pulse while downed | G | 0 or Numpad 0 | Y / Triangle |
| Save the last eight seconds as a replay | F8 | F8 | Back / View / Share |

Hold the right stick to aim and fire your rail. **Settings → Auto Aim** is on by default. When you aren’t aiming, the rail leads the nearest enemy in range with a clear shot, then looks for exposed ore. With Auto Aim off, use the right stick, movement keys, or touch steering to aim and fire. The preference is saved locally and applies to the local crew or to your own pilot in online co-op. The arc below your ship shows dash recharge. A dash pressed just before recharge finishes fires as soon as it’s ready. If your dash shield blocks a shot during the boost, you recover 30% of the full recharge once per dash. A gold flash and a chime mark the block.

Solo also accepts arrow keys and Enter. Xbox, PlayStation, and other gamepads with a standard Godot mapping use the same controls. The controller that opens local crew setup takes Pilot 1, and the rest are assigned by connection order. In solo and online, the most recently used menu controller becomes your flight controller. In local play, disconnecting a pilot’s controller pauses flight and preserves the other pilots’ assignments. A replacement fills the vacant slot.

Use the D-pad or left stick to navigate menus and lists. Tilt the stick once per menu step and return it to center between steps. **A / Cross** or a left-stick click confirms, **B / Circle** goes back, and **Start / Options** pauses or resumes flight or replay. Select a text field to open the on-screen keyboard for pilot names, addresses, and invite or flight codes. Use **X / Square** to switch case, **Y / Triangle** to erase, the bumpers to move the caret, and **Start / Options** to keep your edits. Select **Paste** on the keyboard to use a code from the clipboard. Press **F11** or use Settings to toggle fullscreen. Reduced motion turns off camera shake and particle trails while preserving combat warnings.

On the shared local co-op crew screen, each pilot has a separate selector for their hull, build, and secondary weapon. Use the assigned controller, or use W/S and Space for Pilot 1 and the arrow keys and Enter for Pilot 2. Press **X / Square** on your controller to edit your pilot name. Pilot 1 can continue to difficulty or return to the hangar. The mouse can select any option.

### Nintendo Switch NES controller

For the wireless Nintendo Switch NES Controller (L or R), hold **SYNC** until the player lights flash and pair it in your computer's Bluetooth settings. Each pad can serve as its own pilot in local co-op. The desktop build uses SDL for controller input.

On the web, open Nightwake in Chrome or Edge, choose **Settings → Connect NES controller**, and select **NES Controller (L)** or **NES Controller (R)** in the browser's device picker. This lets Nightwake read the D-pad and Select directly. The site remembers any permissions you grant through the picker. Use a desktop build if your browser lacks WebHID.

| Input | Flight | Menus |
| --- | --- | --- |
| D-pad | Steer. Also aim the rail when Auto Aim is off. | Navigate |
| A | Dash | Confirm |
| B | Brake or tow | Back |
| Start | Pause or resume | Save text or pause a replay |
| Tap Select | Save recent replay | Edit your own pilot name on the crew screen |
| Hold Select and press A | Fire the Scrap Cannon if equipped | Reroll at the Exchange or switch case in the on-screen keyboard |
| Hold Select and press B | Place or recall to a beacon | Lock an Exchange offer or erase in the on-screen keyboard |
| Hold Select and press Start | Ping or send a distress pulse | |
| Hold Select and press Left or Right | | Cycle wingmate panels at the Exchange |

Enter an optional pilot name on the crew screen for solo or local co-op. Nightwake remembers each local pilot's name and shows it on the flight HUD, at the Exchange, and in the cargo manifest. Online flights use the names from the lobby.

Flights autosave during play and when you close the game window. To pick up where you left off, reopen Nightwake and select **Resume flight** in the hangar. Starting a new flight asks before replacing the saved flight for its mode. Solo and local co-op share a slot, and hosted online co-op has a separate slot. Confirming **End this run** clears the active flight's save.

## Polish Nightmare

Launch Nightwake on April 1 in your computer’s local time to play **Polski Koszmar**. The hangar, flight controls, HUD, equipment, and online menus appear in Polish, with white-over-red Polish flags throughout the game. The edition uses your regular saves and works with online pilots in either edition. Restarting on another date brings back the usual presentation.

## Online co-op and friends

### Same Wi-Fi network

1. On each computer, open **Wi-Fi & online co-op** and stay on the **Wi-Fi** tab.
2. One player selects **Host Wi-Fi game**. Everyone else selects **Find Wi-Fi games**, picks the host's lobby, and selects **Join selected game**.
3. The host chooses the map, danger, and flight mode while guests outfit their ships. The lobby shows guests the host's current choices. Each guest selects **Ready for launch** when they're ready to depart.

The game picks the host address and port automatically. The host can also choose **Copy invite code** to share a six-character code. Guests on the same network enter it under **Join by invite**. If discovery is unavailable, use **Copy direct invite** to share the longer code.

On macOS, allow local network access when prompted for Wi-Fi co-op. You can manage it under **System Settings → Privacy & Security → Local Network**. [Apple local network privacy guide](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)

### Internet play and saved friends

For internet hosting, open **Public servers** and enter a reachable public address. Choose **Host private** to share an invite code or **Host public** to accept players by address or through the public directory. Allow inbound UDP on the game port in your firewall and router. The default port is **30741**. Guests can join with an invite, use the **By address** tab for a public lobby, or find a listing under **Public servers**. All pilots need matching game versions.

Six-character internet codes require the host and guests to use the same updated lobby directory. **Copy invite code** falls back to a direct invite if the short code is unavailable. A private lobby shared by code stays out of the public list.

To save a friend, select a wingmate in the host's lobby and send a friend request, or send one to the host as a guest. **Join selected friend** uses the last address where you joined that pilot as host. Use a fresh invite after their address or port changes.

In online play, either keyboard layout works. Any pilot can pause. Each pilot makes their own choices at the Exchange, where the whole crew sees the next stage and any Route Map changes the host makes. The flight HUD shows the current stage.

If a guest disconnects during a flight, the host saves and returns the crew to the lobby. Once the same pilots rejoin and ready up, the host can select **Resume flight**. Pilots keep their original ships and equipment even when they reconnect in a different order.

### Public server list and Quick join

Leave **Public directory URL** blank to find and quick-join public games on your local network. The host needs to allow local inbound UDP on discovery port **30742** as well as the chosen game port.

The shared directory is included in [server/lobby_directory.py](server/lobby_directory.py) and needs a running instance for internet discovery. Run `python server/lobby_directory.py` to try it on one PC. In each game instance, open **Public servers** and enter `http://127.0.0.1:8080` in **Public directory URL**. Hosts choose **Host public**. Guests can **Refresh servers** and pick a lobby, or choose **Quick join** to try a random lobby with open seats. Quick join moves on if the first lobby fills up or cannot be reached.

For internet matchmaking, run the directory on a reachable server. For example, run `python server/lobby_directory.py --bind 0.0.0.0 --port 443 --cert fullchain.pem --key privkey.pem` with the PEM files for the directory hostname. Set its HTTPS URL in each game, or distribute it as `nightwake/online/directory_url` in Project Settings for new profiles. The directory lists the host's connection IP and game port. Hosting a public lobby shares that endpoint and the pilot name in the list. Gameplay still connects directly to the host over UDP.

## Flight notes
After outfitting your crew, use the arrows beside the stage preview to browse the maps and choose **Danger 0–5 or Nightmare**. Daily Flight and shared flight codes set the starting map and danger. Danger 0 is available immediately with no modifiers. Win a run to unlock the next danger through Danger 5. Selection and progression are saved locally.

| Difficulty | Rules |
| --- | --- |
| Danger 0 | No modifiers; one boss on round 20. |
| Danger 1 | New stalker enemies appear. |
| Danger 2 | Stalkers and disruptors; one randomly selected elite or horde round on round 11 or 12. |
| Danger 3 | Danger 2 events and enemies; +12% enemy damage and HP. |
| Danger 4 | New enemies; three distinct elite/horde rounds randomly selected from 11–18; +26% enemy damage and HP. |
| Danger 5 | Danger 4 event schedule and enemies; +40% enemy damage and HP; two bosses on round 20, each with 25% less HP after difficulty scaling. |
| Nightmare | Danger 5 enemies, events and twin bosses; +60% enemy damage and HP instead of +40%, +10% movement speed, telegraphed environmental projectiles, and obscuring fog. |

Nightmare requires **ten unique Danger 5 hull and map victories**. Each hull and map pair counts once across the ten maps. Local co-op credits Player 1's hull. Online, each pilot earns progression on their own profile for their own hull. The map screen lists the completed hulls for that map. Damage uses fractional hull values. Elite rounds spawn a large enemy with radial fire, and horde rounds spawn regular enemies about 1.75 times as often. Parts of a normal run also feature named elites with their own movement, attacks, and counters. Nightmare's fog leaves visibility around living pilots, and environmental lanes warn for 1.4 seconds before firing.

### Maps

Each arena is **4,608 × 2,592 world units**. The camera follows the pilot in solo and online play, and zooms to keep the crew in view in local co-op. Obscuring fog surrounds the battlefield. Pilots have three seconds to fly back from the fog before their ship explodes. The minimap marks the safe boundary, pilots, elites, and active objectives. Edge arrows point to offscreen wingmates, ore, and repair caches when a pilot needs one. Dash tangentially beside a purple gravity well to sling around it and gain speed.

| Map | Rule |
| --- | --- |
| Heliopause | Moving debris blocks fire from both sides. |
| Ember Reach | Heat vents glow before they erupt. |
| Graveyard Grid | Wrecks form corridors and open pockets. |
| Ring Station | Rotating gates change the route into each station ring. |
| Darkside Array | Fly through lamps to re-light them. |
| Glass Reef | Prisms split rail shots into weaker shots. |
| Twin Gates | Pilots and enemies can use the paired jump gates. |
| Solar Tide | Passing wind bands push ships sideways. |
| Broken Moon | New gaps open through the rock each wave. |
| Aurora Veil | Moving ribbons interfere with aim. |

Choose each pilot's hull and build in the crew screen. Railgunner starts with Long lens, Skirmisher with Orbit blades, and Guardian with Repair bay. A hull and build can be combined freely. The Moth's hull blade stacks with the Skirmisher's blade. The marks around each ship show its rail range. In co-op, stay near a downed partner for two seconds to revive them.

Every pilot chooses a secondary weapon in the crew screen or online lobby. Most fire automatically. The equipped weapon can reach rank three through level rewards.

| Secondary | Effect |
| --- | --- |
| Arc coil | Chains through nearby targets. Each rank adds damage and a jump. |
| Seeker rack | Launches a homing missile with a strong direct hit and a lighter blast. |
| Pulse emitter | Hits a wide circle around your ship. |
| Lance beam | Pierces enemies along a long, narrow line. |
| Shard fan | Fires a close-range spread of projectiles. |
| Rift mine | Drops a mine at your position. After a short arming delay, it explodes when enemies approach. |
| Magnet Launcher | Shocks a lone enemy or shocks and draws a nearby pair together. |
| Return Blade | Hits on the way out and again when it returns. |
| Scrap Cannon | Use the cannon control to fire a heavy explosive round for one scrap. |
| Cold Snap | Freezes nearby enemy fire. A rail hit shatters a frozen shot into friendly shards. |

Each Split Rail module adds one copy of the pilot's rail shot, secondary attack, and Orbit Blades if equipped. Each stack multiplies damage per hit by 0.85 and time between attacks by 1.12.

Destroy targets within four seconds of each other to sustain a squad chain. Every fifth kill in the chain grants 50 bonus points.

Each survival wave offers an optional contract. Early contracts cover ore, crystals, a relay, and a kill chain. Later contracts can ask you to escort a tug, shoot relay nodes in order, carry cargo, find a radio cache, finish a marked target with a named weapon, rescue pods, or protect an antenna. Signal Hunt shows signal strength on the HUD as you approach the cache. A clean flight earns a purchase discount. Split Relays needs two pilots at separate sites. The Exchange offers a choice of contracts before wave 13 and a chance to accept ten extra seconds before wave 14. Standard contract rewards are 75 points and 2 scrap per pilot.

Survive nineteen 30-second rounds, then defeat the boss encounter on round 20. The HUD counts down to the next dock. Crossing fire, formation attacks, and heavier enemies enter over successive waves. At dock, surviving enemies and their fire leave the arena. Collected crystals bank shared XP. Each earned level lets **each pilot choose one free module** from up to four eligible options before the Exchange opens. Each pilot gets one free reroll per level when additional eligible modules are available. Multiple earned levels are claimed in order. Modules stack up to three times per pilot, including the starting module.

Each pilot starts with 3 scrap and receives 4 more for each wave survived. Each crystal pays half a scrap split between the pilots, with fractional credit carried forward. Personal income bonuses apply to that pilot's share and cap at +100%. Each pilot gets a separate wallet, stock, equipment, and set progress. The module and Exchange screens show two pilots side by side. In a larger crew, use the pilot buttons to view each wingmate’s panel. Every pilot must choose a module for each earned level and mark themselves ready at the Exchange before the next wave. The Exchange rolls up to four offers per pilot. The first two new offers favor a missing set piece and the pilot's build, respectively. Any other new offers draw from the remaining stock. Unspent scrap carries forward. Stock rerolls start at 4 scrap and increase by 2 per reroll at that dock. View each pilot's modules, items, and set progress in the pause menu's Cargo manifest.

At the Exchange, Up and Down move between offers. Left and Right move between the actions on the current row. Use **F** to lock or unlock the selected offer and **R** to reroll stock or modules. In local co-op, Pilot 1 uses WASD, Space, F, and R. Pilot 2 uses the arrows, Enter, comma to lock, and period to reroll. On a controller, use the D-pad or left stick to navigate, **X / Square** to lock, **Y / Triangle** to reroll, and **B / Circle** to go back through Services. In crews of three or four, the bumpers cycle wingmate panels.

A green repair cache drops 15 seconds into each round and restores 1 hull to an injured pilot who flies over it. At the Exchange, **Patch** restores up to 2 hull for 3 scrap. Downed pilots can still be revived by a wingmate in flight.

One gold ore deposit appears each survival wave. Break it with your weapons, then fly close to collect two scrap pickups worth one scrap each before income bonuses. Either pilot can collect them for the crew.

After the nineteenth dock, launch into the round-20 Warden fight (9:30 of combat time). Its hull scales with squad firepower, from a floor of 465 to a cap of 1,800 on solo Danger 0. Regular enemy spawns pause during the fight. The Warden opens with aimed rail fans and rings of fire. At two-thirds hull it starts charging down marked lanes, firing split volleys, and calling in a single raider at a time. At one-third hull it enters Overload with faster charges, split volleys, double rings of fire, and up to two reinforcements per call. Up to three reinforcements can be active at once, shared between twin Wardens on higher difficulties. Its hull briefly locks at each phase change, and the boss and HUD change color to mark the new phase.

Score 750 points in one run to unlock the Interceptor in Settings. It trades a hull segment for a faster starting weapon. High score, unlocked rig, and audio and motion preferences persist locally.

### Flight modes and pilot records

Choose **Quick Flight** in the hangar to outfit a solo pilot for eight 22-second waves and a smaller Warden. Open **Flight modes** from the hangar or difficulty screen for more formats. Endless Wake continues after the Warden with a cash-out action. Boss Circuit offers one module between battles. Daily Flight shares a UTC date seed, map, loadout pool, and initial Exchange stock. Draft Flight rolls a fresh loadout pool. Route Map lets the crew choose between safer relay routes and busier salvage routes at each Exchange. Blackout Run adds darkness and hazard warnings. Bounty Board runs short preset missions, and Test Range offers practice targets without replacing the active save.

Copy a flight code from results after a Standard, Seeded, Daily, or Draft flight and load it from **Flight modes**. Codes carry the seed, starting map, danger, Warden opening, and pilot loadouts. Turn on the personal best ghost in Settings to see your previous path when you replay the same setup.

The **Pilot archive** keeps flight results, recent damage, enemy previews, salvaged transmissions, mastery challenges, trophies, cosmetics, and saved replays. Complete a hull's mastery challenge to unlock its equipment set for later flights. Trophies unlock hull paint and engine trails. Settings also offer three HUD layouts, custom hazard shapes, and a pilot radio toggle.

## Edit
FlightDeck.tscn is the main scene. scripts/flight.gd contains simulation, menus, pacing, and upgrades. scripts/instruments.gd draws the ships, arena, and instruments. scripts/sound.gd synthesizes sound effects and music voices. assets/heliopause.png is the original orbital backdrop.

The built-in ImageGen tool created `assets/ember_reach.png` with this prompt.

> Create a widescreen 16:9 background plate for Ember Reach, a 2D top-down space survival game. Deep near-black charcoal and plum open space with a very low-contrast, nearly empty central playfield. Along the far right and bottom edges, partially cropped dark volcanic asteroids and a distant view of a copper-orange stellar limb with finely textured incandescent magma fissures and thin atmospheric glow. Sparse tiny subdued stars, faint warm dust, powerful sense of depth, painted cinematic science fiction, restrained contrast and saturation across the center so luminous game projectiles are immediately legible. Full bleed. No spaceships, no characters, no symbols, no words, no HUD, no framing, no large bright objects in the center.

scripts/online_session.gd handles connections and saves friends in `user://online.cfg`. scripts/online_menu.gd draws the lobby and server browser. scripts/flight_network.gd syncs the host's game with guests. scripts/lobby_directory.gd handles listing and searching public lobbies.

## Build for macOS or Linux

Install the matching official export templates under **Editor → Manage Export Templates**. Export the **macOS** or **Linux** preset as a ZIP. You can also run these commands from the project root with `godot` on your PATH.

```sh
mkdir -p .build
godot --headless --path . --import
godot --headless --path . --export-release macOS .build/Nightwake-macOS.zip
godot --headless --path . --export-release Linux .build/Nightwake-Linux-x86_64.zip
```

## Regression checks

Run `godot --headless --audio-driver Dummy --path . --script res://tests/controller_regression.gd` to exercise controller input through the main scene, including every flight format, online menus, text entry, four-pilot controls, Exchange services, and replays.

Run `godot --headless --audio-driver Dummy --path . --script res://tests/contracts_regression.gd` to check contract payouts, save and resume, guest snapshots, and buffered dashes.

Run `godot --headless --audio-driver Dummy --path . --script res://tests/polish_nightmare_regression.gd` to check the April 1 date rule, Polish UI and equipment text, and saved-flight compatibility.
Run `godot --headless --audio-driver Dummy --path . --script res://tests/regression.gd`. Checks cover purchases, prism income and cap, controller reconnection and dash ownership, pause navigation, 20-round pacing, difficulty modifiers, elite/horde schedules, environmental attacks, sequential unlocks, saved unique-clear progression, and a simulated run through Warden arrival. Physical controller feel should also be checked in play.

Run `godot --headless --audio-driver Dummy --path . --script res://tests/online_regression.gd` with localhost UDP access to test invites, persistent friends, joining a saved friend, guest flight controls, simultaneous dock choices, results, and resume after leaving or disconnecting.

Run `godot --headless --audio-driver Dummy --path . --script res://tests/invite_regression.gd` to test six-character invites. Set `NIGHTWAKE_TEST_DIRECTORY` to a running local directory URL to include the internet lookup path.

Run `godot --headless --audio-driver Dummy --path . --script res://tests/expansion_regression.gd` to check the enlarged arenas, stage rules, new combat and co-op actions, encounter patterns, contracts, Exchange services, alternate modes, and pilot archive.

Run `godot --headless --audio-driver Dummy --path . --script res://tests/four_player_regression.gd` to exercise a host and three guests on loopback. With the bundled directory running, set `NIGHTWAKE_TEST_DIRECTORY=http://127.0.0.1:8080` to test the public list and Quick join in the same run.

## Linked equipment
Use **Lock** beside an Exchange offer to reserve it for free, even if you’re short on scrap. Locked offers take up one stock slot each and stay available through rerolls, later docks, and saved flights. Each pilot manages their own locks. Buy the item or choose **Unlock** to release its reservation.

The Exchange has 148 items across eight standalone items and 28 five-piece sets, including five unlocked through hull mastery. Gear has a two-copy limit per pilot. A second copy costs 4 extra scrap. Owning 2, 3, and 5 distinct pieces from a set unlocks its Link, Overdrive, and Evolution bonuses. Completing compatible signature sets unlocks a fusion. The manifest lists bonuses and missing parts. Gear and module progress reset on launch.

The Exchange prices set pieces by their effects, with basic utility upgrades cheaper than extra projectiles and orbit blades. Most equipment gives benefits with no stat penalty. Glass lens adds 1 rail damage and increases rail cooldown by 3%. Crimson cell adds 0.5 rail damage, grants 40% more rail damage at half hull or below, and reduces repair strength by 5%. Salvage claw cuts dash cooldown on crystal pickup, Ghost exhaust speeds up rail fire during a dash, and Recycler drum pays an extra scrap after each survived wave. Trading in a copy removes its effects.

The Exchange's **Services** menu offers loans, trade-ins, custom orders, wishlists, and co-op options for gifting offers and funding crew upgrades. Each loan pays back up to 2 scrap per survived wave. A custom order costs 3 scrap and requests an item from the chosen family. A pilot who reaches the Exchange alive with one hull point or less gets one discounted offer.

When its third new stock slot is available, the Exchange favors an unowned signature piece if your shelf has none. Each one activates immediately, and completing its set adds 4 damage to the effect.

| Set | Signature piece | Effect |
| --- | --- | --- |
| Thunder express | Railway spike | Dash to fire a piercing beam along your heading. |
| Star eater | Hunger core | Every four XP crystals you collect release a shockwave. The pips below your ship track the charge. |
| Last light | Reprisal drum | Taking hull damage fires ten shards in a circle. |

For example, Storm needle, Arc capacitor, Thunder relay, Lightning cage, and Tempest coil form Storm circuit. Two different pieces improve fire rate, three add rail damage, and five add a projectile.
