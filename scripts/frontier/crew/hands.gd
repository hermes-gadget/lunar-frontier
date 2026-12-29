extends RefCounted
## Use the continuous deck hand pair as a mesh donor. Borrow the live
## Traverse skin after checking the bind table. Never assign Skeleton3D
## indices to vertex joints, which are offsets into the Skin instead.
const Finish:=preload("res://scripts/crew/flight_finish.gd")
const Knit:=preload("res://scripts/crew/knit.gd")
const SOURCE:="res://assets/crew/deck_hands.glb"
static var _sleeves:ArrayMesh
static var _palm:StandardMaterial3D
static var _used:={}
static var _mesh:Mesh
static var _slots:=PackedStringArray()
static var _poses:Array[Transform3D]=[]

static func _load_pair()->void:
	if _mesh:return
	var pair:Node3D=(load(SOURCE) as PackedScene).instantiate()
	var hand:=pair.find_child("DeckHands",true,false) as MeshInstance3D
	var rig:=hand.get_node(hand.skeleton) as Skeleton3D
	_mesh=hand.mesh
	var arrays:=_mesh.surface_get_arrays(0)
	var joints:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	for j in joints.size():
		if weights[j]>0.:_used[joints[j]]=true
	for i in hand.skin.get_bind_count():
		var key:=hand.skin.get_bind_name(i)
		if key==&"":key=rig.get_bone_name(hand.skin.get_bind_bone(i))
		_slots.append(key)
		_poses.append(hand.skin.get_bind_pose(i))
	pair.free()

static func fit(cuff:MeshInstance3D,skin:StandardMaterial3D)->void:
	_load_pair()
	var rig:=cuff.get_node(cuff.skeleton) as Skeleton3D
	var hands:=MeshInstance3D.new()
	hands.name="DeckHands"
	hands.mesh=_mesh
	hands.material_override=skin
	hands.skeleton=NodePath("../"+String(cuff.skeleton))
	hands.skin=cuff.skin
	# The pair is mounted before the first cabin switch. As a child mesh
	# it needs the interior lighting layer explicitly.
	hands.layers=cuff.layers|8
	hands.cast_shadow=cuff.cast_shadow
	hands.ignore_occlusion_culling=cuff.ignore_occlusion_culling
	hands.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	hands.extra_cull_margin=.9
	# Keep Godot's imported mesh LODs and reuse the existing skeleton RID
	# on a matching export. Handle an importer reordering bind slots too.
	var shared:=cuff.skin.get_bind_count()==_slots.size()
	for i in _slots.size():
		if not shared:break
		var key:=cuff.skin.get_bind_name(i)
		if key==&"":key=rig.get_bone_name(cuff.skin.get_bind_bone(i))
		shared=key==_slots[i] and _poses[i].is_equal_approx(cuff.skin.get_bind_pose(i))
	if not shared:
		var binding:=Skin.new()
		for i in _slots.size():
			var bone:=rig.find_bone(_slots[i])
			# Echo has 47 bones. Unweighted leg, eye and face slots
			# remain in the source table but never drive a vertex.
			assert(bone>=0 or not _used.has(i))
			binding.add_bind(maxi(0,bone),_poses[i])
		hands.skin=binding
	cuff.add_child(hands)
	Knit.install(cuff)

# Keep the original station jacket, analog watch and fasteners. Replace
# the five old skin and nail surfaces on both the camera and its shadow.
static func player(cuff:MeshInstance3D)->void:
	if not _sleeves:
		_sleeves=ArrayMesh.new()
		for i in cuff.mesh.get_surface_count():
			var mat:=cuff.mesh.surface_get_material(i) as StandardMaterial3D
			if mat.resource_name=="SW07_Skin":
				_palm=mat.duplicate() as StandardMaterial3D
				_palm.vertex_color_use_as_albedo=true
				Finish.skin(_palm)
			if mat.resource_name.begins_with("SW07_"):continue
			_sleeves.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,cuff.mesh.surface_get_arrays(i))
			_sleeves.surface_set_material(_sleeves.get_surface_count()-1,mat)
		assert(_palm)
	cuff.mesh=_sleeves
	fit(cuff,_palm)
