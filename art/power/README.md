# Night Grid

These three original surface stations extend the field utility and volatile processing sets. The P08 Tide fuel cell has a low gas cradle, stepped copper cooling loops and a guarded recirculation witness wheel. The F40 Umbra is a fictional sealed 40 kW power lander with a quartet of folding, double-sided radiator leaves. The T12 Needle feeder mast has a visible rotary disconnect, paired insulated side terminals and an overhead cable socket.

## Local coordinates and placement

Godot metres, origin at the centre of the footprint on the ground, +Y up and controls facing −Z. Blender +Y is Godot −Z. Rotate the entire model at its datum. Every GLB ships in its active pose, with no autoplay animation. `assets/power/manifest.json` gives the machine-readable pivots, socket directions, gauge bands, lamp controls, angular limits, measured continuous sweep and file hashes.

| Asset | Placement rectangle X × Z | Active Y | Reserve Y through motion | PowerPort | DataPort |
|---|---:|---:|---:|---|---|
| `cell.glb` | 5 × 4 m | 4.817 | 4.817 | (−1.839, 1.05, −1.993) | (1.839, 1.05, −1.993) |
| `fission.glb` | 12 × 12 m | 6.110 | 6.823 | (−1.071, 1.05, −2.898) | (1.071, 1.05, −2.898) |
| `pylon.glb` | 4 × 4 m | 7.026 | 7.026 | (−1.071, 1.05, −1.964) | (1.071, 1.05, −1.964) |

The field plugs point toward −Z. All three `StatusLamp` housings have a separate emissive `LF_Field_pilot` lens material. Leave the dark surround in place when dimming the lens. Give each installation its own surface override when varying the status. Safety beacons and locator marks are independent of the online lights.

- On P08, `RailLeft` (−2.5, 1.05, 0) admits the sled and `RailRight` (2.5, 1.05, 0) sends it onward in +X. Each runner is 0.41 m from the centreline. Reserve the clear 1.30 m corridor from the rail top to Y 2.50 for cargo. Exclude the sled from any solid walk collider.
- On F40, moving geometry reaches X ±5.847 m, rounding outward. The widest stance in Z is set by the foot pads at ±4.125 m. Keep cables and visitors clear of the full footprint through deployment. The power module is a closed exterior model with no internal assembly.
- On T12, the principal cable terminates at `FeederPort` (0, 7.026, 0), outward +Y. For a transverse span use `FeederLeft` (−1.893, 6.291, 0) or `FeederRight` (1.893, 6.291, 0), outward −X and +X respectively. Begin a cable tangent along the matching outward vector before curving toward its destination.

## Animation and live feedback

Set the following **absolute local Z angles** on named nodes in Godot. Each actuator starts at 0°. Its origin is the bearing centre. The travel fraction increases toward standby, open or folded. A deployment fraction instead uses `1.0 - deployed`. A wheel uses unwrapped rotation or a phase value.

| Assembly | Pivot XYZ | End angle | Motion |
|---|---|---:|---|
| `StackSwitch` | (−0.524, 1.918, −1.783) | +77° | Online to standby |
| `Circulation` | (−1.594, 1.93, 1.814) | +360° | Repeat while flowing, coast to rest on stop |
| `SailLeftFront` | (−2.168, 2.248, −1.506) | −51.7° | Extended to upright |
| `SailRightFront` | (2.168, 2.248, −1.506) | +51.7° | Extended to upright |
| `SailLeftRear` | (−2.168, 2.248, 1.506) | −34.2° | Extended to upright |
| `SailRightRear` | (2.168, 2.248, 1.506) | +34.2° | Extended to upright |
| `HVSwitch` | (0.705, 3.474, −0.796) | −67° | Closed to open |

The manifest `drive` entries supply the limits. Cache nodes by name when creating each instance. The simulation owns time, saved state and permissions for changing a machine's state.

```gdscript
func set_stow(part: Node3D, limit_degrees: float, stowed: float) -> void:
    part.rotation.z = deg_to_rad(limit_degrees) * clampf(stowed, 0.0, 1.0)

func show_band(part: Node3D, gauge: Dictionary, fraction: float) -> void:
    var bars := roundi(clampf(fraction, 0.0, 1.0) * float(gauge.count))
    part.visible = int(gauge.index) <= bars
```

On Tide, `Hydrogen01` through `Hydrogen08`, `Oxygen01` through `Oxygen08` and `Water01` through `Water08` are independent, numbered bottom to top. Hide excess bands according to the matching vessel level. The export has all bands visible. `StackLive` and `BusLive` signal generation and bus connection. Needle has `FeederLive` below the disconnect.

Umbra has two exchanger lamps, `FrontLive` and `BackLive`, each including four central diodes. The four amber heat strips wrap around the tips of the folding leaves. Each strip inherits its own sail's transform, e.g. `SailLeftFront/HeatLeftFront`. The other names end in `RightFront`, `LeftRear` and `RightRear`. Hide these strips when heat rejection is zero. For graduated feedback, duplicate the first strip's material once per machine, share that copy on all four `material_override` slots, and set its `emission_energy_multiplier` between 0 and 3.82 according to cooling duty. This lets the strips show residual cooling independently of electric generation.

## Reproduction and inspection

Run from the project root with Blender 4.5 LTS. All models, surface details and signage are original. The scripts share the local `art/lander`, `art/works` and `art/volatiles` helpers and existing ceramic, foil and grain maps. The new 2048² decal atlas uses rasterized DejaVu lettering. The two 512² directional grain maps give the radiator panels their rolled finish. The first command below is necessary only when regenerating those supplied maps. It uses Pillow, NumPy and the system DejaVu fonts.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B art/power/inscribe.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/power/build.py -- --proof --steps 64
OPENBLAS_NUM_THREADS=1 python3 -B art/power/verify.py --proof
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/power/build.py -- --asset fission --view hero front detail stowed --samples 6 --width 1152
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/power/build.py -- --publish --steps 64
OPENBLAS_NUM_THREADS=1 python3 -B art/power/verify.py
```

`--proof` builds a scratch catalogue in `/tmp/lf-art/power/proof`. CPU Cycles inspection frames go in `/tmp/lf-art/power` and use representative gauge values. `--publish` creates the three self-contained GLBs, their manifest and the packed editable `night_grid.blend`. The blend arranges the collections on a studio grid. Each datum empty corresponds to the origin of its own GLB. Carry manual changes into the generators before republishing.

The Blender publisher checks moving assemblies against the fixed geometry and one another at 65 equally spaced poses with the command above. It also tests the P08 rail corridor and includes extrema between samples when calculating continuous angular bounds. `verify.py` reads GLB vertex buffers independently, checks hashes, anchors, parent relationships, surface attributes, gauge and light names, motion ranges and exact angular extents, and samples each rotation at 81 positions. Contact checks are discrete and do not replace gameplay colliders.
