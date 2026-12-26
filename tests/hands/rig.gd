extends SceneTree
## Checks the imported GLB, the camera projection and deliberate action priorities.

const FieldHands := preload("res://scripts/crew/field_hands.gd")
const Engineer := preload("res://scripts/actors/eva.gd")
const DT := 1.0 / 60.0

var hands := FieldHands.new()
var actor := Engineer.new()
var eye := Camera3D.new()
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures < 18:
			push_error(message)


func step(ticks: int, building := false, enabled := true, motion := 1.0) -> void:
	for i in ticks:
		if actor.airborne <= 0.0:
			actor.stride += Vector2(actor.velocity.x, actor.velocity.z).length() * DT / 1.64
		hands.sample(DT, actor, building, enabled, motion)
		if enabled and hands.visible:
			for key in [&"LeftHand", &"RightHand", &"Turntable", &"Hinge", &"Sweep"]:
				var idx := hands.skeleton.find_bone(key)
				var pose := hands.skeleton.get_bone_global_pose(idx)
				check(pose.is_finite(), "invalid bone pose %s" % key)


func joint(key: StringName) -> Transform3D:
	var bone := hands.skeleton.find_bone(key)
	return hands.skeleton.get_bone_global_pose(bone)


func dial() -> Vector2:
	var world := hands.skeleton.to_global(joint(&"Sweep").origin)
	return eye.unproject_position(world) / root.get_visible_rect().size


func _test() -> void:
	root.add_child(eye)
	root.add_child(actor)
	actor.make()
	eye.current = true
	eye.near = 0.043
	eye.fov = 71.0
	hands.setup(eye, 3)
	check(hands.get_parent() == eye and not hands.visible, "hidden after setup")
	var skeleton := hands.skeleton
	check(not skeleton.get_node("SeatHarness").visible,"No vehicle seat geometry in the field")
	var player := hands.player
	check(skeleton.get_bone_count() == 47, "47 bones including the reader pivots")
	for key in [&"Gauntlets", &"Pressure", &"Reader", &"Needle"]:
		var mesh := skeleton.get_node(NodePath(key)) as MeshInstance3D
		check(mesh != null and mesh.skin != null, "skinned %s" % key)
		check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "helmet shadows")
	for key in [&"Left", &"Right"]:
		for digit in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			for i in 3:
				check(skeleton.find_bone(key + digit + str(i + 1)) != -1, "missing articulated digit")
	for clip in FieldHands.LOOPS + FieldHands.EVENTS.values() + [&"Lift"]:
		check(player.has_animation(clip), "imported %s" % clip)
		check((player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR) == (clip in FieldHands.LOOPS),
				"looping %s" % clip)
	step(1)
	check(hands.visible and hands.activity == &"Poise", "standing guard")
	hands.setup(eye, 0)
	check(hands.skeleton == skeleton, "quality changes reuse the rig")
	check(not hands.get_node("ScopeBounce").visible, "low suppresses scope bounce")
	actor.velocity.z = -2.42
	step(22)
	check(hands.activity == &"Stride", "walking cadence")
	actor.velocity.z = -4.72
	step(46)
	check(hands.activity == &"Run", "run")
	var pos := player.current_animation_position / player.current_animation_length
	check(absf(pos - fposmod(actor.stride * 0.5, 1.0)) < 0.001, "paired footfalls")
	actor.airborne = 0.3
	step(25)
	check(hands.activity == &"Float", "ballistic rise")
	hands.event(&"land")
	actor.airborne = 0.0
	actor.velocity = Vector3.ZERO
	step(18)
	check(hands.activity == &"Touchdown", "touchdown")
	step(28)
	check(hands.activity == &"Poise", "settled")
	hands.event(&"survey")
	step(25)
	check(hands.activity == &"Survey", "scan started")
	var scan := hands.skeleton.find_bone(&"Sweep")
	var last := skeleton.get_bone_pose_rotation(scan)
	var turn := 0.0
	for i in 54:
		step(1)
		var q := skeleton.get_bone_pose_rotation(scan)
		turn += last.angle_to(q)
		last = q
	check(absf(turn - TAU) < 0.04, "one full physical sweep at %.4f radians" % turn)
	step(32)
	check(hands.activity == &"Poise", "scan folded away")
	step(6, true)
	check(hands.activity == &"Lift", "reader unfolding")
	step(40, true)
	check(hands.activity == &"Build", "reader raised")
	var baseline := dial()
	check(baseline.x > 0.02 and baseline.x < 0.36 and baseline.y > 0.55 and baseline.y < 0.90,
			"dial stays outside construction guide at %s" % baseline)
	for fov in [48.0, 71.0, 98.0]:
		eye.fov = fov
		hands.sample(0.0, actor, true, true)
		check(dial().distance_to(baseline) < 0.001, "framing at %s degrees" % fov)
	eye.fov = 71.0
	hands.event(&"place")
	hands.event(&"land")
	step(16, true)
	check(hands.activity == &"Place", "placement wins over footfall")
	step(29, true)
	check(hands.activity == &"Build", "ready for another placement")
	step(28)
	hands.event(&"reach")
	step(24)
	var fingertip := joint(&"RightIndex3") * Vector3(0.0, 0.021, 0.0)
	check(fingertip.distance_to(Vector3(0.149, -0.073, -0.584)) < 0.002,
			"terminal index contact %s" % fingertip)
	hands.event(&"grab")
	step(30)
	check(hands.activity == &"Grab", "close on handle")
	step(1, false, false)
	check(not hands.visible and not player.is_playing(), "hidden on transition out of EVA")
	hands.event(&"survey")
	step(1, false, false)
	step(4)
	check(hands.activity == &"Poise", "no stored gesture after closing menu")
	eye.fov = 16.0
	step(1)
	check(not hands.visible, "hidden in binocular mode")
	eye.fov = 71.0
	actor.velocity.z = -4.72
	step(29, false, true, 0.0)
	check(hands.activity == &"Poise", "motion reduction")
	var still := joint(&"RightHand").origin
	step(47, false, true, 0.0)
	check(still.distance_to(joint(&"RightHand").origin) < 0.00001, "zero-motion stance")
	hands.event(&"land")
	step(2, false, true, 0.0)
	check(hands.activity == &"Poise", "motion reduction suppresses touchdown")
	actor.velocity = Vector3.ZERO
	hands.room(true)
	step(27)
	check(hands.activity == &"Cabin","Relaxed indoor stance")
	var inside := joint(&"RightHand").origin
	check(inside.distance_to(still)>.02,"Cabin wrist falls away from the visitor")
	step(30,false,true,0.)
	var quiet := joint(&"RightHand").origin
	step(42,false,true,0.)
	check(quiet.distance_to(joint(&"RightHand").origin)<.00001,"Cabin supports motion reduction")
	hands.room(false)
	step(22)
	check(hands.activity == &"Poise","Return to EVA stance")
	step(36, true)
	hands.event(&"place")
	step(30, true)
	hands.event(&"place")
	step(6, true)
	check(hands.activity == &"Place" and player.current_animation_position < 0.15,
			"repeat at the end of a placement starts the next confirmation")
	step(37, true)
	check(hands.activity == &"Build", "repeated confirmation returns to construction")
	print("Field hands   ", checks, " checks   ", failures, " failures")
	quit(1 if failures else 0)
