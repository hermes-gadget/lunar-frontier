# Kestrel payload indicator checks

Use the published Kestrel, W06 and cargo meshes. The geometry checks read the actual GLBs and never write an import. The runtime fixtures use a private game profile created by the repository helpers.

## Geometry

```sh
flock /tmp/lf-heavy.lock python3 -B tests/weighbridge/clearance.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/weighbridge/proof.py -- --check
```

The first check verifies finite mesh and UV data, hashes, scale spacing, the three sightlines, sample case and stencil clearances, suspension clearance and the A04 cargo and spreader envelopes. The Blender test checks for triangle intersections against the actual S6. The rear feet and two sensor leads are allowed to meet the original stowage deck and rail.

## Runtime

```sh
flock /tmp/lf-heavy.lock tools/check.sh weighbridge/reading weighbridge/transfer
LF_TRIAL=tests/weighbridge/transfer.gd tools/replay.sh /tmp/lf-art/weighbridge/visor --preview
LF_TRIAL=tests/weighbridge/transfer.gd tools/replay.sh /tmp/lf-art/weighbridge/visor-high --quality=High --select=empty,half,loaded,rail,rear,chase,chase_back,chase_return,full
```

`reading` checks all catalogued products, tie handling, mixed loads, label width and a monotonically increasing scale from 0 through 1,100 kg. `transfer` stages Kestrel beside a working depot at Glass Flats. It seeds the initial depot stock, then uses real inventory actions and the load signal. Check each side, the rear and the driver's normal approach from the ground.

| Scene | Net mass | Expected result |
| --- | ---: | --- |
| Empty and returned | 0 kg | Two sample cases, silver EMPTY, all lamps dark |
| Six silica, one water and ten seals | 550 kg | SILICA+, six aqua lamps |
| Thirteen silica | 1,092 kg | SILICA, eleven amber lamps, another silica refused |
| Thirteen silica and eight seals | 1,100 kg | SILICA+, twelve amber lamps |
| Eight seals | 8 kg | B06 case and a single aqua lamp |

The headless transfer test saves and reloads the 1,092 kg state. It checks computed lamp placements because Godot’s headless dummy renderer returns identity when asked to read back a MultiMesh instance. The graphical test additionally reads back all 36 live instance transforms.

Both paths board Kestrel, switch to chase view, hold the rear glance with the right mouse button and controller B in turn, then release. The rear dial should return to view at the same orbit and reading. After dismounting, the complete load is returned to the original depot and the final stock is checked. Controller events are synthetic. See [the model notes](../../art/weighbridge/README.md) for source and mounting details.
