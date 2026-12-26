# Field utility set

The four installations share the Shearwater coatings and indexing conventions. Grip surfaces are orange, data sockets are teal, and the status lamps are separate, replaceable surfaces. An orange double arrow marks carrier movement. The Sun-facing array has four individually hinged leaves, the DC bank exposes three cassette handles, the relay uses telescoping sections and a slewing dish, and the depot has two full-width split doors.

## Production

`field_utilities.blend` packs all texture data in four named collections. Layout-only datum empties separate the models in the Blender scene. Each corresponding GLB is standalone, has no parent layout transform and sits at its own footprint center. Units are metres. The 4.5 LTS helpers in `../lander/` supply the geometric kernel, shared texture fields and review light. All model geometry, wafer pattern, signs and paint are original. Raster lettering uses DejaVu Sans and Mono. Rebuilding `make_maps.py` uses NumPy and Pillow. Checked-in maps let that step be skipped.

Run from the repository root. Keep the host render lock around individual Blender commands.

```sh
OPENBLAS_NUM_THREADS=1 python3 -B art/works/make_maps.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/works/build.py -- --verify --publish
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/works/build.py -- --asset solar depot --view hero stowed side --width 1120 --samples 8
```

The inspection images appear under `/tmp/lf-art/works/`. They are Cycles studies. Integration review requires the game cameras. The verifier samples thirteen deployed-to-stowed positions per machine. It checks ground and footprint limits, selected mechanical contacts outside the hinge bearings and the depot's open carrier passage. It does not simulate dynamic player collisions. Publication rejects missing normal, tangent or UV data, incomplete node sets, missing embedded images, triangle-count mismatches and oversized files. Blender may report shared image samplers. The maps use a common repeat/interpolation configuration. The runtime manifest records hashes, bounds, texture sizes, hierarchy, local transforms, controls and sockets.

## Godot attachment points

The controls face −Z. Positive X points to the output of the through-track. Coordinates are local to the assembly, Y up. All cable exits point toward −Z. Both socket nodes and each `StatusLamp` are real mesh nodes. To alter lamp state use a per-instance override on the lamp's `LF_Field_pilot` surface.

| Model | X × Z allocation | Height | PowerPort XYZ | DataPort XYZ | Triangles |
| --- | --- | --- | --- | --- | --- |
| solar.glb | 6 × 4 | 4.476 | (−0.538, 1.05, −1.806) | (+0.538, 1.05, −1.806) | 43,074 |
| battery.glb | 3 × 2 | 2.573 | (−1.221, 1.05, −0.985) | (+1.221, 1.05, −0.985) | 44,758 |
| mast.glb | 3 × 3 | 6.321 | (−0.235, 1.05, −1.274) | (+0.235, 1.05, −1.274) | 37,868 |
| depot.glb | 5 × 4 | 3.336 | (−1.839, 1.05, −1.993) | (+1.839, 1.05, −1.993) | 80,852 |

## Animation

All models are supplied deployed. Store the authored local poses and animate from those values. These are transforms for game-side control, without baked animation clips.

* **Sundial.** `SolarPitch` rests at +17° X. `InnerLeft` and `InnerRight` are its children. Each carries an outer leaf. From deployed to stowed, return pitch toward 0° while folding `OuterLeft` and `OuterRight` to −180° and +180° Y in the first half, then `InnerLeft` and `InnerRight` to −90° and +90° Y in the second half. Reverse this order for deployment. Use signed angles through the 180° endpoints.
* **Reserve.** `Radiator` opens from 0° X to +32° X. Set `Charge1` through `Charge5` visible in ascending order as charge fills. `Cell1` to `Cell3` are independent replaceable parts. Rear status lens and forward charge bar are separate.
* **Relay.** Retract `TopStage` by 0.890 m in local −Y, then `MiddleStage` by 0.947 m in local −Y. Move the dish `Elevation` from +24° toward +77° X for transport. The `Azimuth` node slews around Y. Restore the stages in reverse order. The optical survey head stays at hand height.
* **Harbor.** `RailLeft` at (−2.5, 1.05, 0) receives a carrier from −X, and `RailRight` at (+2.5, 1.05, 0) releases it toward +X. Runners are centered at Z ±0.41 with top Y 1.05. Keep the 1.30 m-wide corridor clear to Y 2.50. Each door pair slides sideways. To close, offset `InFrontGate` and `OutFrontGate` by +0.756 local Z, `InRearGate` and `OutRearGate` by −0.756. Wait for clear track before closing. Show `StockFrontLeft`, `StockFrontRight`, `StockRearLeft` and `StockRearRight` in proportion to stock. Keep the bed, upper lamps and side supports present at every fill level.
