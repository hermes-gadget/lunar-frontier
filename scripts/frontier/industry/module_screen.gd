extends ArrayOccluder3D
## Inserts in the actual, static kit pieces assembled by hab/view._module.
## Keep tile joints, sliding leaves and all openings free. No pressure,
## door-state or occupancy inference. Nothing here controls simulation.
var base:Node3D
var _complete:=false
var _parts:Array[MeshInstance3D]=[]
var _meshes:Array[Mesh]=[]
var _poses:Array[Transform3D]=[]
var _points:=PackedVector3Array()
var _triangles:=PackedInt32Array()

func _init(room:Node3D,kit:Dictionary)->void:
	base=room
	var kind:String=room.get_meta("record",{}).get("kind","")
	if kind not in ["room","control"]:return
	# Floor tiles are direct children. Roof tiles and frame panels sit
	# under one static transform. Ignore all furniture and moving parts.
	for child in room.get_children():
		if child is MeshInstance3D:_add(child,kit,child.transform)
		elif child is Node3D:
			for part in child.get_children():
				if part is MeshInstance3D:_add(part,kit,child.transform*part.transform)
	# 8 deck tiles plus either 4 × (hatch + two lites) or a panoramic
	# window, four side windows and one framed rear opening.
	if _parts.size()!=(20 if kind=="room" else 16):return
	set_arrays(_points,_triangles)
	_complete=true

func intact(mask:int)->bool:
	if not _complete:return false
	for i in _parts.size():
		var part:=_parts[i]
		if not is_instance_valid(part) or not part.is_visible_in_tree():return false
		if not (mask & part.layers) or part.mesh!=_meshes[i]:return false
		if not part.global_transform.is_equal_approx(base.global_transform*_poses[i]):return false
	return true

func _quad(t:Transform3D,centre:Vector3,u:Vector3,v:Vector3)->void:
	var n:=_points.size()
	for corner:Vector3 in [centre-u-v,centre+u-v,centre+u+v,centre-u+v]:
		_points.append(t*corner)
	_triangles.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))

func _add(part:MeshInstance3D,kit:Dictionary,t:Transform3D)->void:
	# art/frontier_hab/generate.py and art/control/build.py. Each plate
	# lies inside the solid core, inset clear of fillets and edge bevels.
	if part.mesh==kit.Deck:
		_quad(t,Vector3(0,-.155,0),Vector3.RIGHT*1.95,Vector3.BACK*1.95)
	elif part.mesh==kit.Hatch:
		for side in [-1.,1.]:
			_quad(t,Vector3(1.461*side,2,0),Vector3.RIGHT*.48,Vector3.UP*1.92)
		_quad(t,Vector3(0,3.195,0),Vector3.RIGHT*.92,Vector3.UP*.75)
	elif part.mesh==kit.Lite or part.mesh==kit.Glass or part.mesh==kit.BayWindow:
		var bay:bool=part.mesh==kit.BayWindow
		var half:=4. if bay else (2. if part.mesh==kit.Glass else 1.)
		for side in [-1.,1.]:
			_quad(t,Vector3(0,2+side*(1.63 if bay else 1.56),0),
				Vector3.RIGHT*(half-.08),Vector3.UP*(.29 if bay else .36))
			_quad(t,Vector3(side*(half-.14),2,0),Vector3.RIGHT*.08,Vector3.UP*1.4)
	else:return
	_parts.append(part)
	_meshes.append(part.mesh)
	_poses.append(t)
