class_name SurfaceTerrain
extends Node3D
## A quadtree of shared meshes. The same sub-metre terrain shape drives sun,
## wheel contact, footprints and distant ridges. Only visual tessellation changes.

const Region = preload("res://scripts/world/region.gd")
const MATERIAL := preload("res://shaders/regolith.gdshader")
const GRAIN := preload("res://assets/terrain/fines.png")
const BANDS := preload("res://assets/terrain/ejecta.png")
const CELL := 128
const ROOT_TILE := 1024
const PATCH := 257

var region: Region
var material := ShaderMaterial.new()
var _grid: ArrayMesh
var _chunks: Dictionary = {}
var _collision: CollisionShape3D
var _patch_center := Vector2i(10000, 10000)
var _surface_revision := -1
var _eye := Vector2(10000,10000)
var _range := 1.5
var _min_tile := 64
var _division := 64


func setup(field: Region, quality := 2) -> void:
	name = "PolarHighlands"
	region = field
	material.shader = MATERIAL
	material.set_shader_parameter("relief", region.texture())
	material.set_shader_parameter("grain", GRAIN)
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
	_min_tile = 64
	_division = [24,32,64,64][level]
	_range = [0.83,1.21,1.48,2.12][level]
	_grid = _make_grid(_division)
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
		return
	var chunk := MeshInstance3D.new()
	chunk.name = "Regolith_%d_%d_%d" % [x,z,side]
	chunk.mesh = _grid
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
	if side>256:
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chunk)
	_chunks[key] = chunk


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
