extends Node3D
## The S6 engineer sits in vehicle space, independent of the pilot's look.
## The caller retains authority over driving, camera mode and input.

const Kestrel := preload("res://scripts/vehicles/kestrel.gd")
const Hands := preload("res://scripts/crew/field_hands.gd")
const SHAFT := Vector3(-.38,1.536,-1.21)
const AXIS := Vector3(0.,.49,.87)
const TILT := 13.
const THUMB_KEYS := 8

var yoke: Node3D
var skeleton: Skeleton3D
var _vehicle: Kestrel
var _rest := Transform3D.IDENTITY
var _player: AnimationPlayer
var _thumbs: Array[int] = []
var _rocker: Array[Array] = []
var _steer := 0.
var _brake := 0.
var _reverse := 0.
var _active := false
var _gloves := true
var _light_has_gloves := false


func setup(vehicle: Kestrel,quality := 2) -> bool:
	if not is_instance_valid(vehicle) or not vehicle.art:
		return false
	if is_instance_valid(_vehicle):
		if _vehicle!=vehicle:
			return false
		set_detail(quality)
		return true
	yoke = vehicle.art.model.find_child("HandController",true,false) as Node3D
	if not yoke:
		return false
	_vehicle = vehicle
	_rest = yoke.transform
	_light_has_gloves = bool(vehicle.art.cabin.light_cull_mask & Hands.GLOVE_MASK)
	if not get_parent():
		vehicle.art.add_child(self)
	elif get_parent() != vehicle.art:
		reparent(vehicle.art,false)
	transform = vehicle.art.global_transform.affine_inverse()*vehicle.art.eye.global_transform
	hide()
	var packet := load(Hands.ASSET) as PackedScene
	var suit := packet.instantiate() as Node3D
	add_child(suit)
	skeleton = suit.find_child("Skeleton3D",true,false) as Skeleton3D
	_player = suit.find_child("AnimationPlayer",true,false) as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh: MeshInstance3D in suit.find_children("*","MeshInstance3D",true,false):
		mesh.visible = mesh.name in [&"Gauntlets",&"Pressure",&"SeatHarness"]
		# One layer only. The rear lens masks this bit and the cabin lamp
		# temporarily illuminates it while the engineer is seated.
		mesh.layers = Hands.GLOVE_MASK
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh.extra_cull_margin = 1.05
	set_detail(quality)
	# Cache the local rotations of both thumb chains along the two
	# pushbutton strokes. They remain valid at all steering angles.
	for side in ["Left","Right"]:
		for i in 3:
			_thumbs.append(skeleton.find_bone(side+"Thumb"+str(i+1)))
	_player.play(&"Rockers")
	_player.advance(0.)
	for i in THUMB_KEYS+1:
		_player.seek(_player.current_animation_length*i/THUMB_KEYS,true)
		var keys: Array[Quaternion] = []
		for k in _thumbs:
			keys.append(skeleton.get_bone_pose_rotation(k))
		_rocker.append(keys)
	_player.play(&"Yoke")
	_player.advance(0.)
	return true


func set_detail(quality: int) -> void:
	if not skeleton: return
	for part in skeleton.get_children():
		if part is MeshInstance3D:
			if part.visible:Hands.Coatings.dress(part,quality)
			if part.name==&"Gauntlets":Hands.Trim.apply(part,quality)
			part.lod_bias = 1.5 + .5*clampi(quality,0,3)


func set_gloves(enabled: bool) -> void:
	# The yoke is part of the vehicle. Its angle and control animations
	# still have to follow the steering input with the suit hidden.
	_gloves = enabled
	visible = _active and enabled


func sample(steering: float,brake: float,reverse: bool,enabled: bool,dt := 0.) -> void:
	if not is_instance_valid(yoke) or not is_instance_valid(_vehicle): return
	if not enabled:
		if _active: _release()
		return
	var amount := clampf(steering,-1.,1.)
	var press := clampf(brake,0.,1.)
	# The steering input should already be the actual, smoothed wheel steer.
	# The brake and reverse thumb strokes take 130 ms in a continuous drive.
	var step := 1. if not _active or dt <= 0. else 7.5*dt
	var brake_next := move_toward(_brake,press,step)
	var reverse_next := move_toward(_reverse,1. if reverse else 0.,step)
	if _active and _steer == amount and _brake == brake_next and _reverse == reverse_next:
		return
	_steer = amount
	_brake = brake_next
	_reverse = reverse_next
	var mounting := not _active
	if mounting:
		_vehicle.art.cabin.light_cull_mask |= Hands.GLOVE_MASK
		_active = true
		visible = _gloves
	var turn := Basis(AXIS.normalized(),deg_to_rad(-TILT*amount))
	yoke.transform = Transform3D(turn,SHAFT-turn*SHAFT)*_rest
	if mounting and yoke.is_inside_tree():
		yoke.reset_physics_interpolation()
	_player.seek((amount+1.)*.5*_player.current_animation_length,true)
	for i in _thumbs.size():
		var s := (_brake if i<3 else _reverse)*THUMB_KEYS
		# Ease into the detent without moving either palm off its yoke.
		s = THUMB_KEYS*smoothstep(0.,1.,s/THUMB_KEYS)
		var a := mini(floori(s),THUMB_KEYS-1)
		var from: Quaternion = _rocker[a][i]
		skeleton.set_bone_pose_rotation(_thumbs[i],from.slerp(_rocker[a+1][i],s-a))


func _release() -> void:
	hide()
	if is_instance_valid(yoke):
		yoke.transform = _rest
		if yoke.is_inside_tree():
			yoke.reset_physics_interpolation()
	if not _light_has_gloves and is_instance_valid(_vehicle) and is_instance_valid(_vehicle.art) and is_instance_valid(_vehicle.art.cabin):
		_vehicle.art.cabin.light_cull_mask &= ~Hands.GLOVE_MASK
	_active = false


func _exit_tree() -> void:
	if _active: _release()
