# Iris C16

Iris is a solar dynamic power unit for Rook Highlands. Its segmented collector follows the predicted Sun over a static plinth. The thermal reserve and electrical bus have independent scales. A visitor can see the loss of direct collection at the focus collar and a continuing discharge at the cabinet.

The general idea of a lunar concentrator powering a heat engine comes from [Colozza and Wong, NASA/TM-2006-214360](https://ntrs.nasa.gov/citations/20060028456). The split chevron mission crest, hardware, reflector layout, labels and materials belong to the original Lunar Frontier art set. The 16 kW rating and 1.4 kWh reserve are game values. The optics and meter checks below verify presentation only.

## Installation

Use a level 12 × 12 m lot with the origin at ground level. Godot uses +Y up, an operator standing toward −Z and a horizontal optical axis of −Z before deployment. The Blender source uses +Z up and +Y toward the operator. All coordinates and sizes here use Godot metres.

| Datum | Position | Purpose |
| --- | --- | --- |
| PowerPort | +0.62, 0.87, −4.84 | Output boot, facing −Z |
| OperatorPanel | −0.29, 1.24, −4.79 | Front of calibrated heat and load scales |
| OperatorStand | −0.29, 0, −5.72 | Standing position when facing +Z |
| Collector | 0, 6.86, 0 | Fixed deployed irradiance sample |
| Azimuth | 0, 5.38, 0 | Nominal azimuth and lift datum |
| Pivot | 0, 5.21 to 6.86, 0 | Moving elevation trunnion |
| Focus | Pivot plus 4.41 × optical axis | Moving focus plane centre |

The near model has twelve grounded feet, four each for the plinth, fixed cooling banks and cabinet. The upper lift tube turns inside an annular bearing. A dogleg at its upper end preserves access to the two stationary trunnion cheeks, allowing the lowest spokes to pass the mounting plate at horizon elevations. The service jack accepts the existing `PowerLead.terminal` connector without an adapter. No rail or feedstock is involved.

The silvered aperture has a 9.10 m nominal diameter, 24 open girders, and 240 individually framed flats in five bands. The paraboloid vertex sits 435 mm ahead of the elevation axis and the nominal focal distance is 3.975 m from that vertex. The three reinforced load shoes, coolant loops, tension cables and the receiver move as one.

The detailed assembly sweeps a radius of 4.911 m rounded up. Its highest point is 11.768 m and the lowest moving rim clears 2.248 m throughout the lift and tracking range. The parked bowl clears 4.995 m. The simplified model stays within a 4.917 m radius and 11.777 m height. A conservative horizontal-band check found 192 mm or more between the main mast and the closest plate. The sliding shoe has 23 mm radial clearance and the flange has 75 mm when fully lowered. A two-stage overhead guard on collision layer 1 begins at 2.225 m. It reserves the sweep for vehicle clearance while allowing a suited specialist to walk under the outer rim. The centre, two radiators, cable cover and cabinet have separate solid shapes.

## Calling the rig

```gdscript
const Iris := preload("res://scripts/structures/iris.gd")

var unit := Iris.make(true, 2) as Iris
add_child(unit)
unit.position = graded_location
unit.rotation.y = build_yaw
var local_sun := unit.global_basis.inverse() * light.direction
unit.sample(deployment, local_sun, sunlit, output_kw, reserve_kwh, game_seconds)
```

- `make(physical, quality)` defaults to a solid unit at detail 1. A nonphysical preview omits the second model and collision.
- `sample` takes absolute inputs. The first 36% of a deployment lifts the face-up crown by 1.65 m. Only the raised head pitches down to bear on the source. Sampling backwards retraces the same motion. No timer or background process advances this installation.
- Supply a local vector **toward** the Sun. `alignment()` returns the optical axis in that same machine-local space. `socket(key)` returns world points before or after tree entry. The head follows the computed bearing even in a terrain shadow.
- Park indicates that the collector is still lowered or slewing. Track and the amber receiver collar indicate direct collection. Shadow indicates a raised collector without direct sun. The two horizontal gauges independently accept 0 through 1.4 kWh of stored thermal energy and 0 through 16 kW delivered power. A shaded collector can still indicate load. Power accounting belongs to the caller.
- `set_quality(q)` and `set_detail(q)` set the same rendering level. The frame, turntable and collector each have one paired distance mesh, sharing the exact pivot transforms. Thresholds are 63, 92, 134 and 172 m, with 1.75 m hysteresis. The real receiver collar remains visible in both representations. Its runtime transform is copied from the trunnion so a range switch on the inspection model cannot hide it.

## Authoring and verification

The scripts directly reuse Lunar Frontier field coatings, raw ceramic and foil maps, bevel and UV helpers and export checks. Transit and DejaVu Sans supply the stencilled type. Blender packs the maps into the compressed editable master. Only temporary export copies are joined. The level features and control origins remain editable in separate objects. The range collection is hidden when opening the source.

Run from the project root. Use the shared heavy-work lock on this workstation.

```sh
flock /tmp/lf-heavy.lock python3 -B art/iris/markings.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/iris/build.py -- --proof --view hero front rear panel --tag review
python3 -B tests/iris/export.py /tmp/lf-art/iris/proof
```

Scratch files and Cycles views go to `/tmp/lf-art/iris`. Add `--park`, `--az` and `--el` to inspect specific poses. Angles are in degrees. `--verify` runs the hinge tests without exporting. Use `--publish` in place of `--proof` to write the reviewed master, both GLBs and the JSON manifest.

```sh
python3 -B tests/iris/export.py
flock /tmp/lf-heavy.lock godot --headless -s tests/iris/rig.gd
flock /tmp/lf-heavy.lock xvfb-run -a godot --display-driver x11 --audio-driver Dummy --rendering-method forward_plus --resolution 1120x630 --windowed --disable-vsync -s tests/iris/proof.gd -- --quality=2 --frames=/tmp/lf-art/iris/high
```

Run engine checks in an imported checkout. Change `--quality=2` to `--quality=0` and provide a separate folder for the lower-cost pass. Optional `--only=hero,glint,back,panel,return` limits the visual capture. The test uses production polar lighting and contacts, an isolated graded clearing, the highlands sky and the physical service lead. The `inspection` and `profile` shots hold the apparent dish size constant on either side of the distance switch. The test compares draw counts and samples the projected receiver to check its amber light.

- The authoring checks evaluate extrema of every vertex over the elevation interval plus arbitrary yaw. They compare clipped height bands at the stationary mast, measure the bushing clearances and check trunnion interference at 91 elevations.
- The binary test reads each published GLB independently, measures the real coated normals and reflects the central ray of each flat toward the receiver. The worst centre-ray errors were 14.3 mm in the detailed assembly and 9.8 mm in the profile, rounded up. It also verifies texture encapsulation, contact, the electrical jack, gauge origins and swept bounds.
- The engine test drives a polar cycle, arbitrary horizons, near-zenith cases, a bearing wrap, interrupted deployment, independent shadow and load changes, quality thresholds, the second profile and actual suit and operator collision queries.
