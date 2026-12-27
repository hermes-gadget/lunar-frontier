extends Node3D
## Outer GPU-displaced survey quadtree, inner shared visual/physical meshes.
## The worker never accesses nodes or mutable world state. Old generations
## remain in place until the replacements can be presented together.
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const Net=preload("res://scripts/frontier/geo/net.gd")
const Meshes=preload("res://scripts/world/terrain.gd")
const TILE:=Bed.TILE
const ROOT:=2048
var _field:Bed
var _material:ShaderMaterial
var _grid:ArrayMesh
var _tiles:Dictionary[Vector3i,MeshInstance3D]={}
var _colliders:Dictionary[Vector2i,StaticBody3D]={}
var _cache:Dictionary[Vector2i,Dictionary]={}
var _tasks:Dictionary[Vector2i,Dictionary]={}
var _upcoming:Dictionary[Vector2i,Dictionary]={}
var _lod:=1.
var _eye:=Vector2.INF
var _anchor:=Vector2.INF
var _keep:Dictionary={}


func prepare(bed:Bed,mat:ShaderMaterial,quality:int)->void:
	_field=bed
	_material=mat
	set_quality(quality)


func set_quality(level:int)->void:
	_lod=[.8,1.03,1.32,1.66][level]
	_grid=Meshes._make_grid([20,32,40,48][level])
	_eye=Vector2.INF
	for key in _tiles:
		if key.y>TILE:_tiles[key].mesh=_grid


func follow(physical:Vector3,viewer:Vector3)->void:
	var eye:=Vector2(viewer.x,viewer.z)
	var anchor:=Vector2(physical.x,physical.z)
	_drain()
	if eye.distance_squared_to(_eye)<10.*10. and anchor.distance_squared_to(_anchor)<9.*9.:return
	_eye=eye
	_anchor=anchor
	_keep.clear()
	for z in range(-8192,8192,ROOT):
		for x in range(-8192,8192,ROOT):
			_pick(Vector3i(x,ROOT,z))
	for k:Vector3i in _tiles.keys():
		if not _keep.has(k):
			_tiles[k].queue_free()
			_tiles.erase(k)
	for k:Vector2i in _colliders.keys():
		if _distance(k,anchor)>67.:
			_colliders[k].queue_free()
			_colliders.erase(k)
	for k:Vector2i in _cache.keys():
		if minf(_distance(k,eye),_distance(k,anchor))>224.:_cache.erase(k)
	for origin in [eye,anchor]:
		var near:=Bed.key(origin.x,origin.y)
		for x in range(-4,5):
			for z in range(-4,5):
				var k:=near+Vector2i(x,z)*TILE
				var d:=_distance(k,anchor)
				if _field.sectors.has(k) and not _cache.has(k):
					_request(k)
					if d<=12.:_publish(k,true)
				if d<=67. and not _colliders.has(k):
					_collision(k)
		if eye==anchor:break


func _distance(k:Vector2i,q:Vector2)->float:
	var delta:=((q-Vector2(k)-Vector2.ONE*16.).abs()-Vector2.ONE*16.).max(Vector2.ZERO)
	return delta.length()


func _pick(k:Vector3i)->void:
	var side:=k.y
	var start:=Vector2(k.x,k.z)
	var end:=start+Vector2.ONE*side
	var d:=minf(_eye.distance_to(_eye.clamp(start,end)),_anchor.distance_to(_anchor.clamp(start,end)))
	if side>TILE and d<maxf(float(side)*_lod,100.):
		var half:=side>>1
		_pick(Vector3i(k.x,half,k.z))
		_pick(Vector3i(k.x+half,half,k.z))
		_pick(Vector3i(k.x,half,k.z+half))
		_pick(Vector3i(k.x+half,half,k.z+half))
		return
	_keep[k]=true
	if _tiles.has(k):return
	var tile:=MeshInstance3D.new()
	var id:=Vector2i(k.x,k.z)
	if side==TILE and _cache.has(id):
		tile.mesh=_cache[id].mesh
	else:
		_standard(tile,k)
	tile.position=Vector3(k.x,0,k.z)
	tile.material_override=_material
	_tiles[k]=tile
	add_child(tile)


var _near:ArrayMesh
func _standard(tile:MeshInstance3D,k:Vector3i)->void:
	if not _near:_near=_flat_grid()
	tile.mesh=_near if k.y==TILE else _grid
	var y:=_field.base(k.x+k.y*.5,k.z+k.y*.5)
	var margin:=float(k.y)*.84+12.
	tile.custom_aabb=AABB(Vector3(0,y-margin,0),Vector3(1.,2.*margin,1.))
	tile.scale=Vector3(k.y,1.,k.y)


# Only coarse tiles need skirts. A skirt hanging below a near tile can cover
# a cave mouth when an edit straddles a chunk border.
static func _flat_grid()->ArrayMesh:
	var vs:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var ids:=PackedInt32Array()
	for j in TILE+1:
		for i in TILE+1:
			var a:=vs.size()
			vs.append(Vector3(i,0,j)/float(TILE))
			ns.append(Vector3.UP)
			if i<TILE and j<TILE:
				ids.append_array(PackedInt32Array([a,a+1,a+33,a+1,a+34,a+33]))
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vs
	arr[Mesh.ARRAY_NORMAL]=ns
	arr[Mesh.ARRAY_INDEX]=ids
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh


func _collision(k:Vector2i)->void:
	var body:=StaticBody3D.new()
	body.collision_layer=1
	var part:=CollisionShape3D.new()
	if _cache.has(k):
		part.shape=_cache[k].shape
		part.position=Vector3(k.x,0,k.y)
	else:
		var heights:=PackedFloat32Array()
		for j in TILE+1:
			for i in TILE+1:
				heights.append(_field.base(k.x+i,k.y+j))
		var shape:=HeightMapShape3D.new()
		shape.map_width=TILE+1
		shape.map_depth=TILE+1
		shape.map_data=heights
		part.shape=shape
		part.position=Vector3(k.x+16,0,k.y+16)
	body.add_child(part)
	if _colliders.has(k):
		var old:=_colliders[k]
		remove_child(old)
		old.queue_free()
	add_child(body)
	_colliders[k]=body


func _request(k:Vector2i)->void:
	if _tasks.has(k):return
	var job:=Net.new(_field,k)
	var task:=WorkerThreadPool.add_task(job.build,false,"Gallery surface")
	_tasks[k]={"id":task,"net":job}


func anticipate(brush:Dictionary)->void:
	# Work ahead during a powered stroke. A prediction has its own immutable
	# list of cuts and never touches the live cache, support or collision.
	for k in Bed.tiles(brush.bounds):
		if _upcoming.has(k):continue
		if not _tiles.has(Vector3i(k.x,TILE,k.y)) and not _colliders.has(k):continue
		var job:=Net.new(_field,k)
		job.ops.append(brush)
		var task:=WorkerThreadPool.add_task(job.build,false,"Roadheader surface")
		_upcoming[k]={"id":task,"net":job,"expires":Time.get_ticks_msec()+15000}


func _finish(job:Dictionary)->void:
	if job.has("id"):
		WorkerThreadPool.wait_for_task_completion(job.id)
		job.erase("id")


func _bake(net:Net)->Dictionary:
	var shape:=ConcavePolygonShape3D.new()
	shape.set_faces(net.faces)
	return {"mesh":net.mesh(),"shape":shape}


func _publish(k:Vector2i,wait:=false)->void:
	var job:=_tasks[k]
	if not wait and job.has("id") and not WorkerThreadPool.is_task_completed(job.id):return
	_finish(job)
	_tasks.erase(k)
	var key:=Vector3i(k.x,TILE,k.y)
	_cache[k]=job.ready if job.has("ready") else _bake(job.net)
	if _tiles.has(key):
		var node:=_tiles[key]
		node.scale=Vector3.ONE
		node.custom_aabb=AABB()
		node.mesh=_cache[k].mesh
	if _colliders.has(k):_collision(k)


func _drain()->void:
	if _tasks.is_empty() and _upcoming.is_empty():return
	for k:Vector2i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[k].id):
			_publish(k)
			return
	# Bake one spare mesh and physics shape per frame. Neither joins the
	# scene until impact. Stop retaining work for paused or cancelled drives.
	if not _upcoming.is_empty():
		var now:=Time.get_ticks_msec()
		for k:Vector2i in _upcoming.keys():
			var job:=_upcoming[k]
			if job.has("id") and not WorkerThreadPool.is_task_completed(job.id):continue
			if now>job.expires:
				_finish(job)
				_upcoming.erase(k)
			elif not job.has("ready"):
				_finish(job)
				job.ready=_bake(job.net)
			else:continue
			return


func changed(keys:Array[Vector2i])->void:
	for k in keys:
		_cache.erase(k)
		if _tasks.has(k):
			_finish(_tasks[k])
			_tasks.erase(k)
		var needed:=_tiles.has(Vector3i(k.x,TILE,k.y)) or _colliders.has(k)
		if _upcoming.has(k):
			var predicted:=_upcoming[k]
			_upcoming.erase(k)
			# A hand edit or a second drive can win this tile. Only publish
			# the exact ordered CSG committed by the main thread.
			if needed and predicted.net.ops==_field.sectors[k]:_tasks[k]=predicted
			else:_finish(predicted)
		if needed:_request(k)
	for k in keys:
		if _tasks.has(k):_publish(k,true)


func _exit_tree()->void:
	for task:Dictionary in _tasks.values():_finish(task)
	for task:Dictionary in _upcoming.values():_finish(task)
	_tasks.clear()
	_upcoming.clear()
