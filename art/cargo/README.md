# T01 interchangeable production freight

Six original load silhouettes cover finished parts, boxed equipment, wire, ceramic cloth, bulk fluids and cryogenic propellant. Each near package has a matching `_far` load. They mount on the articulated [industry sled](../industry/README.md), a vehicle’s bay or a transfer rig. Every master includes its own original materials and geometry. The corresponding [GLBs and JSON manifests](../../assets/cargo) contain no sled geometry.

| ID | Contents | Default band | Near triangles | Far triangles |
| --- | --- | --- | ---: | ---: |
| `cast` | Three strapped pump housings with paired flanged bores | `#F6B534` | 7,060 | 548 |
| `electronics` | Stacked transit cases with guards, catches and ESD plate | `#28B59C` | 6,258 | 288 |
| `cable` | Braced open reel with ten-turn copper winding and terminal | `#EB652C` | 7,680 | 396 |
| `refractory` | Three rolls with spiral ends, ceramic cloth and paper cores | `#B64241` | 5,952 | 520 |
| `reservoir` | Reinforced fluid tank with sight glasses and return hose | `#227FD0` | 5,036 | 416 |
| `dewar` | Vacuum flask with crash guards, phase couplings and gauges | `#9058C4` | 7,348 | 448 |

## Local Godot datums

* Unit scale is one metre. The cargo root and `Base` are (0, 0, 0). Place that root at the host’s `LoadPad`, nominally (0, 1.35, 0) on T01. The shared envelope permits X ±0.371, Z ±0.533 and height up to 1.025. `Pickup` at (0, 1.025, 0) is the top plane of the handling envelope.
* `CargoLabelLeft` at (−0.369, 0.38, 0) faces −X. `CargoLabelRight` at (+0.369, 0.38, 0) faces +X. Both markers have identity rotation. For lettering whose front points along +Z, yaw −π/2 on the left and +π/2 on the right. Keep lettering centred within 0.480 × 0.114 m. White block lettering with a cap height around 0.078 m works well. The black plate lies 4 mm behind the marker. Proof text is optional and rendered only by the studio.
* `CargoBody` has three PBR surfaces. Keep the embedded vertex colours enabled on each. `ColorBand` is a separate one-surface mesh whose material has the same name. For each distinct in-game code, duplicate the band’s original material once, change its albedo and reuse the variant as a surface override. The roughness and normal maps remain intact. Leave the base material shared by other codes untouched.
* The `_far` models keep all marker positions and collapse the assembly to `CargoBody` with one vertex-colour surface and no textures. The default class colour stays visible. Hide the live text and omit band overrides on that LOD. Swapping at a small projected width or grouping distant instances by ID keeps the draw count down.

## Production

Blender 4.5 LTS authors Z-up metric masters and converts +Y to Godot −Z on export. The scripts import the original material and fabrication tools from `art/habitat`, `art/industry` and `art/metals`. They need no external media. Run from the repository root with those directories present.

```bash
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/cargo/pack.py -- --study
python3 -B art/cargo/verify.py --study
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/cargo/proof.py -- --study --letter --shot boxes loops fluids
```

The temporary study writes to `lf-art/cargo` under the system temporary directory. Omit `--study` to publish the masters, GLBs and JSON or inspect the production set. Use `--asset` to limit generation or verification. The verifier checks the GLB buffers, triangle areas, UVs, pigment ranges, attachment markers, full label clearance and band colour. Add `--distant --shot line` for a six-sled overview of the lightweight assets. Other proof views are `dry` and `cold`.
