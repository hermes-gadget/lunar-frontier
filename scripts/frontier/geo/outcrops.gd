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
	"frost":Color(.62,.826,.912),
	"ore":Color(.37,.14,.059),"basalt":Color(.062,.071,.089),"silica":Color(.64,.652,.559),
	"ice":Color(.42,.735,.924),"ilmenite":Color(.245,.117,.155),"sulphur":Color(.692,.531,.081),
	"nickel":Color(.243,.375,.221),"zircon":Color(.364,.481,.765),"crystal":Color(.096,.73,.915),
	"inclusion":Color(.843,.301,.052)}
const PHASE={
	"frost":Vector3(.018,.18,.705),
	"ore":Vector3(.52,.51,.49),"basalt":Vector3(.17,.84,.71),"silica":Vector3(.04,.35,.68),
	"ice":Vector3(.0,.25,.79),"ilmenite":Vector3(.68,.42,.64),"sulphur":Vector3(.12,.61,.54),
	"nickel":Vector3(.74,.38,.62),"zircon":Vector3(.16,.36,.53),"crystal":Vector3(.035,.23,.78),
	"inclusion":Vector3(.58,.4,.65)}
const TRACK_EDGE:=1.84
const TYRE_INNER:=1.30
const SKIRT:=1.24
const BYPASS_PAD:=.38
const GRAVEL_RANGE:=[24.,32.,39.,46.]
const REFRESH:=8.
const SPRAY_CELL:=8
const SPRAY_REACH:=11.
var road_contact:Dictionary={}
var _bed:Bed
var _map:Survey
var _rocks:Array[Mesh]=[]
var _hulls:Array[Shape3D]=[]
var _material:ShaderMaterial
var _groups:Dictionary[int,MultiMeshInstance3D]={}
var _resident:Dictionary[int,Array]={}
var _shadow_revision:=0
var _zones:Dictionary={}
var _gravel:Dictionary[Vector2i,Array]={}
var _spray:Dictionary[Vector2i,Array]={}
var _reserves:Dictionary={}
var _cleared:Dictionary[Vector3i,bool]={}
var _physical:Dictionary[Vector2i,StaticBody3D]={}
var _last:=Vector2.INF
var _old_eye:=Vector2.INF
var _level:=2
var _finder:Dictionary[String,Node3D]={}
var _specimen:=Specimen.new()
var _last_target:=Vector4.ZERO
var _last_gain:=0.
var _mineral:=ShaderMaterial.new()
var _strata:ShaderMaterial
static var _shadow:ImageTexture
var _contacts:Array[Decal]=[]
var _sun:=Vector3.INF
var _range:=-2.


func prepare(bed:Bed,atlas:Survey,mat:ShaderMaterial,quality:int,cleared:Dictionary[Vector3i,bool]={})->void:
	_bed=bed
	_map=atlas
	_cleared=cleared
	_material=mat
	_level=quality
	for d in _map.deposits:_reserve(d.pos)
	for pos in _map.rescue_sites:_reserve(pos)
	var set_root:=Clasts.ROCK_SET.instantiate()
	for label:String in Clasts.NAMES:
		for detail in range(2,6):
			var part:MeshInstance3D=set_root.find_child("%s_%d"%[label,detail],true,false)
			_rocks.append(part.mesh)
			if detail==2:_hulls.append(part.mesh.create_convex_shape(true,false))
	set_root.free()
	_strata=Specimen.finish(mat)
	_mineral.shader=DEPOSIT_SHADER
	for key:String in ["relief","drift","grain"]:
		_mineral.set_shader_parameter(key,mat.get_shader_parameter(key))
	_mineral.set_shader_parameter("ejecta",mat.get_shader_parameter("dust"))
	_mineral.set_shader_parameter("breccia",preload("res://assets/terrain/breccia.png"))


func _reserve(pos:Vector3)->void:
	var q:=Vector2(pos.x,pos.z)
	for i in [-8.,8.]:
		for j in [-8.,8.]:
			_reserves.get_or_add(Bed.key(q.x+i,q.y+j),[]).append(q)


func set_quality(level:int)->void:
	if _level!=level:
		for obj:Node3D in _finder.values():obj.queue_free()
		_finder.clear()
		_gravel.clear()
		_spray.clear()
	_level=level
	invalidate()


func _drop_body(k:Vector2i)->void:
	if not _physical.has(k):return
	var body:=_physical[k]
	_physical.erase(k)
	remove_child(body)
	body.queue_free()


func invalidate(tiles:Array[Vector2i]=[])->void:
	road_contact={}
	for k in tiles:
		_zones.erase(k)
		_gravel.erase(k)
		_drop_body(k)
	if not tiles.is_empty():
		for cell:Vector2i in _spray.keys():
			if Bed.key(cell.x,cell.y) in tiles:_spray.erase(cell)
	if not _last.is_finite():return
	var old:=_last
	_last=Vector2.INF
	# Rebuild the batches even when the operator is standing still.
	follow(Vector3(old.x,0.,old.y),Vector3(_old_eye.x,0.,_old_eye.y))


func spall_mesh()->Mesh:
	return _rocks[9*4]


func _cross_section(row:Array,port:Vector3,lateral:float)->PackedVector2Array:
	# The mesh bounds contain empty corners. Project the same convex hull
	# used for driving onto a plane through the wheels, in metres.
	var axes:Basis=row[0].basis
	var hull:ConvexPolygonShape3D=_hulls[row[1]]
	var section:=PackedVector2Array()
	for local in hull.points:
		var delta:=axes*local
		section.append(Vector2(lateral+delta.dot(port),delta.y))
	return Geometry2D.convex_hull(section)


static func _peak(section:PackedVector2Array,lo:float,hi:float)->float:
	var peak:=0.
	for i in range(1,section.size()):
		var a:=section[i-1]
		var b:=section[i]
		if a.x>=lo and a.x<=hi:peak=maxf(peak,a.y)
		if (a.x-lo)*(b.x-lo)<0.:peak=maxf(peak,lerpf(a.y,b.y,inverse_lerp(a.x,b.x,lo)))
		if (a.x-hi)*(b.x-hi)<0.:peak=maxf(peak,lerpf(a.y,b.y,inverse_lerp(a.x,b.x,hi)))
	return peak


func _track_height(row:Array,port:Vector3,lateral:float)->float:
	return _peak(_cross_section(row,port,lateral),-TRACK_EDGE,TRACK_EDGE)


func _bypass(point:Vector3,forward:Vector3,port:Vector3,ignore:Vector3i)->Vector3:
	# A local clearance hint only. Decline a side squeezed by an adjacent
	# boulder, severe crossfall, cliff edge or open shaft.
	var centre:=Bed.key(point.x,point.z)
	for i in range(-1,2):
		for j in range(-1,2):
			for row:Array in _zones.get(centre+Vector2i(i,j)*Bed.TILE,[]):
				if row[3]==ignore:continue
				var d:Vector3=row[0].origin-point
				if absf(d.dot(forward))>7. or absf(d.dot(port))>5.:continue
				if _track_height(row,port,d.dot(port))>.29:return Vector3.INF
	point.y=_bed.top(point.x,point.z)
	for t:float in [-3.4,0.,3.4]:
		var across:=point+forward*t
		var a:=across+port*1.545
		var b:=across-port*1.545
		var h1:=_bed.top(a.x,a.z)
		var h2:=_bed.top(b.x,b.z)
		if absf(h1-h2)>1.24 or maxf(absf(h1-point.y),absf(h2-point.y))>1.72:return Vector3.INF
	return point


func _readout(row:Array,at:Vector3,heading:Vector3,port:Vector3,lateral:float,
		section:PackedVector2Array,rise:float)->Dictionary:
	var pose:Transform3D=row[0]
	var hull:ConvexPolygonShape3D=_hulls[row[1]]
	var summit:=Vector3(0.,-INF,0.)
	var limits:=Vector2(INF,-INF)
	var approach:=INF
	for local in hull.points:
		var p:=pose*local
		if p.y>summit.y:summit=p
		var x:=(p-at).dot(port)
		limits.x=minf(limits.x,x)
		limits.y=maxf(limits.y,x)
		if p.y>=pose.origin.y+.2 and absf(x)<TRACK_EDGE+.15:
			approach=minf(approach,(p-at).dot(heading))
	if not is_finite(approach):approach=(pose.origin-at).dot(heading)
	var middle:=pose.origin-port*lateral
	var shift:=0.
	var gap:=Vector3.INF
	var left:=limits.y+TRACK_EDGE+BYPASS_PAD
	var right:=limits.x-TRACK_EDGE-BYPASS_PAD
	# Positive cross-track values mean port, looking along the motion.
	# Keep a near-tie steady while a wheel rides over uneven ground.
	var prefer_left:=absf(left)<absf(right)
	if absf(left+right)<.45 and road_contact.get("id")==row[3] and road_contact.port.dot(port)>.9:
		prefer_left=road_contact.shift>0.
	var turn_only:=_peak(section,-TRACK_EDGE,TRACK_EDGE)<.30
	for offset:float in ([left,right] if prefer_left else [right,left]):
		# A stone in a possible turn but clear of the straight line is
		# a reason to ease steering, never an invitation to turn into it.
		if turn_only:break
		if absf(offset)>6.:continue
		var crossing:=_bypass(middle+port*offset,heading,port,row[3])
		if not crossing.is_finite() or absf(crossing.y-pose.origin.y)>2.25:continue
		gap=crossing
		shift=offset
		break
	var wheels:=Vector2(_peak(section,TYRE_INNER,TRACK_EDGE),_peak(section,-TRACK_EDGE,-TYRE_INNER))
	var keel:=_peak(section,-SKIRT,SKIRT)
	return {"id":row[3],"point":summit,"span":limits,"port":port,"heading":heading,
			"gap":gap,"shift":shift,"nose":maxf(0.,approach-2.46),"rise":rise,
			"wheels":wheels,"keel":keel,"turn_only":turn_only}


func driving_hazard(at:Vector3,heading:Vector3,speed:float,yaw_rate:float)->Vector3:
	# Keep the public braking sample compact. The driver display shares the
	# accepted hull, not the nearest screen-space rock or a different LOD.
	var nearest:=Vector3(-1.,0.,0.)
	var shoulder:=nearest
	var chosen:Array=[]
	var profile:=PackedVector2Array()
	var rise:=0.
	var reach:=clampf(speed*speed/2.45+speed*.6+10.,16.,74.)
	var port:=Vector3.UP.cross(heading)
	for tile in _physical:
		for row in _zones.get(tile,[]):
			var pose:Transform3D=row[0]
			var delta:=pose.origin-at
			var along:=delta.dot(heading)
			if along<.1 or along>reach+4.:continue
			var lateral:=delta.dot(port)
			if absf(lateral)>18. or absf(delta.y)>3.+along*.65:continue
			var seconds:=minf(along/maxf(1.,speed),2.75)
			var offset:=clampf(.5*yaw_rate*speed*seconds*seconds,-10.,10.)
			var miss:=absf(lateral-clampf(lateral,minf(0.,offset),maxf(0.,offset)))
			if miss>6.:continue
			var box:AABB=pose*_rocks[row[1]*4].get_aabb()
			if box.end.y-pose.origin.y<.30:continue
			var radius:=.5*maxf(box.size.x,box.size.z)
			if miss>radius+1.95:continue
			var range_m:=maxf(0.,along-radius)
			if nearest.x>=0. and range_m>=nearest.x:continue
			# Retain the turn envelope for initial braking. At close range
			# require the hull to actually reach a tyre or the belly pan.
			var section:=_cross_section(row,port,lateral)
			var sweep:=offset if range_m>=14. else 0.
			var contact:=_peak(section,-TRACK_EDGE+minf(0.,sweep),TRACK_EDGE+maxf(0.,sweep))
			if contact<.30:
				if shoulder.x<0. or range_m<shoulder.x:
					shoulder=Vector3(range_m,delta.y,0. if range_m<14. else box.end.y-pose.origin.y)
				continue
			chosen=row
			profile=section
			rise=contact
			nearest=Vector3(range_m,delta.y,contact if range_m<14. else box.end.y-pose.origin.y)
	if not chosen.is_empty():
		var lateral:float=(chosen[0].origin-at).dot(port)
		road_contact=_readout(chosen,at,heading,port,lateral,profile,rise)
		road_contact.make_read_only()
	else:road_contact={}
	return nearest if nearest.x>=0. else shoulder


func settle_foundations(bounds:Array[AABB])->void:
	# Paid structural pieces break up loose stones in their footprint.
	# Use a fixed mesh LOD so a quality change never blocks a doorway.
	var tiles:={}
	var dirty:Array[Vector2i]=[]
	for box in bounds:
		var lo:=Bed.key(box.position.x-6.,box.position.z-6.)
		var hi:=Bed.key(box.end.x+6.,box.end.z+6.)
		for x in range(lo.x,hi.x+1,32):
			for z in range(lo.y,hi.y+1,32):
				tiles.get_or_add(Vector2i(x,z),[]).append(box)
	for k:Vector2i in tiles:
		var records:Array=_zones[k] if _zones.has(k) else _populate(k)
		for row in records:
			var hull:AABB=row[0]*_rocks[row[1]*4].get_aabb()
			for box:AABB in tiles[k]:
				if not hull.intersects(box):continue
				_cleared[row[3]]=true
				if _zones.has(k) and k not in dirty:dirty.append(k)
				break
	if dirty:invalidate(dirty)

func target_rock(eye:Vector3,ray:Vector3,operator:RID,reach:float)->Dictionary:
	if not eye.is_finite() or not ray.is_finite() or ray.is_zero_approx() or not is_finite(reach) or reach<=0.:return {}
	# Terrain and equipment are on layer 1. A parked Kestrel on layer 4
	# also shields whatever is behind its chassis.
	var query:=PhysicsRayQueryParameters3D.create(eye,eye+ray.normalized()*reach,1|4)
	if operator.is_valid():query.exclude=[operator]
	query.hit_from_inside=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():return {}
	var body:=hit.collider as StaticBody3D
	if not body or body.get_parent()!=self:return {}
	var shape:=body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
	return describe_rock(shape,hit.position)


func describe_rock(shape:CollisionShape3D,position:Vector3)->Dictionary:
	if not is_instance_valid(shape) or not shape.is_inside_tree() or not shape.has_meta(&"clast"):return {}
	if shape.get_parent().get_parent()!=self or _cleared.has(shape.get_meta(&"clast")):return {}
	var width:=shape.transform.basis.x.length()
	return {"id":shape.get_meta(&"clast"),"position":shape.global_position,"contact":position,
		"width":width,"tint":shape.get_meta(&"albedo"),"cost":clampi(1+ceili(width*.66),2,4)}


func clear_rock(id:Vector3i)->bool:
	var tile:=Vector2i(id.x,id.y)
	if _cleared.has(id) or not _physical.has(tile):return false
	var rows:Array=_zones[tile]
	for i in rows.size():
		if rows[i][3]!=id:continue
		_cleared[id]=true
		# Keep the other shapes attached, including any under a parked wheel.
		# _solids installs one shape per record in the same order.
		var body:=_physical[tile]
		var piece:=body.get_child(i)
		body.remove_child(piece)
		piece.queue_free()
		rows.remove_at(i)
		if rows.is_empty():_drop_body(tile)
		invalidate()
		return true
	return false


func _pose(p:Vector2,width:float,style:int,rng:RandomNumberGenerator,colour:Color)->Array:
	var y:=_bed.base(p.x,p.y)
	var turn:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis(Vector3.RIGHT,rng.randf_range(-.35,.35))
	var origin:=Vector3(p.x,y,p.y)
	return [Transform3D(turn.scaled(Vector3.ONE*width),origin),style,colour]


# A sector may contain just the rim of a brush, a distant cave entrance,
# or a tunnel far below an intact surface. Check the actual bearing column
# against the fixed collision LOD, including floors beneath overhangs.
func _supported(row:Array)->bool:
	var pose:Transform3D=row[0]
	var p:=pose.origin
	if not _bed.sectors.has(Bed.key(p.x,p.z)):return true
	var stack:=_bed.column(p.x,p.z)
	var bounds:=pose*_rocks[row[1]*4].get_aabb()
	for i in range(0,stack.size(),2):
		var floor_y:=stack[i]
		if is_equal_approx(floor_y,p.y) or (floor_y>bounds.position.y and floor_y<bounds.end.y):
			return true
	return false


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
		# Use the unfiltered draw index, and consume all draws before skipping
		# the record. A cleared or obstructed slot cannot move its neighbours.
		var id:=Vector3i(k.x,k.y,j)
		if _cleared.has(id):continue
		var safe:=true
		for home in _map.landings:
			if p.distance_squared_to(Vector2(home.x,home.z))<17.*17.:safe=false
		if not safe or not _supported(record):continue
		for q:Vector2 in _reserves.get(k,[]):
			if p.distance_squared_to(q)<pow(w+3.,2.):safe=false
		if safe:
			record.append(id)
			result.append(record)
	return result


func _solids(k:Vector2i,records:Array)->void:
	if _physical.has(k) or records.is_empty():return
	var body:=StaticBody3D.new()
	body.collision_layer=1
	for row:Array in records:
		var piece:=CollisionShape3D.new()
		piece.shape=_hulls[row[1]]
		piece.transform=row[0]
		piece.set_meta(&"clast",row[3])
		piece.set_meta(&"albedo",row[2])
		body.add_child(piece)
	add_child(body)
	_physical[k]=body


# The one-metre grid uses two triangles per square, while Bed.base blends
# all four corners. On a saddle the difference can lift a whole chip clear
# of the ground. Evaluate the same diagonal as Surface._flat_grid.
func _gravel_floor(p:Vector2)->float:
	var corner:=p.floor()
	var uv:=p-corner
	var step_m:=1.
	if uv.x+uv.y>1.:
		corner+=Vector2.ONE
		uv=Vector2.ONE-uv
		step_m=-1.
	var h:=_bed.base(corner.x,corner.y)
	return h+uv.x*(_bed.base(corner.x+step_m,corner.y)-h)+uv.y*(_bed.base(corner.x,corner.y+step_m)-h)


func _seat(rows:Array, row:Array, reach:float)->void:
	if not _supported(row):return
	# Test the original column first. Only settle cosmetic gravel down,
	# never lift it above a finer mesh around a cut or change a hull.
	var pose:Transform3D=row[0]
	var p:=Vector2(pose.origin.x,pose.origin.z)
	pose.origin.y=minf(pose.origin.y,_gravel_floor(p))
	row[0]=pose
	# Fade a chip before recycling, including one complete stream step.
	row.append(Color(reach,0.,0.,0.))
	row.append((reach+REFRESH)*(reach+REFRESH))
	rows.append(row)


func _splinters(rows:Array, k:Vector2i, p:Vector2, seed_value:int, width:float, style:int)->void:
	# A short fan of smaller fragments breaks up uniform scatter at the
	# foot of a larger chip. Keep fragments in the parent chunk so an
	# excavation invalidates every visible piece of the broken stone.
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var turn:=rng.randf_range(-PI,PI)
	var amount:=mini(rng.randi_range(2,8),[1,2,4,7][_level])
	for i in amount:
		var direction:=Vector2.from_angle(turn+rng.randf_range(-1.13,1.13))
		var f:=rng.randf()
		var spot:=p+direction*width*(.64+2.15*f)
		var size:=width*rng.randf_range(.135,.44)*(1.-.56*f)
		var luma:float=Clasts.ALBEDOS[style]*rng.randf_range(.7,1.22)
		var child:=_pose(spot,size,rng.randi_range(0,11),rng,Color(luma,luma,luma*.97))
		if size<.025 or Bed.key(spot.x,spot.y)!=k:continue
		_seat(rows,child,minf(size*275.,[8.,11.,14.,17.][_level]))


func _gravel_tile(k:Vector2i)->Array:
	# Only visual chips are cached. Their unique seed sequence, the actual
	# supporting column and every cut mask are shared across view changes.
	var rows:=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=Clasts._seed(k)+3348719
	var amount:int=[80,126,180,262][_level]
	for m in amount:
		var p:=Vector2(k)+Vector2(rng.randf(),rng.randf())*32.
		var width:=.035+pow(rng.randf(),4.)*.32
		var style:=rng.randi_range(0,11)
		var luma:float=Clasts.ALBEDOS[style]
		var row:=_pose(p,width,style,rng,Color(luma,luma,luma*.96))
		_seat(rows,row,minf(GRAVEL_RANGE[_level],width*420.))
		if width>.179:
			_splinters(rows,k,p,rng.seed^((m+1)*65537),width,style)
	return rows


# Thin fans of broken melt and pale crust. Centimetre fragments share
# the existing instanced meshes. A smaller grid keeps their CPU cost
# local to the boots, including at a boundary of four 32 m sectors.
func _fan(cell:Vector2i)->Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=Clasts._seed(cell)^195387428
	var rows:=[]
	var low:=Vector2(cell)
	for i in (18 if _level==3 else 10):
		var root:=low+Vector2(rng.randf(),rng.randf())*SPRAY_CELL
		var axis:=Vector2.from_angle(rng.randf_range(-PI,PI))
		var pale:=rng.randf()<.46
		var size:=rng.randf_range(.047,.144)
		for j in rng.randi_range(2,6):
			var t:=0. if j==0 else rng.randf()
			var p:=root+axis*(t*.72+.13)*t+axis.orthogonal()*rng.randf_range(-.27,.27)*t
			var width:=size*lerpf(1.,.19,t)*rng.randf_range(.62,1.)
			var style:=rng.randi_range(0,11)
			var value:=rng.randf_range(.19,.38) if pale else rng.randf_range(.068,.16)
			var chip:=_pose(p,width,style,rng,Color(value,value,value*(1.02 if pale else .92)))
			if width<.021 or p.x<cell.x or p.y<cell.y or p.x>=cell.x+SPRAY_CELL or p.y>=cell.y+SPRAY_CELL:continue
			_seat(rows,chip,minf(SPRAY_REACH,width*149.))
	return rows


func _near_scree(q:Vector2,sets:Dictionary)->void:
	var radius:=REFRESH+SPRAY_REACH
	var keep:={}
	var first:=Vector2i(((q-Vector2.ONE*radius)/SPRAY_CELL).floor())
	var last:=Vector2i(((q+Vector2.ONE*radius)/SPRAY_CELL).floor())
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var cell:=Vector2i(x,y)*SPRAY_CELL
			var lo:=Vector2(cell)
			if q.distance_squared_to(q.clamp(lo,lo+Vector2.ONE*SPRAY_CELL))>radius*radius:continue
			keep[cell]=true
			if not _spray.has(cell):_spray[cell]=_fan(cell)
			for row:Array in _spray[cell]:
				var p:Vector3=row[0].origin
				if q.distance_squared_to(Vector2(p.x,p.z))<=row[4]:
					sets.get_or_add(row[1]*4,[]).append(row)
	for cell:Vector2i in _spray.keys():
		if not keep.has(cell):_spray.erase(cell)


func _scatter(q:Vector2,sets:Dictionary)->void:
	var center:=Bed.key(q.x,q.y)
	var keep:={}
	var bound:float=GRAVEL_RANGE[_level]+REFRESH
	var radius:=ceili(bound/Bed.TILE)
	for i in range(-radius,radius+1):
		for j in range(-radius,radius+1):
			var k:=center+Vector2i(i,j)*Bed.TILE
			var low:=Vector2(k)
			if q.distance_squared_to(q.clamp(low,low+Vector2.ONE*Bed.TILE))>bound*bound:continue
			keep[k]=true
			if not _gravel.has(k):_gravel[k]=_gravel_tile(k)
			for row:Array in _gravel[k]:
				var p:Vector3=row[0].origin
				if q.distance_squared_to(Vector2(p.x,p.z))<=row[4]:
					sets.get_or_add(row[1]*4,[]).append(row)
	for k:Vector2i in _gravel.keys():
		if not keep.has(k):_gravel.erase(k)
	if _level>=2:_near_scree(q,sets)


func _clast_detail(pose:Transform3D,eye:Vector2)->int:
	# Evaluate angular width per boulder. Sector-wide swaps made large
	# rocks lose their edges at the same time as tiny nearby chips.
	if _level==0:return 0
	var d2:=Vector2(pose.origin.x,pose.origin.z).distance_squared_to(eye)
	var w2:=pose.basis.x.length_squared()
	if _level==3 and d2<maxf(18.*18.,17.*17.*w2):return 3
	if _level>=2 and d2<maxf(32.*32.,35.*35.*w2):return 2
	return 1 if d2<maxf(48.*48.,68.*68.*w2) else 0


func _instrument(d:Dictionary)->void:
	if not _finder.has(d.id):
		_finder[d.id]=_specimen.probe(d.item) if d.kind=="expedition" else _specimen.field_case(d.item=="instrument",_level)
		add_child(_finder[d.id])
	var station:=_finder[d.id]
	station.position=d.pos
	var azimuth:=Basis(Vector3.UP,float(d.id.hash()%30)*.15)
	station.basis=Specimen.bedding(_bed,d.pos,.29)*azimuth*Basis(Vector3.RIGHT,-.021)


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
			style=5 if d.item=="ice" else 3
			shape*=Vector3(1.23,.88,.79)
		var spin:=Basis(Vector3.UP,rng.randf_range(0.,TAU))*Basis(Vector3.RIGHT,rng.randf_range(-.71,.71))
		var tint:Color=TONES[d.item]*rng.randf_range(.64,1.13)
		if i%3==0:tint=tint.lerp(Color(.136,.132,.129),.75)
		tint.a=1.
		var fabric:=phase
		fabric.b=clampf(fabric.b+rng.randf_range(-.5,.17),0.,1.)
		sets.get_or_add(_rocks.size()+style*4,[]).append([Transform3D(spin*Basis.from_scale(shape),point),style,tint,fabric])


# Each deposit retains its original survey centre and per-block random stream.
# Use the centre and selected satellite slots for actual mineral cross-sections.
func _exposure(sets:Dictionary,d:Dictionary,index:int,p:Vector3,size:float,fabric:Color)->bool:
	var large:bool=d.kind=="seam"
	if index!=0:
		if not large:return false
		if not ((d.item=="ice" and index%6==0) or (d.item=="silica" and index%12==0)):return false
	var variant:=5
	var dimensions:=Vector3(1.04,.93,1.)*size
	var strike:=fabric.a*TAU+sin(index*2.147)*.61
	match d.item:
		"ice":
			variant=1 if index%12==0 else 0
			dimensions=Vector3(1.24,.91,1.15)*size
		"crystal","inclusion":
			variant=2 if d.item=="crystal" else 3
			dimensions=Vector3.ONE
		"silica":variant=4
	if not large and index==0 and d.kind=="sample":dimensions*=Vector3(1.,.72,.96)
	var tint:Color=TONES[d.item]
	tint.a=fabric.a
	# Retain a broad buried foot under the exposed core on uneven slopes.
	var local:=Specimen.bedding(_bed,p,clampf(size*.52,.25,.72))
	var pose:=Transform3D(local*Basis(Vector3.UP,strike)*Basis.from_scale(dimensions),p)
	sets.get_or_add(_rocks.size()*2+variant,[]).append([pose,variant,Color.WHITE,tint])
	return true


# Thin blue-white bedding, exposed in overlapping splinters around the
# auger's footprint. This reads quite differently to raised industrial ice.
func _frost(sets:Dictionary,at:Vector3,rng:RandomNumberGenerator,dist:float)->void:
	var strike:=rng.randf()*TAU
	var tangent:=Vector3.RIGHT.rotated(Vector3.UP,strike)
	var cross:=tangent.cross(Vector3.UP)
	for n in (46 if dist<72. else 19):
		var angle:=n*2.39996
		var r:=sqrt(rng.randf()) if n>0 else 0.
		var p:=at+(tangent*cos(angle)*2.18+cross*sin(angle)*1.62)*r
		p.y=_bed.below(p+Vector3.UP*.7)
		if absf(p.y-at.y)>.7:continue
		var turn:=strike+rng.randf_range(-.25,.25)
		var tilt:=Specimen.bedding(_bed,p,.38)*Basis(Vector3.UP,turn)
		if n<4:
			var plate:=Vector3(1.25 if n==0 else .71,.17,.8 if n==0 else .38)
			var cap:=Transform3D(tilt.scaled_local(plate),p)
			sets.get_or_add(_rocks.size()*2,[]).append([cap,0,Color.WHITE,Color(.64,.84,.96,strike/TAU)])
			continue
		var width:=rng.randf_range(.55,1.18)*(1. if n<19 else .35)
		var size:=Vector3(1.,rng.randf_range(.09,.23),rng.randf_range(.34,.65))*width
		var style:=rng.randi_range(0,11)
		var tint:Color=TONES.frost.lerp(Color(.19,.28,.35),rng.randf()*.56)
		var vein:=Color(PHASE.frost.x,PHASE.frost.y,PHASE.frost.z+rng.randf_range(-.125,.125),strike/TAU)
		var key:=_rocks.size()+style*4+(_level if dist<36. else 0)
		sets.get_or_add(key,[]).append([Transform3D(tilt.scaled_local(size),p),style,tint,vein])


func _ore(q:Vector2,sets:Dictionary,known:Dictionary)->void:
	for d in _map.deposits:
		if d.amount==0:continue
		var at:Vector3=d.pos
		var dist:=q.distance_to(Vector2(at.x,at.z))
		if dist>286.:continue
		if d.kind=="expedition" or d.item in ["instrument","log"]:
			known[d.id]=true
			_instrument(d)
			continue
		var rng:=RandomNumberGenerator.new()
		rng.seed=d.id.hash()
		if d.kind=="frost":
			_frost(sets,at,rng,dist)
			continue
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
			if _exposure(sets,d,n,point,size,mix):continue
			if d.item in ["ice","silica","crystal","inclusion"]:
				# Jointed wall rock, not a field of identical mineral spikes.
				style=[2,4,7,8,10,11][n%6]
				var stock:=.81 if seam else .61
				scale3=Vector3(1.,.47 if d.item=="ice" else .75,.75)*size*stock
				if n%3==0:
					color=color.lerp(Color(.131,.127,.124),.76)
					mix.b=.45
				elif d.item=="ice":
					color=color.lerp(Color(.371,.41,.465),.22)
				if d.item=="ice" or d.item=="silica":
					turn=Basis(Vector3.UP,fabric.a*TAU+sin(n*1.48)*.46)
			var k:=_rocks.size()+style*4+detail
			sets.get_or_add(k,[]).append([Transform3D(turn*Basis.from_scale(scale3),point),style,color,mix])


static func rng_variation(index:int,key:String)->float:
	return posmod(hash(key+str(index)),100)/200.-.31


# Forward+ pairs this frame's MultiMesh slot with that same slot last frame.
# Teleporting the parent doesn't clear the per-instance velocity history.
# Keep every surviving centre that still fits in the compact visible prefix.
static func _stable_slots(previous:Array,rows:Array)->Array:
	if previous.is_empty():return rows
	var slots:Dictionary[Vector3,int]={}
	for i in mini(previous.size(),rows.size()):
		slots[previous[i][0].origin]=i
	var ordered:=[]
	ordered.resize(rows.size())
	var extra:=[]
	for row:Array in rows:
		var slot:int=slots.get(row[0].origin,-1)
		if slot>=0 and ordered[slot]==null:
			ordered[slot]=row
		else:
			# Includes entrants, survivors past a shrinking end and any
			# coincident centres. Never discard or merge a physical record.
			extra.append(row)
	if extra.is_empty():return ordered
	var cursor:=0
	for i in ordered.size():
		if ordered[i]==null:
			ordered[i]=extra[cursor]
			cursor+=1
	return ordered


func _upload(idx:int,batch:MultiMesh,rows:Array)->void:
	var previous:Array=_resident.get(idx,[])
	if previous==rows:return
	var ordered:=_stable_slots(previous,rows)
	if previous==ordered:return
	var grow:=batch.instance_count<ordered.size()
	# Changing capacity discards the entire previous buffer.
	if grow:batch.instance_count=ordered.size()+8
	if batch.visible_instance_count!=ordered.size():batch.visible_instance_count=ordered.size()
	for i in ordered.size():
		var row:Array=ordered[i]
		if not grow and i<previous.size() and previous[i]==row:continue
		batch.set_instance_transform(i,row[0])
		batch.set_instance_color(i,row[2])
		if batch.use_custom_data:
			var custom:Variant=row[3]
			# Physical clasts have a stable Vector3i ID here. Always reset a
			# reused slot so a former chip cannot hide a real obstruction.
			batch.set_instance_custom_data(i,custom if custom is Color else Color.TRANSPARENT)
	_resident[idx]=ordered
	_shadow_revision+=1


func follow(physical:Vector3,viewer:Vector3)->void:
	var daylight:Variant=_material.get_shader_parameter("sun_vector")
	var reach:Variant=_material.get_shader_parameter("cascade_range")
	if daylight is Vector3 and daylight!=_sun:
		_sun=daylight
		_mineral.set_shader_parameter("sun_vector",_sun)
		_strata.set_shader_parameter("sun_vector",_sun)
	if reach is float and reach!=_range:
		_range=reach
		_mineral.set_shader_parameter("cascade_range",reach)
		_strata.set_shader_parameter("cascade_range",reach)
	var anchor:=Vector2(physical.x,physical.z)
	var eye:=Vector2(viewer.x,viewer.z)
	if _last.distance_squared_to(anchor)<REFRESH*REFRESH and _old_eye.distance_squared_to(eye)<REFRESH*REFRESH:return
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
				for row:Array in records:
					var detail:=_clast_detail(row[0],eye)
					sets.get_or_add(row[1]*4+detail,[]).append(row)
		if anchor.distance_squared_to(eye)<100.:break
	for k:Vector2i in _zones.keys():
		if not keep.has(k):_zones.erase(k)
	for k:Vector2i in _physical.keys():
		if (Vector2(k)+Vector2.ONE*16.).distance_to(anchor)>=90.:
			_drop_body(k)
	_scatter(eye,sets)
	_ore(eye,sets,known)
	for key:String in _finder.keys():
		if not known.has(key):
			_finder[key].queue_free()
			_finder.erase(key)
	_contact_pass(sets,eye)
	for key:int in _groups:
		var active:=sets.has(key)
		if _groups[key].visible!=active:_groups[key].visible=active
		if not active and _resident.erase(key):_shadow_revision+=1
	for idx:int in sets:
		if not _groups.has(idx):
			var node:=MultiMeshInstance3D.new()
			node.multimesh=MultiMesh.new()
			node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			node.multimesh.use_colors=true
			var ore:=idx>=_rocks.size()
			# Decorative gravel shares the lowest mesh with distant solid
			# boulders. Only these batches need the extra visual range.
			node.multimesh.use_custom_data=ore or idx%4==0
			var section:=idx>=_rocks.size()*2
			if not section:node.multimesh.mesh=_rocks[idx%_rocks.size()]
			node.material_override=_strata if section else _mineral if ore else _material
			add_child(node)
			_groups[idx]=node
		var batch:=_groups[idx].multimesh
		if idx>=_rocks.size()*2:
			var mesh:=Specimen.piece(Specimen.KINDS[idx-_rocks.size()*2],_level)
			if batch.mesh!=mesh:batch.mesh=mesh
		_upload(idx,batch,sets[idx])


# A short, soft projection puts contact occlusion on the *receiving* dust.
# It hugs cuts, fades over voids and needs no transparent ground-facing cards.
static func _footprint()->ImageTexture:
	if _shadow:return _shadow
	var image:=Image.create(64,64,true,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var a:=(Vector2(x,y)-Vector2.ONE*31.5)/31.5
			var radius:=a.length()*(1.+.058*sin(a.angle()*7.)+.037*sin(a.angle()*13.))
			var dark:=1.-smoothstep(.27,.97,radius)
			image.set_pixel(x,y,Color(.003,.004,.006,.71*dark))
	image.generate_mipmaps()
	_shadow=ImageTexture.create_from_image(image)
	return _shadow


func _contact_pass(sets:Dictionary,eye:Vector2)->void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="gl_compatibility":return
	var limit:int=[24,32,44,56][_level]
	var near:=[]
	for key:int in sets:
		for row:Array in sets[key]:
			var pose:Transform3D=row[0]
			var width:=pose.basis.x.length()
			if width<.26:continue
			var distance:=eye.distance_squared_to(Vector2(pose.origin.x,pose.origin.z))
			if distance>900.:continue
			var depth:=pose.basis.z.length()
			if key>=_rocks.size()*2:
				width*=1.38
				depth*=1.26
			else:
				var box:=_rocks[row[1]*4].get_aabb()
				depth*=box.size.z
			near.append([distance/maxf(.6,width),pose.origin,width,depth,atan2(pose.basis.z.x,pose.basis.z.z)])
	for case:Node3D in _finder.values():
		var distance:=eye.distance_squared_to(Vector2(case.position.x,case.position.z))
		if distance<900.:near.append([distance,case.position,.64,.53,case.rotation.y])
	if near.size()>limit:near.sort_custom(func(a,b):return a[0]<b[0])
	var count:=mini(limit,near.size())
	while _contacts.size()<count:
		var patch:=Decal.new()
		patch.texture_albedo=_footprint()
		patch.normal_fade=.53
		patch.distance_fade_enabled=true
		patch.distance_fade_begin=13.
		patch.distance_fade_length=8.
		add_child(patch)
		_contacts.append(patch)
	for i in _contacts.size():
		var patch:=_contacts[i]
		patch.visible=i<count
		if i>=count:continue
		var p:Array=near[i]
		var depth:=minf(.57,.06+.34*p[2])
		patch.position=p[1]-Vector3.UP*depth*.29
		patch.rotation.y=p[4]
		patch.size=Vector3(p[2]*1.64,depth,p[3]*1.64)


func highlight(target:Vector4,gain:float)->void:
	if target==_last_target and is_equal_approx(_last_gain,gain):return
	_last_target=target
	_last_gain=gain
	for material in [_mineral,_strata]:
		material.set_shader_parameter("survey_target",target)
		material.set_shader_parameter("survey_gain",gain)
