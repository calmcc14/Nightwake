# Nightwake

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

1. On each computer, open **Wi-Fi & online co-op** and select the **Wi-Fi** tab.
2. One player selects **Host Wi-Fi game**. Other players select **Find Wi-Fi games**, choose the host's lobby, and select **Join selected game**. Guests can also use **Join by invite** with a code from the host.
3. Guests select **Ready for launch**, then the host launches the flight.

To host over the internet, open **Public servers**, enter a reachable public address, and choose **Host private** or **Host public**. Allow inbound UDP on the game port, `30741` by default, in your firewall and router. Guests can use an invite or join a public lobby from **By address**.
