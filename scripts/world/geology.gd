class_name LunarGeology
extends Node3D
## Repeatable geology sectors. A boulder is generated from its location and
## mineral variant, never from camera frame order. Collision is independent of LOD.

const Region = preload("res://scripts/world/region.gd")
const ROCK_SET := preload("res://assets/terrain/clasts.glb")
const ROCK_SHADER := preload("res://shaders/fragment.gdshader")
const NAMES := ["Vesicle","Keel","Fault","Shard","Scree","Flake","Spire","Melt","Rift","Chip","Cap","Split"]
const ALBEDOS := [.30,.087,.162,.226,.203,.097,.164,.134,.27,.136,.226,.228]
const TILE := 32
const GROUP := 4
const NEAR_ROCKS := [
	# The rim of the shallow crater between the ramp and the Sun Saddle.
	Vector4(-13.7,-27.5,2.91,2),Vector4(-11.8,-27.0,1.62,3),
	Vector4(-14.5,-26.7,.87,9),Vector4(-14.1,-28.6,2.04,6),
	Vector4(-11.6,-24.5,.57,0),Vector4(17.2,-31.8,2.33,5),
	Vector4(20.2,-32.51,1.6,1),Vector4(22.,-35.3,4.12,11),
	Vector4(22.8,-31.75,1.64,0),Vector4(6.4,-20.3,.63,3),
	Vector4(-6.8,-19.4,.44,7),Vector4(34.,-23.,3.72,10),
	Vector4(-28.2,10.3,3.6,3),Vector4(-31.5,12.7,5.3,8),
	Vector4(-28.6,13.1,1.7,11),Vector4(14.9,21.3,2.7,5)
]

signal cuts_changed
var cuts:Dictionary[Vector3i,bool]={}
var field: Region
var origins: Array[Vector2] = []
var meshes: Array[Mesh] = []
var hulls: Array[ConvexPolygonShape3D] = []
var material := ShaderMaterial.new()
var abundance := FastNoiseLite.new()
var _quality := 2
var _seen := Vector2(8888,8888)
var _zones := {}
var _collision := {}
var _fragments := {}


func prepare(soil: Region, level: int) -> void:
	name = "Ejecta"
	field = soil
	abundance.seed = 573419
	abundance.frequency = .014
	abundance.fractal_octaves = 4
	for site: Vector2i in field.SITES.values():
		origins.append(Vector2(site))
	_quality = clampi(level,0,3)
	material.shader = ROCK_SHADER
	material.set_shader_parameter("relief",soil.texture())
	material.set_shader_parameter("grain",preload("res://assets/terrain/fines.png"))
	material.set_shader_parameter("dust",preload("res://assets/terrain/ejecta.png"))
	var set_root := ROCK_SET.instantiate()
	for id in NAMES.size():
		for detail in range(2,6):
			var part: MeshInstance3D = set_root.find_child("%s_%d" % [NAMES[id],detail],true,false)
			meshes.append(part.mesh)
			if detail == 2:
				hulls.append(part.mesh.create_convex_shape(true,false))
	set_root.free()


func set_quality(level: int) -> void:
	_quality = clampi(level,0,3)
	for node: Node3D in _fragments.values():
		node.queue_free()
	_fragments.clear()
	_seen = Vector2(8888,8888)


func refresh(position_on_ground: Vector3) -> void:
	var center := Vector2(position_on_ground.x,position_on_ground.z)
	if center.distance_squared_to(_seen) < 7.5*7.5:
		return
	_seen = center
	var radius: float = [172.,255.,365.,485.][_quality]
	var around := Vector2i((center / TILE).floor())
	var reach := ceili(radius / TILE)
	var rocks := {}
	var solids := {}
	var known := {}
	for y in range(around.y-reach,around.y+reach+1):
		for x in range(around.x-reach,around.x+reach+1):
			var k := Vector2i(x,y)
			var distance := (Vector2(k)*TILE+Vector2.ONE*(TILE*.5)).distance_to(center)
			if distance>radius:
				continue
			var level := 0
			if distance < 35.: level = 3
			elif distance < 79.: level = 2
			elif distance < 158.: level = 1
			var records := []
			if _zones.has(k):
				records = _zones[k]
			else:
				records = _population(k)
				_zones[k] = records
			known[k] = true
			if distance<105.0:
				solids[k] = true
				if not _collision.has(k):
					_collision[k] = _solid_rock(records)
			for record: Array in records:
				var detail := mini(level, 2 if _quality==0 else 3)
				var transform: Transform3D = record[0]
				var variant: int = record[1]
				if transform.basis.x.length() < 1. and detail>0:
					detail -= 1
				var mesh_index := variant*GROUP+detail
				if not rocks.has(mesh_index): rocks[mesh_index] = []
				rocks[mesh_index].append(record)
	# Only decorative loose chips and dust scale in count.
	_loose_gravel(center,rocks)
	for k: Vector2i in _zones.keys():
		if not known.has(k):
			_zones.erase(k)
	for k: Vector2i in _collision.keys():
		if not solids.has(k):
			_collision[k].queue_free()
			_collision.erase(k)
	_sync(rocks)


func _solid_rock(placements: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for p: Array in placements:
		var shape := CollisionShape3D.new()
		shape.shape = hulls[p[1]]
		shape.transform = p[0]
		shape.set_meta(&"clast",p[3])
		shape.set_meta(&"albedo",p[2])
		body.add_child(shape)
	add_child(body)
	return body


func _population(key: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(key)
	var corners := Vector2(key)*TILE
	var region := Rect2(corners,Vector2.ONE*TILE)
	var rocks := []
	if corners.length()<108.:
		for point: Vector4 in NEAR_ROCKS:
			var u := Vector2(point.x,point.y)
			if region.has_point(u):
				rocks.append(_pose(u,point.z,int(point.w),rng))
	var count := clampi(roundi(1.9 + abundance.get_noise_2dv(corners)*4.1 + rng.randf_range(-1.,1.)),0,8)
	for i in count:
		var p := corners + Vector2(rng.randf(),rng.randf())*TILE
		var width := .46 + pow(rng.randf(),3.3)*4.2
		if _protected(p,width):
			continue
		rocks.append(_pose(p,width,rng.randi_range(0,NAMES.size()-1),rng))
		if width > 1.6:
			for j in rng.randi_range(1,3):
				var next := p + Vector2.RIGHT.rotated(rng.randf()*TAU) * rng.randf_range(.6,1.35) * width
				if not _protected(next, width*.6):
					rocks.append(_pose(next,rng.randf_range(.22,.67)*width,rng.randi_range(0,NAMES.size()-1),rng))
	# Assign keys after drawing the whole sector so removing one boulder
	# never consumes fewer random samples or renumbers its neighbours.
	for i in range(rocks.size()-1,-1,-1):
		var id:=Vector3i(key.x,key.y,i)
		if cuts.has(id):rocks.remove_at(i)
		else:rocks[i].append(id)
	return rocks


static func valid_cuts(saved:Variant) -> bool:
	if not saved is Array:return false
	var unique:={}
	for id:Variant in saved:
		if not id is Vector3i:return false
		if id.x< -97 or id.x>96 or id.y< -97 or id.y>96 or id.z<0 or id.z>=48:return false
		if unique.has(id):return false
		unique[id]=true
	return true


func _reset_tile(tile:Vector2i) -> void:
	_zones.erase(tile)
	if _collision.has(tile):
		var node:StaticBody3D=_collision[tile]
		_collision.erase(tile)
		remove_child(node)
		node.queue_free()
	_seen=Vector2(8888.,8888.)


func restore_cuts(saved:Array) -> void:
	if cuts.is_empty() and saved.is_empty():return
	var previous:=cuts
	cuts={}
	for id:Vector3i in saved:cuts[id]=true
	for id:Vector3i in previous:
		if not cuts.has(id):_reset_tile(Vector2i(id.x,id.y))
	for id:Vector3i in cuts:
		if not previous.has(id):_reset_tile(Vector2i(id.x,id.y))
	cuts_changed.emit()


func target(eye:Vector3,ray:Vector3,operator:RID) -> Dictionary:
	# Only a direct hit. A visible boulder behind a handrail is protected.
	var query:=PhysicsRayQueryParameters3D.create(eye,eye+ray*18.,1,[operator])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider.get_parent()!=self:return {}
	var body:=hit.collider as StaticBody3D
	var owner_id:=body.shape_find_owner(hit.shape)
	var shape:=body.shape_owner_get_owner(owner_id) as CollisionShape3D
	if not shape or not shape.has_meta(&"clast"):return {}
	var width:=shape.transform.basis.x.length()
	return {"id":shape.get_meta(&"clast"),"position":shape.global_position,
		"contact":hit.position,"width":width,"tint":shape.get_meta(&"albedo"),
		"cost":clampi(1+ceili(width*.66),2,4)}


func clear_rock(id:Vector3i) -> bool:
	var tile:=Vector2i(id.x,id.y)
	if cuts.has(id) or not _zones.has(tile):return false
	for record:Array in _zones[tile]:
		if record[3]!=id:continue
		cuts[id]=true
		_reset_tile(tile)
		cuts_changed.emit()
		return true
	return false


func _protected(p: Vector2, size: float) -> bool:
	if p.length_squared() < 42.*42.: return true
	for i in range(1,origins.size()):
		if p.distance_to(origins[i]) < size + (66. if i==7 else 13.):
			return true
	return false


func _pose(p: Vector2, size: float, variant: int, rng: RandomNumberGenerator, loose := false) -> Array:
	var tilt := Basis(Vector3.UP,rng.randf_range(-PI,PI)) * Basis(Vector3.FORWARD,rng.randf_range(-.32,.32))
	var normal := field.up(p.x,p.y,maxf(1.,size*.36))
	var orientation := Basis(Quaternion(Vector3.UP,normal)) * tilt
	var origin := field.ground(p)
	var high: float = meshes[variant*GROUP].get_aabb().size.y
	origin.y += size * high * rng.randf_range(-.09,.18)
	var luma: float = ALBEDOS[variant]*rng.randf_range(.73,1.1)
	# Loose gravel collects below the headwall. Finish all random draws
	# so the remaining chips and embedded boulders stay where they were.
	if loose and normal.y < .73:return []
	return [Transform3D(orientation.scaled(Vector3.ONE*size),origin),variant,Color(luma*1.015,luma,luma*.98)]


func _loose_gravel(center: Vector2, records: Dictionary) -> void:
	const CELL := 12
	var density: int = [18,49,82,120][_quality]
	var extent: int = [2,3,4,5][_quality]
	var tile := Vector2i((center/CELL).floor())
	var rng := RandomNumberGenerator.new()
	for z in range(tile.y-extent,tile.y+extent+1):
		for x in range(tile.x-extent,tile.x+extent+1):
			var key := Vector2i(x,z)
			var mid := Vector2(key)*CELL
			var b := mid.distance_to(center)
			rng.seed = _seed(key) + 31170843
			var n := int((.68 + abundance.get_noise_2dv(mid))*density)
			if b > 30: n = mini(n,int(n*.32))
			for j in n:
				var pt := mid+Vector2(rng.randf(),rng.randf())*CELL
				var size := rng.randf()
				size = .024 + .324 * pow(size,5.)
				var id := rng.randi_range(0,11)
				var record := _pose(pt,size,id,rng,true)
				if size < b*.0026 or record.is_empty():
					continue
				var detail := 1 if b < 15. and size>.12 and _quality>0 else 0
				var mesh_index := id*GROUP+detail
				if not records.has(mesh_index): records[mesh_index] = []
				records[mesh_index].append(record)


static func _seed(t: Vector2i) -> int:
	return (t.x * 9774337) ^ (t.y * 37017611) ^ 81239019


func _sync(records: Dictionary) -> void:
	for key: int in _fragments.keys():
		_fragments[key].visible = records.has(key)
	for key: int in records:
		if not _fragments.has(key):
			var field_part := MultiMeshInstance3D.new()
			field_part.multimesh = MultiMesh.new()
			field_part.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			field_part.multimesh.use_colors = true
			field_part.multimesh.mesh = meshes[key]
			field_part.material_override = material
			add_child(field_part)
			_fragments[key] = field_part
		var m: MultiMesh = _fragments[key].multimesh
		var samples: Array = records[key]
		if m.instance_count < samples.size():
			m.instance_count = maxi(samples.size(),ceili(samples.size()*1.24))
		m.visible_instance_count = samples.size()
		for index in samples.size():
			m.set_instance_transform(index,samples[index][0])
			m.set_instance_color(index,samples[index][2])
