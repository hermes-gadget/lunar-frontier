# W06 payload scales

Three sealed load indicators bolt onto Kestrel S6. Two split collars on each existing 46 mm upper rail carry the side instruments. A short independent bridge stands behind the load bay above the rear lift stencil. The clamps, routed sensor leads, backing plates, sunshades, anti-glare windows, fins, lens seats and reusable lens are original geometry.

## Mount and data

The source is `gauge.blend` in metres. Blender +Y faces the nose and Z points up. The exported `res://assets/weighbridge/gauge.glb` uses the existing S6 ground datum, Godot +Y up and −Z forward. Parent the gauge node at identity below `KestrelArt`. It has no collision, lights or polling. The S6 mesh, doors and cargo sockets are unchanged.

| Socket | Forward | Purpose |
| --- | --- | --- |
| `PortDial` | −X | Boarding side |
| `StarboardDial` | +X | Opposite side |
| `RearDial` | +Z | Tailgate |
| `CellLens` | +Z | One replaceable lamp, hidden at runtime and instanced across all three scales |

Preload `res://scripts/vehicles/load_gauge.gd`, create one child with `Gauge.new()` and call `make()` once. From `show_load(stock)` call `gauge.display(stock)` **before** returning when the heaviest cargo class is unchanged. Quantities and admixtures can change while the original pallet remains fixed. Repeated updates to an unchanged readout reuse the existing labels and lamp strip.

The numbers are net manifest kilograms, using `ProductionLine.mass` and `FieldYard.TRUCK_LIMIT`. The 1,100 kg operating limit matches the field desk. A small plus sign after the dominant product identifies mixed freight. For specialised hardware the readout uses the physical case code. A blank hold reads `0 KG` and `EMPTY` even when the two sample boxes are present.

- With an empty hold the scale is dark and the readout is silver.
- From the first kilogram the scale and mass readout are aqua.
- At 85% capacity the scale and mass readout turn amber.
- The twelfth lamp is reserved for the actual limit. Thirteen silica pallets weigh 1,092 kg and light eleven lamps.

## Rebuilding

From the repository root, the following commands produce a trial master and exported GLB, check geometry and render in-context CPU studies. Test output goes to the temporary `lf-art/weighbridge` folder. A trial build also checks for intersections with the S6 and captures a quick fit image unless `--skip-fit` is set. Omit `--study` for the published paths. The proof script uses the actual S6, cargo, indicator, lens and typeface. Its text and lamp values are posed in memory. The game test is authoritative for the live display.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/weighbridge/build.py -- --study
flock /tmp/lf-heavy.lock python3 -B tests/weighbridge/clearance.py --study
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/weighbridge/proof.py -- --study
```

After importing the runtime GLB, run [the weighing and transfer tests](../../tests/weighbridge/README.md).
