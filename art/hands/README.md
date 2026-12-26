# Echo S14 · first-person field kit

The field engineer carries a folding survey instrument in the left hand. The thumb rocks the orange key and the dial swings upright on two bearings. A physical needle makes one revolution during the visor pulse. The free hand points, confirms placement or closes on a handle.

The reduced Traverse armature keeps both anatomical arm chains and all thirty finger bones. The pressure gloves, woven sleeves, seals and patches share the specialist suit's materials. Each articulated finger has a flexible padded underside, a cloth cradle, a dorsal guard and a moulded tip. Additional knuckle cradles, overglove seams, grasp surfaces, pressure controls and the Echo instrument are authored here. The handset grip follows the individual wrapped fingers.

## Runtime

The expedition owns when an action succeeds. This presentation controller never sends input, places anything or takes over the camera. Attach it to the first-person Camera3D and sample once per physics update, after the player and helmet have moved.

```gdscript
const FieldHands := preload("res://scripts/crew/field_hands.gd")
var hands := FieldHands.new()

func mount(helmet: Camera3D, quality: int) -> void:
    hands.setup(helmet, quality)

func present(dt: float, actor: FieldEngineer, building: bool, free_eva: bool) -> void:
    hands.sample(dt, actor, building, free_eva, actor.view_motion)

func on_scan() -> void:
    hands.event(&"survey")
```

- `setup(camera, quality)` mounts the controller if it is unparented. Repeating setup updates the quality without rebuilding the GLB. Tiers 0 and 1 suppress the local instrument spill. Tiers 2 and 3 illuminate the gloves with an isolated, shadowless light using visibility layer 20.
- `room(inside)` selects the low, relaxed cabin stance and enables the hab light layer while inside.
- `sample(dt, actor, building, enabled, motion)` consumes seconds, the existing EVA actor, the construction tool state, the visible EVA state and an optional 0–1 movement setting. Pass false for enabled while driving, using a mast or menu, or during the opening. Disabled samples stop the current animation and discard queued events. The binocular field of view below 36° also hides the arms. A zero motion setting holds a still pose between deliberate actions.
- `event(action)` accepts `survey`, `place`, `reach`, `grab` and `land`. Survey and placement animate the reader. Reach taps a panel. Grab closes on a handle. A landing cannot replace a pending deliberate action.
- The controller uses stride and actual planar speed for ground cadence, with one full arm cycle every two steps. Unsupported motion uses the floating pose. Send `land` when the actor reports an impact.

### Coordinate conventions

The eye is the origin. Godot looks along −Z, with +X on the right. The armature remains metre scale. The camera child compresses visible reach uniformly to 31% and compensates the view-plane axes for the user's vertical field of view. This keeps the arms inside the player's collision envelope and the display off the reticle. The view shares the scene's depth and illumination. The arms cast no world shadows. There is no second viewport.

The contact pose is an authored first-person gesture. Its right index pad reaches (0.149, −0.073, −0.584) m in unscaled camera space. It does not solve world-space inverse kinematics for individual terminal meshes. The driving pose is a separate skin instance in vehicle space.

### Kestrel S6

`DriverHands` sits at the real `DriverEye` datum and moves the existing `HandController` about the column. The articulated shoulders, both pressure gloves, knee plates and boots share the seated eye space. The upper webbing attaches to the existing seat guides and crosses the quilted pressure collar. The dashboard, road wheel motion, camera, driver inputs and transmission remain under their original owners. Keep this layer exclusive to the visible first-person cockpit and the EVA hands option. Sample it after the instruments, including a disabled sample on exit.

```gdscript
const DriverHands := preload("res://scripts/crew/driver_hands.gd")
const Instruments := preload("res://scripts/vehicles/instruments.gd")
var seat := DriverHands.new()

func mount_driver(quality: int) -> void:
    seat.setup(pilot.rover, quality)

func present_driver(in_cab: bool, dt: float) -> void:
    var steer := Instruments.steering_curvature(pilot.rover.wheel_yaw) / pilot.rover.MAX_CURVATURE
    seat.sample(steer, pilot.brake, instruments.gear_code == "R", in_cab and show_hands, dt)
```

- `setup(rover, quality)` parents one skin under the S6 art. Call `set_detail(quality)` when changing tiers 0 to 3. Keep this instance for the life of the car.
- `sample(steer, brake, reverse, enabled, dt)` takes steer from −1 left to +1 right, brake pressure from 0 to 1 and time in seconds. The left thumb presses the red brake button. The right reaches the amber switch in reverse. A zero timestep seeks both directly for stills or a restored view.
- The gloves and seated body use layer 20, excluded by the hitch camera. The existing cabin light temporarily includes that layer. Disabling or freeing the rig restores the exact rest transform and releases the light mask. The controller has no independent physics or viewport.
- The yoke is 412 mm between grips. Its rotation axis is the normalized Godot vector (0, 0.49, 0.87) at (−0.38, 1.536, −1.21) m. The animation keys parameterize wheel rotation from −13° to +13° and independent rocker strokes. The mast and on-foot modes never display the seat layer.

## Source and checks

`echo.blend` is packed, compressed and editable. Its default pose shows the deployed reader. Pressure, Gauntlets, Reader and Needle are active in the field. To edit the seated pose, unhide SeatHarness, hide Reader and Needle and select the Yoke or Rockers action. Each of fourteen clips is an editable 30 Hz action. `assets/hands/echo.glb` contains the same skin, all clips and maps. `assets/hands/manifest.json` gives durations, looping rules, reader pivots, surfaces, dimensions and a file checksum.

Run these commands from the project root with Blender 4.5 LTS. The optional first command rebuilds the supplied dial atlas using Pillow and DejaVu. The other materials and texture maps come from the local `art/lander` and `art/crew` sets.

```sh
python3 -B art/hands/inscribe.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --proof --metrics
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --view eye right --pose Reach:0.5 Poise:0.25 Run:0.31
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --view eye thumb grip screen --pose Survey:0.5
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --view seated pads lap --pose Yoke:0.5 Yoke:1.0 Rockers:1.0
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --publish --metrics
```

Proofs and Cycles renders use `/tmp/lf-art/hands/`. The metric pass checks inverse kinematic reach, wrist deflection, cyclic seams, screen-space clearance, reader contact, thumb-key compression and the terminal point. It also sweeps the actual Kestrel controller, console, trim and deck. The original folded seat restraints and cushion compress beneath the worn suit. The rover model is read from its GLB into memory for this check and stays separate from the exported hands. The publisher validates the exported skin, UVs, tangents, embedded images, motion lengths and triangle counts.

For matched cockpit captures, set `LF_TRIAL=tests/hands/field.gd` on a `tools/replay.sh` run with a saved profile. Select `--select=poise,room,pulse,down,left,right,brake,reverse,high,lookback,centred` to include both on-foot and seated poses.

After importing the GLB, use the Godot tests to exercise the real animation tracks, stride phase, camera field of view, gesture interruption, input gating and motion reduction. The driver test covers the full steering range and both independent thumb actions under a translated and tilted car. The last command needs a display and captures a neutral stage.

```sh
flock /tmp/lf-heavy.lock godot --headless --path . -s res://tests/hands/rig.gd
godot --headless --path . -s res://tests/hands/driver.gd
LF_HAND_REVIEW=/tmp/lf-art/hands/check flock /tmp/lf-heavy.lock godot --path . --resolution 1040x585 -s res://tests/hands/inspect.gd -- idle walk run air land reach grab open pulse fold build place shadow
```
