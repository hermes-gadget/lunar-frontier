# M01 surface miner, P01 sintering press and T01 rail

The line has a single travel gauge, one cargo deck and a clear machine throat. All full-detail GLBs preserve their named animation pivots. The individual Blender masters are editable. The meshes, stencils and map data are original, generated offline from source here and the shared fabrication tools in `art/habitat/`.

## Installation

Coordinates use Godot local metres, Y up and forward along −Z. A Blender point converts to (x, z, −y). Apply unit scale. Machine, track and sled origins sit on the ground. Freight uses the centre of the **bottom** of its pallet.

| Asset | Socket or extent | Integration |
| --- | --- | --- |
| `rail.glb` | `RailStart` (0, 1.05, 1), `RailEnd` (0, 1.05, −1) | Centre spacing 2 m. The steel running surfaces sit at X ±0.41 and Y 1.05. The chevrons point toward −Z. |
| `sled.glb` | `TrackContact` (0, 1.05, 0), `LoadPad` (0, 1.35, 0) | Match the rail root transform at the desired longitudinal position. The open cradle displays amber chevrons on the empty return. |
| `ore.glb`, `cassette.glb`, `ice.glb` | Base (0, 0, 0), envelope X ±0.371, Z ±0.533, height ≤1.025 | Attach one pallet at `LoadPad`. Orange rim is ore, banded white ribs are frame stock, cyan twin bottles are frozen feed. |
| `digger.glb` | 5 × 5 footprint | The flight and teeth point toward the operator at −Z. Keep soil at Y 0 around the contacts. |
| `press.glb` | 5 × 4 footprint | The anvil faces −Z. Vents occupy the rear and upper shoulders. |

The two machines include a 5 m rail run along X from `RailLeft` (−2.5, 1.05, 0) through `RailStation` (0, 1.05, 0) to `RailRight` (2.5, 1.05, 0). Use a −90° Godot yaw to align the canonical sled or another straight span with +X flow. Centres of adjacent straight spans are at X ±3.5. The loaded carriage has a clear width of 1.30 m and a top elevation limit of 2.50 m throughout the machine. Height already includes the carrier and cargo. Keep a 1.3 m clear crossing at each side if generating compound collision boxes. Block access to the moving cutter and platen.

Each machine’s `OperatorPanel` and `PowerPort` are local interaction transforms. `Discharge` and `HopperMouth` identify the miner’s gates and input. `Anvil` identifies the contact die. `HeatSource` is an optional local light point. Exact positions and AABBs are recorded in each GLB’s adjacent JSON file.

## Articulation

Store rest positions after import and calculate every transform relative to rest. The animation axes below are Godot local axes. There are no baked animation loops.

| Sibling node | Motion |
| --- | --- |
| `SledFrontRoller`, `SledRearRoller` | X rotation by −distance / 0.095 radians for movement toward −Z. Reverse with movement. |
| `Auger` | Local Y rotation. Suggested 1.85 radians per second when powered and cutting. |
| `CutterWheel` | Local Z rotation at approximately 0.89 radians per second when active. Its teeth enter the top few centimetres of the soil. `DiggerSpoil` is a removable surface detail. |
| `DiggerGateLeft`, `DiggerGateRight` | Translate X −0.397 and +0.397 m respectively while releasing the batch. `DiggerHopperLoad` can be hidden when empty. |
| `Platen`, `PistonLeft`, `PistonRight` | Drive all three with the same phase, translating Y from rest to −0.479 m below rest. The tool clears the hot blank at full stroke. |
| `PressBlank`, `PressHeat` | Toggle the workpiece with the batch. Show the hot vent bars only while the furnace is hot. |
| `DiggerStatus`, `PressStatus` | Each combines the operating strips and luminous beacon as a separately replaceable emission mesh. Use a per-instance material override for state colour. |

To change the mineral identity, attach **one** of `digger_ice.glb`, `digger_silica.glb` and `digger_ilmenite.glb` at the same unrotated origin as the common miner. The overlay provides four directionally legible plates, a roof identifier and physical colour bands. Leave all three detached for the neutral miner. The hardware, rig and sockets are shared.

## Repeated geometry

Instances of rails and rolling stock can be grouped per mesh and spatial cell. The high-detail assets remain available at close range. Use `rail_far.glb`, `sled_far.glb`, `ore_far.glb`, `cassette_far.glb` and `ice_far.glb` for distant instances. Each independent far group uses a single vertex-coloured surface, with no image textures. The far carrier incorporates both wheelsets into the rigid silhouette. Its payload attaches using exactly the same transform.

Both rail versions expose separate `RailSpan` and `RailSupport` meshes. The support origin lies at (0, 0.746, 0). Preserve that imported offset when extracting its Mesh resource for a MultiMesh. To meet terrain at local Y = g, use support scale.y = (0.746 − g) / 0.746 while leaving its origin fixed. This keeps the upper saddle aligned to the span. For a sloping span, keep the mast upright and move the crown to the transformed saddle. Keep the support scale positive and choose a plausible span height. The rail itself keeps its cross-section and head width unchanged.

## Regeneration and checks

Use Blender 4.5.18 LTS with its bundled NumPy. Invoke from the repository root. On a separate workstation the host’s shared `flock` prefix can be omitted.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/industry/generate.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/industry/verify.py --
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/industry/proof.py -- --shot line rig variants --samples 10 --width 1440
```

Use `-- --asset rail rail_far` to regenerate a subset. Rebuilds replace the matching Blender masters and exports. Add `--study` after the argument separator to any command to use the system temporary folder `lf-art/industry` instead. Cycles proof images always go there. `proof.py` also supports `--shot press die press_rear digger feed cutter grade`, `--kit silica` and `--distant`. The proof ground and lighting never ship inside a mesh.

Each detailed model embeds its 1024² linear coating and machined-metal normal and packed roughness/metalness maps. Mineral aggregate has an additional basalt pair. Their seeded UV0 maps repeat by surface length. The short-range identification kits are solid pigments, without map dependencies. The exporter may warn about multiple uses of a shared image sampler because both green and blue channels come from the same packed image. All use the same interpolation and wrapping. Source faces stay editable. The exporter triangulates n-gons in memory before calculating tangents.

`verify.py` can also run under standalone Python with NumPy. It reads the exported GLBs and checks pivots, UV and geometric area, material pigments, far vertex colours, texture dimensions, grade, tooling travel, load envelope and loaded-rail clearance. These checks measure exported art. Gameplay motion, physics, engine lighting and performance require separate Godot tests.

## Surface miner service views

The operation panel uses two elevations of the installed M01. The front shows the ore hopper, auger drive and outlet. Selecting the breaker turns the instrument to the rear panel. To regenerate both images, run this from the project root.

~~~sh
blender -b art/industry/digger.blend --factory-startup --disable-autoexec -t 2 --python-exit-code 8 --python art/industry/inspection.py
~~~

The script renders transparent Cycles plates at 1120 × 1060 in `assets/plates`. If you change the framing, check the four pointer positions in `scripts/frontier/ui/equipment_elevation.gd` against the actual components. Run the `miner_instruments` scenario with both text sizes.
