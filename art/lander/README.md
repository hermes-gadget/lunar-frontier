# LD–07 Shearwater

An original four-engine lunar freight lander. The removable white wing emblems use a central negative-space keel and one orange spur. The split arrow markings on the deck lead toward the pressure hatch. Copper and silver quilted insulation identifies the port tank rack. The opposing crane keeps its lifting line between two rails so the first canister can be set down while the jib is folded.

## Authoring and verification

The editable master is `art/lander/shearwater_07.blend`. Every logical assembly is a named mesh made from separable solid islands. The weighted-normal and final polygon triangulation modifiers remain editable. Textures are packed. The source maps and original generators are beside it. No third-party models, textures, recordings or game data were used. DejaVu Sans and Mono from the system font directory are rasterized in the instrument and stencil atlases. The split wing and 07 glyph are drawn in `make_surfaces.py`.

From the repository root on this host, regenerate the optional maps with CPython, Pillow and NumPy. Use the supplied maps to skip the first command. Use Blender 4.5 LTS with its glTF exporter.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B art/lander/make_surfaces.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/lander/build.py -- --verify --publish
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/lander/build.py -- --review hero entry closed interior desk aft surface reverse lift delivery --width 1280 --samples 12
```

Use `--cabin --review entry closed` to isolate the cabin for inspection. Keep the complete build for publication and mechanical validation. The review rig generates Cycles CPU studies under `/tmp/lf-art/lander/`. The rig, lights, ground and camera are added after export. These views are diagnostic renders. Godot captures remain the gameplay acceptance evidence.

The runtime resource is `res://assets/lander/shearwater_07.glb`. Its generated manifest has SHA-256, counts, dimensions of embedded maps and absolute rest pivots. Godot may extract the embedded PNGs beside the GLB during import. Keep its import metadata with the game resources. Design the LOD policy in Godot so the flight instruments, hatch seals and handrails remain legible. The GLB contains the full master geometry, with authored metric planar and cylindrical UVs, individual decal UVs, tangent-space normals, packed roughness and explicit color and metallic factors. Blender may report shared sampler inputs. Every source texture uses the same repeat and interpolation modes.

The publisher rejects missing normal, UV or tangent streams, missing mesh nodes, external images and files above 50 MiB. The revised model exported 368,740 triangles, 32 named meshes, 342 material surfaces and 12 embedded images. The compressed .blend is about 12.5 MiB and the GLB is about 26.1 MiB.

## Space and collision contract

All coordinates below are local **Godot metres**, with Y up and the nose facing −Z. Blender vectors (x, y, z) map to (x, z, −y). The vehicle origin is the ground between the four shoes. The nominal landed envelope is X ±6.5, Z −12.8 through +6.7. Allow Y 7.3 stowed and Y 8.7 for lifting. Reserve a clear working bay on starboard to X +9.1. Keep the ground level beneath the four shoes and ramp toe.

Spawn at feet (0, 2.40, −1.25) with eye near (0, 4.02, −1.25). The clear working aisle is X ±1.10 from Z +2.7 through −5.40. Move toward −Z, through an opening 2.26 wide and about 2.55 high with clipped corners. Continue along the ramp to (0, 0, −12.60). The sealed aft bulkhead is at Z +3.0. The aft inspection lens and flight-deck sign are scenery.

Use separate simple physics shapes on the game-side wrapper. Visual hoses, fasteners and labels should never become floor collision. Suggested boxes below use full dimensions, center coordinates and no rotation unless indicated.

| Part | Center (X, Y, Z) | Dimensions (X, Y, Z) |
| --- | --- | --- |
| Deck including sill | (0, 2.28, −1.20) | (3.60, 0.24, 8.40) |
| Side furnishings and pressure walls | (±1.85, 3.86, −1.20) | (1.47, 2.92, 8.40) |
| Aft bulkhead | (0, 3.78, +3.12) | (4.4, 3.0, 0.40) |
| Hatch when shut | (0, 3.68, −5.05) | (2.30, 2.56, 0.27) |
| Ramp, −18.43495° around X | (0, 1.11462, −8.97154) | (2.24, 0.18, 7.58947) |
| Rail guards, same X rotation | (±1.164, 1.68, −9.0) | (0.106, 1.03, 7.58947) |
| Keel below deck | (0, 1.98, +0.40) | (4.40, 0.84, 11.40) |
| Aft utility housing | (0, 3.25, +4.80) | (4.10, 3.50, 3.45) |
| Port tanks | (−3.44, 3.86, +2.50) | (1.94, 3.06, 5.60) |
| Forward pods | (±3.40, 3.62, −2.73) | (2.03, 3.14, 3.72) |
| Freight bed | (+3.47, 2.34, +2.42) | (2.04, 0.70, 6.38) |

Use radius 0.78 and height 0.38 cylinders for footpads at (±5.653, 0.19, ±5.397). A 0.285 radius capsule can follow each leg from the shoe ankle at Y 0.41 toward (±4.005, 3.278, ±3.058) matching its quadrant. The aft starboard knee alone is at (+4.939, 2.50, +3.33) to clear the swept load. Descent bells are centered at (±3.074, 1.44, ±2.67) with radius 0.80 and height 1.70. The ramp stays deployed for the opening. Its pivot is at (0, 2.40, −5.40).

## Operation and lighting

The hatch leaves are sibling nodes `HatchL` and `HatchR`, resting at (±0.59, 3.69, −5.05). Their X signs are negative for left and positive for right. Slide them in local X to ±1.87 over a single eased stroke. Open collision after travel, or parent the blocker halves to the leaves. Prevent closing across an occupied threshold. The inner release paddle sits at (+1.742, 3.02, −4.342), the vent paddle at (−1.742, 3.02, −4.342). The two sets of aqua witness strips lie at X ±1.227 and Y 2.664 or 4.583 on `EgressFrame`. For state-specific light, override the frame's SW07_pilot surface per instance. The helm displays in `DescentStation` are fixed mission graphics, including a descent history. They do not provide live simulation telemetry.

Use lights in the game wrapper for illumination. The fixture geometry is emissive. Approximate cabin fill positions at X ±1.37, Y 4.76, Z −3.4 and +0.6 give a starting point. Use warm ivory at one side and a near-neutral task light on the other. Aim away from the lettering, use modest specular response and keep bloom low enough to preserve the registration, labels and sightline to Earth.

## Cargo handling

All transforms below use Godot axes and radians. Use the original transforms as reference, with zero rest rotations and unit rest scales. Only the crane hierarchy is nested.

```text
CraneYaw                         (3.56, 5.50, 0.105)
  CraneBoom                      (0, 0, 0)
    CraneJib                     (0, 0.746, 3.94)
      HoistCable                 (0, 0.645, −1.87)
      HoistHead                  (0, −1.257, −1.87)
CargoA                           (3.56, 2.707, 2.175)
CargoB                           (3.56, 2.707, 4.493)
```

The unloaded lower boom has a real hinge but remains at its rest angle for the following paths. The yaw bearing turns about local Y. The jib pitches about its local X. Let q be that pitch. Keep the cable plumb with `HoistCable.rotation.x = −q` and `HoistHead.rotation.x = −q`. For a line length L set cable Y scale to L / 1.902. Set the head position in jib coordinates to `Vector3(0, 0.645, -1.87) - Vector3.UP.rotated(Vector3.RIGHT, -q) * L`. Keep cargo upright when lifting. For each carried canister rotate its horizontal displacement from the yaw pivot around +Y by the yaw angle. Add the signed lift h to rest Y and set its own Y rotation to the same yaw angle.

1. With jib pitch zero, raise A by 0.52 m. Use L = 1.902 − h. Slew +π/2 with the load raised, then lower until h = −2.706. A is now at (5.63, 0.001, 0.105).
2. Release A. Reel the empty head to L = 0.544. Slew back to zero, then raise the jib to q = 1.4671153145. Lower the line to L = 3.183712513 and engage B.
3. Lift B 0.52 m, slew +π/2 and lower as for A, using L = 3.183712513 − h. B finishes at (7.948, 0.001, 0.105). Reel in before restoring the empty crane.

`verify.py` samples 63 poses with triangle BVH tests of the two doors, both loaded arcs, vertical lowering and unloaded jib extension against stationary geometry. It also checks the line against the lower girder. This is discrete geometry evidence. Game collision, player exclusion during operation, load release, timing and save state belong in the game wrapper.
