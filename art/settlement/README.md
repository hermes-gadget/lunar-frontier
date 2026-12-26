# HEARTH pressure extensions

C02 is the crew wing. W03 houses the workshop, environmental lab and nursery.
Each original Blender drawing uses metres, Z up and +Y toward the front.
All placement and interaction coordinates below use local Godot axes in metres.
The asset origin is centered on the ground between the jack pads.

| Module | Editable source | Runtime model | Triangles | Meshes | Materials | Surfaces |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| C02 | `crew_wing.blend` | `assets/settlement/crew_wing.glb` | 534,764 | 22 | 58 | 337 |
| W03 | `workshop.blend` | `assets/settlement/workshop.glb` | 546,760 | 10 | 53 | 202 |

Each GLB embeds eight 1024 × 1024 PBR maps. Ceramic, turned metal, insulation
foil and fabric have independent normal and packed roughness/metal maps.
Lettering, instruments, hand-shaped prints, soft furnishings and vegetation
are geometry. The editable sources retain separate fixtures, moving parts,
interaction points and all materials. Static room components combine by
family during export. The sibling JSON records the original grouping.

## Placing the chain

Keep the yaw and scale of H01. Starting from its origin, place the airlock at
Z −6.8, C02 at +10 and W03 at +20. In Blender the corresponding Y offsets are
+6.8, −10 and −20. Each wing has an open front collar at −Z and a powered
rear hatch at +Z. An unattached rear hatch must stay closed in vacuum.

| Local measurement | C02 | W03 |
| --- | ---: | ---: |
| Deck height | 0.90 | 0.90 |
| Pad-to-pad width | 9.40 | 9.40 |
| Top of roof | 4.7425 | 5.02173 |
| Front and rear snap planes | −5, +5 | −5, +5 |
| Full mesh Z bounds | −5.0695 to +5.1755 | −5.0695 to +5.1755 |

The seal and manual bypass intentionally cross the snap planes into recesses
in the next module. Use a 10 m center pitch. Match `PortalFront` and
`PortalRear` at the deck, without applying the full mesh length as spacing.

## Hatches, collision and illumination

For C02 prepend `Crew` to the following names. For W03 prepend `Workshop`.
All transforms are relative to the imported root and all moving parts are
independent. The collision table uses full box dimensions in XYZ.

- `RearL` and `RearR` rest at X −0.472 and +0.472, Y 2.035, Z 4.748.
  Move the left leaf by −1.0 and the right leaf by +1.0 on local X to open.
  Their working clear rectangle is 1.80 wide and 2.25 high.
- `RearDialInside` and `RearDialOutside` have centers on the bypass shaft.
  Rotate locally around Z. `RearKeypadIn` and `RearKeypadOut` identify
  the control faces. `Start` is a floor point 1.527 m inside the entry.
- `godot_collision_boxes` has 29 entries for C02 and 26 for W03. Build one
  box per entry using `centre` and `size`. An entry with `follows` tracks
  the named leaf from its closed pose. Use the displacement from that pose
  exactly once. The deck spans the full 10 m. The compact furniture proxies
  keep feet off benches and beds without colliding with utensils or leaves.
- `godot_markers` records positions for the direct child markers.
  `study_lights` supplies an aim target, RGB, area span and Blender watts
  for each of the twelve lights per room. The runtime chooses light energy
  to suit its exposure. Rows A through D cover the central aisle in order
  from the rear toward the entry. Local fixtures identify each task area.
  Materials include the luminous diffusers. The GLBs contain no light nodes.

## Crew routines

`godot_anchors` identifies standing points, seat surfaces and bunk centers,
including facing vectors and associated approaches. Read the vector in the
module basis. The source empties carry positional data only. For a sleeping
pose `lie_feet` points from the head toward the feet. Navigate to the floor
approach before transitioning to a seated or sleeping pose. The seat and bunk
positions are occupied by solid furniture. Handle the transition separately
from walking collision, especially at the two window-side dining seats.

| Resident | Trim | Desk and bed Z | Dining seat | Facing at meal |
| --- | --- | ---: | --- | --- |
| Inez | orange `#F56024` | −1.17 | 1 | +X |
| Sam | teal `#149F95` | +1.17 | 2 | +X |
| Noor | violet `#9A71DC` | +3.51 | 4 | −X |
| Engineer | graphite | — | 3 | −X |

Replace `{Name}` with a resident name. Three specialists have the following
stations.

- `Crew{Name}Work` is the aisle approach at X −1.78. `Crew{Name}Seat` is the
  top of a 0.43 m deep cushion at X −2.397, Y 1.367, facing −X.
  `Crew{Name}Pad` lies 0.501 m forward and 0.454 m above the seat. The
  desktop starts 0.340 m ahead and tops out at Y 1.78. `Display` gives the
  instrument target.
- `Crew{Name}Rest` is the approach at X +2.03. `Crew{Name}Bunk` is centered
  at X +3.143, Y 1.648. `Crew{Name}Pillow` sits 0.711 m toward −Z and
  0.040 m higher.
- `Crew{Name}Dine` gives the standing approach. `Crew{Name}DiningSeat` and
  `CrewDiningSeat1` through `CrewDiningSeat4` refer to cushion tops at
  Y 1.371. `Crew{Name}Plate` and `CrewMeal` give individual and shared
  targets. The engineer has a fourth setting and matching anchors.

The JSON `arrival_meshes` lists four visibility groups per specialist. Toggle
them together for a move-in, or separately for a routine.

| Suffix after `Crew{Name}` | Props |
| --- | --- |
| `Kit` | Desk instruments, personal tools, mug and display graphics |
| `Curtain` | Tied fabric screen and runners |
| `Photos` | Two berth snapshots and one print on the shared dayroom board |
| `Meal` | Tray, dish, food, cutlery and colored mug |

`CrewEngineerMeal` is independently visible. The assigned nameplates, clean
bedding, desk, keyboard, furniture and central bouquet stay in the room.

## Workshop routines

| Approach | Local XYZ | Face | Purpose |
| --- | --- | --- | --- |
| `WorkshopInezWork` | (2.18, 0.9, −1.17) | +X | Test leads, drive scope, vise |
| `WorkshopSamWork` | (−2.18, 0.9, 1.17) | −X | Root return and nutrient loop |
| `WorkshopNoorWork` | (−2.18, 0.9, −1.17) | −X | Guidance and launch window |

Each station has `Pad` and `Display` markers in place of `Work`.
`WorkshopDiagnostic` identifies the mobility scope. The optional
`Traction`, `Optics`, `Assay`, `Recovery` and `Canopy` stations have paired
`Work` and `Pad` points. `WorkshopRotor` centers on (2.984, 2.226, −3.739)
and turns around local X. The orange witness rotates with the hub.

## Rebuild and inspect

Run from the project root with Blender 4.5 LTS and a Python with NumPy.
The shared construction tools and original map recipes live in
`art/habitat/`. The assembled inspection also uses its published masters.

```sh
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/settlement/generate.py
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 python3 -B art/settlement/verify.py
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/settlement/proof.py -- --shot assembly throat first meal bunks lab garden service flight diagnostics
```

Append `-- --study` to the generation command to write both drafts to
`/tmp/lf-art/settlement/`. Specify `--study` after the argument separator in
the inspection command and pass `--study` directly to the verifier to use
those drafts. The optional `--asset crew_wing` or `--asset workshop` rebuilds
one drawing. All rendered PNGs stay in the temporary directory.

`verify.py` reads the actual GLB accessors in runtime coordinates. It checks
material factors, embedded images, normals, tangents, UV areas, marker
positions, furniture clearance, reach and moving collision drivers. It casts
25 clear-aisle rays through all five open hatches, checks both closed leaves
per hatch, checks eleven window sightlines and samples both floor seams.
These measurements cover the exported models. Engine collision, navigation,
shading and frame time require an integrated game run.
