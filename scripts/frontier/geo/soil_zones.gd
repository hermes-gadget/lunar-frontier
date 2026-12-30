extends RefCounted
## The terrain's nearest physical footprints. No decals, new terrain data,
## or duplication of the marks in the pressure-history ring.
const LIMIT:=8
# Floor sections below the lower envelope of all 360 measured skylines
# over the expedition cycle. X, Z and conservative radius, in metres.
# These are patches of surface rime, never a deposit or survey target.
const TRAPS:=[Vector3(4672,3432,8),Vector3(4634,2808,24),Vector3(-744,-408,4)]
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
var _lenses:Array[Dictionary]=[]
var _vaults:Array[Dictionary]=[]
var _key:=Vector3i(-1,-1,-1)
var _eye:=Vector3.INF
var count:=0
var _next:=0
var _checked:={}


func survey(field:Node3D)->void:
	_checked.clear()
	_lenses.clear()
	_vaults.clear()
	# Keep references to the live records. Survey.settle updates their Y
	# after grading and excavation, without changing the original lens IDs.
	for site:Dictionary in field.deposits:
		if site.item in ["ice","frost"] and site.kind in ["seam","frost"]:_lenses.append(site)
	for cave:Dictionary in field.caves:
		if cave.style=="ice":_vaults.append(cave)


static func _zone(list:Array,eye:Vector3,p:Vector3,half:Vector2,kind:float)->void:
	var delta:=eye-p
	var edge:=(Vector2(delta.x,delta.z).abs()-half).max(Vector2.ZERO)
	var d:=edge.length_squared()+delta.y*delta.y
	if d<1024.:list.append({"at":p,"half":half,"kind":kind,"d":d})


func _intact(field:Node3D,site:Vector2)->bool:
	# Preserve only the unmodified bowl. Its full wall envelope is
	# within 380 m. Don't let new excavations inherit an old guarantee.
	if _checked.has(site) and _checked[site].version==field.revision:return _checked[site].cold
	var cold:=true
	for edit:Dictionary in field.bed.edits:
		var bounds:AABB=Bed.prepare(edit).bounds
		var footprint:=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		if footprint.grow(380.).has_point(site):
			cold=false
			break
	_checked[site]={"version":field.revision,"cold":cold}
	return cold


func follow(field:Node3D,works:RefCounted,eye:Vector3)->void:
	var key:=Vector3i(works.revision,field.revision,field._quality)
	if key==_key:
		var movement:=eye.distance_squared_to(_eye)
		if key.z<2 or movement<25.:return
		if movement<400. and Time.get_ticks_msec()<_next:return
	_key=key
	_eye=eye
	_next=Time.get_ticks_msec()+180
	var near:Array[Dictionary]=[]
	if key.z>=2:
		for patch:Vector3 in TRAPS:
			var point:=Vector2(patch.x,patch.y)
			if point.distance_squared_to(Vector2(eye.x,eye.z))>3600.:continue
			if _intact(field,point):
				var centre:=Vector3(point.x,field.bed.base(point.x,point.y),point.y)
				_zone(near,eye,centre,Vector2.ONE*patch.z,3.)
		for site in _lenses:
			var r:=2.3 if site.kind=="frost" else 3.28
			_zone(near,eye,site.pos,Vector2.ONE*r,1.)
		for cave in _vaults:
			# Confine the sheen to the roofed centre of ice galleries.
			_zone(near,eye,cave.center,Vector2.ONE*cave.width,2.)
		for site:Dictionary in works.sites.values():
			if eye.distance_squared_to(site.pos)>2500.:continue
			if site.kind in works.w.freight.cards or site.kind in ["pylon","sign"]:continue
			if site.kind in works.w.hab.catalog and works.w.hab.shape(site) not in ["module","floor","lift","lock"]:continue
			var box:AABB=works.box(site)
			var p:=box.get_center()
			p.y=site.pos.y
			_zone(near,eye,p,Vector2(box.size.x,box.size.z)*.5,0.)
	if near.is_empty() and not count:return
	if near.size()>LIMIT:near.sort_custom(func(a,b):return a.d<b.d)
	count=mini(near.size(),LIMIT)
	var rectangles:=PackedVector4Array()
	var supports:=PackedVector2Array()
	rectangles.resize(LIMIT)
	supports.resize(LIMIT)
	for i in count:
		var zone:=near[i]
		rectangles[i]=Vector4(zone.at.x,zone.at.z,zone.half.x,zone.half.y)
		supports[i]=Vector2(zone.at.y,zone.kind)
	field.material.set_shader_parameter("soil_boxes",rectangles)
	field.material.set_shader_parameter("soil_layers",supports)
	field.material.set_shader_parameter("soil_count",count)
