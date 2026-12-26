extends "res://tests/boots/fit.gd"
## Sample the bind-relative rig for the optional full skin audit.

var snapshot := 0
var dense := OS.get_cmdline_user_args().has("--dense")


func _observe(enabled := true, room := false) -> void:
	super._observe(enabled,room)
	if not lower.visible: return
	snapshot += 1
	if not dense and snapshot%7 != 1: return
	var t: Dictionary = {}
	var rig := lower.rig
	for i in rig.get_bone_count():
		var d := rig.get_bone_global_pose(i) * rig.get_bone_global_rest(i).affine_inverse()
		var elements := []
		for a in [d.basis.x,d.basis.y,d.basis.z,d.origin]:
			elements.append_array([a.x,a.y,a.z])
		t[rig.get_bone_name(i)] = elements
	var p := actor.position
	print("SKIN ",JSON.stringify([[p.x,p.y,p.z,actor.yaw,actor.stride,actor.airborne,eye.global_position.y-p.y,SLOPE],t]))
