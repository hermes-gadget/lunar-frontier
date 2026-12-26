extends Node3D
## Loose grains travel in vacuum. A particle has one impact and no drag,
## buoyancy or billboard animation. No external RNG state is consumed.
const Grain:=preload("res://shaders/soil_grain.gdshader")
const Region:=preload("res://scripts/world/region.gd")
const CAPACITY:=[0,384,1024,3072,6144]
const WINDOW:=4.25
const HALF_G:=.81
const G:=1.62

class Volley extends MultiMeshInstance3D:
	var surface:=ShaderMaterial.new()
	var seconds:=0.
	var last_landing:=0.
	var total:=0

	func init(limit:int) -> void:
		physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		surface.shader=Grain
		material_override=surface
		multimesh=MultiMesh.new()
		multimesh.transform_format=MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data=true
		multimesh.mesh=QuadMesh.new()
		multimesh.instance_count=limit
		reset()

	func reset() -> void:
		visible=false
		seconds=0.
		last_landing=0.
		total=0
		multimesh.visible_instance_count=0
		surface.set_shader_parameter("epoch_seconds",0.)

	func advance(dt:float) -> void:
		seconds+=dt
		if visible:
			surface.set_shader_parameter("epoch_seconds",seconds)
			if seconds>=last_landing:visible=false

	func add(point:Vector3,velocity:Vector3,span:float,radius:float,tone:float) -> void:
		var id:=total%multimesh.instance_count
		var shape:=Basis.from_scale(Vector3(radius,span,tone))
		multimesh.set_instance_transform(id,Transform3D(shape,point))
		multimesh.set_instance_custom_data(id,Color(velocity.x,velocity.y,velocity.z,seconds))
		total+=1
		if total<=multimesh.instance_count:multimesh.visible_instance_count=total
		last_landing=maxf(last_landing,seconds+span)
		# Preserve a tight bounding volume around the event, including
		# the first and last frames of motion up and down a grade.
		var bounds:=AABB(point,Vector3.ZERO).expand(point+velocity*span-Vector3.UP*(HALF_G*span*span))
		bounds.size.y+=maxf(velocity.y,0.)*maxf(velocity.y,0.)/(G*2.)
		var swept:=bounds.grow(.055)
		custom_aabb=swept if not visible else custom_aabb.merge(swept)
		if not visible:
			visible=true
			surface.set_shader_parameter("epoch_seconds",seconds)


var field:Region
var batches:Array[Volley]=[]
var level:=-1
var active:=0
var generated:=0
var last_launch:=Vector3.ZERO
var last_velocity:=Vector3.ZERO
var last_span:=0.
var _random:=RandomNumberGenerator.new()


func setup(region:Region,detail:int) -> void:
	name="FlyingGrains"
	field=region
	_random.seed=380970
	set_detail(detail)


func set_detail(detail:int) -> void:
	var q:=clampi(detail,0,4)
	if level==q:return
	for b in batches:
		b.visible=false
		b.queue_free()
	batches.clear()
	level=q
	generated=0
	active=0
	if not q:return
	for i in 2:
		var shot:=Volley.new()
		add_child(shot)
		shot.init(CAPACITY[level])
		batches.append(shot)


func advance(seconds:float) -> void:
	if level<=0:return
	for b in batches:b.advance(seconds)
	if batches[active].seconds>=WINDOW:
		active=1-active
		batches[active].reset()


func _above(p:Vector3,v:Vector3,t:float) -> float:
	return p.y+v.y*t-HALF_G*t*t-field.height(p.x+v.x*t,p.z+v.z*t)


func flight_time(p:Vector3,v:Vector3) -> float:
	# The heightfield is bilinear between adjacent one-metre samples.
	# Within one cell a straight ground track makes that height quadratic
	# in time, just like the flight. Solve each interval in travel order.
	var dx:=1./absf(v.x) if absf(v.x)>.00001 else INF
	var dz:=1./absf(v.z) if absf(v.z)>.00001 else INF
	var tx:=(1.-fposmod(p.x*signf(v.x),1.))*dx
	var tz:=(1.-fposmod(p.z*signf(v.z),1.))*dz
	var t:=0.
	var c:=_above(p,v,0.)
	if c<=0.:return 0.
	while t<WINDOW:
		var end:=minf(WINDOW,minf(tx,tz))
		var middle:=_above(p,v,(t+end)*.5)
		var after:=_above(p,v,end)
		# Fit a*u^2+b*u+c for u in [0,1]. Select the crossing
		# towards the surface, using the stable form near u=0.
		var a:=2.*(after+c-2.*middle)
		var b:=after-c-a
		var disc:=b*b-4.*a*c
		if disc>=0.:
			var d:=sqrt(disc)-b
			if d>=2.*c-1e-9 and d>0.:return t+(end-t)*minf(1.,2.*c/d)
		if after<=0.:return end
		if tx<=end:tx+=dx
		if tz<=end:tz+=dz
		c=after
		t=end
	return 0.


func scatter(center:Vector3,up:Vector3,back:Vector3,width:float,kick:float,amount:int) -> void:
	if level<=0:return
	var direction:=back.slide(up).normalized()
	var across:=direction.cross(up)
	for i in amount:
		var p:=center+across*_random.randf_range(-width,width)+direction*_random.randf_range(-.042,.076)
		p.y=field.height(p.x,p.z)+.009
		var lift:=_random.randf_range(.21,1.13)*kick
		var lateral:=_random.randf_range(-.53,.53)*kick
		var exit:=_random.randf_range(.16,1.54)*kick
		var velocity:=up*lift+across*lateral+direction*exit
		var span:=flight_time(p,velocity)
		if span<=.03:continue
		var size:=lerpf(.0023,.0112,pow(_random.randf(),2.6))
		batches[active].add(p,velocity,span,size,_random.randf_range(.05,1.))
		generated+=1
		last_launch=p
		last_velocity=velocity
		last_span=span
