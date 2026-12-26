# Hearth H01 and Seam L01

Two metre-scale pressure vessels share an aperture. The lock is a separate reusable airlock and ramp. Both editable Blender files contain the original, unbatched mesh families, packed material maps and interaction pivots. The GLBs join rigid surfaces by function, preserve the moving nodes and embed all eight maps. No external models, fonts, HDRIs or images are needed.

## Workshop

Use Blender 4.5.18 LTS from the repository root. The scripts use Blender's bundled Python and NumPy. On the shared Linux host, run Blender under the common heavy-work lock. On a separate workstation omit the initial flock wrapper.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/habitat/generate.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/habitat/verify.py --
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/habitat/proof.py -- --shot exterior interior interior_b --samples 12 --width 1440
```

- Append `-- --asset habitat` or `-- --asset airlock` to the first command for a single module. Rebuilding replaces that module’s Blender file, GLB and JSON. Save manual edits separately first.
- Use `-- --study` for a scratch build. Add `--study` after the argument separator on the other commands to check that build. Study files and all proof images go under the system temporary directory in `lf-art/habitat`.
- `proof.py` loads the two source models into a temporary Cycles lighting study. The simple test ground and the lamps are absent from runtime geometry. Views include `airlock`, `lock`, `entry`, `berth`, `desk`, `work`, `stowage`, `service`, `galley`, `locker`, `port`, `roof`, `side` and `dusk`. These are Blender art reviews. Runtime visual acceptance requires Godot captures.
- `verify.py` also runs directly under Python with NumPy. It decodes GLB bytes independently, validates triangle and UV area, normals, tangents, pigment factors, embedded texture dimensions, node origins, 25 open and six closed hatch rays, six unobstructed window axes and 18 ramp samples. Engine collision and interaction testing remain separate.
- `fabricate.py` defines swept solids, shaped panels, cloth grids and original stroke lettering. `finish.py` builds seeded ceramic, alloy, foil and twill maps with periodic microstructure. `hull.py`, `hatches.py`, `yard.py`, `cabin.py` and `life.py` hold the drawings. The GLB exporter triangulates n-gons after saving the source so tangent calculation sees only triangles and quads. Blender may warn about a shared image sampler when both packed roughness and metallic channels reference the same image. Both channels intentionally use identical repeat and interpolation modes.
- UV0 uses metre-scaled projection or a distance unwrap on swept stock. Repeated material UVs overlap by design. A unique lightmap channel must be generated separately if needed. Each module has four 1024² OpenGL normal maps and four 1024² linear packed maps with roughness in green, metalness in blue, and white red-channel data. No baked occlusion. The manifests under `assets/habitat/` record exact GLB mesh counts, maps, rigid families and marker positions. Only full-detail LOD is embedded.

## Installation and interactions

All coordinates below use Godot local metres, with X across, Y up and forward along −Z. Convert a Blender point using (x, z, −y). Each origin sits at ground level. Both imports take the same yaw and unit scale. Place the lock at **(0, 0, −6.80)** relative to the habitat to match `LockConnector` to `HabPortalFront`. Do not apply that offset twice.

| Local datum | Position or dimensions |
| --- | --- |
| Habitat | Jack centres at X ±3.21 and Z −3.949, 0, 3.949. Pad envelope X ±3.645. Crown Y 4.597. |
| Habitat face sockets | `HabPortalFront` (0, 0.90, −5), `HabPortalRear` (0, 0.90, 5). External handles project up to 0.125 beyond the face. Preserve clearance inside a link. |
| Habitat service sockets | `HabServicePort` (−3.45, 1.28, 2.005), `HabServiceStarboard` (3.45, 1.28, −2.005). |
| Habitat walking | `HabStart` (0, 0.90, −2.13). Look down +Z toward the workstation and berth or −Z toward the lock. Eye height 1.57 above deck in the proof. |
| Airlock | Pads X ±2.495. Crown Y 4.158. `LockConnector` (0, 0.90, 1.80), `LockSill` (0, 0.90, −1.80), `LockCycle` (0, 0.90, 0). The habitat supplies the inner door. |
| Ramp | `LockToe` (0, 0, −5.80) or (0, 0, −12.60) in habitat space. The lip extends below grade by 0.142. Span 4.00, rise 0.90, tread width 1.836. |
| Port centres | Habitat X ±3.1, Y 2.447, Z ±1.17. Lock X ±2.062, Y 2.447, Z 0.151 + 0.27 × sign(X). |
| Lighting | `HabLightA` through `HabLightD` at X 0, Y 3.63, Z −3.51, −1.17, 1.17, 3.51. `LockLightA` and `LockLightB` at X 0, Y 3.41, Z 0.79 and −0.63. `LockLightApron` at (0, 3.263, −2.19). |

Add runtime illumination at the lamp nodes. Start with soft warm overhead pools in the habitat, neutral white inside the lock and a short downward apron light. `HabLightBench`, `HabLightBerth` and `HabLightGalley` are optional local task lights. Keep direct lighting on the controls and a little fill on the graphite reveals. The emissive lenses alone cannot light the interior without indirect lighting.

Each GLB exposes sibling nodes under the imported root. `HabShell`, `HabInterior`, `HabFurniture`, `LockShell`, `LockInterior` and `LockRamp` are static. The two exported scenes remain independent. Marker nodes are plain transforms.

| Node family | Local pivot and motion |
| --- | --- |
| `HabFrontL`, `HabFrontR` | X −0.472 and +0.472, Y 2.035, Z −4.748 |
| `HabRearL`, `HabRearR` | Same X and Y, Z +4.748 |
| `LockOuterL`, `LockOuterR` | Same X and Y, Z −1.551 in lock space |
| `HabFrontDialInside`, `HabFrontDialOutside` | (−1.495, 1.61, −4.427), (1.495, 1.61, −5.069). Turn about local Z. |
| `HabRearDialInside`, `HabRearDialOutside` | (1.495, 1.61, 4.427), (−1.495, 1.61, 5.069). Turn about local Z. |
| `LockOuterDialInside`, `LockOuterDialOutside` | (−1.495, 1.61, −1.230), (1.495, 1.61, −1.872). Turn about local Z. |
| `HabSurveyDisplay` | (2.268, 2.16, 0.742). Small pitch changes about local Z. `HabBench` is the separate interaction point. |
| `LockerInez`, `LockerSam`, `LockerNoor` | Individual clip-on panels, X −1.868, Y 2.2924, Z 4.155, 3.510, 2.865. Hide at first and show for each arrival. Base bag codes remain visible when hidden. |

For open fraction f in [0,1], set each leaf’s X to ±(0.472 + f), using negative for L. Keep Y and Z fixed. Apply the same fraction to a separate collision leaf. Interlock the two airlock doors in gameplay and keep the rear closed until a safe link is attached. Stop closure around an occupied doorway. The proof can open both for sightline inspection.

The cabin control markers are `HabKeypad`, `HabOuterKeypad`, `HabRearKeypad` and `HabRearOuterKeypad`. The lock has `LockInnerKeypad` and `LockOuterKeypad`. Additional markers include `HabBench`, `HabBunk`, `HabAirPanel`, `HabStoresPanel`, `HabLookout` and `LockExtraction`. Exact coordinates are in each JSON manifest.

## Suggested collision proxies

Use separate simple shapes in the game. All dimensions below are **full sizes**. No collision data is embedded in the GLBs.

- Put a deck box at Y 0.78 of height 0.24, width 5.4 and length 10 for the habitat, width 3.47 and length 3.6 for the lock. Keep the walking surface exactly Y 0.90. Add underfloor blocking if crawling is unsupported.
- Leave a 1.80 × 2.25 opening centered at X 0 with its sill at 0.90. At each hatch Z use a 0.42-deep return on either side extending from |X| 0.90 to the shell, plus a header above Y 3.15. Only the habitat supplies a wall at the shared seam. The lock’s rear ring has a much wider throat.
- Use one 0.93 × 2.30 × 0.20 box per moving leaf at its pivot. Give the lock side walls inside faces at |X| 1.27 to clear the hoses and cases. Use ceiling blockers no lower than Y 3.61 in the habitat and 3.40 inside the lock.
- For the four habitat bays with centres Z −3.51, −1.17, 1.17, 3.51, extend appliance boxes from the hull to |X| 1.60, 1.84, 1.69, 1.56 on +X, and 1.71, 2.02, 1.94, 1.80 on −X. Add the stool separately at (1.586, 1.15, 1.028), radius 0.236 and height 0.50. Keep a central aisle of at least 2.5 m outside the hatch returns. Provide broad exterior proxies at the jacket and jack footprints.
- Use a single smooth ramp box whose **top centre** is (0, 0.45, −3.80) in lock coordinates. Rotate it −12.6804° about X and use length 4.10 and width 2.18. Offset its actual centre down by half the thickness along the rotated local Y axis. Run two guard boxes along the same slope at X ±1.111, about 1.04 high. Let the decorative bars and individual anti-slip strips remain visual only.
