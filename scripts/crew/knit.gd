extends RefCounted
## Elastic bridge between a hard instrument cuff and bare moving wrist.
## Alternating rolled edges and ribs share one draw for both arms.
const SEGMENTS:=32
# Distance along the hand, half width and thickness, hand influence,
# yarn shade. First and last rows turn back into the underlying garment.
const RINGS:=[
	[-20.,32.,38.,0.,.46],[-12.,39.,43.,.08,.7],[-7.,40.,44.,.19,.9],
	[-3.,39.,43.,.32,.64],[1.,40.,44.,.48,.84],[5.,38.,43.,.61,.65],
	[9.,39.,44.,.74,.88],[14.,37.,43.,.87,.61],[18.,36.,43.,.96,.91],
	[21.,35.,43.,1.,.75],[24.,34.,43.,1.,.86],[27.,33.,42.,1.,.62],
	[29.,31.,41.,1.,1.],[31.,29.,39.,1.,.9],[30.,19.,30.,1.,.38]]
static var _cache:Dictionary[String,ArrayMesh]={}

static func install(source:MeshInstance3D)->void:
	if source.get_node_or_null(^"UnderCuff"):return
	var rig:=source.get_node(source.skeleton) as Skeleton3D
	var slot:Dictionary[StringName,int]={}
	for i in source.skin.get_bind_count():
		var key:=source.skin.get_bind_name(i)
		if key==&"":key=rig.get_bone_name(source.skin.get_bind_bone(i))
		slot[key]=i
	var layout:="%d/%d/%d/%d"%[slot.LeftHand,slot.LeftForearm,slot.RightHand,slot.RightForearm]
	if not _cache.has(layout):_cache[layout]=_mesh(slot)
	var node:=MeshInstance3D.new()
	node.name="UnderCuff"
	node.mesh=_cache[layout]
	node.skin=source.skin
	node.skeleton=NodePath("../"+String(source.skeleton))
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.layers=source.layers|8
	node.cast_shadow=source.cast_shadow
	node.extra_cull_margin=1.
	node.ignore_occlusion_culling=source.ignore_occlusion_culling
	source.add_child(node)

static func _mesh(slot:Dictionary[StringName,int])->ArrayMesh:
	var v:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colours:=PackedColorArray()
	var joints:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	var indices:=PackedInt32Array()
	for s:float in [-1.,1.]:
		var hand:int=slot.LeftHand if s<0. else slot.RightHand
		var arm:int=slot.LeftForearm if s<0. else slot.RightForearm
		var pivot:=Vector3(.347*s,.889,-.054)
		var axis:=Vector3(.004*s,-.094,-.021).normalized()
		var out:=Vector3.RIGHT.slide(axis).normalized()
		var side:=out.cross(axis)
		var start:=v.size()
		for j in RINGS.size():
			var row:Array=RINGS[j]
			for i in SEGMENTS:
				var a:=TAU*i/SEGMENTS
				var grain:float=row[4]*(.78 if i%2 else 1.)
				var p:=axis*float(row[0])+out*cos(a)*float(row[1])+side*sin(a)*float(row[2])
				v.append(pivot+p*.001)
				joints.append_array([arm,hand,0,0])
				weights.append_array([1.-row[3],row[3],0.,0.])
				colours.append(Color(grain,grain,grain))
		for j in RINGS.size():
			for i in SEGMENTS:
				var a:=start+j*SEGMENTS+i
				var b:=start+j*SEGMENTS+(i+1)%SEGMENTS
				var left:=start+j*SEGMENTS+posmod(i-1,SEGMENTS)
				var up:=v[a+(SEGMENTS if j<RINGS.size()-1 else 0)]-v[a-(SEGMENTS if j else 0)]
				normals.append(up.cross(v[b]-v[left]).normalized())
				if j:indices.append_array([a-SEGMENTS,b-SEGMENTS,a,b-SEGMENTS,b,a])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colours
	arrays[Mesh.ARRAY_BONES]=joints
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var cloth:=StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo=true
	cloth.albedo_color=Color("434e58")
	cloth.roughness=.82
	cloth.metallic_specular=.2
	mesh.surface_set_material(0,cloth)
	return mesh
