# Building Nightwake previews

The full Godot game uses the same source for Windows x86-64, Linux x86-64 (including the Steam Deck desktop build), universal macOS, Web, Android arm64 and the project-only iPhone/iPad preview. This is not a console SDK, an iOS installer, or a store submission.

On Windows, install Python 3.12+, Git, Godot 4.7.2 stable and its matching official export templates. Set `GODOT4` to the full path of the Godot console executable. For Android, configure the Android SDK, JDK and preview signing keystore in Godot's editor settings. To update an existing Android installation without replacing its identity, use the same signing keystore as the earlier build. Do not commit local settings, credentials, keystores or logs.

```powershell
python tools/package_release.py --check
python tools/package_release.py --revision HEAD --out .build/release-5.1.0-final
# Or just generate a desktop and browser preview:
python tools/package_release.py --targets windows web
```

The normal command exports only the named **commit**, including its scenes, scripts, assets and version metadata. Commit your reviewed changes first; uncommitted changes are never part of the build. An explicit `--android-settings FILE` can point at another local Godot 4.7 editor settings file. `--check` validates working-copy preset/version alignment without building. Pick an empty output directory; the tool never deletes previous release assets. Only publish the output files listed in `manifest.json`, plus that manifest (SHA-256, exact byte counts, engine version and commit). Never distribute the temporary source/profile/log directory. Hashes identify a specific run; signed packages need not be bit-identical across computers.

- Windows: embedded game pack; PE architecture check and headless executable startup from outside the source checkout.
- macOS: archive validation, bundle version and executable slices for Apple silicon and Intel. Ad hoc signing, not notarization.
- Linux / Deck: executable permission and x86-64 ELF header checks.
- Web: deploy extracted Web archive to a static HTTP(S) host; opening the HTML as a local file is not supported. Keep the NES controller helper next to the exported HTML. The standard Godot web export does not run the desktop ENet multiplayer transport.
- Android: preview-signed APK, not a Play Store release. Uses the existing preview app ID.
- iOS: unsigned Xcode project. Choose a signing team on a Mac. The team and bundle ID must match an existing installation to update it. No iPad install is attempted by this script. Starting with Nightwake 5.0.0, the iOS build string is 10.0.0 (after build 9); subsequent versions increment its components, keeping the same bundle identifier.
- Native console/homebrew ports have separate source and toolchains. Updating the full game or exporting a desktop build does **not** update their ROMs, establish physical-hardware support or imply an official platform release.

The checks above are deliberately narrower than device testing. Playtest solo, local shared/split multiplayer, native Wi-Fi host/join and touch/controllers on their actual target devices before calling hardware behavior verified.

For a browser launch smoke test, use Node 22+ and Chromium: `node tools/smoke_web.mjs docs` (or give it an extracted Web artifact directory). Set `CHROME` to your Chromium executable if needed. It starts a loopback-only server and a separate headless profile; this checks startup, not multiplayer or every game mode.

## Release verification on Windows, macOS and Linux

The actual six-target export wrapper runs on **Windows** with the listed toolchain. The independent validation tools are pure Python 3.12+ and Node.js; no signing keys, SDKs, account or dependencies are needed for their offline tests:

```sh
python -B tools/package_release.py --check
python -B -m unittest discover -s tools -p 'test_*.py'
node tools/test_web_controller.mjs
```

The read-only GitHub Actions preflight runs these on all three OS families when packaging or controller files change. It does not publish or sign games. WebHID simulation covers two independent Nintendo NES pads, a late connection completing after unplug, releasing buttons when a tab hides or loses focus, and leaving native gamepads alone when WebHID isn't available. It is not a hardware test.

Before publication, validate the actual export directory against the full **source** commit (not a later GitHub Pages-only commit). Start with the six core packages and their manifest in an otherwise clean folder; do not mix in fallback builds, release notes, credentials, or retro archives. A SHA identifies these exact bytes; it is not proof that an unsigned game or specific hardware is trusted.

```sh
python tools/release_preflight.py .build/release-5.1.0-final --revision FULL_SOURCE_SHA --version 5.1.0 --write-checksums
```

To refresh Pages, add `--sync-web docs` to this gate after smoke-testing the exported Web archive. The mirror first checks the checkout: it refuses a build superseded by a game-source commit, uncommitted runtime edits, or generated website files edited by hand. Documentation-only commits and repeated deployment of identical output are safe. Only the allowlisted generated browser files change; the handwritten controller adapter and documentation are retained. Use `--targets windows web` if and only if that is the entire intended preview. For a full release do not select a smaller target set just to make a failure pass.

**Optional original Switch homebrew preview**: take the [known 4.4.0 Switch runtime package](https://github.com/calmcc14/Nightwake/releases/download/v4.4.0-console-preview/Nightwake-Switch-Full-Homebrew-Preview.zip), not a retail or Switch 2 package. With Godot 4.7.2 on your build host:

```sh
python tools/package_switch_preview.py --base-4-4 PATH_TO_4.4_SWITCH_ZIP --godot PATH_TO_GODOT --revision FULL_SOURCE_SHA --out .build/release-5.1.0-final/Nightwake-Switch-Full-Homebrew-Preview.zip
python tools/release_preflight.py .build/release-5.1.0-final --revision FULL_SOURCE_SHA --version 5.1.0 --switch --write-checksums
```

This verifies the archived runtime's published digest, retains its native core and licenses, updates its display-version metadata, and packs the selected committed game with Switch feature flags. The exact data pack is launched on desktop Godot. The final gate checks the PCK, NRO asset bounds, version metadata, checksums and recorded source. An actual Switch boot, controller test, compatibility with retail systems or storefront release is **not** implied.

## Runtime proof, not just filenames

The release gate reads the packed `project.binary` from every supported artifact (including the executable's appended PCK on Windows and Linux). It requires the internal name `Nightwake`, the requested game version and `res://FlightDeck.tscn` as the startup scene. Export labels, signatures and externally supplied hashes alone don't establish those facts.

For desktop builds, on the matching OS run:

```sh
python tools/smoke_native.py PATH_TO_EXE_OR_NATIVE_ZIP --version 5.1.0 --sha256 EXPECTED_FULL_SHA256
```

This runner validates structure, hash, internal version, and macOS code signature where applicable. It uses a temporary profile, runs a 180-frame headless startup and requires both FlightDeck and FlightGame to load. This is an application startup check, not evidence of live gameplay, hardware rendering, audio, controller or Steam Deck testing. Windows on ARM can run the supplied x86-64 executable under emulation.

**iPhone and iPad:** the 4.7.2 template used here contains an arm64 runtime for devices, but its simulator library is x86-64 only. The exporter reads the actual Mach-O architectures, preserves the device library, and corrects the generated XCFramework's simulator description if it disagrees. It does not invent an arm64 simulator slice or install anything. A Mac with Xcode can separately check the device target **without signing or deploying** (from the extracted project directory):

```sh
xcodebuild -project NightwakePreview.xcodeproj -scheme NightwakePreview -configuration Release -destination 'generic/platform=iOS' -derivedDataPath ./qa-derived CODE_SIGNING_ALLOWED=NO build
```

An unsigned build is not an iPad update or an App Store submission. Native Apple Silicon simulator play is not supported by this template.

Starting in **4.7**, phones and tablets can play in either landscape direction. Android uses userLandscape, respecting the system rotation preference; iPhone and iPad declare both landscape directions, never portrait. The release gate checks the compiled APK manifest (install ID, version code/name, arm64 ABI and orientation) and the exported Xcode project (install ID, version/build, iPhone/iPad targeting and orientations), independently of the game pack. The macOS bundle must also retain its ID and both version fields. These checks verify settings, not a physical rotation test.

From **4.9**, both exporters write the immutable source commit into the isolated game copy before packing. The release gate reads that commit back from all seven runtime payloads and requires it to match the requested source, even if the display version is identical. The editor checkout is not changed. This distinguishes candidate builds; it is not a digital signature. For a matching desktop artifact, pass the same full commit to `tools/smoke_native.py --revision` as an additional check.


## Native desktop and mobile cross-play

Windows, Linux, macOS, Android and iOS use the same native ENet protocol; all
players must use compatible revisions. Android needs its INTERNET permission,
and Apple devices need permission to access the local network. The 5.0+
release gate checks the actual APK manifest for INTERNET without a maximum SDK
cap and the iOS/macOS Info.plist for a nonempty local-network usage description,
not just the preset. This is a packaging check, not a live device connection
test.

The standard iPhone/iPad project does not request Apple's restricted multicast
networking entitlement. Apple's [local network privacy guidance](https://developer.apple.com/documentation/Technotes/tn3179-understanding-local-network-privacy)
requires it for UDP broadcast/multicast on iOS. Thus Wi-Fi lobby discovery may
not work in a personal-team build even when Local Network is allowed. Use
Manual hosting with the host's LAN address, then Join by address or a direct
invite; both devices must be on a network permitting direct peer traffic.
Check the iOS/macOS Local Network privacy setting if prompted, and allow the
host's selected UDP port in its firewall only for the intended network.
No multicast entitlement, router changes, signing or device installations are
performed by the packaging tool.
