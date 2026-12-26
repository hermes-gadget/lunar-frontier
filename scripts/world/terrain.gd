class_name SurfaceTerrain
extends Node3D
## A quadtree of shared meshes. The same sub-metre terrain shape drives sun,
## wheel contact, footprints and distant ridges. Only visual tessellation changes.

const Region = preload("res://scripts/world/region.gd")
const MATERIAL := preload("res://shaders/regolith.gdshader")
const BRECCIA := preload("res://assets/terrain/breccia.png")
const GRAIN := preload("res://assets/terrain/fines.png")
const BANDS := preload("res://assets/terrain/ejecta.png")
const CELL := 128
const ROOT_TILE := 1024
# Selection refreshes after 16 m, keeping at least 30 m of one-metre
# triangles around boots and near wheels in a moving camera.
const UNDERFOOT := 46.
const PATCH := 257
const NEAR_TILE := 64
const NEIGHBOURS := [Vector3i(0,0,-64), Vector3i(64,0,0), Vector3i(0,0,64), Vector3i(-64,0,0)]

var region: Region
var material := ShaderMaterial.new()
var _grid: ArrayMesh
var _detail: ArrayMesh
var _beds: Dictionary[Vector3i, int] = {}
var _seams: Dictionary[int, ArrayMesh] = {}
var _chunks: Dictionary = {}
var _collision: CollisionShape3D
var _patch_center := Vector2i(10000, 10000)
var _surface_revision := -1
var _eye := Vector2(10000,10000)
var _range := 1.5
var _min_tile := NEAR_TILE
var _division := 64
var _underfoot := false


func setup(field: Region, quality := 2, underfoot := false) -> void:
	_underfoot = underfoot
	name = "PolarHighlands"
	region = field
	material.shader = MATERIAL
	# Footings share this surface, including incident light and ore beds.
	# The field can outlive a scene and must not own its material.
	region.set_meta(&"regolith_material",weakref(material))
	region.set_meta(&"regolith_surface",weakref(self))
	material.set_shader_parameter("relief", region.texture())
	material.set_shader_parameter("grain", GRAIN)
	material.set_shader_parameter("breccia", BRECCIA)
	material.set_shader_parameter("deposit", BANDS)
	var labels:Dictionary={"frozen":"Cold Cut","glassy":"Glass Flats","basalt":"Switchback Pass","titanium":"Far Spur","silts":"Kiln Quarry"}
	for key:String in labels:
		material.set_shader_parameter(key+"_bed",Vector2(Region.SITES[labels[key]]))
	var body := StaticBody3D.new()
	body.name = "Bedrock"
	body.collision_layer = 1
	_collision = CollisionShape3D.new()
	body.add_child(_collision)
	add_child(body)
	change_quality(quality)


func change_quality(quality: int) -> void:
	var level := clampi(quality,0,3)
	_min_tile = NEAR_TILE
	_division = [24,32,64,64][level]
	_range = [0.83,1.21,1.48,2.12][level]
	_grid = _make_grid(_division)
	_seams.clear()
	_detail = _grid if _division == NEAR_TILE else null
	for node: MeshInstance3D in _chunks.values():
		node.queue_free()
	_chunks.clear()
	_eye = Vector2(10000,10000)


func follow(view_position: Vector3, physical_origin: Vector3) -> void:
	var v := Vector2(view_position.x,view_position.z)
	if v.distance_squared_to(_eye) > 16.0 * 16.0:
		_eye = v
		var keep := {}
		for z in range(-Region.LIMIT, Region.LIMIT, ROOT_TILE):
			for x in range(-Region.LIMIT, Region.LIMIT, ROOT_TILE):
				_pick(x,z,ROOT_TILE,keep)
		for key: Vector3i in _chunks.keys():
			if not keep.has(key):
				_chunks[key].queue_free()
				_chunks.erase(key)

	var cx := clampi(roundi(physical_origin.x / CELL) * CELL, -Region.LIMIT + CELL, Region.LIMIT - CELL)
	var cz := clampi(roundi(physical_origin.z / CELL) * CELL, -Region.LIMIT + CELL, Region.LIMIT - CELL)
	if _patch_center != Vector2i(cx,cz) or _surface_revision!=region.revision:
		_surface_revision=region.revision
		_patch_center = Vector2i(cx,cz)
		_collision.shape = region.collision_patch(_patch_center, PATCH)
		_collision.position = Vector3(cx,0,cz)


func _pick(x: int, z: int, side: int, keep: Dictionary) -> void:
	var nearest := _eye.clamp(Vector2(x,z), Vector2(x+side,z+side))
	if side > _min_tile and nearest.distance_to(_eye) < side * _range:
		var half := side >> 1
		_pick(x,z,half,keep)
		_pick(x+half,z,half,keep)
		_pick(x,z+half,half,keep)
		_pick(x+half,z+half,half,keep)
		return
	var key := Vector3i(x,side,z)
	keep[key] = true
	if _chunks.has(key):
		# As the camera moves, a tile may keep its quadtree key but
		# change resolution or gain a new high-resolution neighbour.
		if _underfoot and side==NEAR_TILE and _division<NEAR_TILE:
			var existing:MeshInstance3D=_chunks[key]
			var selected:=_mesh_for(key)
			if existing.mesh!=selected:existing.mesh=selected
		return
	var chunk := MeshInstance3D.new()
	chunk.name = "Regolith_%d_%d_%d" % [x,z,side]
	chunk.mesh = _mesh_for(key)
	chunk.material_override = material
	var size := float(side)
	var low := 999.0
	var high := -999.0
	for j in 7:
		for i in 7:
			var h := region.height(x+i*size/6.0,z+j*size/6.0)
			low = minf(low,h)
			high = maxf(high,h)
	var extra := 8.0 + 0.18 * size
	chunk.custom_aabb = AABB(Vector3(0,low-extra,0), Vector3(1,high-low+2*extra,1))
	chunk.position = Vector3(x,0,z)
	chunk.scale = Vector3(size,1,size)
	# A large tile can shade a nearby instrument from more than a
	# kilometre away. Let the directional frustum cull the casters.
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(chunk)
	_chunks[key] = chunk


func reserve_grade(area: Rect2, delta: int) -> void:
	# A coarse terrain triangle can pass through a thin deck. Retain the
	# one-metre grid for nearby occupied tiles, across quality changes and
	# streaming. Several structures may be standing on the same tile.
	var changed := {}
	for i in range(floori(area.position.x / NEAR_TILE), floori(area.end.x / NEAR_TILE) + 1):
		for j in range(floori(area.position.y / NEAR_TILE), floori(area.end.y / NEAR_TILE) + 1):
			var tile := Vector3i(i * NEAR_TILE, NEAR_TILE, j * NEAR_TILE)
			var before: int = _beds.get(tile, 0)
			var after := maxi(0, before + delta)
			if after > 0:
				_beds[tile] = after
			else:
				_beds.erase(tile)
			if _division < NEAR_TILE and ((before > 0) != (after > 0)):
				changed[tile] = true
				for offset: Vector3i in NEIGHBOURS:
					changed[tile + offset] = true
	for key: Vector3i in changed:
		if _chunks.has(key):
			_chunks[key].mesh = _mesh_for(key)


func _dense(key:Vector3i) -> bool:
	if _beds.has(key):return true
	if not _underfoot:return false
	var corner:=Vector2(key.x,key.z)
	var near_point:=_eye.clamp(corner,corner+Vector2.ONE*NEAR_TILE)
	return _eye.distance_squared_to(near_point)<=UNDERFOOT*UNDERFOOT


func _mesh_for(key: Vector3i) -> ArrayMesh:
	if _division == NEAR_TILE or key.y != NEAR_TILE or (not _underfoot and _beds.is_empty()):
		return _grid
	if _dense(key):
		if _detail == null:
			_detail = _make_grid(NEAR_TILE)
		return _detail
	var mask := 0
	for i in 4:
		if _dense(key + NEIGHBOURS[i]):
			mask |= 1 << i
	if mask == 0:
		return _grid
	if not _seams.has(mask):
		_seams[mask] = _join_edges(_division, mask)
	return _seams[mask]


static func _join_edges(n: int, mask: int) -> ArrayMesh:
	# Keep the coarse interior and merge the two ordered rows at each
	# boundary. Only sides facing a fine tile receive a one-metre rim.
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var stride := n - 1
	for j in range(1, n):
		for i in range(1, n):
			var a := vertices.size()
			vertices.append(Vector3(float(i) / n, 0.0, float(j) / n))
			if j < stride and i < stride:
				indices.append_array(PackedInt32Array([a,a+1,a+stride,a+1,a+stride+1,a+stride]))
	var corners := [Vector3.ZERO, Vector3.RIGHT, Vector3(1,0,1), Vector3.BACK]
	var starts := [0, stride - 1, stride * stride - 1, stride * (stride - 1)]
	var steps := [1, stride, -1, -stride]
	for side in 4:
		var count := NEAR_TILE if mask & (1 << side) else n
		var base := vertices.size()
		var start: Vector3 = corners[side]
		var end: Vector3 = corners[(side + 1) % 4]
		for j in count + 1:
			var p := (start * (count - j) + end * j) / float(count)
			vertices.append(p)
			vertices.append(p + Vector3.DOWN * 6.0)
			if j < count:
				var a := base + j * 2
				indices.append_array(PackedInt32Array([a+1,a+3,a,a+3,a+2,a]))
		var outer := 0
		var inner := 0
		var step: int = steps[side]
		var first: int = starts[side]
		while outer < count or inner < stride - 1:
			var a := base + 2 * outer
			var b := first + step * inner
			if inner == stride - 1 or (outer < count and (outer + 1) * n <= (inner + 2) * count):
				indices.append_array(PackedInt32Array([a, a + 2, b]))
				outer += 1
			else:
				indices.append_array(PackedInt32Array([a, b + step, b]))
				inner += 1
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _make_grid(resolution: int) -> ArrayMesh:
	# The outside row is a dropped duplicate. Skirts cover T-junctions
	# between neighbouring detail levels without touching collision.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var stride := resolution+3
	for j in range(-1,resolution+2):
		for i in range(-1,resolution+2):
			var skirt := i == -1 or j == -1 or i > resolution or j > resolution
			vertices.append(Vector3(clampf(float(i)/resolution,0,1),-6.0 if skirt else 0.0,clampf(float(j)/resolution,0,1)))
			normals.append(Vector3.UP)
			if i <= resolution and j <= resolution:
				var a := vertices.size()-1
				indices.append_array(PackedInt32Array([a,a+1,a+stride,a+1,a+stride+1,a+stride]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
