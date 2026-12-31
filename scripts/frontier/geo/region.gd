extends Node3D
## Public 2.0 terrain API. Keep gameplay queries live offscreen. The render
## view and the physical observer can move independently for relay building.
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const Survey=preload("res://scripts/frontier/geo/survey.gd")
const Surface=preload("res://scripts/frontier/geo/stream.gd")
const Outcrops=preload("res://scripts/frontier/geo/outcrops.gd")
const GalleryArt=preload("res://scripts/frontier/geo/cavern_art.gd")
const SPAWNS=Survey.SPAWNS
const LIMIT=Bed.LIMIT
const SAFE_LIMIT=LIMIT-8
var bed:=Bed.new()
var survey:=Survey.new()
var material:=ShaderMaterial.new()
var rock_material:=ShaderMaterial.new()
var deposits:Array[Dictionary]=[]
var caves:Array[Dictionary]=[]
var spawn:=Vector3.ZERO
var world_seed:=0
var district:=0
var revision:int:
	get:return bed.revision
const Span:=preload("res://scripts/world/polar_span.gd")
var _ranges:Span
var _surface:Surface
var _geology:Outcrops
var _galleries:GalleryArt
var _cleared:Dictionary[Vector3i,bool]={}
var _quality:=2
var _debris:=2
var _configured:=false


func configure(seed_value:int,entry:int=0,saved:Dictionary={}) -> void:
	world_seed=int(saved.get("seed",seed_value))
	district=clampi(int(saved.get("district",entry)),0,SPAWNS.size()-1)
	_cleared.clear()
	for id in saved.get("cleared_rocks",[]):
		if id is Vector3i:_cleared[id]=true
	bed.load_survey()
	survey.generate(bed,world_seed,saved.get("taken",{}),saved.get("graded",not saved.has("version")))
	deposits=survey.deposits
	caves=survey.caves
	spawn=survey.landings[district]
	for record:Dictionary in saved.get("edits",[]):
		if record.get("mode") in Bed.CUT_TYPES and record.get("pos") is Vector3:
			bed.add(Bed.prepare(record))
	if not bed.edits.is_empty():survey.settle()
	material.shader=preload("res://shaders/frontier_geo.gdshader")
	rock_material.shader=preload("res://shaders/frontier_geo_clast.gdshader")
	for m:ShaderMaterial in [material,rock_material]:
		m.set_shader_parameter("relief",bed.relief)
		m.set_shader_parameter("drift",bed.detail)
		m.set_shader_parameter("grain",preload("res://assets/terrain/fines.png"))
	material.set_shader_parameter("breccia",preload("res://assets/terrain/breccia.png"))
	material.set_shader_parameter("deposit",preload("res://assets/terrain/ejecta.png"))
	material.set_shader_parameter("surface_detail",_quality)
	rock_material.set_shader_parameter("dust",preload("res://assets/terrain/ejecta.png"))
	rock_material.set_shader_parameter("breccia",preload("res://assets/terrain/breccia.png"))
	rock_material.set_shader_parameter("surface_detail",_debris)
	_configured=true
	if is_inside_tree():_setup()


func _ready()->void:
	if _configured:_setup()


func _setup()->void:
	_surface=Surface.new()
	_surface.prepare(bed,material,_quality)
	add_child(_surface)
	_ranges=Span.new()
	_ranges.setup(bed.relief,_quality)
	add_child(_ranges)
	_geology=Outcrops.new()
	_geology.prepare(bed,survey,rock_material,_debris,_cleared)
	add_child(_geology)
	_galleries=GalleryArt.new()
	_galleries.prepare(bed,survey,_quality)
	add_child(_galleries)


func snapshot()->Dictionary:
	return {"version":1,"graded":survey.regional,"seed":world_seed,"district":district,"taken":survey.taken.duplicate(),
		"edits":bed.edits.duplicate(true),"cleared_rocks":_cleared.keys()}


func target_rock(eye:Vector3,ray:Vector3,operator:RID=RID(),reach:float=18.)->Dictionary:
	if not _geology:return {}
	return _geology.target_rock(eye,ray,operator,reach)

func driving_hazard(at:Vector3,heading:Vector3,speed:float,turn:float)->Vector3:
	# Ignore surface rocks when driving beneath an intact roof.
	if not _geology:return Vector3(-1.,0.,0.)
	if bed.top(at.x,at.z)>at.y+3.:
		_geology.road_contact={}
		return Vector3(-1.,0.,0.)
	return _geology.driving_hazard(at,heading,speed,turn)


func driving_contact()->Dictionary:
	# Read the footprint selected by the most recent driving_hazard call.
	return _geology.road_contact if _geology else {}

func clear_rock(id:Vector3i)->bool:
	return _geology!=null and _geology.clear_rock(id)


func supported_rock(shape:CollisionShape3D)->Dictionary:
	if not _geology or not is_instance_valid(shape) or not shape.is_inside_tree():return {}
	return _geology.describe_rock(shape,shape.global_position+Vector3.UP*.45)


func spall_mesh()->Mesh:
	return _geology.spall_mesh() if _geology else null

func settle_foundations(bounds:Array[AABB])->void:
	if _geology and not bounds.is_empty():_geology.settle_foundations(bounds)
	if _galleries and not bounds.is_empty():_galleries.protect(bounds)


func follow(physical:Vector3,view:Vector3=Vector3.INF,mast:=Vector3.INF)->void:
	if _surface==null:return
	if not view.is_finite():view=physical
	_surface.follow(physical,view,mast)
	_geology.follow(physical,view)
	_galleries.follow(view)


func set_quality(level:int,debris:=-1)->void:
	# A preset supplies one value. Custom graphics keep the terrain and
	# rock batches independent, including before the first tile is built.
	var relief:=clampi(level,0,3)
	var stones:=relief if debris<0 else clampi(debris,0,3)
	if _quality!=relief:
		_quality=relief
		if _configured:material.set_shader_parameter("surface_detail",_quality)
		if _surface:
			_surface.set_quality(_quality)
			_ranges.set_detail(_quality)
		if _galleries:_galleries.set_quality(_quality)
	if _debris!=stones:
		_debris=stones
		if _configured:rock_material.set_shader_parameter("surface_detail",_debris)
		if _geology:_geology.set_quality(_debris)


func illuminate(sun:Vector3,scale_factor:float=1.)->void:
	if _surface:_ranges.illuminate(sun)
	for m:ShaderMaterial in [material,rock_material]:
		m.set_shader_parameter("sun_vector",sun*scale_factor)


func height(x:float,z:float)->float:return bed.top(x,z)
func height_at(p:Vector2)->float:return bed.top(p.x,p.y)
func ground(p:Vector2)->Vector3:return Vector3(p.x,height_at(p),p.y)
func floor_at(p:Vector3)->float:return bed.below(p)
func solid(p:Vector3)->bool:return bed.solid(p)
func texture()->Texture2D:return bed.relief


func up(x:float,z:float,step:=1.)->Vector3:
	return Vector3(height(x-step,z)-height(x+step,z),step*2.,height(x,z-step)-height(x,z+step)).normalized()


func covers_ray(start:Vector3,end:Vector3,interval:=4.)->bool:
	var length:=start.distance_to(end)
	var direction:=start.direction_to(end)
	var t:=.3
	while t<length-.12:
		var p:=start+direction*t
		if absf(p.x)>LIMIT or absf(p.z)>LIMIT:break
		if solid(p):return true
		t+=minf(maxf(interval,.15),.32 if bed.sectors.has(Bed.key(p.x,p.z)) else maxf(.4,t*.12))
	return false


func sun_visible(origin:Vector3,direction:Vector3)->bool:
	return bed.sun_visible(origin,direction)


# Creation is the world's responsibility. Keep the finite ration inventory
# out of terrain snapshots so reloading or digging cannot refill a case.
func rescue_sites()->Array[Vector3]:
	var sites:Array[Vector3]=[]
	for point in survey.rescue_sites:
		sites.append(ground(Vector2(point.x,point.z)))
	return sites


func nearest(item:String,source:Vector3,count:int=3,kind:String="",exclude:Dictionary={})->Array:
	var results:=[]
	for d in deposits:
		if d.amount==0 or (item!="" and d.item!=item) or (kind!="" and d.kind!=kind) or d.id in exclude:continue
		var dist:=source.distance_squared_to(d.pos)
		var j:=0
		while j<results.size() and source.distance_squared_to(results[j].pos)<=dist:j+=1
		if j>=count:continue
		results.insert(j,d)
		if results.size()>count:results.pop_back()
	return results


func take(id:String,amount:int=1)->int:
	if amount<=0 or not survey.catalog.has(id):return 0
	var d:=survey.catalog[id]
	if d.kind=="frost":return 0
	if d.amount<0:return amount
	var n:=mini(amount,d.amount)
	d.amount-=n
	survey.taken[id]=int(survey.taken.get(id,0))+n
	if _geology and d.amount==0:_geology.invalidate()
	return n


func preview(op:Dictionary,protect:Array=[],check_fill:=Callable(),check_cut:=Callable())->Dictionary:
	return bed.preview(op,protect,check_fill,check_cut)


func stage_stroke(op:Dictionary)->void:
	if _surface:_surface.anticipate(Bed.prepare(op))


func edit(op:Dictionary,protect:Array=[])->Dictionary:
	var quote:=preview(op,protect)
	if not quote.ok:return quote
	var brush:=Bed.prepare(op)
	bed.add(brush)
	survey.settle()
	var tiles:=Bed.tiles(brush.bounds)
	if _surface:_surface.changed(tiles)
	if _geology:_geology.invalidate(tiles)
	return quote


func highlight(contact:Dictionary,gain:float)->void:
	if not _geology:return
	if gain<=0. or contact.is_empty():
		_geology.highlight(Vector4.ZERO,0.)
		return
	var pos:Vector3=contact.pos
	var radius:=4.3 if contact.kind=="seam" else (2.75 if contact.kind=="frost" else 1.45)
	_geology.highlight(Vector4(pos.x,pos.y,pos.z,radius),gain)
