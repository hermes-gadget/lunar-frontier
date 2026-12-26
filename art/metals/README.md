# Lunar Frontier · mineral finishing and transfer

The F01 vacuum furnace, A02 precision cell and J01 turnout share the T01 rail and carrier geometry in [industry](../industry/README.md). The six freight variants fit that carrier. Every GLB has an editable metre-scale Blender master, generated UVs and a companion JSON file in [assets/metals](../../assets/metals). The manifests give imported node names, pivot positions, marker positions, collision box centres and full sizes, control states, mesh counts and bounds. Text, colour coding, mineral facets, tooling and material maps are original.

## Placement

All measurements below are in metres in local Godot space. Blender +Y maps to Godot −Z. Place machines at ground centre with the operator on the −Z face. Their working track goes left to right along +X. A T01 sled yawed −π/2 from its −Z rest heading runs toward +X.

| Asset | Foundation X × Z | Rest height | RailLeft A | RailStation | RailRight B |
| --- | --- | --- | --- | --- | --- |
| `smelter` | 5 × 4 | 5.1425 | (−2.5, 1.05, 0) | (0, 1.05, 0) | (+2.5, 1.05, 0) |
| `assembler` | 5 × 4 | 4.4675 | (−2.5, 1.05, 0) | (0, 1.05, 0) | (+2.5, 1.05, 0) |
| `junction` | 5 × 5 | 2.3765 | (−2.5, 1.05, 0) | (0, 1.05, 0) | (+2.5, 1.05, 0) |

The additional J01 socket `RailBranch` is C at (0, 1.05, +2.5). The common `LoadPad` is (0, 1.35, 0). Place the **sled root** at ground Y = 0 under `RailStation`. Attach the **load root** at the sled’s `LoadPad`. The pair of runners is 0.82 m apart and the unobstructed cargo passage is at least 1.30 m wide from Y = 1.05 to 2.50. Reserve the moving assembly separately from static collision boxes. Use `PowerPort` for the power lead, `OperatorPanel` for the interaction target and `StatusLamp` for an optional runtime light. Geometry named `SmelterStatus`, `AssemblerStatus` or `JunctionStatus` carries the active beacon and indicators.

## Animated controls

All controls are sibling nodes at authored pivots. Apply local translations as differences from their original transforms. Markers describe the rest pose. If an effect follows a tool, use the same displacement as its moving mesh. Set visibility explicitly on spawn, load and every state transition. The standalone GLBs expose all control meshes for inspection.

* **F01** reduces ilmenite or melts silica. Spin `SmelterRotor` around local Y at about 0.76 rad/s during charging. Move `SmelterBell` up by 0 to 0.228 m and allow 5.316 m of overhead clearance. The rotating annulus clears the bell by at least 32 mm. Show `SmelterHeat` on hot cycles and use `HeatSource` to place an optional warm spill light.
* **A02** turns valve hardware and checks survey optics. Spin `AssemblerSpindle` and `AssemblerBlank` about local X at the same absolute phase, about 3.6 rad/s. Hide the blank when unloaded. Translate `AssemblerCarriage` along X between −0.474 and +0.474. The cutting insert clears the blank by at least 9 mm over the stroke. `ToolLight` lights the working bed. The independent `AssemblerScanner` traverses X between −1.01 and +1.01. `SpindleAxis`, `ToolContact` and `InspectionAxis` are effect anchors.
* **J01** indexes only while a stopped sled is centred on a reserved deck. Keep the incoming approach, deck and selected outgoing connection clear of other vehicles until the sled exits. Rotate `Turntable` about local Y and apply the same yaw increment to the stopped sled and its cargo. The rest angle 0 runs straight A to B. For splitting A to C, turn from 0 to −π/2. For merging C to B, preset +π/2 before entry and turn to 0. Wait for full alignment before moving the sled off. Reset an empty deck before the next differently aligned admission. The twelve gauged tread joints leave 12.4 to 12.8 mm clearance. The free 1.01 m radius exceeds the loaded sled sweep of 0.900 m.
* Enable **one** branch direction indicator, `BranchOut` for a split or `BranchIn` for a merge. Enable **one** reserved destination indicator, `RouteThrough` for B (+X, aqua), `RouteBranch` for C (+Z, amber) or `RouteLeft` for A (−X, violet). The last identifies the left port if it needs highlighting. The physical main-line arrows assume A to B operation. Hide all three destination meshes while unreserved. Each mesh includes an inner bank and two elevated strips outside the cargo path, fixed to the port throughout a turn.

## Freight

Each load has a local `Base` at (0, 0, 0) and handling datum `Pickup` at (0, 1.025, 0). The cargo envelope is 0.742 × 1.025 × 1.066 m in XYZ. Near assets use textured PBR surfaces. The `_far` variant has the same mount and one vertex-colour surface, suitable for grouped distant instances.

| Asset | Cargo | Near triangles | Far triangles |
| --- | --- | ---: | ---: |
| `silica` | Pale quartz in yellow crate | 12,318 | 480 |
| `ilmenite` | Dark faceted ore in oxide-red basket | 13,552 | 492 |
| `titanium` | Blue cradle and stacked billets | 11,936 | 416 |
| `glass` | Sheet rack with jade corner guards | 11,152 | 312 |
| `valves` | Red cryogenic handwheels and flanges | 14,020 | 632 |
| `lenses` | Violet transport case and paired optical barrels | 13,448 | 488 |

## Rebuild and inspect

Run from the project root using Blender 4.5 LTS with the bundled glTF exporter, then Python 3 with NumPy. The verifier reads the exported position, index, UV and other attribute buffers, checks manifest consistency and measures machine clearances. It needs `assets/industry/sled.glb` and its companion JSON. Blender proofs assemble the original industry rail and sled masters.

```bash
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/metals/foundry.py -- --study
python3 -B art/metals/verify.py --study
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/metals/proof.py -- --study --shot layout dispatch_eye junction_eye_branch transfer
```

`--study` directs source, GLB and JSON output to the temporary `lf-art/metals` folder. Omit it to rebuild the checked-in assets. Use `--asset` with one or more names for a partial build or verification. Proofs always write to the temporary folder. Other views include `line`, `raw`, `finished`, `assembler`, `lathe`, `assembler_rear`, `smelter`, `induction`, `smelter_rear`, `junction` and `branch`. Add `--distant` for the lightweight rail, carrier and cargo, or `--cold` for idle processing equipment.
