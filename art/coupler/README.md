# Port 01

A camera inside the docking collar shows the last 82 mm of a transfer. Two groups of three nested sleeves travel out of Halcyon to the sprung seats on Harrier. As the locks turn, an orange index moves between two fixed arrows on each line. The two small lock witnesses then light on Harrier’s plate. Calibrated bars, mechanical number wheels and the existing bands on Harrier track both stores independently.

All of this hardware lives in `assets/coupler/coupler.glb`. The editable source is `art/coupler/port.blend`. It uses the original Lunar Frontier flight materials, a small local stencil atlas and DejaVu lettering. Both approved spacecraft remain independent. The receiver and carrier fittings share the same origin in the source, corresponding to the instant of face contact.

## Sequence

Put the two [craft](../tanker/README.md) and the rig under a common local Node3D in metre coordinates. Godot +Y is up and both bows point toward −Z. Keep the flight stage near the origin to resolve the millimetre clearances. Use the separate orbit backdrop for altitude. The incoming ship’s centre is at Y −14.60 m relative to Halcyon when the ring is fully extended and the exposed faces touch.

```gdscript
const Coupler := preload("res://scripts/vehicles/coupler.gd")
var fluid := Coupler.new()
flight_frame.add_child(fluid)
if not fluid.setup(harrier, halcyon, quality):
    push_error("Unable to load Port 01")
    return

# In the shot controller, after assembly and the current flight poses.
harrier.transform = halcyon.transform * Transform3D(Basis.IDENTITY, Vector3(0., -14.60-gap_m, 0.))
harrier.command(0., 0., 1., 0.)
halcyon.command(0., 0., latch, 0.)
fluid.sample(stroke, oxygen_received, hydrogen_received, seconds)

# Use the scene camera. Apply the narrow near plane only for this cut.
var key := "ports"
camera.global_transform = fluid.view(key)
camera.near = fluid.camera_mounts[key].near_m
camera.fov = fluid.field_of_view(key, camera.get_viewport().get_visible_rect().size.aspect())
```

1. Load Harrier with the assembled shipment and extend its capture ring. Close the gap along +Y with latch and stroke both zero.
2. Stop at face contact. Move Halcyon’s four latches to their closed stops with the existing `command`. The rig reports `contact` and `latched` separately. A stroke request with a missing latch, incomplete extension or misaligned face leaves the plugs parked.
3. Raise `stroke` from 0 to 1. The first 78% extends the concentric barrels. The last 22% turns the two keyed sleeves in opposite directions through 43°. Both witnesses light at `engaged`.
4. While engaged, provide the actual units accepted by Halcyon. `oxygen_received` and `hydrogen_received` are separate absolute numbers from 0.0 through 24.0, in that order. The drums turn over in the last fifth of each unit. The eight scale divisions each represent three units. The rig updates the complementary bands on Harrier, so call it after any `assemble` update. The caller owns the two quantities, timing and completion.
5. Keep the final received quantities at 24 while retracting. Reverse stroke to zero before opening the latches. Then descend along −Y to clear the dock. Hold the capture ring extended until the ship is clear.

`seconds` is time in seconds on the shot clock. Pass the same values to pause or seek. `set_quality(q)` accepts the same integer 0 through 3 as the scene. The rig owns its lights, models and optional camera transforms. `clear()` frees the rig’s parts for reuse. Freeing the flight scene also removes all the added hardware. Harrier retains its last displayed tank quantities until the next assembly update.

## Camera guide

`view(key)` returns a world-space Transform3D. Use the vertical field of view (degrees) and near distance (metres) stored in `camera_mounts[key]`. Restore the previous near plane and field of view on an external cut. The inspection lens samples the same scene with the active camera. No additional viewports are required. The optional `field_of_view(key, aspect)` helper opens the lens on narrower displays to preserve both lateral marks.

| Key | Near | Vertical FOV | Suggested cut |
| --- | ---: | ---: | --- |
| `approach` | 0.005 | 51° | Halcyon looking straight down the axis. Show the two keyed ports at 1.25 m gap and the target at 0.25 m |
| `ports` | 0.004 | 57° | Both scales, locks and the Harrier plate. Use after capture through receipt and retraction |
| `oxygen` | 0.004 | 10.5° | Starboard close view. Follow the last 22% of stroke to line up the orange key |
| `hydrogen` | 0.004 | 10.5° | Port close view. Follow a partial extension or the reverse turn on release |

Leave the axial lens before reducing the gap below 0.20 m. The incoming target otherwise fills the frame. A side view through `ports` at a gap of 0.083 m shows the last instant before contact. For the moving latches, put the camera at (2.52, −0.972, −4.96) looking at (0, −0.113, 0) with 42° vertical field of view. Cut back to `ports` once the latches stop.

The exterior tank check is at (1.37, −8.05, −6.53) aimed at (0, −8.48, −2.271) with a 41° vertical field. Both external camera positions are in Halcyon’s metre frame. At an oxygen receipt of 16 and a hydrogen receipt of 9, Harrier should show two complete bars on the left and five on the right. On the receiving face the viewing direction reverses, so hydrogen is on the left. The colour key stays violet for hydrogen and green for oxygen.

## Housing and optics

Receiving hardware is driven from the current world transform of `DockRing`. Harrier’s seat follows the moving `CaptureRing`, including its 220 mm extension. Neither vessel owns a child from the transfer rig. The line centres are X +0.373 m for oxygen and −0.373 m for hydrogen. Three 36 mm barrels move 27.33, 54.67 and 82.00 mm downward in the fixed frame. Their nested edges retain at least 8.6 mm overlap. Each keyed middle sleeve turns 43° only after the delivery tips reach their seats. The collars and latch contact planes come from the current vehicle meshes.

One instrument camera faces down Halcyon’s −Y axis. The other looks back along −Z across the inside of both flanges. Two short work lights and an axial fill from the inspection lens fade up between 3.20 and 1.36 m of separation. There is no exposed liquid jet or glowing fluid. The small instruments use real rollers, printed faces and independent, eight-division displays. Each barrel carries its own circumferential tool marks and a brushed normal map. Camera distances of 15, 20, 27 and 34 m cut off these recessed parts in the four quality tiers.

## Rebuilding and verification

Run from the project root. Use the workstation’s shared lock for each Blender or Godot invocation. The master and runtime meshes share the same original metric hardware. The two approved flight masters are appended in memory only after export for inspection. Blender’s clearance check reads the packed flight GLBs directly.

```sh
flock /tmp/lf-heavy.lock python3 -B art/coupler/inscriptions.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/coupler/build.py -- --verify --proof --view approach closing open moving ports oxygen
OPENBLAS_NUM_THREADS=1 python3 -B tests/coupler/export.py /tmp/lf-art/coupler/proof
```

The scratch folder is `/tmp/lf-art/coupler`. Use `--publish` instead of `--proof` to release reviewed files. Repeat the binary check without an argument for the published version. In an imported Godot checkout, run the numerical test and camera study.

```sh
flock /tmp/lf-heavy.lock godot --headless -s tests/coupler/rig.gd
flock /tmp/lf-heavy.lock xvfb-run -a godot --display-driver x11 --audio-driver Dummy --rendering-method forward_plus --resolution 1280x720 --windowed --disable-vsync -s tests/coupler/proof.gd -- --quality=2 --frames=/tmp/lf-art/coupler/high
```

Use `--quality=0` with a separate folder to exercise the lower internal resolution. The optional selection `--only=approach,target,clasp,reach,locked,receive,full,withdraw` reduces rendering time. The `loaded`, `balance` and `spent` shots use the same camera over Harrier’s exterior tank scales. The `repeat` view revisits the receipt after a complete unload and withdrawal. When both are requested the test compares the returned pixels with `receive`.

Run `python3 -B tests/coupler/sights.py /tmp/lf-art/coupler/high /tmp/lf-art/coupler/low` on the complete 16:9 sets to test the displayed levels and aligned witness marks directly from the saved pixels. A separate 960 × 720 folder containing just `locked` and `receive` may be added as a third argument to test a narrower screen. This uses the same Pillow installation as the stencil generator.

The Blender audit checks 21 positions for extension, 21 for twist and 21 through one tooth of each wheel. The independent Python test measures the GLB recesses, strokes, index alignment and all forty number faces. Godot checks the real craft on a moving local frame, disabled or incomplete hardware, every unit count including decimal carry, release and replay, all quality settings and the four sight lines.
