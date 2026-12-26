# D01 side lift

This optional assembly adds a roof-mounted, double-extension crane and a
rolling intake door to the Harbor depot. Four saddles bear on the sidewall
headers and inner roof returns. The raised beams span the existing orange
handles. The centre of the depot stays open for rail traffic.

The Blender master uses metres, Z up and +Y toward the operator. The GLB
uses Godot metres, Y up and −Z toward the truck. Both use the depot centre
at ground level as the origin. The gantry, stock chamber, shelf, lettering
and rig are editable in `handler.blend`. The matching JSON contains the
GLB checksum, material and mesh counts, datums, interlocks and slot centres.

## Installation

1. Hide the depot's `StockFrontRight` while a road link is installed.
   Keep the other stock slots, signal, cable ports and gates in service.
2. Preload `res://scripts/structures/handler.gd` as `Handler`.
   `var lift := Handler.make(depot, quality) as Handler` mounts a child
   directly on the root of the instantiated D01 model. Use the unscaled
   depot transform. The stationary lift stays inside 5 × 4 m, with its
   highest point at 6.9975 m.
3. Call `lift.set_payload(scene)` with the selected near T01 pallet
   resource, then mark `lift.freight` with its live identity and colour.
   Passing the same scene preserves the instance. Passing null releases it.
4. Call `lift.set_cycle(slot, heading, progress, loading)` on each change
   of normalized progress. Use `Handler.table_at(progress, loading)` as the
   H8 presentation fraction, with a signed travel of `heading * 2.10` on
   the vehicle's own X axis. Show the transferred slot on the vehicle only
   while `Handler.carrier_has_load(progress, loading)` is true. Keep the
   status of the other eight slots independent.
5. `lift.set_idle()` parks and closes the rig. `lift.set_quality(q)` toggles
   one local, non-shadowing work light at quality 1 or above. Removing the
   link calls `lift.queue_free()` and restores depot stock visibility.

The visual rig never edits inventory, charge, timing or collision. The
simulation owns the reservation and commit. A paused or restored cycle
uses the same four arguments, without accumulating a local clock.

## Berth

Park a level H8 at `(0, 0, −5.80)` in the depot frame. Heading +1 faces
local +X and heading −1 faces local −X. The 2.10 m stroke leaves 112.5 mm
between the closest presented cradle lip and the original depot frame.
The longer A04 stroke would hit the housing.

| Datum | Depot X | Y | Z |
|---|---:|---:|---:|
| TransferHome, idle spreader | 0.8 | 4.07 | −1.375 |
| ReceiptHome, closed carrier | 0.8 | 1.197 | −1.375 |
| ReceiptOut, overhead transfer | 0.8 | 1.197 | −2.760 |
| HarborDock, vehicle origin | 0 | 0 | −5.800 |

Slots run from 0 through 8 in H8 order. At presentation their Y is
2.065. For heading +1 the three bay X coordinates are 1.032, −0.367
and −1.766. Within a bay the three Z coordinates are −4.573, −3.700
and −2.827. Reverse heading negates bay X and reverses Z order.
The pallet's −Z axis points along the vehicle's direction of travel.

## Transfer sequence

Each slot takes 9.50 seconds at nominal speed. The table refers to
truck-to-depot unloading. Loading runs the same poses in reverse.

| Elapsed fraction | Action |
|---|---|
| 0.016–0.236 | Present the H8 cradle while traversing high |
| 0.124–0.343 | Roll the twelve shutter leaves over the header |
| 0.234–0.316 | Lower the spreader over the selected slot |
| 0.316–0.334 | Close both 9 mm jaw strokes |
| 0.334 | Take the pallet from the vehicle |
| 0.334–0.435 | Raise the pallet base to 4.07 m |
| 0.377–0.606 | Extend the empty receiving shelf below the cradle |
| 0.435–0.639 | Traverse over the receiving shelf |
| 0.438–0.635 | Return the H8 cradle before the pallet descends |
| 0.639–0.755 | Lower the pallet onto the shelf |
| 0.755–0.777 | Release the jaws |
| 0.777–0.914 | Raise the empty spreader |
| 0.841–0.934 | Draw the pallet into the stock chamber |
| 0.902–1.000 | Park the arm, closing the shutter from 0.941 |

The shelf fits a 1.064 × 0.742 m rotated T01 pallet up to 1.025 m high.
The compliant jaw shoes close on the pallet rails with up to 3 mm of
compression. The H8's existing locating studs remain at the pallet base.

## Interlock

The depot and truck own their static collisions. During handling reserve
the sweeps returned by `Handler.occupied_bounds()` in depot coordinates.
For an upright actor use `Handler.intersects(depot.to_local(feet), radius,
height)`. This conservative cylinder test includes both outer jack tips,
even behind the truck. Use transformed hull boxes against the AABBs for
a tighter rover test. Exclude the assigned H8. Hold the transaction and
both presentations at the same progress on an intrusion. Release the
temporary swept region when the rig is parked so controls stay accessible.

## Build and check

From the project root, with Blender 4.5 LTS, Python 3, NumPy and Godot 4.8
available. Cycles uses CPU rendering. The proof script poses the released
depot, H8 and cargo together without saving any changes to those sources.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/harbor/build.py
python3 -B art/harbor/verify.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/harbor/proof.py -- --shot wide port drawer receipt eye rear
flock /tmp/lf-heavy.lock python3 -B tests/harbor/check.py --plates
```

The `--study` option selects temporary build products under
`/tmp/lf-art/harbor` for all four commands. For Blender, put the option
after a standalone `--`. Checks read the exported geometry and inspect
both headings and all slots. The engine test imports the actual depot,
lift and two representative loads into a disposable project with private
HOME and XDG paths. It compares non-sequential restoration poses, moving
parts, cargo ownership, lamp state and interlocks. Optional plates use
Xvfb. These checks cover the visual mechanism. Full road integration also
requires the game's reservation logic and the live H8 rig.
