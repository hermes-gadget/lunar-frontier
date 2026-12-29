extends "res://scripts/crew/crew_art.gd"
## A single Traverse silhouette occupies the engineer's physical position.
## The helmet camera sees the shadow only. From a survey mast the complete
## pressure suit is visible beside the buildings. No second controller.
const Hands:=preload("res://scripts/crew/field_hands.gd")
const Lower:=preload("res://scripts/crew/field_lower.gd")
const Engineer:=preload("res://scripts/actors/eva.gd")
const CASTER:=1<<16
enum View { OFF, SHADOW, SURVEY }
var view:=View.OFF
var legs:=PackedInt32Array()
var arms:=PackedInt32Array()
var _head_id:=-1
var _back:=PackedInt32Array()
var _incline:=0.


func setup(actor:Engineer,boots:Lower,hands:Hands,lamp:SpotLight3D) -> void:
	name="Traverse"
	actor.add_child(self)
	_mount()
	_attention.active=false
	_set_trim(Color("f3692a"))
	for slot in _layers:
		var item:=_layers[slot]
		item.visible=slot in EVA
		if item.visible:
			item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			item.extra_cull_margin=.53
	for light in _headlights:light.hide()
	# The helmet lamp originates inside the shell. Keep the player's
	# own pressure vessel out of that light's list of occluders.
	lamp.shadow_caster_mask&=~CASTER
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_head_id=skeleton.find_bone(&"Head")
	for key in [&"Spine",&"Chest",&"Neck",&"Head"]:
		_back.append(skeleton.find_bone(key))
	# Each wearable has a strict subset of the same rest skeleton.
	# The boots own pelvis displacement. The reader's three pivots
	# have no matching joint on the suit.
	for i in boots.rig.get_bone_count():
		var joint:=skeleton.find_bone(boots.rig.get_bone_name(i))
		if joint>=0:legs.append_array([i,joint])
	for i in hands.skeleton.get_bone_count():
		var key:=hands.skeleton.get_bone_name(i)
		var joint:=skeleton.find_bone(key)
		if joint>=0 and key!=&"Pelvis":arms.append_array([i,joint])
	hide()


func _switch(next:View) -> void:
	if next==view:return
	view=next
	_reader.active=view==View.SURVEY
	if view==View.OFF:
		hide()
		return
	var full:=view==View.SURVEY
	for key in EVA:
		var item:=_layers[key]
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if full else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		item.layers=1 if full else CASTER
	_equipment.layers=_layers[&"Helmet"].layers
	_equipment.cast_shadow=_layers[&"Helmet"].cast_shadow
	if full:
		player.play(&"Inspect")
		player.advance(0.)
	else:
		player.stop()
		skeleton.reset_bone_poses()
	show()
	reset_physics_interpolation()


func _match(source:Skeleton3D,pairs:PackedInt32Array) -> void:
	for i in range(0,pairs.size(),2):
		skeleton.set_bone_pose(pairs[i+1],source.get_bone_pose(pairs[i]))


func _crouch(fold:Vector2)->void:
	# Shift the load over the feet, keeping the pack upright and the
	# face toward the crossing. Set rotations only: no scaled limbs.
	var pitch:=[-1.-.20*fold.y,-.32,-.73,-.14+.10*_incline]
	var parent:=skeleton.get_bone_global_rest(skeleton.get_bone_parent(_back[0])).basis
	for i in _back.size():
		var id:=_back[i]
		var target:=Basis(Vector3.RIGHT,pitch[i])*skeleton.get_bone_global_rest(id).basis
		var pose:=skeleton.get_bone_pose(id)
		pose.basis=pose.basis.slerp(parent.inverse()*target,fold.x)
		skeleton.set_bone_pose(id,pose)
		parent=target


func sample(dt:float,next:View,boots:Lower,hands:Hands,tilt:float) -> void:
	_switch(next)
	if view==View.OFF:return
	basis=boots.basis
	if view==View.SURVEY:
		player.advance(dt)
	else:
		if hands.visible:
			if player.is_playing():player.stop()
			_match(hands.skeleton,arms)
			skeleton.reset_bone_pose(_back[2])
		else:
			# Zooming retracts the reader. Do not leave its last pose
			# frozen on the ground for the entire optics session.
			if not player.is_playing():player.play(&"IdleInez")
			player.advance(dt)
		_incline=lerpf(_incline,clampf(tilt*.49,-.53,.39),1.-exp(-13.*dt))
		var neck:=skeleton.get_bone_rest(_head_id)
		neck.basis=Basis(Vector3.RIGHT,_incline)*neck.basis
		skeleton.set_bone_pose(_head_id,neck)
	_match(boots.rig,legs)
	if boots.fold.x>0.:_crouch(boots.fold)
