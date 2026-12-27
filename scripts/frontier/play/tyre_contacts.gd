extends MultiMeshInstance3D
## Low omits screen-space occlusion. Shade only the point under each
## touching tyre, including under a suit lamp. The suspension has already
## measured the surface, so this pass needs no further physics queries.
const Rig:=preload("res://scripts/vehicles/kestrel.gd")
const SEGMENTS:=18
const MARK:=Vector3(.52,1.,.56)
var _car:Rig
var _last:=Transform3D.IDENTITY
var _count:=-1

static func _patch()->ArrayMesh:
	var vertices:=PackedVector3Array([Vector3.ZERO])
	var colours:=PackedColorArray([Color(0.,0.,0.,.80)])
	var triangles:=PackedInt32Array()
	var radii:=[.28,.56,.78,1.]
	var strength:=[.68,.37,.14,0.]
	for ring in radii.size():
		var index:=vertices.size()
		for step in SEGMENTS:
			var angle:=step*TAU/SEGMENTS
			vertices.append(Vector3(cos(angle),0.,sin(angle))*float(radii[ring]))
			colours.append(Color(0.,0.,0.,float(strength[ring])))
			var a:=index+step
			var b:=index+(step+1)%SEGMENTS
			if not ring:triangles.append_array([0,a,b])
			else:triangles.append_array([a-SEGMENTS,a,b,b,b-SEGMENTS,a-SEGMENTS])
	var surface:=[]
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX]=vertices
	surface[Mesh.ARRAY_COLOR]=colours
	surface[Mesh.ARRAY_INDEX]=triangles
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo=true
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	result.surface_set_material(0,material)
	return result

func setup(rig:Rig,detail:int)->void:
	name="TyreContacts"
	_car=rig
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=38.
	visible=false
	set_physics_process(false)
	set_detail(detail)

func set_detail(detail:int)->void:
	if visible==(detail==0):return
	if detail==0 and not multimesh:
		multimesh=MultiMesh.new()
		multimesh.transform_format=MultiMesh.TRANSFORM_3D
		multimesh.mesh=_patch()
		multimesh.instance_count=Rig.WHEEL_COUNT
		multimesh.visible_instance_count=0
	visible=detail==0
	set_physics_process(visible)
	_count=-1

static func placement(hub:Vector3,point:Vector3,n:Vector3,along:Vector3)->Transform3D:
	# The cleat at the front or the side may win the probe. Keep the
	# patch under the hub without projecting it across a cliff edge.
	var centre:=point+(hub-point).slide(n).limit_length(.25)+n*.014
	var frame:=Basis.looking_at(along.normalized(),n)*Basis.from_scale(MARK)
	return Transform3D(frame,centre)

func _physics_process(_dt:float)->void:
	if not _car or not visible:return
	var pose:=_car.global_transform
	if _car.freeze and _last==pose and _count==_car.grounded_wheels:return
	_last=pose
	_count=_car.grounded_wheels
	var inverse:=pose.affine_inverse()
	var shown:=0
	for i in Rig.WHEEL_COUNT:
		if not _car.wheel_grounded[i]:continue
		var n:=_car.contact_normals[i]
		if n.y<.5:continue
		var hub:=_car.art.wheels[i].global_position
		var point:=_car.contact_points[i]
		var reach:=(hub-point).dot(n)
		if reach<Rig.RADIUS-.23 or reach>Rig.RADIUS+.1:continue
		var along:=(-pose.basis.z).rotated(pose.basis.y,_car.wheel_yaw[i]).slide(n)
		if along.length_squared()<.01:continue
		multimesh.set_instance_transform(shown,inverse*placement(hub,point,n,along))
		shown+=1
	multimesh.visible_instance_count=shown
