# Ground contact

[survey.py](survey.py) reads each installation's actual glTF mesh buffers. It finds the planar faces supporting the load at grade, welds their outlines and stores reusable polygons and placements in [contacts.json](../../assets/footings/contacts.json). Coordinates are local Godot metres in X and Z. Hearth includes the attached lock. Moving cutters and approach ramps stay clear of the fixed bearing survey.

## Assembly

Call `SurfaceTerrain.setup(field, quality)` before building installations. Add `Footing.make(u, field, quality)` directly to the rig whose origin and rotation already match `u.position` and `u.yaw`. Do this after selecting the machine meshes for construction effects. The returned `RegolithContact` node uses local identity. A planner without a rendered surface receives an empty node.

One opaque surface per installation contains the compressed toe, displaced lip and fragments. The outer banks follow measured cut and fill along the graded bed. Their shapes and distribution are seeded by machine type and position. Rebuild when the bed or nearby earthworks change. Call `set_quality(level)` to adjust the draw range to 24, 37, 52 or 68 m. The mesh receives light and shadow. The region height field still supplies collision, wheel loads and the solar horizon.

* The region holds weak references to the active terrain and material. The shared [regolith shader](../../shaders/regolith.gdshader) supplies the same minerals, grain and lighting as the surrounding tiles.
* UV.x seats the inside of the ribbon against the metal. UV2.x scales the local albedo. UV2.y above 1.5 selects shaped soil, with 2 subtracted to recover the local normal strength. Exterior vertices follow the two resident triangles per metre.
* Each contact entering or leaving the tree adjusts a count on every covered 64 m tile. Nearby occupied tiles retain 1 m samples to keep decks clear, including at Low. Coarser neighbouring tiles share matching edge samples. The cache holds one mesh per active edge mask. Quality changes and streaming preserve the counts.

The playable valley also requests a local one-metre lattice around the viewpoint. The edge is selected at 46 m with a 16 m refresh distance. The close mesh and every joining edge move together, with the persistent installation count kept separately. The isolated fixture enables the two mechanisms independently to check ownership.

## Checks

Run from the repository root with Python 3, NumPy and Godot 4.8 on PATH. Omit `--check` to regenerate the survey after editing the original assets.

```sh
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 python3 -B art/footings/survey.py --check --report
flock /tmp/lf-heavy.lock python3 -B tests/footings/check.py
```

The geometry test imports an isolated temporary project. The version in the normal suite runs against the full project. All support surfaces keep the original 11,000-triangle cap. S13 and L01 also receive cut and fill along a 104 m perimeter. Their banks have a separate limit of 24 triangles per sampling interval, including loose chips. It checks the surveyed profiles, slope contacts, multiple registrations, dismantling, rebuilding, streaming, quality switches, all fine-to-coarse edge masks and an angled dispatch deck that penetrated coarse terrain.

Optional captures use a private Xvfb display and save PNGs in the temporary `lf-art/footings` directory. Use `--renderer forward_plus` for Vulkan. The default is Compatibility.

```sh
flock /tmp/lf-heavy.lock python3 -B tests/footings/check.py --plates control depot low under under_low press press_low dispatch dispatch_low shade cold eye seam cabin
```
