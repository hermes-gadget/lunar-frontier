# Volatile line

Three original stations share the through-track of the Harbor depot. A horizontal insulated drum separates water on P05. Paired pressure bottles and a copper-tied membrane stack distinguish P06. P07 has two silver accumulators feeding one larger copper thermal store with independently hinged louver banks. The cylinders, lagging, stencils and carrier frames were designed for this game.

## Rebuild

Use Blender 4.5 LTS and the existing `art/lander` and `art/works` tools and maps. The signage atlas is supplied. Rebuilding it uses system Python with Pillow, NumPy and DejaVu fonts. Run from the project root.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B art/volatiles/inscriptions.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/volatiles/build.py -- --publish
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/volatiles/build.py -- --asset thermal --view hero back track --samples 6 --width 1200
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/volatiles/build.py -- --view line --samples 6
```

Without `--publish` the script validates in memory. Renders go to `/tmp/lf-art/volatiles/`. The packed `volatile_line.blend` arranges editable collections on a grid. Each collection's datum is the origin for its corresponding GLB in `assets/volatiles/`. Geometry, pivots, text and materials are generated before the spatial layout is applied. Changes made manually to the blend need to be transferred back to the Python generators before regenerating.

## Game contract

All positions below are local Godot coordinates in metres. Each plant is a 5 × 4 m rectangle centered at ground level. Controls face −Z. Rotate the whole assembly to snap to a route. Use the full footprint for construction exclusion. A walk collider can cover the full plant at ground level. Keep that collider off the rail-sled collision mask.

| Node | XYZ | Direction | Function |
|---|---|---|---|
| RailLeft | (−2.5, 1.05, 0) | −X outward | Incoming freight |
| RailRight | (2.5, 1.05, 0) | +X outward | Processed freight |
| PowerPort | (−1.839, 1.05, −1.993) | −Z | Power lead |
| DataPort | (1.839, 1.05, −1.993) | −Z | Control cable |
| StatusLamp | (0.998, 1.062, −1.908) | −Z | Shared field status light |

Track tops lie at Y 1.05, with runner centrelines at Z ±0.41. The full length has a clear 1.30 m opening from rail top to Y 2.50. `manifest.json` lists bounds, named nodes and pivots, motion metadata, map sizes, checksums and triangle counts. Imported nodes have no autoplay tracks.

| Asset | Height | Mechanism | Gauge |
|---|---:|---|---|
| purifier | 4.518 m | Rotate `Drum` around local X at (0, 3.682, 0), coasting to rest when feed stops | Blue `Level1` through `Level5` |
| electrolyser | 5.240 m | Oscillate `PumpCarriage.position.x` between −0.431 and +0.431 m, retaining Y 3.316 and Z −1.067 | Violet `H2Level1` through `H2Level5` and green `O2Level1` through `O2Level5` |
| thermal | 5.717 m | Set absolute X angle for `FrontVane1` through `FrontVane5` from 0° closed to −59° open. Mirror positive angles for `RearVane1` through `RearVane5`. Exported angles are ∓43° | Amber `Level1` through `Level5` |

Hide each emissive band above the displayed fill. Segments are numbered bottom up, so an empty tank shows a dark recessed well and each step represents a fifth. `Bypass` on P05/P07 and `Diverter` or `RearValve` on P06 are quarter-turn wheels about local Z. The station remains stationary as machinery moves.

## Loaded sleds

Parent a load at the sled's `LoadPad` (0, 1.35, 0) with no additional rotation, long axis Z, forward −Z. The tray is part of the load. Its allowed envelope is X ±0.370, Z ±0.532, Y 0 to 1.025. The three forms stay distinct by profile, label and colour.

| Asset | Form | Top above pad |
|---|---|---:|
| water | Low blue rectangular bladder case with a raised filler, handle pair and white lid edge | 0.928 m |
| oxygen | One green horizontal capsule with twin steel bands and an end valve | 0.886 m |
| hydrogen | Three upright violet bottles and a raised transfer bridge | 1.007 m |

Each load has a matching `_far.glb` with one vertex-colour surface, no maps, the same pivot and the same maximum envelope. Use a distance or screen-space switch with hysteresis. The near loads retain material response, bolts and the full identification atlas.

## Checks

Each build verifies the footprint and uses triangle overlap plus interior vertex tests for the rail corridor. It samples the drum, pump, handwheels and shutters at 25 poses including both travel limits. The pump guides pass through their shoes, and hinge pins fit inside their bearings, so these intended bearing contacts are excluded. These are discrete preview tests. The publisher checks exported triangle counts, material factors, UV attributes and tangent data on the detailed assets. Distant loads must each retain one indexed primitive and a `COLOR_0` stream.
