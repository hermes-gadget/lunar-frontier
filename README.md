# Lunar Frontier

Build a permanent foothold on the Moon. Step out of the lander, establish power in the low polar Sun and turn the first ice haul into a working industrial settlement. Your final payload will fuel a Mars expedition.

[![Kestrel S6 on the lunar surface](captures/expedition/glazing/high-002_glint.jpg)](docs/GALLERY.md)

[View the in-game gallery](docs/GALLERY.md) · [Gameplay films](docs/FOOTAGE.md) · [Field guide](docs/FIELD_GUIDE.md) · [Controls and driving](docs/DRIVING.md) · [Building native packages](docs/PACKAGING.md)

Lunar Frontier is an original offline, first-person PC game. The [campaign report](docs/CAMPAIGN_QA.md) follows a settlement from landing through all five production orders, launch and free play. See [current progress](docs/PRODUCTION.md), [game design](docs/DESIGN.md), [assets](docs/ASSETS.md) and [verification](docs/QA.md).

## Development

Use Godot 4.8 stable for the game and Blender 4.5.18 LTS for editable source art. Run from the project directory on Linux.

```sh
tools/lf --headless --import
tools/lf
```

The wrapper keeps development data under `~/.cache/lunar-frontier`. Set `LF_CACHE` to a different absolute directory to work with a separate profile. On either OS, open `project.godot` directly in Godot 4.8 to use the regular editor profile.

`tools/templates.sh` verifies the official Godot export template archive using the published SHA-512 digest and installs only the Linux and Windows x86-64 templates into the private tool cache. Run `tools/package.py` from a clean checkout to import and package both platforms. Binaries stay in `dist/` outside source control. See [build, launch and verification instructions](docs/PACKAGING.md).

Run the [hardware comparison](docs/BENCHMARK.md) from an extracted package. The built-in route exercises five sections of a flight-ready campaign. An optional Python runner pairs Low through Ultra frame times with host measurements.

The `art/` tree contains editable originals and generation tools. The engine consumes exports in `assets/`. Keep source masters separate from runtime imports. See each asset family's instructions for reproduction.

Run a [fresh campaign regression](docs/CAMPAIGN_QA.md) with `python3 tools/campaign.py`. Add `--gallery` for an X11 run with Low review frames or use `--through first_watch` for a shorter opening check.

## Current playable checkpoint

After unloading you set the route. **Hold G or RB** to pick a material on the scanner wheel. Aim and release to pulse. Tap to repeat. Each material gives three mineable returns. Press **M or D-pad up** while the pulse is visible to compare and track any of them. **I or D-pad right** opens your inventory outside construction. In **Settings → Play → Field guidance** choose Order only, Step by step or Off.

Choose **New expedition** and **Campaign**. Use E or the controller's X button to cycle the departure hatch. Walk down the ramp, turn right and follow the visor to the crane. Open both field crates. Sandbox starts with the hatch open, crates unloaded and the Kestrel available to drive.

Use B or Y to browse the field kit. Choose a plate with Enter or A. Aim at the surface and place with the left mouse button or X. Cancel with the right mouse button or B. G surveys the surroundings. Once the relay has power, select Survey mast on the tool wheel or use V or D-pad down while building. Establish Hearth, two solar arrays, a battery, relay and depot. Reach Kiln Quarry to extract regolith. Link the mine to the habitat circuit with a power lead and feed a press with a sled conveyor. One frame pays for one span. You can dismantle misplaced equipment to recover its cost.

Inspect the press with E or X. Use Tab or View to open and close the field desk. The shift clock lets you wait for either the rover threshold or the full order. Collect the new frames from the press, return to Hearth and use **Deliver cargo**. Three newly pressed frames release the rover. Twelve complete the first order and open the ice survey. Four more orders follow.

Use Q or LB for the tool wheel and M or D-pad up for the region map. Mark Cold Cut to start the first ice run. The [field guide](docs/FIELD_GUIDE.md) covers preparing for the trip, the build kit, freight, grid controls, process index and navigation.

Bring the ice to a depot. Use conveyors to join the depot, press, purifier, furnace and precision cell in one row. Connect power to each installation. Open **Work orders** at the depot and select **Beneath the Ice**. Watch for missing ingredients and power cuts on the machine row. The same line returns finished parts to the depot.

Use the rear collar on Hearth for crew quarters. Load finished goods through **Cargo → Use Kestrel → Load current order**. Drive within 12 m of Hearth, park clear of the ramp and sign for the shipment inside. Inez walks aboard, takes a bunk and begins her watch. Use E or X to check in with her, review supplies and link the pantry to a local depot. A powered W03 gives her a drive controller to test between desk shifts. The third order opens long-distance freight.

Order **Road exchange and Tern** in the depot's Installation parts menu. Build a powered exchange by a route you drove, with a second depot or exchange at the far end. Open **Road freight** to rate the crossing and set the return cargo. Inspect the running service to check arrival time, change the charging limit or wait for a load. See [the road guide](docs/ROUTES.md).

On foot, stand close to the side of a low conveyor, face it and tap Space or A to vault between loads. To carry a conveyor across the road, centre a **Sled crossing** on a straight section and connect both ends with S12. Use the cabinet beside the blue end to inspect or pause the six-pallet rack. See [clearances and freight controls](docs/ROUTES.md).

The fourth order needs silica from Glass Flats and ilmenite from Far Spur. Demonstrate auxiliary supply on the inhabited grid, then use the relay to request the optics package from the depot. See [Long Shadow](docs/FIELD_GUIDE.md#long-shadow). Park near the lab, walk inside through Hearth and deliver at W03 to unlock **Beyond the Moon**. Use the six-tool workshop to prepare [two consignments](docs/FIELD_GUIDE.md#beyond-the-moon) for Departure Terrace. Build L01 and its observation gallery and deliver at the apron. [Clear the range](docs/FIELD_GUIDE.md#clear-the-range) and launch from inside G01. Watch the final case go aboard Harrier, the tanker dock with Halcyon and the Mars departure above your settlement. Free play continues with three engineering commissions.

Use WASD or the left stick to move, the mouse or right stick to look, Shift or left-stick click to sprint, and Space or A to jump or brake. E or X also boards the rover. V or D-pad down switches views. Hold the right mouse button or gamepad B to check behind Kestrel. Esc or Menu pauses the expedition. Use the pause menu for manual saves and settings. F5 saves quickly and F9 twice restores that slot. See the [display and control guide](docs/FIELD_GUIDE.md#display-and-controls) for safe startup, remapping and recovery.

Use `tools/lf -- --preview` for a temporary low-resolution development profile, or `tools/lf -- --safe-video` to recover a display configuration. Both avoid writing temporary changes to the preferences file. Saves remain enabled. Set `LF_PROFILE` to a fresh absolute directory for an isolated set of saves. See the [verification ledger](docs/QA.md) for replay commands and limitations.
