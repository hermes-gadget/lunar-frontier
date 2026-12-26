# Native packages

## Build on Linux

Use the official Godot 4.8 stable editor for Linux x86-64 and its matching export templates. The command line needs Bash, git, curl, unzip, sha512sum and Python 3.10 or later. Blender is only needed to change an authored model. The game uses the exported assets in the checkout.

```sh
# Run in the repository. Set GODOT to an absolute path if godot is outside PATH.
unset LF_PROFILE
tools/templates.sh
tools/package.py
```

The first command checks the published SHA-512 of the [4.8 stable template archive](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable) before extracting the four desktop templates into the private tool cache. Set `LF_CACHE` to an absolute path to move this cache. Keep it outside the project. The second command imports the project, checks for a clean checkout and builds the two release presets using Godot. The Windows pack uses the embedded resource editor. Windows packages are unsigned.

* Find the two ZIPs, SHA256SUMS, SOURCE.txt and extracted directories in `dist/<first 12 characters of commit>/`. Binaries, tool logs and editor caches stay local. The script refuses to overwrite an existing publication. Use `--name second-run` to keep another copy.
* For iteration, use `--platform Linux` or `--platform Windows`. Use `--skip-import` only after importing the same sources. `--allow-dirty` is for explicitly labelled local testing.
* A package contains a native x86-64 launcher, LunarFrontier.pck, README.txt, offline guides, [engine and dependency notices](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html) and a checksum for every other file. Keep the notices with the files.
* The build checks the architecture, executable bit on Linux, expected resource remaps, raw height data and JSON, principal scripts, top-level content, ZIP integrity and SHA-256 hashes. Check `build/package-*/` for the manifest and per-platform logs. A PCK audit runs with the matching editor. Each executable still needs its own launch test. ZIP metadata uses the commit time. The digest identifies these particular archives. Imported content can differ between hosts.

## Play a package

Extract the whole directory onto a local drive. Keep the PCK beside its launcher. On Linux run `./LunarFrontier.x86_64` inside its directory. If an extractor dropped the execute bit, first run `chmod +x LunarFrontier.x86_64`. On Windows open `LunarFrontier.exe`. Use a Vulkan-capable GPU and driver. No editor or online service is needed to play.

Verify downloaded or copied files before running. In the directory containing the ZIPs, run `sha256sum -c SHA256SUMS` on Linux. On Windows, use `Get-FileHash -Algorithm SHA256 .\LunarFrontier-Windows-x86_64.zip` in PowerShell and compare with SHA256SUMS. The version inside each package checks its extracted contents separately.

The native game uses the platform's Godot application data directory. On Linux that defaults to `~/.local/share/godot/app_userdata/Lunar Frontier/`. On Windows open `%APPDATA%\Godot\app_userdata\Lunar Frontier`. Close the game before backing up the colonies folder. To recover a display setting, add `-- --safe-video` after the executable name. Use [Controls](FIELD_GUIDE.md#controls) to get started.

Both packages include the [benchmark instructions](BENCHMARK.md) and an optional Python runner. To check the scenario and reporting code in a source checkout, run `tools/check.sh profiling/record` and `python3 -B tests/profiling/host_test.py`. These are functional tests. Use release binaries for actual hardware measurements.

## Verify a native Linux package

Install Xvfb, xauth, xwininfo, xprop, libX11, libXtst and ImageMagick for the optional native probe. Use a system with Vulkan support. Run this from the repository.

```sh
tools/probe_linux.py "dist/$(git rev-parse --short=12 HEAD)/LunarFrontier-Linux-x86_64"
```

The probe uses a private X server and player profile. It starts the release binary at 960 × 540 on Low, identifies the window by process, sends XTest keyboard input, leaves Shearwater, quicksaves and quits using the pause menu. A second process resumes the saved game. A separate reader validates the autosave and quicksave, elapsed time and position. Inspect the images and logs in the printed temporary directory. This check uses fixed steps and silent audio, so it cannot assess sound, frame rates or the physical input devices.

### Check Harbor after a long drive

Set `delivery` to either the verified `29-return_glass` or `36-pit_road` folder from the [campaign replay](CAMPAIGN_QA.md). The probe checks the receipt and copies the quicksave into an isolated Linux profile. It opens Harbor's cargo panel, selects Kestrel, quicksaves, quits and starts a second process. Both visits capture the selected Quit action before confirmation.

```sh
tools/probe_linux.py "dist/$(git rev-parse --short=12 HEAD)/LunarFrontier-Linux-x86_64" --depot-from "$delivery"
```

Inspect `depot.png`, `restored.png` and the two quit confirmations. The archive check requires that Kestrel stayed empty, both visits advanced the game clock, and the player retained the original position, delivery history, crew count, installations and odometer. Only the private profile receives save writes.

### Carry the native build through departure

After [the campaign replay](CAMPAIGN_QA.md) passes `47-window_seat`, set `seat` to that step’s directory. Run the extended check with the extracted Linux build.

```sh
tools/probe_linux.py "dist/$(git rev-parse --short=12 HEAD)/LunarFrontier-Linux-x86_64" --departure-from "$seat"
```

The probe checks the step and its recorded file digest, then copies just the quicksave into a fresh profile. Keyboard input opens the gallery console and confirms the flight. The full sequence runs without a skip. The reader compares both autosaves with the quicksave before exit and the one written after restarting. It checks the flight duration, crew, installation count, distance and all five receipts. The original replay remains untouched.

## Verify on Windows

1. Record OS, GPU driver, active display mode, monitor scaling, audio device and controller. Check the ZIP hash and extract it, including to a path containing spaces.
2. Launch with a clean profile. Check the Windows icon, title, campaign and sandbox selections, opening shot, suit audio, hatch, first marker and Earth. Reopen Settings with keyboard, mouse and controller. Try windowed, fullscreen, Apply and Revert.
3. Deploy Hearth, an array, a bank and a relay. Disconnect power, reconnect and save. Exit to desktop, launch again and continue. Compare time, place, frames, cargo, network and order. Verify an earlier manual save remains selectable. Check for load and shader errors in the Godot log.
4. Repeat the drive, construction and late-game checks in the verification ledger. Capture any issue with a screenshot, a save before the action, input sequence and local log. Keep the original saves backed up.
