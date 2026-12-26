# Kestrel S6

Original two-seat electric survey rover for Lunar Frontier. Kestrel has a pressure shell, a port gull-wing hatch, six airless spring wheels with individual electric hubs, a stereo survey head, two sample cases and a coupler for an unpressurised sled. The open webs, cleats, wheel motors, pinned arms, feed lines, ladder treads, hand controls, fasteners and engraved legends are geometry. The two seats and deck occupy the same pressure shell seen from outside.

## Build

Use Blender 4.5.18 LTS from the project root. The generator uses Python and NumPy shipped with Blender. No asset downloads or external fonts are involved. The following invocation rebuilds the editable source, the texture tiles and the self-contained runtime GLB, then makes three offline inspection images under the system temporary directory.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 \
    --python art/rover/kestrel.py -- --export \
    --width 1280 --samples 10 --shots hero rear driver --out /tmp/lf-art/rover
```

The Linux development host shares the file lock between Blender and Godot jobs. On another machine, run the command beginning with `blender` in a single job and set `--out` to a writable temporary folder. To review a change without updating release assets, omit `--export`. Additional inspection angles are `boarding`, `wheel`, `quarter`, `front`, `side` and `roof`. The inspection stage uses CPU Cycles and exists only in the generator's rendering session. Game screenshots come from Godot.

- `kestrel_s6.blend` retains the editable high-resolution panels, grouped parts, original cap topology, shared wheel and fender meshes, and control pivots. It links the PNGs by project-relative paths. Keep both folders in their project layout. Rebuilding overwrites the generated source, so preserve manual edits in a separate working copy.
- `../../assets/rover/kestrel_s6.glb` carries the full geometry, named pivots and seven embedded maps. `../../assets/rover/manifest.json` records actual exported mesh statistics, bounds, marker coordinates, texture sizes, LOD policy and provenance. The script triangulates large caps in temporary shared meshes for tangent generation, then restores the artist meshes.
- `geometry.py` supplies panels, swept profiles, lathed sections, curve and hard-surface tools. `mobility.py` builds the running gear. `coachwork.py` and `cockpit.py` build the exterior equipment and interior. `insignia.py` defines the original technical lettering and flight badge. `materials.py` and `finishes.py` define the palette and deterministic PBR tiles. `studio.py` is the offline stage. `release.py` verifies the exported pivots, mesh sharing, normals, tangent frames, UVs, glass and PBR colour response.
- UV0 is projected by dominant face direction in local metres. Texture repeat is intentional. The shared sRGB wear tile is multiplied by the dye colour. Data maps use linear roughness in G and metalness in B. Painted, brushed, carbon and insulation finishes respond differently to light. R stays white. Normal maps are tangent-space. There is no baked-in light direction.

## Integration

Blender source uses +Y forward and +Z up. All positions below are relative to the vehicle root in **Godot metres**, +X right, +Y up and −Z forward. Rest origin is ground under the middle axle. Preserve names and rest transforms. Parent physics to a separate chassis and six wheel queries, keeping visual animation off the rigid body.

| Node | Position or action |
| --- | --- |
| `DriverEye` | (−0.38, 2.29, −0.72). Start around 13° down. Use 58° vertical FOV at 16:10 for an inspection view. |
| `PassengerEye` | (+0.38, 2.29, −0.72). |
| `PilotDisplay` | (−0.402, 1.674113, −1.626328). Local +Z faces pilot. Centre speed digits on the marker within 0.16 × 0.048 m. The adjacent M/S legend is modelled. |
| `PassengerDisplay` | (+0.402, 1.674113, −1.626328). Existing bus diagram occupies the centre. |
| `Boarding`, `Exit` | (−1.64, 0.48, −0.875) on the port ladder and (−2.32, 0.03, −0.875) outboard. Query terrain and clearance before disembarking. |
| `GullWing_L` | (−1.25, 2.675, −0.88). Rotate local Z from 0 to −102° for open. The seated entry aperture is about 1.10 m wide and 1.26 m high above the sill. |
| `Hitch` | (0, 0.702, 2.721) at the tow pin. |
| `CargoAnchor` | (0, 1.229, 1.78). Hide `SampleCase_0` and `SampleCase_1` before replacing the payload. |
| `SensorMast` | (0.65, 2.86, 0.40). Yaw around local Y. |
| `Beam_L`, `Beam_R` | Headlamp origins just ahead of the lenses. Mount actual spotlights separately. |
| `Windshield`, `Port_Pane`, `Starboard_Pane` | Two-sided `K6_Glass` with alpha blend. Keep transparent panes from casting solid shadows. |

Axle suffixes are `FL FR ML MR RL RR`. Left and right centres are X ±1.545 m. Neutral wheel centre height is 0.625 m. The front, middle and rear axles are at Z −1.81, 0, +1.81 m respectively.

1. Translate `Suspension_*` on local Y from its rest position. Its child `Steer_*` yaws around Y. Positive yaw turns left.
2. Spin `Wheel_*` around local X by minus the forward distance divided by 0.625. `Fender_*` is a sibling under the steering node and stays clear of wheel roll.
3. `Wishbone_*` is a separate chassis child, pivoted at X ±0.70 m, Y 0.685 m. An approximate arm rotation about local Z is `asin(vertical_delta / (side * 0.566))`, with side −1 left, +1 right. Clamp before evaluating. The rigid links are visual assemblies, with no embedded suspension solver.

## Direction and review

The first enclosed silhouette used broad guards and an automotive nose. The revised design exposes the radial spring webs, separates the guards into three ceramic segments, opens the visible undercarriage and replaces the road grille with capped electrical and oxygen connections. Interior passes added the instrument sockets, occupied seat envelopes, overhead lighting, ladder links, and an open-hatch inspection view. The exterior pass added a solar trickle panel, replaceable heat exchangers, insulated samples, bayonet locks, handholds and a tow pin. The visibility pass lowered the cowl and recessed the dashboard to clear the instruments on crests.

Revision 5 keeps the same vehicle, pivot tree, wheel assembly, cargo and driver datums. A matte number panel uses a taller stencil backing on the original forward mounts. Read the orange port handle and descending arrows as the boarding cue. The fixed starboard cover now has a metallic service key and directions around the nose. Aft drawer names and rocker legends are opaque geometry. Split lift points leave the reversing camera clear.

The three glass meshes carry a second UV channel, one unit rectangle per pane. The head seal is at UV2.y = 0 after export. `KestrelArt.make()` applies one shared `assets/rover/glazing.gdshader` material to these three meshes and turns off their solid shadows. The shader uses the authored outward face winding to select a lighter interior coating. It resolves individual ceramic dots up close and blends to their area coverage farther away. The self-contained GLB retains neutral tinted glazing for inspection outside Godot.

From an imported checkout, run the material and mount checks with `tools/lf --headless --fixed-fps 60 -s tests/kestrel_finish/rig.gd`. Inspect the real terrain, headlights, seat, and instrument surfaces from matched angles with the following commands. Repeat with `--quality=low` for the smaller screen check. Omit `--select` to include the open hatch, shade, instrument rack and additional pitch sweep.

```sh
LF_TRIAL=tests/kestrel_finish/study.gd LF_SIZE=1120x630 \
    tools/replay.sh /tmp/lf-art/kestrel-study --quality=high \
    --select=glint,service,driver,front
LF_TRIAL=tests/kestrel_finish/study.gd LF_SIZE=1024x576 \
    tools/replay.sh /tmp/lf-art/kestrel-angles --quality=low \
    --select=minus12,plus12,plate_low,plate,plate_high,descent,level,climb
```

The release check probes nine points across the live digits. It also measures central vertical sightlines with rays from `DriverEye` through the transparent panes. These are neutral, level-ground geometry checks. Verify dynamic suspension clearance, HUD legibility, slope visibility and boarding transitions in the integrated game.
