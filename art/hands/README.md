# Echo S14 · first-person field kit

The field engineer carries a folding survey instrument in the left hand. The thumb rocks the orange key and the dial swings upright on two bearings. A physical needle makes one revolution during the visor pulse. The free hand points, confirms placement or closes on a handle.

The reduced Traverse armature keeps both anatomical arm chains and all thirty finger bones. The pressure gloves, woven sleeves, seals and patches share the specialist suit's rest geometry and materials. Additional knuckle cradles, overglove seams, grasp surfaces, pressure controls and the Echo instrument are authored here. The handset grip follows the individual wrapped fingers.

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
- `sample(dt, actor, building, enabled, motion)` consumes seconds, the existing EVA actor, the construction tool state, the visible EVA state and an optional 0–1 movement setting. Pass false for enabled while driving, using a mast or menu, or during the opening. Disabled samples stop the current animation and discard queued events. The binocular field of view below 36° also hides the arms. A zero motion setting holds a still pose between deliberate actions.
- `event(action)` accepts `survey`, `place`, `reach`, `grab` and `land`. Survey and placement animate the reader. Reach taps a panel. Grab closes on a handle. A landing cannot replace a pending deliberate action.
- The controller uses stride and actual planar speed for ground cadence, with one full arm cycle every two steps. Unsupported motion uses the floating pose. Send `land` when the actor reports an impact.

### Coordinate conventions

The eye is the origin. Godot looks along −Z, with +X on the right. The armature remains metre scale. The camera child compresses visible reach uniformly to 31% and compensates the view-plane axes for the user's vertical field of view. This keeps the arms inside the player's collision envelope and the display off the reticle. The view shares the scene's depth and illumination. The arms cast no world shadows. There is no second viewport.

The contact pose is an authored first-person gesture. Its right index pad reaches (0.149, −0.073, −0.584) m in unscaled camera space. It does not solve world-space inverse kinematics for individual terminal meshes. The seated driver and chase body are separate modes.

## Source and checks

`echo.blend` is packed, compressed and editable. Its default pose shows the deployed reader. The four skinned layers are Pressure, Gauntlets, Reader and Needle. Each of eleven clips is an editable 30 Hz action. `assets/hands/echo.glb` contains the same skin, all clips and maps. `assets/hands/manifest.json` gives durations, looping rules, reader pivots, surfaces, dimensions and a file checksum.

Run these commands from the project root with Blender 4.5 LTS. The optional first command rebuilds the supplied dial atlas using Pillow and DejaVu. The other materials and texture maps come from the local `art/lander` and `art/crew` sets.

```sh
python3 -B art/hands/inscribe.py
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --proof --metrics
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --view eye right --pose Reach:0.5 Poise:0.25 Run:0.31
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --view eye thumb grip screen --pose Survey:0.5
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/hands/build.py -- --publish --metrics
```

Proofs and Cycles renders use `/tmp/lf-art/hands/`. The metric pass checks inverse kinematic reach, wrist deflection, cyclic seams, screen-space clearance, reader contact, thumb-key compression and the terminal point. The publisher validates the exported skin, UVs, tangents, embedded images, motion lengths and triangle counts.

After importing the GLB, use the Godot tests to exercise the real animation tracks, stride phase, camera field of view, gesture interruption, input gating and motion reduction. The second command needs a display and captures a neutral stage.

```sh
flock /tmp/lf-heavy.lock godot --headless --path . -s res://tests/hands/rig.gd
LF_HAND_REVIEW=/tmp/lf-art/hands/check flock /tmp/lf-heavy.lock godot --path . --resolution 1040x585 -s res://tests/hands/inspect.gd -- idle walk run air land reach grab open pulse fold build place shadow
```
