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
# Six H01 hatch leaves fit under this shared allowance. Keep large
# pressure shells on cascades. At most one cold extraction per snapshot.
const MIXED_MESH := 10240
const MIXED_TOTAL := 61440
const MIXED_SURFACES := 16
var _mixed := {}
var _mixed_count := 0
var _mixed_loaded := false
var _sun_layers := 0xfffff
var _faces := {}
var _dominant := {}
var _pigments := {}
var _gather_color := false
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


static func _albedo(part:MeshInstance3D, surface:int=0) -> Color:
	# A coarse diffuse material per instance. Do not fetch texture pixels
	# from the GPU. Unknown or texture-only surfaces get neutral stone.
	var base := Color(.14,.135,.13)
	if not part or not part.mesh.get_surface_count():return base
	var material:=part.get_active_material(surface)
	if material is BaseMaterial3D:
		var paint:Color=material.albedo_color
		var diffuse:=base if material.albedo_texture and paint==Color.WHITE else paint.srgb_to_linear()
		return diffuse*(1.-.85*material.metallic)
	if material is ShaderMaterial and material.shader:
		var file:String=material.shader.resource_path.get_file()
		if file in ["habitat.gdshader","equipment.gdshader","rolled_stock.gdshader"]:
			var field:Variant=material.get_shader_parameter("paint" if file=="habitat.gdshader" else "pigment")
			if field is Color:
				var coat:Color=field
				var rm:Variant=material.get_shader_parameter("material_rm" if file=="habitat.gdshader" else "base_rm")
				var metal:=clampf(rm.y,0.,1.) if rm is Vector2 else 0.
				return coat.srgb_to_linear()*(.72*(1.-.85*metal))
	return base


# Indexed and unindexed triangle lists. Read only retained surfaces once
# on cold admission. Never rely on the ordering of Mesh.get_faces().
static func _extract(mesh:ArrayMesh, skip:int, count:int) -> PackedVector3Array:
	var points:=PackedVector3Array()
	points.resize(count*3)
	var at:=0
	for i in mesh.get_surface_count():
		if skip&(1<<i):continue
		var data:=mesh.surface_get_arrays(i)
		if data.is_empty() or not data[Mesh.ARRAY_VERTEX] is PackedVector3Array:return PackedVector3Array()
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var indexed:=not indices.is_empty()
		var size:=indices.size() if indexed else vertices.size()
		if at+size>points.size():return PackedVector3Array()
		for j in size:
			points[at+j]=vertices[indices[j] if indexed else j]
		at+=size
	return points if at==points.size() else PackedVector3Array()


func _retain(key: Variant, mesh: Mesh, pose: Transform3D, shapes: Dictionary, poses: Dictionary,
		part:MeshInstance3D=null, skip:=0) -> bool:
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
			if _loaded>=NEW_MESH_LIMIT or (skip and _mixed_loaded):
				limited=true
				return false
			if mesh is ArrayMesh:
				var count:=0
				var vertices:=0
				# One pigment record per instance. Reuse the cold budget
				# scan to choose the surface with the most triangles.
				var largest:=0
				var surface:=0
				for i in mesh.get_surface_count():
					if skip and skip&(1<<i):continue
					if skip:
						if mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return false
						vertices+=mesh.surface_get_array_len(i)
					var indices:int=mesh.surface_get_array_index_len(i)
					var length:int=indices if indices>0 else mesh.surface_get_array_len(i)
					if skip and length%3!=0:return false
					var faces:int=length/3
					count+=faces
					if faces>largest:
						largest=faces
						surface=i
				var excess:=count>MIXED_MESH or vertices>3*MIXED_MESH or _mixed_count+count>MIXED_TOTAL
				if triangles+count>MAX_TRIANGLES or (skip and excess):
					limited=true
					_missed[key]=true
					return false
				if surface!=0:_dominant[key]=surface
				if skip:
					_mixed_loaded=true
					points=_extract(mesh,skip,count)
			_loaded+=1
			if not skip:points=mesh.get_faces()
		if points.is_empty():return false
		if triangles+points.size()/3>MAX_TRIANGLES:
			limited=true
			return false
		if skip:
			if _mixed_count+points.size()/3>MIXED_TOTAL:
				limited=true
				return false
			_mixed_count+=points.size()/3
		triangles+=points.size()/3
		shapes[key]=points
		poses[key]=[]
	poses[key].append(pose)
	if _gather_color and part:
		if not _pigments.has(key):_pigments[key]=[]
		# Shaded rigs and cabin fittings still block rays. They cannot
		# return sunlight excluded by the directional light's layer mask.
		var lit:=(part.layers&_sun_layers)!=0
		_pigments[key].append(_albedo(part,_dominant.get(key,0)) if lit else Color.BLACK)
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


# -1 skips the instance, 0 keeps its original fast path. Positive masks
# mark transparent surfaces excluded from a small multi-material mesh.
static func _filter(part:MeshInstance3D) -> int:
	var mesh:=part.mesh
	if not mesh or part.skin or part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:return -1
	if mesh is ImmediateMesh or mesh is QuadMesh or mesh is TextMesh or part.transparency>.01:return -1
	var skip:=0
	for i in mesh.get_surface_count():
		var mat:=part.get_active_material(i)
		# A wet-pane shader temporarily replaces the translucent base.
		if mat is ShaderMaterial:mat=mesh.surface_get_material(i)
		if mat is BaseMaterial3D:
			if mat.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED:return -1
			if mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
				if not mesh is ArrayMesh or mesh.get_surface_count()>MIXED_SURFACES:return -1
				skip|=1<<i
	if skip and skip==(1<<mesh.get_surface_count())-1:return -1
	return skip


func _gather(node: Node3D) -> void:
	if not is_instance_valid(node) or not node.is_visible_in_tree():return
	for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if _parts.size()>=MAX_PARTS:return
		var skip:=_filter(part)
		if skip<0:continue
		if skip:
			# Build one key at scan time. Overrides can differ on two
			# instances sharing one mesh, and the BLAS must differ too.
			var id:=part.mesh.get_instance_id()
			_mixed[part]=[id,skip,"%d/%d"%[id,skip]]
		_parts.append(part)


func _scan(world: Node, eye: Vector3) -> void:
	_parts.clear()
	_mixed.clear()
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


func snapshot(world: Node, dt: float, gather_color:=false) -> Dictionary:
	_gather_color=gather_color
	if gather_color:_sun_layers=world.lighting.sun.light_cull_mask
	_mixed_count=0
	_mixed_loaded=false
	_pigments={}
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
		var id:=part.mesh.get_instance_id()
		if _mixed.has(part):
			var record:Array=_mixed[part]
			if record[0]==id:_retain(record[2],part.mesh,pose,shapes,poses,part,record[1])
		else:_retain(id,part.mesh,pose,shapes,poses,part)
	# Never mutate a dictionary published to the render thread. The
	# packed arrays are immutable and can be shared without copying.
	_faces=shapes.duplicate()
	for key in _dominant.keys():
		if not shapes.has(key):_dominant.erase(key)
	stats={"tiles":tiles,"rocks":rocks,"parts":instances-tiles-rocks,"meshes":shapes.size(),
		"triangles":triangles,"loaded":_loaded,"built_tiles":_created,"limited":limited or _parts.size()>=MAX_PARTS}
	return {"shapes":shapes,"poses":poses,"sun":world.lighting.direction,"colors":_pigments}
