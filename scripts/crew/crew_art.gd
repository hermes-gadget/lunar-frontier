extends Node3D
## Visual rig for a single specialist. The route follower owns motion and yaw.
## Origin is on the sole plane, forward is −Z. Call configure before first use.

const ReaderPose := preload("res://scripts/crew/reader_pose.gd")
const Gear := preload("res://scripts/crew/eva_equipment.gd")
const Finish := preload("res://scripts/crew/flight_finish.gd")
const ASSET := "res://assets/crew/traverse.glb"
const PROFILES := {
	&"inez": ["Inez", Color("f56024"), Vector3(1.024, 0.975, 1.0)],
	&"sam": ["Sam", Color("149f95"), Vector3(0.984, 1.033, 1.0)],
	&"noor": ["Noor", Color("9a71dc"), Vector3(0.945, 1.002, 1.0)],
}
const EVA := [&"Helmet", &"Overshoes", &"Pressure", &"Rucksack", &"Gauntlets"]
const STATION := [&"Coveralls", &"DeckShoes", &"InnerGloves", &"Headset", &"Shade"]
const PAINT := [&"LF_Suit_RoleCloth", &"LF_Suit_RolePaint"]
const WALK_MPS := 1.15
const LOPE_MPS := 1.90

var specialist: StringName = &"inez"
var inside := false
var activity: StringName = &"idle"
var player: AnimationPlayer
var skeleton: Skeleton3D
var _model: Node3D
var _layers: Dictionary[StringName, MeshInstance3D] = {}
var _reader: ReaderPose
var _equipment: MeshInstance3D
var _headlights: Array[SpotLight3D] = []
var _use_lights := false
var _speed := 0.0
var _attention: Attention
var _visitor := Vector3.ZERO
var _following := false


class Attention:
	extends SkeletonModifier3D
	## Final additive pose. Skeleton3D restores the authored tracks after drawing.
	## Usable on all three builds, including their different head and eye heights.
	const DIAL_REST := Vector3(-0.424, 1.035, 0.004)
	var action := &"idle"
	var visitor := Vector3.ZERO
	var follow := false
	var _look := Vector2.ZERO
	var _amount := 0.0
	var _head := -1
	var _arm := -1
	var _eyes: Array[int] = []
	var _hands: Array[int] = []

	func _process_modification_with_delta(delta: float) -> void:
		var rig := get_skeleton()
		if not rig:
			return
		if _head < 0:
			_head = rig.find_bone(&"Head")
			_arm = rig.find_bone(&"LeftForearm")
			_eyes = [rig.find_bone(&"LeftEye"), rig.find_bone(&"RightEye")]
			_hands = [rig.find_bone(&"LeftHand"), rig.find_bone(&"RightHand")]
		var aim := Vector3.ZERO
		var track := true
		match action:
			&"seated":
				aim = Vector3(0.0, 0.921, -0.501)
			&"inspect":
				var arm := rig.get_bone_global_pose(_arm)
				aim = arm * (rig.get_bone_global_rest(_arm).affine_inverse() * DIAL_REST)
			&"operate", &"crouch":
				var left := rig.get_bone_global_pose(_hands[0]).origin
				var right := rig.get_bone_global_pose(_hands[1]).origin
				aim = left.lerp(right, 0.5) + Vector3(0.0, -0.035, -0.093)
			&"idle":
				aim = rig.to_local(visitor) if follow else Vector3.ZERO
				track = follow and aim.z < -0.34 and absf(aim.x) < -1.45 * aim.z
			_:
				track = false
		if not track and _amount < 0.002:
			_look = Vector2.ZERO
			_amount = 0.0
			return
		var face := rig.get_bone_global_pose(_head)
		var authored := face.basis * rig.get_bone_global_rest(_head).basis.inverse()
		var target := Vector2.ZERO
		if track:
			var eyes := rig.get_bone_global_pose(_eyes[0]).origin
			eyes = eyes.lerp(rig.get_bone_global_pose(_eyes[1]).origin, 0.5)
			var d := authored.inverse() * (aim - eyes).normalized()
			var down := -0.41 if action == &"idle" else -0.58
			if action == &"inspect":
				# Let the eyes finish the glance instead of burying the chin
				# in the collar while the hands rise toward the display.
				down = -.28
			target.x = clampf(asin(clampf(d.y, -1.0, 1.0)) * 0.93, down, 0.32)
			target.y = clampf(atan2(-d.x, -d.z) * 0.94, -0.78, 0.78)
		var ease := 1.0 - exp(-10.5 * maxf(0.0, delta))
		_amount = lerpf(_amount, 1.0 if track else 0.0, ease)
		_look = _look.lerp(target, ease)
		var corrected := authored * Basis.from_euler(Vector3(_look.x, _look.y, 0.0))
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(_head))
		var local := parent.basis.inverse() * corrected * rig.get_bone_global_rest(_head).basis
		rig.set_bone_pose_rotation(_head, local.get_rotation_quaternion())
		if not track:
			return
		var head_base := rig.get_bone_global_pose(_head).basis.inverse()
		for eye in _eyes:
			# Converge independently on near targets. Preserve a little saccadic drift.
			var d := corrected.inverse() * (aim - rig.get_bone_global_pose(eye).origin).normalized()
			var pitch := clampf(asin(clampf(d.y, -1.0, 1.0)), -0.107, 0.083)
			var yaw := clampf(atan2(-d.x, -d.z), -0.148, 0.148)
			var iris := corrected * Basis.from_euler(Vector3(pitch, yaw, 0.0))
			var eye_pose := head_base * iris * rig.get_bone_global_rest(eye).basis
			var base := rig.get_bone_pose_rotation(eye)
			rig.set_bone_pose_rotation(eye, base.slerp(eye_pose.get_rotation_quaternion(), _amount * 0.95))


func configure(id: StringName, indoor := false) -> void:
	var key := StringName(String(id).to_lower())
	if not PROFILES.has(key):
		push_warning("No Traverse suit profile for %s" % id)
		key = &"inez"
	var change := not _model or key != specialist
	specialist = key
	inside = indoor
	if not _model:
		_mount()
	if change:
		_set_trim(PROFILES[specialist][1])
	_refresh()
	_play()


func set_inside(indoor: bool) -> void:
	if inside == indoor:
		return
	inside = indoor
	if _model:
		_refresh()
		_play()


func set_activity(action: StringName, speed_mps := 0.0) -> void:
	var next := action
	if action not in [&"idle", &"walk", &"crouch", &"operate", &"inspect", &"seated"]:
		next = &"idle"
	var changed := activity != next
	activity = next
	_speed = maxf(speed_mps, 0.0)
	if not player:
		return
	if changed:
		_refresh()
	_play()


func set_lamp(enabled: bool) -> void:
	_use_lights = enabled
	if _model:
		_lights()


func set_look_target(world_position: Vector3) -> void:
	## Feed a nearby visitor's eye position while they are in conversation.
	## A seated or working specialist continues looking at the task.
	_visitor = world_position
	_following = true
	if _attention:
		_attention.visitor = _visitor
		_attention.follow = true


func clear_look_target() -> void:
	_following = false
	if _attention:
		_attention.follow = false


func _mount() -> void:
	var packed: PackedScene = load(ASSET)
	_model = packed.instantiate()
	add_child(_model)
	player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	for item in skeleton.get_children():
		if item is MeshInstance3D:
			_layers[item.name] = item
			if item.name in EVA:
				Finish.dress(item,-1)
	_equipment = Gear.install(_layers[&"Helmet"])
	for clip in player.get_animation_list():
		if clip != &"RESET":
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# Preview silhouettes can be discarded before a skeleton is mounted.
	_reader = ReaderPose.new()
	_reader.mount(skeleton)
	_attention = Attention.new()
	_attention.name = "Attention"
	_attention.follow = _following
	_attention.visitor = _visitor
	skeleton.add_child(_attention)
	# The dual housings follow the animated head, including while crouching.
	var lamp_bar := BoneAttachment3D.new()
	lamp_bar.name = "LampBar"
	skeleton.add_child(lamp_bar)
	lamp_bar.bone_name = &"Head"
	var index := skeleton.find_bone(&"Head")
	var local_from_rest := skeleton.get_bone_global_rest(index).affine_inverse()
	for side in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		lamp_bar.add_child(light)
		var lens := Vector3(0.168 * side, 1.795, -0.148)
		var axis := Basis(Vector3.RIGHT, -0.121)
		light.transform = local_from_rest * Transform3D(axis, lens)
		light.light_color = Color("d6efff")
		light.light_energy = 1.36
		light.light_specular = 0.21
		light.spot_range = 8.2
		light.spot_angle = 24.0
		light.spot_angle_attenuation = 0.83
		light.distance_fade_enabled = true
		light.distance_fade_begin = 24.0
		light.distance_fade_length = 6.0
		_headlights.append(light)


func _set_trim(color: Color) -> void:
	# Duplicate only the two role coatings. All maps, skins and meshes stay shared.
	var coatings: Dictionary[StringName, StandardMaterial3D] = {}
	for item in _layers.values():
		for i in item.mesh.get_surface_count():
			var original := item.mesh.surface_get_material(i) as StandardMaterial3D
			if not original or original.resource_name not in PAINT:
				continue
			var key := StringName(original.resource_name)
			if not coatings.has(key):
				var copy := original.duplicate() as StandardMaterial3D
				copy.albedo_color = color
				coatings[key] = copy
			item.set_surface_override_material(i, coatings[key])


func _refresh() -> void:
	var callsign: String = PROFILES[specialist][0]
	_reader.indoor = inside
	_reader.active = activity == &"inspect"
	_attention.active = inside or _reader.active
	_attention.action = activity
	var scale_at_rest: Vector3 = PROFILES[specialist][2]
	# All operators share the same fixed desk and key plane.
	if activity == &"seated":
		scale_at_rest.y = 1.0
	_model.scale = scale_at_rest
	var included := STATION if inside else EVA
	var gear := StringName(callsign + ("Station" if inside else "EVA"))
	var portrait := StringName("Face" + callsign)
	for key in _layers:
		_layers[key].visible = key in included or key == gear or (inside and key == portrait)
		_layers[key].set_layer_mask_value(4, inside)
	_lights()


func _lights() -> void:
	var on := _use_lights and not inside
	_layers[&"Beams"].visible = on
	for light in _headlights:
		light.visible = on


func _play() -> void:
	var callsign: String = PROFILES[specialist][0]
	var selected: StringName
	var rate := 1.0
	match activity:
		&"walk":
			selected = &"Walk" if inside else &"Lope"
			if _speed > 0.0:
				rate = _speed / (WALK_MPS if inside else LOPE_MPS)
		&"inspect":
			selected = &"Inspect"
		&"crouch":
			selected = &"Crouch"
		&"seated":
			selected = &"Seated"
		&"operate":
			selected = StringName("Operate" + callsign)
		_:
			selected = StringName("Idle" + callsign)
	player.speed_scale = rate
	if player.current_animation == selected:
		return
	var blend := 0.0 if not player.is_playing() else 0.21
	if blend > 0.0 and (activity == &"walk" or player.current_animation in [&"Walk", &"Lope"]):
		blend = .106
	if activity in [&"crouch", &"seated"] and blend > 0.0:
		blend = 0.39
	player.play(selected, blend)
	if is_inside_tree():
		player.advance(0.0)
