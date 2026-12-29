extends RefCounted
## Snapshot actual triangles on the scene thread. The render thread receives
## only immutable arrays, transforms and resource IDs. All geometry beyond
## this local budget still contributes to the ordinary directional maps.
const TILE := 32
const MAX_TRIANGLES := 420000
const MAX_INSTANCES := 2304
const MAX_PARTS := 1100
const MAX_ROCKS := 1024
const CHIP_RADIUS := 9.
const NEW_MESH_LIMIT := 14
const NEW_TILE_LIMIT := 4
var _faces := {}
var _indices := PackedInt32Array()
var _missed := {}
var _loaded := 0
var _created := 0
var _loose := {}
var _gravel: Array = []
var _rock_limit := false
var _rocks_at := Vector2.INF
var _rocks_eye := Vector2.INF
var _revision := -1
var _anchor := Vector3.INF
var _parts: Array[MeshInstance3D] = []
var _rescan := 0.
var _previous_detail := -1
var triangles := 0
var instances := 0
var limited := false
var stats := {}


func _retain(key: Variant, mesh: Mesh, pose: Transform3D, shapes: Dictionary, poses: Dictionary) -> bool:
	if instances>=MAX_INSTANCES:
		limited=true
		return false
	if not shapes.has(key):
		var points: PackedVector3Array
		if _faces.has(key):points=_faces[key]
		else:
			if _missed.has(key):return false
			# Imported surfaces can require a synchronous device transfer.
			# Bound cold requests, skip geometry exceeding the remaining
			# budget, and never read a whole rejected mesh every frame.
			if _loaded>=NEW_MESH_LIMIT:
				limited=true
				return false
			if mesh is ArrayMesh:
				var count:=0
				for i in mesh.get_surface_count():
					var indices:int=mesh.surface_get_array_index_len(i)
					count+=(indices if indices>0 else mesh.surface_get_array_len(i))/3
				if triangles+count>MAX_TRIANGLES:
					limited=true
					_missed[key]=true
					return false
			_loaded+=1
			points=mesh.get_faces()
		if points.is_empty():return false
		if triangles+points.size()/3>MAX_TRIANGLES:
			limited=true
			return false
		triangles+=points.size()/3
		shapes[key]=points
		poses[key]=[]
	poses[key].append(pose)
	instances+=1
	return true


func _survey(tile: Vector2i, surface: Node) -> PackedVector3Array:
	# The undisplaced unit grid has no elevation in its vertex buffer.
	# Reconstruct the exact 33 × 33 lattice and its triangle diagonal.
	# Prefer existing physics samples. No new collider or world edit.
	var heights := PackedFloat32Array()
	if surface._colliders.has(tile):
		var collider: CollisionShape3D = surface._colliders[tile].get_child(0)
		if collider.shape is HeightMapShape3D:heights=collider.shape.map_data
	# Reproduce stream._flat_grid without reading the mesh back from
	# the renderer. This index pattern is shared by every survey tile.
	var width:=TILE+1
	if _indices.is_empty():
		for z in TILE:
			for x in TILE:
				var a:=z*width+x
				_indices.append_array(PackedInt32Array([a,a+1,a+width,a+1,a+width+1,a+width]))
	var vertices:=PackedVector3Array()
	vertices.resize(width*width)
	for i in vertices.size():
		var p:=Vector3(i%width,0.,i/width)
		p.y=heights[i] if heights.size()==vertices.size() else surface._field.base(tile.x+p.x,tile.y+p.z)
		vertices[i]=p
	var result:=PackedVector3Array()
	result.resize(_indices.size())
	for i in _indices.size():result[i]=vertices[_indices[i]]
	return result


func _ground(world: Node, eye: Vector3, shapes: Dictionary, poses: Dictionary) -> void:
	var surface: Node = world.geo._surface
	var origin:=Vector2(eye.x,eye.z)
	var sun: Vector3=world.lighting.direction
	var end:=origin+Vector2(sun.x,sun.z)*57.
	var order: Array[Vector3i]=[]
	for tile_key: Vector3i in surface._tiles:
		if tile_key.y==TILE:order.append(tile_key)
	var centre:=origin-Vector2.ONE*16.
	order.sort_custom(func(a: Vector3i,b: Vector3i)->bool:
		return centre.distance_squared_to(Vector2(a.x,a.z))<centre.distance_squared_to(Vector2(b.x,b.z)))
	for key in order:
		var tile:=Vector2i(key.x,key.z)
		var mid:=Vector2(tile)+Vector2.ONE*16.
		# Include tall ridges between the receiving area and the Sun.
		var nearest:=Geometry2D.get_closest_point_to_segment(mid,origin,end)
		if mid.distance_squared_to(nearest)>69.*69.:continue
		var node: MeshInstance3D = surface._tiles[key]
		if node.mesh==surface._near:
			if not _faces.has(tile):
				if _created>=NEW_TILE_LIMIT:
					limited=true
					continue
				_faces[tile]=_survey(tile,surface)
				_created+=1
			var frame:=Transform3D(Basis.IDENTITY,node.global_position)
			_retain(tile,node.mesh,frame,shapes,poses)
		else:
			# Excavation publishes a new mesh. Use the explicit floors,
			# overhangs and holes, with the same lifetime as that mesh.
			_retain(node.mesh.get_instance_id(),node.mesh,node.global_transform,shapes,poses)


func _collect_rocks(world: Node, eye: Vector3) -> void:
	var rocks: Node = world.geo._geology
	if _rocks_at==rocks._last and _rocks_eye==rocks._old_eye and _revision==rocks._shadow_revision and _previous_detail==rocks._level:return
	_rocks_at=rocks._last
	_rocks_eye=rocks._old_eye
	_revision=rocks._shadow_revision
	_previous_detail=rocks._level
	_loose.clear()
	_gravel.clear()
	_rock_limit=false
	# Allocate the rock budget to full-sized clasts and deposits first.
	# Cache the next eight metres as well. The camera can travel a full
	# stream step before the drawn instances are published again.
	var radius:float=CHIP_RADIUS+rocks.REFRESH
	var here:=Vector2(eye.x,eye.z)
	var gravel: Array = []
	var count:=0
	for key: int in rocks._resident:
		var batch: MultiMeshInstance3D = rocks._groups[key]
		if not batch.visible or not batch.multimesh.mesh:continue
		var mesh: Mesh=batch.multimesh.mesh
		for row: Array in rocks._resident[key]:
			var pose: Transform3D = row[0]
			var distance_sq:=here.distance_squared_to(Vector2(pose.origin.x,pose.origin.z))
			if distance_sq>66.*66.:continue
			if row[3] is Color and row[3].r>2.:
				var reach:=minf(CHIP_RADIUS,row[3].r)
				if distance_sq<radius*radius:gravel.append([mesh,pose,reach])
				continue
			if count>=MAX_ROCKS:
				_rock_limit=true
				return
			_loose.get_or_add(mesh,[]).append(pose)
			count+=1
	if gravel.size()+count>MAX_ROCKS:
		_rock_limit=true
		gravel.sort_custom(func(a:Array,b:Array):return a[1].origin.distance_squared_to(eye)<b[1].origin.distance_squared_to(eye))
	for pair: Array in gravel:
		if count>=MAX_ROCKS:break
		_gravel.append(pair)
		count+=1


static func _opaque(part: MeshInstance3D) -> bool:
	# Exclude animated skins, glass, billboards and procedural streams.
	# A bind-pose hand or a closed polygon across an open hatch would
	# cast a worse shadow than leaving the object to the regular pass.
	if not part.mesh or part.skin or part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:return false
	if part.mesh is ImmediateMesh or part.mesh is QuadMesh or part.mesh is TextMesh:return false
	if part.transparency>.01:return false
	for s in part.mesh.get_surface_count():
		var mat:=part.get_active_material(s)
		if mat is BaseMaterial3D and (mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED):return false
	return true


func _gather(node: Node3D) -> void:
	if not is_instance_valid(node) or not node.is_visible_in_tree():return
	for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if _parts.size()>=MAX_PARTS:return
		if _opaque(part):_parts.append(part)


func _scan(world: Node, eye: Vector3) -> void:
	_parts.clear()
	var candidates: Array[Node3D] = []
	for vehicle: Node3D in [world.freight.rover,world.freight.carrier,world.pod]:
		if is_instance_valid(vehicle) and eye.distance_squared_to(vehicle.global_position)<58.*58.:
			candidates.append(vehicle)
	for rig: Node3D in world.hab_view.models.values():
		if eye.distance_squared_to(rig.global_position)<64.*64.:candidates.append(rig)
	for station: Dictionary in world.net_view.stations.values():
		if eye.distance_squared_to(station.model.pos)<58.*58.:candidates.append(station.rig)
	candidates.sort_custom(func(a: Node3D,b: Node3D) -> bool:
		return eye.distance_squared_to(a.global_position)<eye.distance_squared_to(b.global_position))
	for rig in candidates:
		if _parts.size()>=MAX_PARTS:break
		_gather(rig)
	for section: Dictionary in world.net_view.runs.values():
		if _parts.size()>=MAX_PARTS:break
		if section.line.kind=="belt" and world.net_view._near(section.path,eye,44.):
			_gather(section.rig)


func snapshot(world: Node, dt: float) -> Dictionary:
	var eye: Vector3 = world.camera.global_position
	var shapes := {}
	var poses := {}
	instances=0
	triangles=0
	limited=false
	_loaded=0
	_created=0
	_missed.clear()
	_ground(world,eye,shapes,poses)
	var tiles:=instances
	_collect_rocks(world,eye)
	limited=limited or _rock_limit
	for mesh: Mesh in _loose:
		for pose: Transform3D in _loose[mesh]:
			if not _retain(mesh.get_instance_id(),mesh,pose,shapes,poses):break
	# Let shadow maps take over from the ray pass for distant chips.
	# Fade over a continuous interval as the camera moves through a tile.
	var ground_eye:=Vector2(eye.x,eye.z)
	for chip: Array in _gravel:
		var pose: Transform3D=chip[1]
		var reach: float=chip[2]
		var distance_m:=ground_eye.distance_to(Vector2(pose.origin.x,pose.origin.z))
		if distance_m>=reach:continue
		if distance_m>.72*reach:
			var width:=1.-smoothstep(.72*reach,reach,distance_m)
			if width<.01:continue
			pose.basis=pose.basis.scaled(Vector3.ONE*width)
		var mesh: Mesh=chip[0]
		_retain(mesh.get_instance_id(),mesh,pose,shapes,poses)
	var rocks:=instances-tiles
	_rescan-=dt
	if _rescan<=0. or eye.distance_squared_to(_anchor)>6.*6.:
		_rescan=.35
		_anchor=eye
		_scan(world,eye)
	for part in _parts:
		if not is_instance_valid(part) or not part.is_visible_in_tree() or not part.mesh:continue
		var pose:=part.get_global_transform_interpolated()
		if absf(pose.basis.determinant())<1.e-10:continue
		if part.visibility_range_end>0. or part.visibility_range_begin>0.:
			# Use the same selection point as the colour pass. Distance
			# shells share a box centre with their independently hinged parts.
			var box:=part.custom_aabb
			if not box.has_surface():box=part.get_aabb()
			var d:=eye.distance_squared_to(pose*box.get_center())
			if part.visibility_range_end>0. and d>part.visibility_range_end**2:continue
			if part.visibility_range_begin>0. and d<part.visibility_range_begin**2:continue
		_retain(part.mesh.get_instance_id(),part.mesh,pose,shapes,poses)
	# Never mutate a dictionary published to the render thread. The
	# packed arrays are immutable and can be shared without copying.
	_faces=shapes.duplicate()
	stats={"tiles":tiles,"rocks":rocks,"parts":instances-tiles-rocks,"meshes":shapes.size(),
		"triangles":triangles,"loaded":_loaded,"built_tiles":_created,"limited":limited or _parts.size()>=MAX_PARTS}
	return {"shapes":shapes,"poses":poses,"sun":world.lighting.direction}
