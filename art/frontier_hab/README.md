# Hearth modular works

Original 2.0 kit for the construction catalogue. The editable drawing in
`kit.blend` holds 25 reusable parts at their assembly pivots. Isolate the
named mesh of interest in the outliner before editing. Godot instances the
matching parts from `assets/frontier_hab/kit.glb`. The adjacent `kit.json`
records 81,046 triangles, individual mesh counts and embedded maps.
The full H01 cabin, L01 lock, C02 quarters and W03 workshop continue to use
the original [habitat](../habitat/README.md) and [wing](../settlement/README.md)
drawings with their interactive pivots.

The kit uses the project's own metre-scaled UV projection and swept-stock
unwrap. Three 1024² normal and packed roughness/metalness texture pairs
cover ceramic, turned metal and fabric. Branding, hazard stripes, controls
and lights are mesh detail. Godot generates LODs and shadow meshes at import.
The gameplay script pairs them with simplified collision shapes, including
smooth stairs and ramp contact surfaces.

Rebuild with Blender 4.5 LTS from the project root. This regenerates the
editable master, so preserve any manual changes separately.

```sh
OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 flock /tmp/lf-heavy.lock blender -t 3 -b --factory-startup --python-exit-code 1 --python art/frontier_hab/generate.py
LF_PROFILE=/tmp/lf-hab-dev flock /tmp/lf-heavy.lock tools/lf --headless --import
tools/check.sh frontier/hab_layout frontier/hab_pressure frontier/hab_model
```

## Assembly

All placement records use the point on the walk surface, centred in plan.
The front is −Z, transformed by integer quarter turns. Hearth's ground
datum is 0.9 m below its floor. Its exit ramp runs 12.6 m forward and the
first expansion collar sits 5 m aft. A corridor centred 7 m aft will mate.
Enter the lock by requesting the outer door, walking to its centre and
requesting the inner door. Reverse the steps to leave. If the grid and
battery fail, the manual crank can equalise the lock with the room.

The simulation in `scripts/frontier/hab/` is independent of the view.
Placement supplies unique positive integer IDs. Use `validate` before
debiting stock, `place` after a successful transaction, and `can_remove`
before dismantling. All air, charge and door state lives in the simulation.
A blueprint copies only the pose, piece type, sign text and finish.

The H01 cartridge holds 300 game air units. Its 144 m³ cabin fills at 25
units/s. The 18 m³ lock recovers gas before opening to vacuum. Powered
extensions share the source reserve, with safety shutters preventing a
depleted branch venting a working neighbour. Air plants in industrial halls
need a powered connection and gas delivery. Rated floors, walls and caps
form a sparse pressure graph with 1 m² columns compressed into 4 m runs.
Room partitions split existing gas by volume. A fully closed 64 × 64 × 12 m
hall takes 49,152 units plus 12,288 reserve and 197.108 kW of circulation.
A normal shed or unlined tunnel stays in vacuum.

Headless tests cover 399 assertions including walking through the physical
Blender cabin into an extension, every catalogue assembly, four-way snap
orientation, elevated supports, pressure partitions, interlocks, manual
egress, power failures, occupancy protection and save/restore. Visual
acceptance still requires an integrated game capture.
