# Tern H8 autonomous carrier

The H8 moves three transverse pallets between prepared exchange aprons. Each pallet takes three industrial cargo footprints. The Kestrel's materials and bay lettering carry over to a low unmanned profile with a shielded optical head, near-ground cameras, eight independently driven wheels, four walking beams, a winding drum and four landing jacks.

## Build

Use Blender 4.5.18 LTS from the project root. Run Blender jobs serially. On the shared Linux host the following command takes the production lock, builds both masters, verifies the release and renders four offline proof views.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 \
    --python art/hauler/tern.py -- --export --width 1280 --samples 10 \
    --shots hero rear transfer empty --out /tmp/lf-art/hauler
```

On a different workstation start with `blender`, using a writable proof folder. Omit `--export` to keep changes out of the master files. Additional views include `terminal`, `broadside`, `bogie`, `drum` and `manifest`. A fresh release overwrites generated masters. Save any manual changes elsewhere before rebuilding.

The generator imports the original hard-surface, lettering and texture tools in `../rover`. The model, rig and seeded material treatment are specific to Tern. All dimensions are in metres. Blender uses +Y forward and +Z up. A temporary mesh copy per datablock converts large caps to triangles for tangent generation. Linked wheels and payloads remain instanced. The editable master retains source topology. Relative PNG links point into `../../assets/hauler/textures`, which Godot skips. The self-contained GLB includes all seven PBR tiles. The offline stage and lighting are created after release.

The first pass established the low bridge and the exposed carrier tables. The second added a hooded rangefinder, side identification and replaceable navigation heads. The running gear pass added split cleats, reduction housings, stabilisers, numbered pods, lift dogs and powered slides. The final pass added a continuous wound cable, electrical connections, aft identification, deck lights and abrasion maps. `../../assets/hauler/manifest.json` contains the measured geometry, UV policy, texture resolution, LOD policy and movement limits.

## Godot handoff

Preload `res://scripts/vehicles/hauler_art.gd`, instantiate the Node3D and call `make(quality)`. The chassis origin is at road height. Forward is −Z and right is +X. The art node represents freight assigned by the simulation. It starts empty and unlit.

| Input | Effect |
| --- | --- |
| `set_travel(metres, steering, travel)` | Absolute distance, normalised steering, optional eight signed vertical displacements in metres. Positive steering turns right. Axles run front to rear, left first per pair. |
| `move_wheel(index, height, steer, phase)` | Direct wheel pose. Nominal wheel height is 0.694, vertical displacement clamps to −0.160 through +0.069. Angular inputs in radians. Positive phase rolls forward. |
| `set_cargo(amount, capacity)` | Fills a centre-first fraction of nine visible slots. |
| `set_bay_cargo(bay, count)` | Shows 0–3 loads at a specific bay. Bays are zero-based, front to rear. |
| `set_slot_scene(index, scene)` | Replaces one of the nine numbered pods with a cargo scene rooted at its base. Use null to restore the sealed version. |
| `slot_transform(index)` | World-space underside of one moving pod. Bay centres are Z −1.032, 0.367 and 1.766. Slot centres per bay are X −0.873, 0 and +0.873. The home plane is Y 2.065. |
| `set_transfer(bay, progress, side)` | Scrub from 0 secured to 1 presented. Side −1 is port. The jacks extend, feet descend, paired stops fold inward, the table rises, both stages traverse and the table settles. Change ownership and visible loads at the endpoint, then reverse to 0. |
| `set_lights(on)`, `set_work_lights(on)` | Separate road lamps and work bank including apron spots. |
| `set_scanner(yaw)` | Upper scanner rotation in radians. |
| `set_tether(world_socket, amount)`, `stow_tether()` | Extend a linked umbilical to a visible socket aft of the vehicle or wind it back. Updates the drum and terminal position. The clear line limit is 64 m. Call again if either endpoint moves. |

Exchange on level ground, one pallet at a time, with straight wheels and clear sides. Stowed dimensions are 7.498 m long and 4.290 m wide. The deployed feet are 5.558 m apart across the vehicle. The pallet moves 3.692 m laterally and its outer edge reaches 5.281 m from centre. Allow for that movement before enabling transfer. A receiving dock should leave the deployed feet and underside of the pallet clear.

The release check measures the spinning wheel envelope over all allowed steering angles, jack pad height, outer rail headroom, the folded locks and slider clearance. It also estimates the centre of load on a level apron with a single extended table. The dry chassis and moving table masses are design assumptions. Dynamic collision, terrain adjustment and the freight timetable belong to the simulation.
