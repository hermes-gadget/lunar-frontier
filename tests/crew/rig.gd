extends SceneTree
## Runtime validation for the original Traverse skin, pose clips and switches.
## Run in an imported checkout with godot --headless -s res://tests/crew/rig.gd.

const Art := preload("res://scripts/crew/crew_art.gd")
const PROFILES := [&"inez", &"sam", &"noor"]
const TITLES := ["Inez", "Sam", "Noor"]
const COLS := ["f56024", "149f95", "9a71dc"]

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Traverse rig check failed — " + label)


func _gear(person: Art, key: String) -> MeshInstance3D:
	return person.skeleton.get_node(key) as MeshInstance3D


func _joint(person: Art, bone: StringName) -> Transform3D:
	var index := person.skeleton.find_bone(bone)
	return person.skeleton.get_bone_global_pose(index)


func _trim(mesh: MeshInstance3D, coating: String) -> StandardMaterial3D:
	for i in mesh.mesh.get_surface_count():
		var paint := mesh.mesh.surface_get_material(i)
		if paint and paint.resource_name == coating:
			return mesh.get_surface_override_material(i) as StandardMaterial3D
	return null


func _pose(person: Art, action: StringName, clip: String, time: float) -> void:
	person.set_activity(action)
	person.player.advance(0.61)
	var ok := person.player.current_animation == clip
	_check(ok, "%s %s plays %s" % [person.specialist, action, clip])
	if not ok:
		return
	var duration := person.player.current_animation_length
	_check(duration > 1.0 and duration < 7.0, "%s duration" % clip)
	_check(person.player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR, "%s loop" % clip)
	person.player.seek(duration * time, true)
	var skeleton := person.skeleton
	for i in skeleton.get_bone_count():
		var pose := skeleton.get_bone_global_pose(i)
		_check(pose.is_finite(), "%s bone %s is finite" % [clip, skeleton.get_bone_name(i)])
		_check(absf(pose.basis.determinant() - 1.0) < 0.0006, "%s rigid pose %d" % [clip, i])


func _roles(crew: Array[Art]) -> void:
	for i in crew.size():
		var person := crew[i]
		_check(person.specialist == PROFILES[i], "%s profile" % TITLES[i])
		for layer in ["Helmet", "Gauntlets", "Coveralls", "Pressure"]:
			var mesh := _gear(person, layer)
			var coat := _trim(mesh, "LF_Suit_RolePaint")
			if not coat:
				coat = _trim(mesh, "LF_Suit_RoleCloth")
			_check(coat and coat.albedo_color.to_html(false) == COLS[i], "%s %s trim" % [TITLES[i], layer])
			if i:
				_check(mesh.mesh == _gear(crew[0], layer).mesh, "%s consumes shared mesh" % layer)
				_check(person.skeleton != crew[0].skeleton, "%s independent rig" % TITLES[i])


func _switches(person: Art, index: int) -> void:
	var label: String = TITLES[index]
	var player := person.player
	var rig := person.skeleton
	var lamp_nodes := rig.find_children("*", "SpotLight3D", true, false)
	_check(lamp_nodes.size() == 2, "twin beams")
	for key in [&"Head", &"LeftLid", &"RightEye", &"RightThumb3", &"LeftIndex3", &"RightToe"]:
		_check(rig.find_bone(key) >= 0, "%s articulated" % key)
	_check(player.get_animation_list().size() >= 11, "all performance clips imported")
	_pose(person, &"idle", "Idle" + label, 0.067)
	person.set_lamp(true)
	for lamp in lamp_nodes:
		_check(lamp.visible, "%s beam on" % label)
	_check(_gear(person, "Beams").visible, "lamp lenses on")
	for indoor in [false, true]:
		person.set_inside(indoor)
		for key in Art.STATION:
			_check(_gear(person, key).visible == indoor, "%s selects %s" % [label, key])
		for key in Art.EVA:
			_check(_gear(person, key).visible != indoor, "%s selects %s" % [label, key])
		for j in TITLES.size():
			var title: String = TITLES[j]
			_check(_gear(person, "Face" + title).visible == (j == index and indoor), "one portrait")
			_check(_gear(person, title + "Station").visible == (j == index and indoor), "one work vest")
			_check(_gear(person, title + "EVA").visible == (j == index and not indoor), "one EVA kit")
		for lamp in lamp_nodes:
			_check(lamp.visible != indoor, "headlights follow suit")
		_pose(person, &"walk", "Walk" if indoor else "Lope", 0.19)
		var pace := Art.WALK_MPS if indoor else Art.LOPE_MPS
		var mark := player.current_animation_position
		person.set_activity(&"walk", pace * 0.75)
		_check(is_equal_approx(player.speed_scale, 0.75), "walk speed follows route")
		_check(is_equal_approx(mark, player.current_animation_position), "walk pace retains phase")
		var left := _joint(person, &"LeftFoot").origin
		player.seek(player.current_animation_length * 0.69, true)
		_check(_joint(person, &"LeftFoot").origin.distance_to(left) > 0.19, "step travel")
		_pose(person, &"inspect", "Inspect", 0.61)
		var raised := _joint(person, &"RightHand").origin
		_check(raised.y > 1.33 and raised.z < -0.095, "right hand reaches left wrist")
		_pose(person, &"crouch", "Crouch", 0.39)
		_check(_joint(person, &"Head").origin.y < 1.39, "crouch lowers body")
		_pose(person, &"operate", "Operate" + label, 0.49)
		_check(_joint(person, &"LeftHand").origin.z < -0.34, "work reach")
	_pose(person, &"seated", "Seated", 0.54)
	var knee := _joint(person, &"LeftShin").origin
	var tip := _joint(person, &"RightIndex3").origin
	# The front of the fitted pad is 89 mm ahead of the tibial pivot.
	_check(knee.y + 0.092 < 0.801 and knee.z - 0.089 < -0.34, "knee fits under workpad")
	_check(tip.y > 0.916 and tip.y < 1.041 and tip.z < -0.443, "index finger over workpad")
	_check(is_equal_approx(rig.global_basis.y.length(), 1.0), "station uses common seat height")
	person.set_inside(false)
	_check(_gear(person, "Beams").visible, "restores lamp preference on exit")
	person.set_lamp(false)
	for lamp in lamp_nodes:
		_check(not lamp.visible, "lamp off")
	_pose(person, &"idle", "Idle" + label, 0.13)
	var index_lid := rig.find_bone(&"LeftLid")
	var open := rig.get_bone_pose_rotation(index_lid)
	player.seek(float([91, 52, 77][index]) / 30.0, true)
	var closed := rig.get_bone_pose_rotation(index_lid)
	_check(open.angle_to(closed) > 0.32, "animated blink")


func _gaze(person: Art) -> void:
	person.configure(&"inez", true)
	person.position = Vector3(1.78, 0.9, -2.1)
	person.rotation.y = PI * 0.5
	var rig := person.skeleton
	rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var attention := rig.get_node("Attention") as SkeletonModifier3D
	var actual: Array[Transform3D] = []
	var observer := func():
		actual.clear()
		for key in [&"LeftEye", &"RightEye"]:
			var index := rig.find_bone(key)
			var base := rig.get_bone_global_rest(index).basis
			var eye := rig.get_bone_global_pose(index)
			actual.append(Transform3D(eye.basis * base.inverse(), eye.origin))
	attention.modification_processed.connect(observer)
	for goal in [Vector3(0.67, 1.72, -1.32), Vector3(0.0, 0.921, -0.501)]:
		var desk: bool = goal.y < 1.0
		_pose(person, &"seated" if desk else &"idle", "Seated" if desk else "IdleInez", 0.32)
		person.player.pause()
		var target: Vector3 = goal
		person.set_look_target(person.to_global(Vector3(0.67, 1.72, -1.32)))
		actual.clear()
		rig.advance(0.92)
		await process_frame
		await process_frame
		_check(actual.size() == 2, "modifier produced a binocular pose")
		for eye in actual:
			var expected := rig.to_local(person.to_global(target))
			var direction := eye.basis * Vector3.FORWARD
			var offset := rad_to_deg(direction.angle_to(expected - eye.origin))
			print("Visitor" if not desk else "Desk", " fixation error degrees ", offset)
			_check(offset < 2.5, "gaze settles on active task")
	attention.modification_processed.disconnect(observer)
	person.clear_look_target()


func _run() -> void:
	var crew: Array[Art] = []
	for title in TITLES:
		var person := Art.new()
		root.add_child(person)
		person.configure(title)
		crew.append(person)
	_roles(crew)
	for i in crew.size():
		_switches(crew[i], i)
	crew[0].configure(&"noor", true)
	_check(_gear(crew[0], "NoorStation").visible, "reassign operator in place")
	crew[0].configure(&"inez")
	_roles(crew)
	await _gaze(crew[0])
	print("Traverse crew checks ", checks, " failures ", failures)
	quit(0 if failures == 0 else 1)
