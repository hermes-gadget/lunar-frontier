extends Node3D
## Draw physical boulders and fine scree in the local neighbourhood. Resource
## clusters have stable silhouettes, scale and hues independent of LOD.
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const Survey=preload("res://scripts/frontier/geo/survey.gd")
const Clasts=preload("res://scripts/world/geology.gd")
const Specimen=preload("res://scripts/frontier/geo/specimen.gd")
const DEPOSIT_SHADER=preload("res://shaders/frontier_outcrop.gdshader")
# Local ore fraction on host rock, metal fraction and surface roughness are
# separate from the survey label. Colours are the fresh fractures, not the matrix.
const TONES={
	"ore":Color(.37,.14,.059),"basalt":Color(.062,.071,.089),"silica":Color(.64,.652,.559),
	"ice":Color(.42,.735,.924),"ilmenite":Color(.245,.117,.155),"sulphur":Color(.692,.531,.081),
	"nickel":Color(.243,.375,.221),"zircon":Color(.364,.481,.765),"crystal":Color(.096,.73,.915),
	"inclusion":Color(.843,.301,.052)}
const PHASE={
	"ore":Vector3(.52,.51,.49),"basalt":Vector3(.17,.84,.71),"silica":Vector3(.04,.35,.68),
	"ice":Vector3(.0,.25,.79),"ilmenite":Vector3(.68,.42,.64),"sulphur":Vector3(.12,.61,.54),
	"nickel":Vector3(.74,.38,.62),"zircon":Vector3(.16,.36,.53),"crystal":Vector3(.035,.23,.78),
	"inclusion":Vector3(.58,.4,.65)}
var _bed:Bed
var _map:Survey
var _rocks:Array[Mesh]=[]
var _hulls:Array[Shape3D]=[]
var _material:ShaderMaterial
var _groups:Dictionary[int,MultiMeshInstance3D]={}
var _zones:Dictionary={}
var _reserves:Dictionary={}
var _physical:Dictionary[Vector2i,StaticBody3D]={}
var _last:=Vector2.INF
var _old_eye:=Vector2.INF
var _level:=2
var _finder:Dictionary[String,Node3D]={}
var _specimen:=Specimen.new()
var _mineral:=ShaderMaterial.new()
var _sun:=Vector3.INF
var _range:=-2.


func prepare(bed:Bed,atlas:Survey,mat:ShaderMaterial,quality:int)->void:
	_bed=bed
	_map=atlas
	_material=mat
	_level=quality
	for d in _map.deposits:
		var q:=Vector2(d.pos.x,d.pos.z)
		for i in [-8.,8.]:
			for j in [-8.,8.]:
				_reserves.get_or_add(Bed.key(q.x+i,q.y+j),[]).append(q)
	var set_root:=Clasts.ROCK_SET.instantiate()
	for label:String in Clasts.NAMES:
		for detail in range(2,6):
			var part:MeshInstance3D=set_root.find_child("%s_%d"%[label,detail],true,false)
			_rocks.append(part.mesh)
			if detail==2:_hulls.append(part.mesh.create_convex_shape(true,false))
	set_root.free()
	_mineral.shader=DEPOSIT_SHADER
	for key:String in ["relief","drift","grain"]:
		_mineral.set_shader_parameter(key,mat.get_shader_parameter(key))
	_mineral.set_shader_parameter("ejecta",mat.get_shader_parameter("dust"))
	_mineral.set_shader_parameter("breccia",preload("res://assets/terrain/breccia.png"))


func set_quality(level:int)->void:
	_level=level
	invalidate()


func invalidate()->void:
	_zones.clear()
	for body:StaticBody3D in _physical.values():
		remove_child(body)
		body.queue_free()
	_physical.clear()
	_last=Vector2.INF


func _pose(p:Vector2,width:float,style:int,rng:RandomNumberGenerator,colour:Color)->Array:
	var y:=_bed.base(p.x,p.y)
	var turn:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis(Vector3.RIGHT,rng.randf_range(-.35,.35))
	var origin:=Vector3(p.x,y,p.y)
	return [Transform3D(turn.scaled(Vector3.ONE*width),origin),style,colour]


func _populate(k:Vector2i)->Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=Clasts._seed(k)
	var result:=[]
	var count:=rng.randi_range(0,5)
	for j in count:
		var p:=Vector2(k)+Vector2(rng.randf(),rng.randf())*32.
		var w:=.51+pow(rng.randf(),3.)*3.8
		var style:=rng.randi_range(0,11)
		var luma:float=Clasts.ALBEDOS[style]*rng.randf_range(.75,1.16)
		var record:=_pose(p,w,style,rng,Color(luma*1.03,luma,luma*.97))
		var safe:=true
		for home in _map.landings:
			if p.distance_squared_to(Vector2(home.x,home.z))<17.*17.:safe=false
		if not safe or _bed.sectors.has(k):continue
		for q:Vector2 in _reserves.get(k,[]):
			if p.distance_squared_to(q)<pow(w+3.,2.):safe=false
		if safe:result.append(record)
	return result


func _solids(k:Vector2i,records:Array)->void:
	if _physical.has(k) or records.is_empty():return
	var body:=StaticBody3D.new()
	body.collision_layer=1
	for row:Array in records:
		var piece:=CollisionShape3D.new()
		piece.shape=_hulls[row[1]]
		piece.transform=row[0]
		body.add_child(piece)
	add_child(body)
	_physical[k]=body


func _scatter(q:Vector2,sets:Dictionary)->void:
	var center:=Bed.key(q.x,q.y)
	var rng:=RandomNumberGenerator.new()
	var amount:int=[53,108,180,262][_level]
	for i in range(-1,2):
		for j in range(-1,2):
			var k:=center+Vector2i(i,j)*32
			rng.seed=Clasts._seed(k)+3348719
			for m in amount:
				var p:=Vector2(k)+Vector2(rng.randf(),rng.randf())*32.
				var width:=.035+pow(rng.randf(),4.)*.32
				var style:=rng.randi_range(0,11)
				var luma:float=Clasts.ALBEDOS[style]
				var r:=_pose(p,width,style,rng,Color(luma,luma,luma*.96))
				if width<p.distance_to(q)*.002 or _bed.sectors.has(k):continue
				sets.get_or_add(style*4,[]).append(r)


func _instrument(d:Dictionary)->void:
	if _finder.has(d.id):
		_finder[d.id].position=d.pos
		return
	var station:=_specimen.field_case(d.item=="instrument")
	station.position=d.pos
	station.rotation=Vector3(-.14,float(d.id.hash()%30)*.15,.12)
	add_child(station)
	_finder[d.id]=station


# Separate seed stream. Chipped edges and debris must never change the
# number, shape, or location of the principal ore blocks on a saved site.
func _chips(sets:Dictionary,d:Dictionary,phase:Color)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=d.id.hash()+671257
	var large:bool=d.kind=="seam"
	var quartz:bool=d.item in ["ice","crystal","silica","zircon"]
	var count:=52 if large else 13
	for i in count:
		var angle:=rng.randf_range(0.,TAU)
		var radius:=rng.randf_range(.2,3.55 if large else .88)
		var point:Vector3=d.pos+Vector3.RIGHT.rotated(Vector3.UP,angle)*radius
		point.y=_bed.below(point+Vector3.UP*1.2)
		if absf(d.pos.y-point.y)>1.18:continue
		var size:=rng.randf_range(.074,.253)
		var shape:=Vector3(1.,rng.randf_range(.44,.9),.69)*size
		var style:=rng.randi_range(0,11)
		if quartz and i%3==0:
			style=6
			shape*=Vector3(.56,1.83,.72)
		var spin:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis(Vector3.RIGHT,rng.randf_range(-.71,.71))
		var tint:Color=TONES[d.item]*rng.randf_range(.64,1.13)
		tint.a=1.
		var fabric:=phase
		fabric.b=clampf(fabric.b+rng.randf_range(-.5,.17),0.,1.)
		sets.get_or_add(_rocks.size()+style*4,[]).append([Transform3D(spin*Basis.from_scale(shape),point),style,tint,fabric])


func _ore(q:Vector2,sets:Dictionary,known:Dictionary)->void:
	for d in _map.deposits:
		if d.amount==0:continue
		var at:Vector3=d.pos
		var dist:=q.distance_to(Vector2(at.x,at.z))
		if dist>286.:continue
		if d.item in ["instrument","log"]:
			known[d.id]=true
			_instrument(d)
			continue
		var rng:=RandomNumberGenerator.new()
		rng.seed=d.id.hash()
		var seam:bool=d.kind=="seam"
		var ore:Vector3=PHASE[d.item]
		var fabric:=Color(ore.x,ore.y,ore.z,float(posmod(d.id.hash(),313))/313.)
		if dist<60.:_chips(sets,d,fabric)
		for n in (26 if seam else 7):
			var offset:=Vector3(rng.randf_range(-1.,1.),0,rng.randf_range(-1.,1.))*(2.8 if seam else .6)
			if n==0:offset=Vector3.ZERO
			var point:=at+offset
			point.y=_bed.below(point+Vector3.UP*.8)
			var size:=rng.randf_range(.28,.65)*(1.88 if seam else 1.)
			if n==0:size=1.47 if seam else 1.05
			var scale3:=Vector3(1.,rng.randf_range(.57,1.31),1.)*size
			var style:=rng.randi_range(0,11)
			if d.item in ["crystal","silica","ice","inclusion"]:
				scale3*=Vector3(.47,1.38,.52)
				style=6 if n%2==0 else 3
			var turn:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis(Vector3.FORWARD,rng.randf_range(-.36,.36))
			var color:Color=TONES[d.item]*rng.randf_range(.73,1.14)
			color.a=1.
			var detail:=maxi(_level,1) if dist<36. else 0
			var mix:=fabric
			mix.b=clampf(mix.b+(.11 if n==0 else rng_variation(n,d.id)),.05,.94)
			var k:=_rocks.size()+style*4+detail
			sets.get_or_add(k,[]).append([Transform3D(turn*Basis.from_scale(scale3),point),style,color,mix])


static func rng_variation(index:int,key:String)->float:
	return posmod(hash(key+str(index)),100)/200.-.31


func follow(physical:Vector3,viewer:Vector3)->void:
	var daylight:Variant=_material.get_shader_parameter("sun_vector")
	var reach:Variant=_material.get_shader_parameter("cascade_range")
	if daylight is Vector3 and daylight!=_sun:
		_sun=daylight
		_mineral.set_shader_parameter("sun_vector",_sun)
	if reach is float and reach!=_range:
		_range=reach
		_mineral.set_shader_parameter("cascade_range",reach)
	var anchor:=Vector2(physical.x,physical.z)
	var eye:=Vector2(viewer.x,viewer.z)
	if _last.distance_squared_to(anchor)<64. and _old_eye.distance_squared_to(eye)<64.:return
	_last=anchor
	_old_eye=eye
	var sets:={}
	var keep:={}
	var known:={}
	var radius:int=[4,6,8,11][_level]
	for center:Vector2 in [anchor,eye]:
		var origin:=Bed.key(center.x,center.y)
		for j in range(-radius,radius+1):
			for i in range(-radius,radius+1):
				var k:=origin+Vector2i(i,j)*32
				if keep.has(k):continue
				var mid:=Vector2(k)+Vector2.ONE*16.
				var d:=mid.distance_to(center)
				if d>radius*32.:continue
				keep[k]=true
				if not _zones.has(k):_zones[k]=_populate(k)
				var records:Array=_zones[k]
				if mid.distance_to(anchor)<90.:_solids(k,records)
				var detail:=mini(_level,3 if d<58. else (2 if d<91. else (1 if d<130. else 0)))
				for row:Array in records:sets.get_or_add(row[1]*4+detail,[]).append(row)
		if anchor.distance_squared_to(eye)<100.:break
	for k:Vector2i in _zones.keys():
		if not keep.has(k):_zones.erase(k)
	for k:Vector2i in _physical.keys():
		if (Vector2(k)+Vector2.ONE*16.).distance_to(anchor)>=90.:
			_physical[k].queue_free()
			_physical.erase(k)
	_scatter(eye,sets)
	_ore(eye,sets,known)
	for key:String in _finder.keys():
		if not known.has(key):
			_finder[key].queue_free()
			_finder.erase(key)
	for key:int in _groups:_groups[key].visible=sets.has(key)
	for idx:int in sets:
		if not _groups.has(idx):
			var node:=MultiMeshInstance3D.new()
			node.multimesh=MultiMesh.new()
			node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			node.multimesh.use_colors=true
			var ore:=idx>=_rocks.size()
			node.multimesh.use_custom_data=ore
			node.multimesh.mesh=_rocks[idx%_rocks.size()]
			node.material_override=_mineral if ore else _material
			add_child(node)
			_groups[idx]=node
		var batch:=_groups[idx].multimesh
		var rows:Array=sets[idx]
		if batch.instance_count<rows.size():batch.instance_count=rows.size()+8
		batch.visible_instance_count=rows.size()
		for i in rows.size():
			batch.set_instance_transform(i,rows[i][0])
			batch.set_instance_color(i,rows[i][2])
			if batch.use_custom_data:batch.set_instance_custom_data(i,rows[i][3])
