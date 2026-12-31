extends SkeletonModifier3D
## An idle resident recognises a visitor once, after eye contact. Traverse
## remains responsible for gaze, blinks, expression, posture and locomotion.
const Rig := preload("res://scripts/crew/crew_art.gd")
var actor: Rig
var variant := 0
var _head := -1
var _eyes: Array[int] = []
var _axis := Vector3.RIGHT
var _contact := 0.
var _absent := 4.
var _responded := false
var _phase := -1.


static func install(art: Rig, team: int, member: int) -> void:
	var nod := new()
	nod.actor = art
	nod.variant = (team+member)%3
	nod.name = "Acknowledgement"
	art.skeleton.add_child(nod)


static func in_front(eyes: Vector3) -> bool:
	if eyes.y < .71 or eyes.y > 2.47 or eyes.z > -.48:return false
	return eyes.x*eyes.x+eyes.z*eyes.z < 10.24 and absf(eyes.x) < -.96*eyes.z


func offset(dt: float, seen: bool, free_now: bool) -> float:
	if seen and free_now:
		_absent = 0.
		_contact += dt
		if not _responded and _contact >= .31+.073*variant:
			_responded = true
			_phase = 0.
	else:
		_contact = 0.
		_absent += dt
		if _absent > 3.5:_responded = false
	if not free_now or _phase > .88:_phase = -1.
	if _phase < 0.:return 0.
	_phase += dt
	var dip := smoothstep(.0,.28,_phase)*(1.-smoothstep(.29,.64,_phase))
	var lift := smoothstep(.48,.67,_phase)*(1.-smoothstep(.67,.87,_phase))
	return -(.123+.015*variant)*dip+.020*lift


func _process_modification_with_delta(dt: float) -> void:
	var free_now := actor.inside and actor.activity == &"idle" and actor.is_visible_in_tree()
	var seen := free_now and actor._following and in_front(actor.to_local(actor._visitor))
	var angle := offset(maxf(dt,0.),seen,free_now)
	if is_zero_approx(angle):return
	var rig := get_skeleton()
	if _head < 0:
		_head = rig.find_bone(&"Head")
		_eyes = [rig.find_bone(&"LeftEye"),rig.find_bone(&"RightEye")]
		_axis = rig.get_bone_global_rest(_head).basis.inverse()*Vector3.RIGHT
		_axis = _axis.normalized()
	var local := rig.get_bone_pose_rotation(_head)
	rig.set_bone_pose_rotation(_head,local*Quaternion(_axis,angle))
	# Both eyes are direct children of Head. Compensate in the parent
	# frame, leaving the lids and original convergence tracks untouched.
	var glance := Quaternion(_axis,-.46*angle)
	for eye in _eyes:
		rig.set_bone_pose_rotation(eye,glance*rig.get_bone_pose_rotation(eye))
