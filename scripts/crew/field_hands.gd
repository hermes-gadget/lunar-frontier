extends Node3D
## Camera-local EVA arms and the folding Echo S14 reader.
## The expedition owns input, action outcomes, view mode and simulation time.

const Deck:=preload("res://scripts/frontier/crew/hands.gd")
const Trim:=preload("res://scripts/crew/suit_trim.gd")
const Coatings:=preload("res://scripts/crew/flight_finish.gd")
const Engineer := preload("res://scripts/actors/eva.gd")
const Sampler := preload("res://scripts/crew/sampler.gd")
const ASSET := "res://assets/hands/echo.glb"
const DAYWEAR := "res://assets/hands/daywear.glb"
const LOOPS := [&"Poise", &"Cabin", &"Stride", &"Run", &"Float", &"Build"]
const EVENTS := {
	&"survey": &"Survey",
	&"place": &"Place",
	&"reach": &"Reach",
	&"grab": &"Grab",
	&"land": &"Touchdown",
}
const REFERENCE_FOV := 71.0
const VIEW_SCALE := 0.31
const GLOVE_MASK := 1 << 19
# The camera rig is drawn at 31% scale. A light attached near the helmet
# reaches the fabric at only a few centimetres, even with the arm extended.
const EVA_SKY_RETURN := .012
const EVA_LAMP_RETURN := .032
const CABIN_RETURN := .083
const RETURN_RESPONSE := 15.

var player: AnimationPlayer
var skeleton: Skeleton3D
var sampler: Sampler
var activity: StringName = &""
var _eye: Camera3D
var _model: Node3D
var _spill: OmniLight3D
var _bounce: OmniLight3D
var _eva_return := EVA_SKY_RETURN
var _inset := 0.0
var _quality := 0
var _hinge := -1
var _dial := -1
var _remaining := 0.0
var _queue: StringName = &""
var _building := false
var _stride := 0.0
var _last_speed := 0.0
var _cabin:=false
var _cuff := 0.
var _wrist := -1
var _fingers := -1
var _authored := Quaternion.IDENTITY
var _rolled := false
var _palm_twist := 0.


## The two existing animation rigs are subsets of the same anatomical bind
## pose. Map by bone name, preserving all four weights on bending fingers.
## A hand skin never weights the leg slots (and conversely).
static func day_layer(source:Node3D, layer:String, destination:Skeleton3D)->MeshInstance3D:
	var template:=source.find_child(layer,true,false) as MeshInstance3D
	var armature:=template.get_node(template.skeleton) as Skeleton3D
	var result:=MeshInstance3D.new()
	result.name=layer
	result.mesh=template.mesh
	var binding:=Skin.new()
	for i in template.skin.get_bind_count():
		var bone:=template.skin.get_bind_name(i)
		if bone==&"":bone=armature.get_bone_name(template.skin.get_bind_bone(i))
		var index:=destination.find_bone(bone)
		binding.add_bind(maxi(index,0),template.skin.get_bind_pose(i))
	result.skin=binding
	result.skeleton=NodePath("..")
	destination.add_child(result)
	result.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	result.ignore_occlusion_culling=true
	result.extra_cull_margin=.8
	return result


func setup(camera: Camera3D, quality: int = 2) -> void:
	_eye = camera
	if not get_parent():
		camera.add_child(self)
	elif get_parent() != camera:
		reparent(camera, false)
	_quality = clampi(quality, 0, 3)
	if not _model:
		var packed := load(ASSET) as PackedScene
		_model = packed.instantiate() as Node3D
		add_child(_model)
		sampler = Sampler.new()
		add_child(sampler)
		sampler.install(GLOVE_MASK)
		player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
		var studio:Node3D=(load(DAYWEAR) as PackedScene).instantiate()
		day_layer(studio,"WorkHands",skeleton)
		studio.free()
		_hinge = skeleton.find_bone(&"Hinge")
		_dial = skeleton.find_bone(&"Sweep")
		_wrist = skeleton.find_bone(&"RightHand")
		_fingers = skeleton.find_bone(&"RightMiddle1")
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for clip in player.get_animation_list():
			if clip != &"RESET":
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if clip in LOOPS else Animation.LOOP_NONE
		_spill = OmniLight3D.new()
		_spill.name = "ScopeBounce"
		add_child(_spill)
		_spill.light_cull_mask = GLOVE_MASK
		_spill.light_color = Color("80e6d6")
		_spill.light_specular = 0.0
		_spill.light_energy = 0.0
		_spill.omni_range = 0.136
		_spill.omni_attenuation = 1.22
		_spill.shadow_enabled = false
		_bounce = OmniLight3D.new()
		_bounce.name = "HelmetBounce"
		add_child(_bounce)
		_bounce.light_cull_mask = GLOVE_MASK
		_bounce.light_color = Color("e5eef7")
		_bounce.light_specular = 0.17
		_bounce.omni_range = 0.52
		_bounce.omni_attenuation = 0.52
		_bounce.shadow_enabled = false
		_bounce.position = Vector3(0.0,0.06,-0.12)
		hide()
	for item in skeleton.get_children():
		if item is MeshInstance3D:
			item.visible = item.name != &"SeatHarness"
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			item.ignore_occlusion_culling = true
			item.extra_cull_margin = 0.80
			item.layers = (1 | GLOVE_MASK) if item.name in [&"Gauntlets", &"Pressure", &"WorkHands"] else 1
			if item.name==&"Gauntlets":Trim.apply(item,_quality)
			if item.name==&"WorkHands" and not item.get_node_or_null(^"DeckHands"):
				Deck.player(item)
			Coatings.dress(item,_quality)
			item.lod_bias = (1.7 if item.name == &"Gauntlets" else 1.0) + 0.6 * _quality
	_spill.visible = _quality >= 2
	room(_cabin,true)


func reader_center() -> Vector2:
	if not visible or _dial<0 or activity not in [&"Survey",&"Build",&"Place"] or not _eye:
		return Vector2.INF
	var position_3d:=skeleton.to_global(skeleton.get_bone_global_pose(_dial).origin)
	if _eye.is_position_behind(position_3d):return Vector2.INF
	return _eye.unproject_position(position_3d)


func set_illumination(dt: float, roof_cover: float, lamp_on: bool) -> void:
	# Only the suit's reflected fill follows cover. The Echo reader still
	# lights its own controls and the real lamp still lights the gallery.
	if _cabin or not _bounce:return
	var covered := EVA_LAMP_RETURN if lamp_on else 0.
	var target := lerpf(EVA_SKY_RETURN, covered, clampf(roof_cover, 0., 1.))
	if _eva_return == target:return
	var blend := 1. - exp(-RETURN_RESPONSE * maxf(dt, 0.)) if visible else 1.
	_eva_return = lerpf(_eva_return, target, blend)
	if absf(_eva_return - target) < .00005:_eva_return = target
	_bounce.light_energy = _eva_return


func room(inside:bool,force:=false) -> void:
	if not force and _cabin==inside:return
	_cabin=inside
	if inside and sampler:
		sampler.stow()
	if not skeleton:return
	_bounce.light_color=Color("ffe9d4") if inside else Color("e5eef7")
	_bounce.light_energy=CABIN_RETURN if inside else _eva_return
	for item in skeleton.get_children():
		if item is MeshInstance3D:
			match item.name:
				&"Gauntlets",&"Pressure":item.visible=not inside
				&"WorkHands":item.visible=inside
			item.set_layer_mask_value(4,inside)


func event(action: StringName) -> void:
	if not EVENTS.has(action):
		return
	# A heel strike can accompany a placement. Keep the deliberate action.
	if action == &"land" and (_queue != &"" or _remaining > 0.0 or _building):
		return
	_queue = EVENTS[action]


func harvesting(active: bool, phase: float, target: Vector3, deep: bool) -> void:
	if not sampler: return
	sampler.engaged = active
	sampler.phase = clampf(phase, 0., 1.)
	sampler.target = target
	sampler.deep = deep


func sample(dt: float, actor: Engineer, building: bool, enabled: bool, motion := 1.0) -> void:
	if not player:
		return
	if _rolled:
		skeleton.set_bone_pose_rotation(_wrist,_authored)
		_rolled=false
	# A zoomed lens has its own controls and must never fill with a glove.
	if not enabled or _eye.fov <= 36.0:
		if sampler and (sampler.visible or sampler.engaged):
			sampler.stow()
		if visible:
			hide()
			player.stop()
			_spill.light_energy = 0.0
		activity = &""
		_queue = &""
		_building = false
		_remaining = 0.0
		_inset = 0.0
		_cuff = 0.0
		return
	var resume := not visible
	show()
	var amount := clampf(motion, 0.0, 1.0)
	var planar := Vector2(actor.velocity.x, actor.velocity.z).length()
	var rising := building and not _building
	_building = building
	if sampler:
		var free := not building and not _cabin and _queue in [&"", &"Grab", &"Touchdown"]
		if planar >= 3.16:
			sampler.engaged = false
		var holding := sampler.visible
		if sampler.drawing(maxf(dt, 0.), _eye, free):
			if not holding or activity != &"Grab":
				# Frame 17 is the authored full finger curl. The tool grip
				# and the hand share this pose for the entire cut.
				_begin(&"Grab", 0.)
				player.seek(player.current_animation_length * 17. / 30., true)
				_remaining = 0.
			_queue = &""
			_frame_view(maxf(dt, 0.))
			sampler.pose(self, maxf(dt, 0.), amount)
			return
		if holding:
			resume = true
	if _queue == &"Touchdown" and (amount < 0.05 or building):
		_queue = &""
	if _queue != &"":
		if activity != _queue or _remaining < 0.10:
			_begin(_queue, 0.0 if resume else 0.094)
		_queue = &""
	elif rising and _remaining <= 0.0:
		_begin(&"Lift", 0.0 if resume else 0.14)
	elif not building and activity == &"Lift":
		_remaining = 0.0
	if _remaining <= 0.0:
		var next := _locomotion(actor, planar, amount)
		if next != activity:
			var blend := 0.0 if resume or amount < 0.05 else 0.21
			if activity == &"Lift" and next == &"Build" and amount >= 0.05:
				blend = 0.04
			_begin(next, blend)
			if next == &"Stride" or next == &"Run":
				player.seek(fposmod(actor.stride * 0.5, 1.0) * player.current_animation_length, true)
				_stride = actor.stride
	var delta := maxf(dt, 0.0)
	var advance := delta
	if activity == &"Stride" or activity == &"Run":
		# One cycle spans two footfalls. Match the existing suit's travel,
		# including backward steps and rate changes on indoor decks.
		var progress := (actor.stride - _stride) * 0.5
		if progress >= 0.0 and progress < 0.4:
			advance = progress * player.current_animation_length
	elif activity in [&"Poise", &"Cabin", &"Build"]:
		advance *= amount
	player.advance(advance)
	# Unroll into a grasp over the same interval as the reach blend.
	# Previously the entire 27.5 degree cabin correction disappeared in
	# one frame, then snapped back during release.
	var twist := -.48 if _cabin and activity not in [&"Grab",&"Reach"] else 0.
	if not _cabin or resume or amount<.05:
		_palm_twist=twist
	else:
		_palm_twist=move_toward(_palm_twist,twist,delta*4.3)
	if _cabin and _palm_twist!=0.:
		# The unencumbered hand rolls inward off the EVA guard. Apply once
		# after sampling so this is stable even when view motion is disabled.
		_authored=skeleton.get_bone_pose_rotation(_wrist)
		var parent:=skeleton.get_bone_global_pose(skeleton.get_bone_parent(_wrist))
		var axis:=skeleton.get_bone_global_pose(_fingers).origin-skeleton.get_bone_global_pose(_wrist).origin
		var roll:=Quaternion((parent.basis.inverse()*axis).normalized(),_palm_twist)
		skeleton.set_bone_pose_rotation(_wrist,roll*_authored)
		_rolled=true
	_remaining = maxf(0.0, _remaining - delta)
	_stride = actor.stride
	_last_speed = planar
	_frame_view(delta)


func _begin(clip: StringName, blend: float) -> void:
	var restart := activity == clip
	activity = clip
	player.play(clip, blend)
	if restart:
		player.seek(0.0, true)
	player.advance(0.0)
	_remaining = 0.0 if clip in LOOPS else player.current_animation_length


func _locomotion(actor: Engineer, planar: float, motion: float) -> StringName:
	if _building:
		return &"Build"
	if motion < 0.05:
		return &"Cabin" if _cabin else &"Poise"
	if actor.airborne > 0.067:
		return &"Float"
	var moving := planar > (0.21 if _last_speed > 0.34 else 0.36)
	if moving:
		return &"Run" if planar > (3.0 if activity == &"Run" else 3.16) else &"Stride"
	return &"Cabin" if _cabin else &"Poise"


func _frame_view(dt: float) -> void:
	# Perspective correction lives on the camera child. The skeleton stays
	# at anatomical scale. The visible reach fits inside the suit capsule.
	var spread := tan(deg_to_rad(_eye.fov * 0.5)) / tan(deg_to_rad(REFERENCE_FOV * 0.5))
	var size := _eye.get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1.0, size.y)
	var edge := clampf(aspect * 9.0 / 16.0, 0.90, 1.08)
	var shape := Vector3(spread * edge, spread, 1.0) * VIEW_SCALE
	# Keep the base of the reader clear of the oxygen gauge as the
	# construction controls roll away. Keep the dial circular.
	var free_dial := activity == &"Survey" or activity == &"Place"
	_inset = lerpf(_inset, 0.020 if free_dial else 0.0, 1.0 - exp(-dt * 10.0))
	# Rest the hand below the lip of the view without changing instrument
	# projection during a scan, reach or placement.
	var rest:=-.025 if _cabin and activity==&"Cabin" else 0.
	_cuff=lerpf(_cuff,rest,1.-exp(-dt*14.))
	transform = Transform3D(Basis.from_scale(shape), Vector3(_inset*edge,_cuff,0)*spread)
	if _quality >= 2:
		var active := activity in [&"Survey", &"Build", &"Place", &"Lift"]
		var goal := 0.0057 if active else 0.0
		_spill.light_energy = lerpf(_spill.light_energy, goal, 1.0 - exp(-dt * 11.0))
		_spill.position = skeleton.get_bone_global_pose(_hinge).origin + Vector3(0.049, 0.017, 0.066)
