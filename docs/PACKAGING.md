# Native packages

## Protect an earlier campaign

Version 2.2 reads South Pole 2.0 and 2.1 saves. It moves older format 1 slots and their recovery copies into `colonies/legacy-1`, keeping repeated imports under different names. If a move fails the affected slot is protected against writes. The benchmark ignores colony slots.

Close both versions before backing up the entire `colonies` folder, including `expeditions/`. This subfolder tracks retired pilots and remaining migration protection. When you return to an older colony you get 60 minutes of active play to prove life support. Pausing and accelerating the shift leave the real-time allowance intact. Keep a copy outside the data directory, especially before running an older executable. Version 2.0 removes recognised 1.x slots on launch.

| System | Default location |
|---|---|
| Linux | `~/.local/share/godot/app_userdata/Lunar Frontier/colonies` or the equivalent under `$XDG_DATA_HOME` |
| Windows | `%APPDATA%\Godot\app_userdata\Lunar Frontier\colonies` |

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

Both desktop presets share one set of assets. The packager compares the PCK, three guides, notices and benchmark script before publishing the pair to disk. It reads each ZIP entry back and matches its bytes to the manifest. Run `python3 tests/release/package_test.py` to exercise the comparison without launching Godot.

The build rejects a stale [process book](RECIPES.md). After changing a recipe, regenerate it with `tools/lf --headless -s tools/formulary.gd`. The pack audit loads the playable expedition, benchmark scripts and each campaign reference from the exported PCK.

### Check a cold rebuild

Keep the printed source revision with the archives. Check out that revision in a fresh directory, with no imported `.godot` folder. Install the same templates and use the same editor. Run `python3 tools/package.py` there and compare the results with the first export. For example, from a checkout with the verification tools, set `original` and `rebuilt` to the two extracted Linux package directories.

```sh
python3 -B tools/compare_packs.py "$original/LunarFrontier.pck" "$rebuilt/LunarFrontier.pck"
python3 -B tests/release/compare_test.py
```

Use SHA-256 for an exact copy. The second diagnostic answers a narrower question about two trusted Godot 4.8 desktop exports of this project. It reads each file in the pack, checks the engine's stored checksum and compares the payloads. If compiled scenes differ, it uses the system Zstandard library to decompress them, checks the bounds and uniqueness of each `node_ids` array and compares every byte outside the ID values. A difference in another resource, a changed scene property or a missing file fails the check. It neither changes the packs nor validates the native executable. Cold imports can produce new node IDs, so the diagnostic can pass when the archive hashes differ.

### Optional offline companions

The [interactive process book](../tools/line_book/README.md) builds from an imported project and checks itself against the current catalogue. The [flight log](../tools/flight_log/README.md) needs a complete recorded expedition and its audit. Keep both beside the extracted native builds. Neither is required for play. The flight log contains the ending.

## Play a package

Back up recognised version 1 slots before starting. A normal 2.0 session removes them and keeps player settings. A benchmark session leaves them alone.

Extract the whole directory onto a local drive. Keep the PCK beside its launcher. On Linux run `./LunarFrontier.x86_64` inside its directory. If an extractor dropped the execute bit, first run `chmod +x LunarFrontier.x86_64`. On Windows open `LunarFrontier.exe`. Use a Vulkan-capable GPU and driver. No editor or online service is needed to play.

Verify downloaded or copied files before running. In the directory containing the ZIPs, run `sha256sum -c SHA256SUMS` on Linux. On Windows, use `Get-FileHash -Algorithm SHA256 .\LunarFrontier-Windows-x86_64.zip` in PowerShell and compare with SHA256SUMS. The version inside each package checks its extracted contents separately.

The native game uses the platform's Godot application data directory. On Linux that defaults to `~/.local/share/godot/app_userdata/Lunar Frontier/`. On Windows open `%APPDATA%\Godot\app_userdata\Lunar Frontier`. Close the game before backing up the colonies folder. To recover a display setting, add `-- --safe-video` after the executable name. Use [Default inputs](FRONTIER.md#default-inputs) to get started.

Both packages include the [benchmark instructions](BENCHMARK.md) and an optional Python runner. To check the scenario and reporting code in a source checkout, run `tools/check.sh profiling/record` and `python3 -B tests/profiling/host_test.py`. These are functional tests. Use release binaries for actual hardware measurements.

## Verify a native Linux package

Set the package directory under the built revision. The probe creates a private X server and profile and sends XTest input to the release executable. It needs Xvfb, xauth, libXtst, xprop, xwininfo and ImageMagick. For a software renderer, append `--compatibility` to the native probe commands.

```sh
package="dist/$(git rev-parse --short=12 HEAD)/LunarFrontier-Linux-x86_64"
python3 tests/profiling/campaign.py --game "$package/LunarFrontier.x86_64" --full
tools/probe_linux.py "$package"
```

The first check validates all five South Pole benchmark scenes, their raw frame logs and a pre-existing set of options and saves. The fixed clock is for functional verification. For frame-rate measurements use [the native benchmark](BENCHMARK.md) on the target GPU.

The second test starts a campaign from an empty profile, waits through the descent, checks the scanner, chart, pack, fabricator and Build on screen, walks across the surface, saves and quits through the pause menu. A second process loads the colony. Inspect the PNGs in the printed directory. The save reader checks both generations, empty starting infrastructure, distance walked, the seed and the player’s position after continuing.

### Follow a mature expedition

Set `journey` to a successful 2.0 campaign replay containing both chapters. The probe verifies the SHA-256 recorded by the replay before copying a checkpoint to its private profile.

```sh
tools/probe_linux.py "$package" --settlement-from "$journey/transfer_order"
tools/probe_linux.py "$package" --departure-from "$journey/transfer_fuel"
```

The first visit checks the loaded colony and its menus. The second starts the final flight from the field desk, waits for the departure autosave and checks for three tanker receipts and a return to free play. Both quit and check the settlement in a second process. Keep every run in its own directory with `--output` if needed.

The probe captures a private Xvfb desktop. Add `--compatibility` on a machine with a software OpenGL renderer. It samples six frames per simulated second during field checks and three during the full departure, with up to 20 physics steps per frame. Review the individual screenshots for visual errors. Judge movement and frame pacing on an unrestricted target-hardware run.

## Verify on Windows

1. Verify the Windows ZIP against SHA256SUMS. Extract it in a fresh folder on a Windows x86-64 machine. Check the PE launcher, icon and independent PCK.
2. Back up any old saves first. Start in a fresh Windows account. Check the title, controls, district selector, capsule descent, visor, suit audio, scanner, low gravity, pack and build controls. Test a gamepad from startup and hotplug. Try a display change and rollback.
3. Make a manual save, quit, continue after reopening and compare the seed, district, stock and position. Repeat with a sandbox. Run a large workshop, rail crossing, area of terrain edits and a tanker launch.
4. Run the [benchmark](BENCHMARK.md) including one warm-up on each preset. Record the build hash, hardware, driver, display mode and frame logs. Audit success on Linux does not verify Windows execution.
