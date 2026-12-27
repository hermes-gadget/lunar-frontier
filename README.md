# Lunar Frontier

Start with a pressure suit and a one-way landing pod. Choose where to live, mine your first structural parts and build a home that can hold an atmosphere. Design the factories and freight network that will keep a crew on the Moon and send a ship to Mars.

[Game design](docs/DESIGN.md) · [First expedition](docs/FRONTIER.md) · [Process book](docs/RECIPES.md) · [Production](docs/PRODUCTION.md) · [Art and sources](docs/ASSETS.md) · [Verification](docs/QA.md) · [Open issues](docs/DEFECTS.md)

[![Nadir landing at the south pole](captures/frontier/second-shift/nadir.jpg)](docs/GALLERY.md)

[Gameplay gallery](docs/GALLERY.md) · [First Breath film](docs/FOOTAGE.md) · [Native builds](docs/PACKAGING.md) · [Campaign log](docs/CAMPAIGN_QA.md) · [Benchmarks](docs/BENCHMARK.md)

## Expansion 2.0 • South Pole

Lunar Frontier is an original offline, single-player Godot game for Linux and Windows PCs. The expansion replaces the earlier five-order campaign with a new region, five landing sites, a manual start, modular pressure habitats, player-built production lines and repeat tanker service. Check the [playable systems and their limits](docs/RELEASE_SCOPE.md) and the [build verification report](docs/RELEASE_QA.md).

Use the [offline process book](tools/line_book/README.md) to work out a line's ingredients, machines, power and transport. The [flight log](tools/flight_log/README.md) follows a recorded colony through the ending. It includes the unmodified saves and a Linux helper to try a checkpoint in a fresh temporary profile.

**Every normal 2.0 launch removes recognised 1.x colony slots and their recovery copies.** Before switching versions, close the game and back up the [colonies folder](docs/PACKAGING.md#protect-an-earlier-campaign) outside the game’s data directory. Settings and bindings carry over. Use a separate profile to keep the earlier edition playable alongside the expansion.

```sh
export LF_PROFILE="$(mktemp -d /tmp/lf-new-XXXXXXXX)"
tools/lf --headless --import
tools/lf
```

## First shift

The landing chart and list select the same five sites. Confirm the district on the landing button. **Settings → Graphics** has Low through Ultra presets. Use **Accessibility** for readability and motion, and **Bindings** to change keyboard, mouse and controller inputs.

Choose **New expedition → Campaign** and a landing district. The pod cannot supply power, air or materials. Hold **G** or **RB** and select a mineral, then release to pulse the scanner. Tap to rescan. Hold **E** or **X** at a sample to mine it. Collect iron breccia, dense basalt and silica glass. Use **C** or **Field kit → Craft** to produce frame sections, plates, seals and tiles. Use **B** or **Y** to project Hearth. Leave space for its access ramp.

At the striped ramp, fit the liner, seat the regulator and run the pressure test with **E** or **X**. Open the outer hatch, stand in the chamber and cycle again. **Inventory → Equipment → Return on foot** gives a walking estimate and lets you mark a usable entrance.

Use the scanner’s **Seams only** mode to choose a permanent mine. Build a power supply and a press, connect their ports and watch the first automated frames arrive at the depot. The field desk shows what the settlement needs next.

## Development

Use Godot 4.8 stable for the game and Blender 4.5.18 LTS for editable source art. Run from the project directory on Linux.

```sh
tools/lf --headless --import
tools/lf
```

### Large settlements

After importing, run `python3 tools/capacity.py` for a headless profile of 100, 500 and 2,000 working machines. Each size uses its own disposable colony, with two trains, a distant yard, edited terrain and lit interiors. The runner checks cargo, pressure, traffic and production across save and reload. Results go to `build/frontier/capacity`.

For a rendered pass on Fedora, keep the game in the foreground. Use `--sizes 100` for a shorter first check.

```sh
python3 tools/capacity.py --renderer gl_compatibility --quality low --stills
python3 tools/capacity.py --renderer forward_plus --quality high --resolution 1920x1080 --stills
```

### Profiles and packaging

The wrapper keeps development data under `~/.cache/lunar-frontier`. Set `LF_CACHE` to a different absolute directory to work with a separate profile. On either OS, open `project.godot` directly in Godot 4.8 to use the regular editor profile.

`tools/templates.sh` verifies the official Godot export template archive using the published SHA-512 digest and installs only the Linux and Windows x86-64 templates into the private tool cache. Run `tools/package.py` from a clean checkout to import and package both platforms. Binaries stay in `dist/` outside source control. See [build, launch and verification instructions](docs/PACKAGING.md).

Run the current clean-profile regression with `tools/check.sh --frontier`. Use `tools/frontier.py --quality low --through harrier` for the [campaign through the first orbital docking](docs/QA.md). Each chapter runs in a fresh process and carries the player's checkpoint forward. Use `tools/lf -- --preview` for a reduced development viewport or `tools/lf -- --safe-video` for display recovery.

The [continuous 2.0 campaign report](docs/CAMPAIGN_QA.md) follows a single save through the third flight and two later contracts. The [gallery](docs/GALLERY.md) and [films](docs/FOOTAGE.md) include the earlier edition for comparison.
