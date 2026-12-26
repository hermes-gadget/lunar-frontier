# Traverse EVA 07 · pressure boots

The wearer sees the waist, gloves and both boots when looking down. The lower suit follows the real engineer in metres. The ground matches the same collision surface used by movement. The visual layer has no collisions, input bindings or footprint spawner. It accepts the existing hand option and the cabin state.

## In the expedition

```gdscript
const FieldLower := preload("res://scripts/crew/field_lower.gd")
var lower := FieldLower.new()

func mount_suit(level: int) -> void:
    lower.setup(actor, camera, level)

func present_suit(dt: float) -> void:
    # Sample immediately after FieldHands, in the physics update.
    lower.sample(dt, hands.visible, camp.cabin > 0)
```

Call `lower.set_detail(level)` for mesh detail changes from 0 through 3. The same node can be mounted again without rebuilding the mesh. Pose evaluation reads the current player state directly. The dt argument is reserved for compatibility with the other presentation controllers. Call setup after creating the engineer, collision capsule and eye camera. Driving, mast views, optics and hidden EVA hands suppress the lower layer. Facing the horizon or looking up costs no ground queries. There is no secondary viewport.

The 11-joint skin sits under the actor and follows yaw. The controller reads ground speed, stride, the active leg and the existing step signal. Each tread begins at that real contact point. A planted foot holds the mark until the swing begins. Knee articulation uses both measured bone lengths and a forward bend. The hips settle to the reach of the supporting leg. During ballistic motion the feet tuck and the pose releases both ground anchors.

The two sole probes on each foot fit a plane underneath a 321 mm overshoe. A third sample is used only when the ends disagree, such as at a deck edge. Each tread has a small positive clearance over the contact surface. The probes use the existing movement mask, exclude the player and are skipped while fully airborne. The cabin lamps illuminate the lower layer only in the relevant interior. A soft, sole-shaped occlusion patch fades as each boot rises. It uses the same support plane, adds no light, and disappears in flight.

## Authoring and checks

`boots.blend` is the packed editable source. The pressure trousers, joint guards, gaiters, instep straps and split-chevron treads come from the original specialist equipment. The waist, relief plates, tool clips and buckle are specific to the field engineer. Blender faces +Y with +Z up. The Godot import faces −Z with +Y up.

`assets/hands/boots.glb` shares nine existing `echo_*.png` files in its own directory. Keep them together. The generator verifies that every packed image is byte-identical to its sibling before replacing the image view with a relative URI. The manifest lists the hashes. The Godot fit test also checks that all nine resources resolved against those original files.

```sh
flock /tmp/lf-heavy.lock blender -t 6 -b --factory-startup --python-exit-code 1 --python art/boots/build.py
flock /tmp/lf-heavy.lock godot --headless --import
tools/lf --headless --fixed-fps 60 --single-threaded-scene --disable-render-loop -s tests/boots/fit.gd
```

To inspect a real first-person view, set `LF_TRIAL=tests/boots/views.gd` on a saved-profile `tools/replay.sh` run. Useful selections include `--select=ledge,wide,dip,lip,ramp,uphill,cross,room,jump,entry,exit`. The fit test follows the real stepping controller down the lander ramp, through Hearth and across a 39.6° grade in eight directions. The camera study uses repeatable pose samples under the matching station and terrain lighting.

The optional `python3 -B tests/boots/clearance.py` check uses NumPy to skin every imported vertex from sampled Godot poses in memory. It measures the full geometry against the fixtures and the horizontal clearance of the player's capsule. Run `flock /tmp/lf-heavy.lock python3 -B tests/boots/clearance.py --dense` to include every simulation tick of the fixture route.
