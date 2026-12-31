extends RefCounted
## Low and Medium lack the High liner. Reuse the existing four iron surfaces
## per nearby room, never add shadow planes, transparent passes or colliders.
const CONTACT := preload("res://shaders/deck_contacts.gdshader")
const Layout := preload("res://scripts/frontier/hab/layout.gd")
var _active := {}
var _hatches := {}
var _revision := -1
var _delay := 0.


func _restore(id:int) -> void:
	for slot:Array in _active[id]:
		if not is_instance_valid(slot[0]):continue
		var part:MeshInstance3D = slot[0]
		if part.get_surface_override_material(slot[1]) == slot[2]:
			part.set_surface_override_material(slot[1],slot[3])
	_active.erase(id)
	for part in _hatches[id]:
		if is_instance_valid(part) and part.lod_bias==2.5:part.lod_bias=1.
	_hatches.erase(id)


func clear() -> void:
	for id in _active.keys():_restore(id)
	_delay = 0.


static func _supports(room:Dictionary,p:Dictionary) -> Array[Vector4]:
	# Measured at the bottom ring of Analysis[Lite], Galley[Lite] and
	# kit/Cot in the source GLBs. Godot yaw is a quarter-turn count here.
	var feet:Array[Vector4] = []
	var at := Layout.turn(p.pos-room.pos,-room.yaw)
	if absf(at.y) > .025:return feet
	var yaw:int = p.yaw-room.yaw
	var boxes:Array[Vector4] = []
	match p.kind:
		"lab":boxes.append(Vector4(0,.0275,.932,.3675))
		"mess":
			for x:float in [-.646,.646]:boxes.append(Vector4(x,0,.088,.69))
		"bunk":
			for x:float in [-1.011,1.011]:
				for z:float in [-.362,.362]:boxes.append(Vector4(x,z,.049,.051))
	for box in boxes:
		var centre := at+Layout.turn(Vector3(box.x,0,box.y),yaw)
		var half_size := Layout.turn(Vector3(box.z,0,box.w),yaw).abs()
		feet.append(Vector4(centre.x,centre.z,half_size.x,half_size.z))
	return feet


func _fit(world:Node,room:Dictionary) -> void:
	var view:Node3D = world.hab_view
	var tread:StandardMaterial3D = view.tread
	var feet:Array[Vector4] = []
	for id in world.hab.fixtures.get(room.id,[]):
		if view.models.has(id) and world.hab.pieces.has(id):
			feet.append_array(_supports(room,world.hab.pieces[id]))
	var leases := []
	_hatches[room.id] = []
	for child in view.models[room.id].get_children():
		# Hatch lives under the rotated wall frame. Exclude the moving
		# leaves, nested equipment and any custom LOD already in use.
		if child is Node3D and not child is GeometryInstance3D:
			for panel in child.get_children():
				if panel is MeshInstance3D and panel.mesh==view.parts["Hatch"] and panel.lod_bias==1.:
					_hatches[room.id].append(panel)
		var part := child as MeshInstance3D
		if not part or part.mesh != view.parts["Deck"]:continue
		for i in part.mesh.get_surface_count():
			if part.get_surface_override_material(i) != tread:continue
			var mat := ShaderMaterial.new()
			mat.shader = CONTACT
			mat.set_shader_parameter("paint",tread.albedo_color)
			mat.set_shader_parameter("material_rm",Vector2(tread.roughness,tread.metallic))
			mat.set_shader_parameter("normal_map",tread.normal_texture)
			mat.set_shader_parameter("relief",tread.normal_scale if tread.normal_enabled else 0.)
			mat.set_shader_parameter("packed_map",tread.roughness_texture)
			var tile := Vector2(part.position.x,part.position.z)
			mat.set_shader_parameter("tile",tile)
			var count := 0
			for box in feet:
				if absf(box.x-tile.x)>2.28+box.z or absf(box.y-tile.y)>2.28+box.w:continue
				mat.set_shader_parameter("foot%d"%count,box)
				count+=1
				if count==4:break
			part.set_surface_override_material(i,mat)
			leases.append([part,i,mat,tread])
	_active[room.id] = leases


func tick(world:Node,dt:float) -> void:
	var view:Node3D = world.hab_view
	if view._quality>=2 or not view.tread:
		if not _active.is_empty():clear()
		return
	if view._revision != world.hab.revision:return
	if _revision != world.hab.revision:
		clear()
		_revision = world.hab.revision
	_delay-=dt
	if _delay>0.:return
	_delay=.15
	var eye:Vector3 = world.camera.position
	var nearby := {}
	# A 13 m query covers the 7 m falloff plus the distance to the centre
	# of each room. Restrict work to the current storey, including jumps.
	for room:Dictionary in world.hab.near(eye,13.):
		if room.kind not in ["room","control","concourse","portico"] or not view.models.has(room.id):continue
		if eye.y<room.pos.y or eye.y>=room.pos.y+4.:continue
		nearby[room.id]=room
	for id in _active.keys():
		if not nearby.has(id):_restore(id)
	for id in nearby:
		if _active.size()>=9:break
		if not _active.has(id):_fit(world,nearby[id])
	# The first generated LOD removes 34 of 66 pen strokes from SEAL 04.
	# Retain detail at reading distance only, with hysteresis at the edge.
	for group:Array in _hatches.values():
		for part in group:
			if not is_instance_valid(part):continue
			var sign:Vector3 = part.to_global(Vector3(0,3.02,0))
			var radius := 7.25 if part.lod_bias==2.5 else 6.75
			var bias := 2.5 if sign.distance_squared_to(eye)<radius*radius else 1.
			if part.lod_bias!=bias:part.lod_bias=bias
