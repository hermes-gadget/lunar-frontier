# S13 · Conveyor crossing

One powered S12 connection carries a T01 shuttle over a two-lane road. [overpass.glb](../../assets/overpass/overpass.glb) contains the entire 48 × 4 m station. Its origin is at road grade on the centreline. [overpass.json](../../assets/overpass/overpass.json) supplies the rail survey, opening, animation pivots, light targets, markers and collision volumes. Distances here use local Godot metres. The track runs along +X. The road runs along Z. Blender +Y maps to Godot −Z.

## Assembly

| Editable source | Placement X | Rail ends in the local section |
| --- | ---: | --- |
| [inbound.blend](inbound.blend) | −15 | (−9, 1.05, 0) to (+9, 5.722, 0) |
| [span.blend](span.blend) | 0 | (−6, 5.722, 0) to (+6, 5.722, 0) |
| [outbound.blend](outbound.blend) | +15 | (−9, 5.722, 0) to (+9, 1.05, 0) |

[overpass.blend](overpass.blend) already has all three collections aligned. The kit can be appended into other Blender scenes. It keeps the full-size supports, UV maps and packed textures. For the game, instantiate one complete station. The exporter joins the rigid structure as `StaticCrossing` after saving the masters. Controls, shafts and named sockets remain independent.

## Roads and operating positions

Place the assembly on a level bench. Keep the terrain at grade below the central span. Use the individual `godot_collision_boxes` with full extents and optional local `rotation_degrees`. The footprint serves construction checks. A single collider covering the footprint would obstruct traffic.

The reserved road is X −5.8 to +5.8 with at least 4.83 m headroom. The published steel provides 11.666 m clear width and 4.853 m overhead. Fixed notices mark a 4.8 m limit. `TrafficA` and `TrafficB` are suggested lane centres at X −2.995 and +1.925. `Walkway` at X +4.971 marks the outer EVA strip. The approach piers carry visible half-metre and metre ticks.

With straight wheels and locked pods, a pair of H8 vehicles leaves 0.630 m between their swept boxes. The wider of the sampled Traverse walk and lope poses has 0.420 m side clearance to the nearer H8. These measurements assume both vehicles are on the lane axes at grade. A turning or tilted vehicle needs a separate runtime clearance check.

* The field cabinet stands to the −Z side of the amber intake. `OperatorStand` is at (−21.952, 0, −2.632) facing the `OperatorPanel`. The power connection is `PowerPort` (−22.913, 0.746, −1.835). `StatusLamp` is the caged light above the switch bank.
* Show `OverpassStatus` for powered operation. The independently lit `InboundSignal`, `SpanSignal` and `OutboundSignal` guide the shuttle. `InboundPortalLight` and `OutboundPortalLight` mark the piers. `SpanGuide` illuminates both lane indicators. `SpanRoadLight` covers the three overhead luminaires at `RoadLight0` through `RoadLight2`.
* Turn `InboundDrum` and `OutboundDrum` about local Z by −travel / 0.238 radians while the rack drives. Apply deltas to each mesh’s own rest transform. Keep the receiver and route reserved during a halt with a shuttle on the grade.

## Shuttle motion

`RailLeft` is (−24, 1.05, 0). `RailStation` is (0, 5.722, 0). `RailRight` is (+24, 1.05, 0). Both S12 landing joints use the existing 0.82 m gauge. Ramp grade reaches 29.2% or 16.28°. At each end of each ramp a 2 m parabolic transition brings the grade smoothly to zero. The centre span is level between `LandingLeft` and `LandingRight`.

[route.py](route.py) is the reference for the curved guideway. `chainage(x)` gives rail distance from the inlet. `coordinate(s)` is its inverse inside the station. Actual travel is 49.281555 m. To run at constant speed, advance in rail metres and recover X from the inverse or the ordered `handling.profile` samples. Each sample stores an X offset in the station’s local frame.

For the rail height at a given X, use `q = clamp(24 − abs(x), 0, 18)`.

| Position q | Height h(x) |
| --- | --- |
| 0 to 2 | 1.05 + 0.073q² |
| 2 to 16 | 1.05 + 0.292(q − 1) |
| 16 to 18 | 5.722 − 0.073(18 − q)² |

Fit the two rollers to a chord instead of pitching at a single point. Start with `d = 0.482` m. Twice calculate `m = (h(x + d) − h(x − d)) / (2d)` and then `d = 0.482 / sqrt(1 + m²)`. The contact midpoint is `p = Vector3(x, (h(x + d) + h(x − d)) / 2, 0)`.

Use `Basis.looking_at(Vector3(1, m, 0), Vector3.UP)` for the carrier basis `b`. The sled root belongs at `p − b * Vector3(0, 1.05, 0)`. The load stays attached to the sled’s `LoadPad` at local Y 1.35. Turn both roller meshes by −travel / 0.095 radians about their local X axes. Run the chord calculation another 0.482 m into each neighbouring straight rail to let both axles enter and leave the transition.

## Rebuild and checks

Run at the repository root with Blender 4.5 LTS and Python 3 with NumPy.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/overpass/build.py -- --study --reference
python3 -B art/overpass/verify.py --study --reference --crew assets/crew/traverse.glb
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/overpass/proof.py -- --study --shot crossing arch approach control rack
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/overpass/proof.py -- --study --kit --shot profile tern under roller crosshead
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/overpass/proof.py -- --study --glb --shot crossing arch rover --prefix runtime-
```

`--study` writes the masters and glTF files in the temporary `lf-art/overpass` directory. Omit it to rebuild or inspect project assets. `--reference` also saves a temporary export with every workshop part separate. The optional comparison checks the PBR values and image data, along with the oriented triangles’ positions, normals, UVs and tangents for each material and moving part.

The verifier reads the actual station, vehicle and sled GLB buffers. It checks rail height and gauge at the joins, clearances against the curved carrier corridor, the rotating gear bores and the central opening. It samples both wheel centres every centimetre along the profile. `--crew` adds the sampled EVA clothing and equipment envelopes. Proof renders always go to the temporary directory. `--kit` exercises the independent libraries at their assembly offsets. `--glb` imports the final station mesh into the proof instead.

## Game integration

[Crossing](../../scripts/sim/crossing.gd) stores distances in a six-place queue. The unit stock retains ownership and matches the queue at every save. Movement follows first-in, first-out order with at least 2.25 m between centres across either joint. The adjacent links each extend 0.12 m onto the rack. Rail speed is 2.45, 2.95 or 3.45 m/s according to drive level. Guide lamps draw 0.06 kW on standby. The moving rack draws 0.40 kW before adjacent shuttle fees.

[Overpass.make(physical, quality)](../../scripts/structures/overpass.gd) builds the calibrated station. `socket(key)` returns a global point. `set_quality(level)` adjusts the cargo detail range and road luminaires. `sample(unit, partial, eye)` poses the six possible carriers and both traction drums. The lamps distinguish no power, standby, moving loads and a held exit.

Construction keeps the whole footprint free of other machines and conveyors. Road planning checks the ramp jambs with the same swept box used on recorded drives. The centre additionally checks the actual bank and pitch of the wheel plane. Loading and jacking beneath the raised span are prohibited. Adding or removing a crossing refits affected road profiles while preserving each travelling truck's location in its current interval.

Run the isolated checks with Godot 4.8 and Python 3 on PATH. `--drive` adds two physical Kestrel passes and clearance probes with the real collision shapes. Optional plates use Xvfb and write to the temporary `lf-art/overpass` directory.

```sh
flock /tmp/lf-heavy.lock python3 -B tests/overpass/check.py --drive
flock /tmp/lf-heavy.lock python3 -B tests/overpass/check.py --renderer forward_plus --plates wide lane lower cab dark rise rack
```
