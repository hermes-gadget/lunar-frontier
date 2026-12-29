extends RefCounted
## Fictional stress luminescence in the chilled rims of lava tubes.
## Sample only the original voids, then reject any lens which no longer
## has rock behind it. No ore, landmark, visibility or power state to save.
const Bed := preload("res://scripts/frontier/geo/bedrock.gd")
const Cavern := preload("res://scripts/frontier/geo/cavern.gd")
const Rim := preload("res://scripts/world/rim_light.gd")
const LIMIT := 24
const REACH := [16.,21.,27.,34.]
const LAMPS := [4,6,10,14]
var enabled := true
var _level := 0
var _last := Vector3.INF
var _revision := -1
var _sites := {}
var _active: Dictionary[Vector3,OmniLight3D] = {}
var _count := -1


func configure(on:bool, lights:int) -> void:
	enabled=on
	_level=clampi(lights,0,3)
	_last=Vector3.INF


# Intersect a horizontal cut through one tube, not the top of the terrain.
# Verify against the combined solid as passages join and players can dig.
func _lens(bed:Bed, op:Dictionary, q:Vector2, side:float, lift:float) -> Dictionary:
	var span:=Bed.section(q,op)
	if span.y-span.x<2.4:return {}
	var y:=span.x+clampf((span.y-span.x)*lift,1.55,3.6)
	var outward:Vector2=op.side*side
	var low:=0.
	var high:float=7.05 if op.mode=="passage" else op.half.x*1.4
	for i in 9:
		var m:=(low+high)*.5
		var walls:=Bed.section(q+outward*m,op)
		if y>walls.x and y<walls.y:low=m
		else:high=m
	var face:=q+outward*low
	var wall:=Vector3(face.x,y,face.y)
	var normal:=Vector3(-outward.x,0.,-outward.y)
	var lamp:=wall+normal*1.04
	if not bed.solid(wall-normal*.38) or bed.solid(lamp) or bed.solid(wall+normal*.48):return {}
	# Reject open skylights and crop the falloff to fit under thin roofs.
	var depth:=minf(bed.base(face.x,face.y),bed.top(lamp.x,lamp.z))-y
	if depth<3.4 or bed.top(face.x,face.y)<y+3.:return {}
	return {"wall":wall,"lamp":lamp,"radius":minf(depth*.79,8.3)}


func _survey(bed:Bed, cave:Dictionary) -> Array[Dictionary]:
	var centre:Vector3=cave.center
	var tubes:Array[Dictionary]=[]
	for cut:Dictionary in bed.sectors.get(Bed.key(centre.x,centre.z),[]):
		if cut.mode=="gallery" and cut.pos==centre:tubes.append(cut)
	tubes.append_array(cave.passages)
	var result:Array[Dictionary]=[]
	# Independent of visit order, quality, and the simulation's random stream.
	var rng:=RandomNumberGenerator.new()
	rng.seed=cave.name.hash()
	for op:Dictionary in tubes:
		var branch:bool=op.mode=="passage"
		var distance:float=(op.span.y-op.span.x)*op.length*.64 if branch else op.half.z*1.48
		var steps:=maxi(1,roundi(distance/(15. if branch else 18.)))
		var hand:=1. if rng.randf()>.5 else -1.
		for i in steps:
			var s:=(i+rng.randf_range(.24,.76))/steps
			var t:=lerpf(-.74,.74,s)
			var point:Vector2
			if branch:
				point=Cavern.axis_point(op,lerpf(.18,.82,s))
			else:
				var bend:float=op.bend*op.half.x*.48*sin(t*TAU)*(1.-absf(t))
				point=op.origin+op.front*(t*op.half.z)+op.side*bend
			var energy:=rng.randf_range(.48,1.09)
			var lift:=rng.randf_range(.34,.60)
			hand=-hand if rng.randf()>.22 else hand
			var lens:=_lens(bed,op,point,hand,lift)
			if lens.is_empty():lens=_lens(bed,op,point,-hand,lift)
			if lens.is_empty():continue
			lens.energy=energy
			result.append(lens)
	return result


func _illuminate(geo:Node3D, lens:Dictionary) -> void:
	var light:OmniLight3D=_active.get(lens.wall)
	if light==null:
		light=OmniLight3D.new()
		light.name="Afterlight"
		light.position=lens.lamp
		light.light_bake_mode=Light3D.BAKE_DISABLED
		light.light_indirect_energy=0.
		light.light_cull_mask=Rim.DIRECT|Rim.INDIRECT
		light.shadow_caster_mask=light.light_cull_mask
		light.shadow_contact_shadows_allow=false
		light.light_color=Color("85dcd4")
		light.light_specular=.37
		light.light_energy=2.65*lens.energy
		light.omni_attenuation=1.35
		light.distance_fade_enabled=true
		light.distance_fade_length=6.
		geo.add_child(light,true)
		_active[lens.wall]=light
	light.omni_range=lens.radius
	light.distance_fade_begin=REACH[_level]
	light.distance_fade_shadow=11.+_level
	light.shadow_enabled=_level>=2


func follow(geo:Node3D, eye:Vector3) -> void:
	if _revision!=geo.revision:
		_revision=geo.revision
		_last=Vector3.INF
		_sites.clear()
	if _last.distance_squared_to(eye)<9.:return
	_last=eye
	var near:Array[Dictionary]=[]
	if enabled:
		for c:Dictionary in geo.caves:
			var distance:=eye.distance_to(c.center)
			if distance>c.length+96.:_sites.erase(c.name)
			if distance>c.length+80.:continue
			if not _sites.has(c.name):_sites[c.name]=_survey(geo.bed,c)
			for lens:Dictionary in _sites[c.name]:
				lens.distance=eye.distance_to(lens.wall)
				if lens.distance<76.:near.append(lens)
	if near.is_empty() and _count==0:return
	near.sort_custom(func(a:Dictionary,b:Dictionary):return a.distance<b.distance)
	var seams:=PackedVector4Array()
	seams.resize(LIMIT)
	var keep:Dictionary[Vector3,bool]={}
	_count=mini(LIMIT,near.size())
	for i in _count:
		var lens:=near[i]
		var point:Vector3=lens.wall
		seams[i]=Vector4(point.x,point.y,point.z,lens.energy)
		if i<LAMPS[_level] and lens.distance<REACH[_level]+11.:
			keep[point]=true
			_illuminate(geo,lens)
	for point:Vector3 in _active.keys():
		if keep.has(point):continue
		var light:=_active[point]
		light.hide()
		light.queue_free()
		_active.erase(point)
	geo.material.set_shader_parameter("cavern_seams",seams)
	geo.material.set_shader_parameter("cavern_count",_count)
