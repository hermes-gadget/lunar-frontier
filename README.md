# Lunar Frontier

Start with a pressure suit and a one-way landing pod. Choose where to live, mine your first structural parts and build a home that can hold an atmosphere. Design the factories and freight network that will keep a crew on the Moon and send a ship to Mars.

[Game design](docs/DESIGN.md) · [First expedition](docs/FRONTIER.md) · [Process book](docs/RECIPES.md) · [Production](docs/PRODUCTION.md) · [Art and sources](docs/ASSETS.md) · [Verification](docs/QA.md) · [Open issues](docs/DEFECTS.md)

[![Nadir landing at the south pole](captures/frontier/second-shift/nadir.jpg)](docs/GALLERY.md)

[Gameplay gallery](docs/GALLERY.md) · [First Breath film](docs/FOOTAGE.md) · [Native builds](docs/PACKAGING.md) · [Campaign log](docs/CAMPAIGN_QA.md) · [Benchmarks](docs/BENCHMARK.md)

## A World Worth Building · 3.0 development

Lunar Frontier is an original offline, single-player game for Linux and Windows. Choose one of five landing districts, prospect for minerals, build a pressurised home and design the supply lines that will fuel the Mars departure. The region spans 16 × 16 km.

Store hand samples in a field crate. Run a belt directly from a miner to a launch pad, configure a train for mixed cargo or exchange whole containers. See [storage and loading](docs/FRONTIER.md#store-and-ship-cargo).

Compare **Map → Regions** to choose where to expand. Bring a sample back for local refining, or lay tracks to richer seams, schedule multi-stop freight and keep the town supplied during a planned outage. See [the regional engineering guide](docs/FRONTIER.md#keep-the-town-supplied).

Choose between a field oxygen station and a first home at touchdown. Prove a water and electricity supply before you count on Hearth for recovery. As the colony grows, manage district supplies, measure real factory output, commission plant upgrades and investigate two missing survey teams. See [the new controls](docs/FRONTIER.md) and [current verification](docs/QA.md). The [previous release report](docs/RELEASE_QA.md) covers 2.0.

Set up a shuttle route, fly to Cairn and float through the station you build. Make parts in orbit and send them back to your lunar workshops. The [spaceport guide](docs/FRONTIER.md#fly-from-a-permanent-spaceport) covers your first crossing.

Use the [offline process book](tools/line_book/README.md) to work out a line's ingredients, machines, power and transport. The [archived flight log](tools/flight_log/README.md) follows a 2.0 colony. Its checkpoints require a compatible 2.0 build and contain story spoilers.

**3.0 starts with a fresh profile.** Keep the previous installation for earlier colonies and blueprints. See [save locations](docs/PACKAGING.md#protect-an-earlier-campaign). To try a fresh profile without touching your normal saves, run the following commands from the project directory.

```sh
export LF_PROFILE="$(mktemp -d /tmp/lf-new-XXXXXXXX)"
tools/lf --headless --import
tools/lf
```

## First shift

The landing chart and list select the same five sites. Confirm the district on the landing button. **Settings → Graphics** has Low through Ultra presets. Use **Accessibility** for readability and motion, and **Bindings** to change keyboard, mouse and controller inputs.

Choose **New expedition → Campaign**. The pod is spent. The starter tank lasts 15 minutes on foot or 7½ minutes at a sustained sprint. Open **First Breath** with **Tab** and choose **Oxygen station** or **Hearth**. Menus stay live until you pause. Select the frame to open its recipe, then scan for iron breccia. Hold **E** or **X** at a sample. As soon as you have two iron, open **Craft** with **C** and make one frame. You can keep mining while it runs.

Choose the next part in **Orders**. Click a design in **Build** to inspect it, then select any required part for its recipe. **Place** starts the projection. Mark a site for free or wait until you have the kit. Check the ramp and the price of any extra tread before committing.

An oxygen station needs four iron and one basalt in total. Put it on shallow ice and use its valve to refill your suit. Stay connected for 20 seconds to fill an empty starter tank by hand. Power the station to export water through a hose to Hearth.

At the striped ramp, fit the liner, seat the regulator and run the pressure test with **E** or **X**. Open the outer hatch, stand in the chamber and cycle again. Open **Life support** to follow two automatic 60-second checks on generation and a charged bank. **Death before proof ends a new campaign**, including earlier saves of that expedition. Once proven, a home gives you somewhere to recover. The map marks the pack you left behind.

Use the scanner’s **Seams only** mode to choose a permanent mine. Build a power supply and a press, connect their ports and watch the first automated frames arrive at the depot. Orders shows the working line and the delivered quantities separately. Hand over stock at Hearth or a depot.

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
