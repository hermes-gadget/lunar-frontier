# R04 Helios field generator

Helios is a sealed, fictional survey reserve. The ceramic faceplate, old split-wing crest, folded copper wrap and insulator shoes connect it to the earlier [survey fleet](../relics/README.md). The tall, paired banks and top beacon make it identifiable from behind. Its visual rig presents an external supply with a nominal output of 350 W. The simulation owns the power budget, continuity, placement, permissions and recovery history.

## Placement and controls

The complete exterior fits within the nominal 2 × 2 m square. The sole plane of all four shoes is local Y zero, with the origin directly beneath the centre of the installation. Rotate about +Y in Godot. The service face and power lead point to −Z. The free approach marker is outside the footprint.

| Socket | Godot local XYZ in metres | Purpose |
| --- | --- | --- |
| PowerPort | +0.240, 0.760, −0.920 | Output at the face of the orange collar. Uses the standard lead orientation. |
| OperatorPanel | −0.130, 1.060, −0.870 | Aim at the service cabinet. |
| OperatorStand | −0.130, 0, −1.720 | Visitor standing position facing +Z. |
| StatusLamp | 0, 1.750, −0.130 | Optical centre of the upper lantern. |

```gdscript
const Helios := preload("res://scripts/structures/field_generator.gd")

var rig := Helios.make(true, quality) as Helios
add_child(rig)
rig.transform = placement
var connector := rig.socket("PowerPort")
rig.sample(bus_enabled, delivered_kw, simulation_seconds)
rig.set_detail(quality)
```

- Static `make(physical = true, quality = 1)` returns one node. A nonphysical preview retains the detailed visual and sockets without colliders, spill light or distance profile. `socket(key)` returns world coordinates even before tree attachment.
- `sample(enabled, flow_kw, seconds)` uses delivered kilowatts and absolute time. The aqua strip shows output enabled. Seven inserts light from left to right, one per 50 W band. A 0.196 kW load fills four inserts. The upper lantern pulses gently with a 4.2-second period while under load. Bus disconnection darkens the witness, inserts and lantern. The amber thermal dial stays warm. No animation clock, grid updates or inventory are owned here.
- `set_detail(0…3)` and `set_quality(0…3)` select the same tier. Low and Medium retain every emissive indication. High and Ultra add one short-range amber spill with no shadow. The per-camera profile threshold is 31, 47, 71 or 94 m with 1.25 m hysteresis. The optical lantern remains the same physical lens on both sides of the switch. The rig uses Godot’s [hierarchical visibility ranges](https://docs.godotengine.org/en/4.8/tutorials/3d/visibility_ranges.html#visibility-parent).
- The single static body has four simple box shapes and a short column for the beacon. There are no conveyor, fluid or service-door mechanisms.

## Editable source

[helios.blend](helios.blend) retains separate carrier, radiator and cabinet surfaces, coupled outlet, inserts and a hidden hand-built distance profile. The [manifest](../../assets/field_generator/helios.json) records the Godot-space bounds, contact coordinates, meshes, source size, embedded maps and hashes. All patterns, marks and 3D parts are authored for Lunar Frontier. The lettering uses the project’s LF Transit and rasterized DejaVu Sans. The aged ceramic and foil treatments share the lander, field utility and survey material tools.

During export only, temporary copies of the fixed carrier, shell and control cabinet are joined around the exact service datum. Static paints then share draw surfaces. All power fittings, status lenses, output inserts and their pivots stay independent. The detailed GLB includes its own PBR images and tangent UVs. The distance profile uses one material and vertex colour.

Run these commands from the project root. `--proof` writes an isolated candidate to the temporary study folder. `--publish` replaces the generated production master and both meshes. Plate regeneration requires Python, Pillow and the same fonts. The independent buffer audit uses NumPy.

```sh
flock /tmp/lf-heavy.lock python3 -B art/field_generator/inscribe.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/field_generator/build.py -- --proof --view three panel back heat low far --width 960 --samples 5
python3 -B tests/field_generator/export.py --proof /tmp/lf-art/field_generator/proof
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/field_generator/build.py -- --publish
python3 -B tests/field_generator/export.py
```

## Engine checks

After normal asset imports, the first test checks all seven thresholds, quality changes, three independent scene instances, transformed sockets and interaction clearance. The second stages the production power connector and captures loaded, idle and disconnected equipment, a four-band reading, the shadow side and matched views across the profile switch. On another machine the local workstation lock can be omitted.

```sh
flock /tmp/lf-heavy.lock godot --headless -s tests/field_generator/rig.gd
flock /tmp/lf-heavy.lock godot --rendering-method forward_plus -s tests/field_generator/proof.gd -- --quality=2 --frames=/tmp/lf-art/field_generator/high
flock /tmp/lf-heavy.lock godot --rendering-method forward_plus -s tests/field_generator/proof.gd -- --quality=0 --frames=/tmp/lf-art/field_generator/low
```
