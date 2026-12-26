# L01 final consignment

[FlightLoading](../../scripts/structures/flight_loading.gd) drives the existing [L01 handling equipment](../../art/launchpad/README.md) and [Harrier](../../art/tanker/README.md) for the last 16 seconds before the countdown. The current paid shipment must already be displayed on a physical L01. That gives the rig the same receipt as the assembly and the tank gauges.

The loading view owns one temporary T01 on the apron track and one marked F07 transfer case. The aft transfer conduits remain fitted to Harrier. The case comes from the same `SurfaceFreight.item("transfer")` inventory art as an ordinary dispatch. It represents a component of that paid order. The loading view never edits the receipt, consumes another package, starts an engine, moves a player, reserves a production route or grants launch clearance.

## Calling from the shot controller

```gdscript
const FlightLoading := preload("res://scripts/structures/flight_loading.gd")
var loading := FlightLoading.new()

# After normal site.show_load() has presented the paid order.
# Keep the range reserved through the countdown and ascent.
site.sequence = true
if not loading.setup(site, quality):
    site.sequence = false
    return

# On the current playback clock, after updating the pad frame.
loading.sample(seconds)
var key := loading.current_view()
camera.global_transform = loading.view(key)
camera.near = loading.camera_mounts[key].near_m
camera.fov = loading.field_of_view(key, camera.get_viewport().get_visible_rect().size.aspect())

# At the next cut or on a skip to countdown.
loading.finish()
```

Use the same 0 through 3 quality integer as the site. The controller is a RefCounted object. Keep a strong reference while the shot runs. No node or viewport setup is needed. The rig rejects a missing receipt entry, unloaded or departed ship, mismatched port, gallery, or concurrent run without changing the site.

`sample(seconds)` accepts absolute elapsed seconds, including seeks and repeats. Apply the three world-space camera poses only while the loader is active. Save and restore the previous camera near plane and FOV on leaving this sequence. The poses include site rotation and offset. The FOV helper preserves framing on narrow displays. The caller controls camera motion and may keep its own angle instead.

| Shot | Time in seconds | Near m | Vertical FOV at 16:9 | Visible event |
| --- | --- | ---: | ---: | --- |
| `lift` | 0.00–6.00 | 0.040 | 39° | Track the T01 as it rolls in, turns and raises the F07 to the four fingers |
| `delivery` | 6.00–12.60 | 0.035 | 39° | Follow the load through the open hatch. Hold on the seated case as the fingers withdraw and the shutter closes |
| `booms` | 12.60–16.00 | 0.050 | 65° | See both witness rings go dark, then both connections separate before ignition |

## Timing and contact

* 0.00–1.46. The actual roller pairs decelerate over the last 3.15 m of the incoming rail. The table and carrier turn together from 1.50 to 2.56, then all seven lift sections raise them 3.05 m from 2.62 to 4.55.
* 4.65–5.79. The head descends 238 mm. At 5.14 the case is on both matching datums. Four short contact pads take up the 7 mm insertion clearance by 5.24 before the head lifts. The underside clears the cradle at 4.638 m above local grade. The shutter travels 1.60 m upward from 5.11 to 6.43.
* 6.00–8.91. The trolley reaches its 3.75 m stop at 7.42. Three concentric slides add a further 3.66 m extension. The load holds its −90° yaw. At 9.40 it is seated on the ship at (−3.39, 4.40, 0) in pad metres.
* 9.40–12.68. Pads retract by 9.46. Each jaw opens 265 mm. The head lifts clear by 10.32 and returns from 10.36 to 12.68. The door closes from 11.36 to 12.42, once all fingers are outside the opening.
* 12.69–16.00. Fingers centre by 13.08. The empty lift lowers, unturns, then the T01 rolls out. The oxygen witness goes out at 12.88 and the boom retracts from 13.07 to 14.54. The hydrogen witness goes out at 13.64 and the second boom retracts from 13.83 to 15.53. Both were already seated during the preceding conditioning.

The common local frame preserves the one package through pickup and set-down. The code samples the first support from the real sled's LoadPad, then uses LaunchBeam, then Delivery. T01's nominal deck is 1.35 m above grade. Its raised registration marks extend up to 3 mm into the contact height of the two rubber skids. The rigid case and fingers clear the running gear.

## Exit and cancellation

Call `finish()` at the normal end or when skipping to the countdown. It removes the temporary pieces once the case is behind the shutter, leaves all paid modules installed, retracts both booms, parks the loader and keeps the engine cold. Call `reset()` instead to cancel during any shot. It restores the exact entry transforms and lights. Both calls restore the value of `site.sequence` from just before setup. If the caller reserved the site, it must release that reservation on cancellation or after departure. While the reservation remains true, ordinary field updates cannot re-arm the booms.

## Checks

Run in an imported checkout from the project root. The numerical test sweeps at 60 Hz, changes frame and yaw, exercises incomplete receipts and concurrent starts, cancels in all three shots, checks both cleanup orders and compares skip with full completion. The geometric audit also runs the original aperture verifier and samples both mating faces on each contact shoe.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B tests/flight_loading/contact.py
flock /tmp/lf-heavy.lock godot --headless -s tests/flight_loading/rig.gd
flock /tmp/lf-heavy.lock xvfb-run -a godot --display-driver x11 --audio-driver Dummy --rendering-method forward_plus --resolution 1280x720 --windowed --disable-vsync -s tests/flight_loading/proof.gd -- --quality=2 --phase=.54 --frames=/tmp/lf-art/flight_loading/high
```

The proof uses the game relief and solar lighting at Departure Terrace. `--phase` is a fraction of the illumination cycle, `--yaw` is degrees, and `--quality=0` exercises Low with a reduced internal resolution. Set a separate output directory for each pass. For a short inspection add `--only=brake,pick,pass,land,clear,shutter,charged,oxygen,isolated`.
