extends Node3D
## Cosmetic only. Listen to EVA strides and read the six loaded struts.
## No changes to the rover integrator, ground, route recording or saves.
const Geo:=preload("res://scripts/frontier/geo/region.gd")
const Engineer:=preload("res://scripts/actors/eva.gd")
const Rover:=preload("res://scripts/vehicles/kestrel.gd")
const Grains:=preload("res://scripts/world/soil_grains.gd")
const Fleck:=preload("res://shaders/frontier_contact_grain.gdshader")
const Pressure:=preload("res://scripts/frontier/geo/contact_pressure.gd")
const Landing:=preload("res://scripts/frontier/play/arrival.gd")
const Dressing:=preload("res://scripts/frontier/geo/soil_zones.gd")
const PITCH:=TAU*Rover.RADIUS/32.
const SPACING:=[0.,.51,.45,.39,.33]
const GRAINS:=[0,4,7,11,16]

class Tyre:
	var point:=Vector3.INF
	var phase:=0.
	var observed:=-1
	var elapsed:=0.

var maps:=Pressure.new()
var _zones:=Dressing.new()
var dust:=Grains.new()
var footsteps:=0
var segments:=0
var carrier:RigidBody3D
var _field:Geo
var _pilot:Engineer
var _tyres:Array[Tyre]=[]
var _epoch:=0
var _level:=0
var _revision:=0
var _ray:=PhysicsRayQueryParameters3D.new()
var _rng:=RandomNumberGenerator.new()

func setup(region:Geo,pilot:Engineer,detail:int)->void:
	_field=region
	_revision=_field.revision
	_pilot=pilot
	_pilot.step.connect(_foot)
	_ray.collision_mask=Rover.ROAD_LAYER
	_rng.seed=380970
	maps.terrain=_field.material
	Landing.ground_pass(_field.material,_field.spawn)
	_zones.survey(region)
	add_child(maps)
	add_child(dust)
	for wheel in Rover.WHEEL_COUNT+2:_tyres.append(Tyre.new())
	set_detail(detail)

func dressing(works:RefCounted,eye:Vector3)->void:
	_zones.follow(_field,works,eye)


func set_detail(density:int)->void:
	var q:=clampi(density,0,4)
	if q==_level:return
	_level=q
	maps.set_detail(q)
	dust.set_detail(q)
	for shot in dust.batches:shot.surface.shader=Fleck
	for tyre in _tyres:tyre.observed=-1

func _soil(p:Vector3,tolerance:float)->Dictionary:
	# Floor flags alone also include decks, settled boulders, rails and
	# machinery. Probe the actual collision mesh at this height, not top().
	_ray.from=p+Vector3.UP*.24
	_ray.to=p-Vector3.UP*.24
	var hit:=get_world_3d().direct_space_state.intersect_ray(_ray)
	var body:=hit.get("collider") as StaticBody3D
	if not body or body.get_parent()!=_field._surface:return {}
	if hit.normal.y<.61 or absf(hit.position.y-p.y)>tolerance:return {}
	return hit

func _foot(pos:Vector3,normal:Vector3,left:bool,metal:bool,force:float)->void:
	if not _level or metal or _pilot.comfortable or not _pilot.is_on_floor() or normal.y<.61:return
	var floor_hit:=_soil(pos,.14)
	if floor_hit.is_empty():return
	var p:Vector3=floor_hit.position
	var yaw:=_pilot.yaw+(.082 if left else -.082)
	var back:=Vector3.BACK.rotated(Vector3.UP,yaw)
	var rear:=Vector2(back.x,back.z)
	var pose:=Transform2D(Vector2(rear.y,-rear.x)*.227,rear*.382,Vector2(p.x,p.z))
	var pressure:=clampf(.51+force*.39,.46,1.)
	maps.stamp(pose,p.y,-1. if left else -2.,.382,pressure)
	footsteps+=1
	_throw(p,back,floor_hit.normal,.062,.09,.34+force*.33,roundi(GRAINS[_level]*pressure*2.3))

func _wheel(car:RigidBody3D,index:int,dt:float,base:=0)->void:
	var load:float=car.wheel_pressure[index]/Rover.DRY_PRELOAD
	if not car.wheel_grounded[index] or load<.055:return
	# The suspension chooses from five probes per tyre. Follow the visible
	# hub instead of jumping between the winning probes on a crest.
	var point:Vector3=car.art.wheels[index].global_position-car.global_basis.y*Rover.RADIUS
	var tyre:=_tyres[base+index]
	var fresh:=tyre.observed!=_epoch-1
	var travel:=point-tyre.point
	var span:=Vector2(travel.x,travel.z).length()
	if not fresh and span<SPACING[_level]:
		tyre.elapsed+=dt
		tyre.observed=_epoch
		return
	if _soil(car.contact_points[index],.08).is_empty():return
	var hit:=_soil(point,.17)
	if hit.is_empty():return
	point=hit.position
	var start:=tyre.point
	var elapsed:=tyre.elapsed+dt
	tyre.point=point
	tyre.elapsed=0.
	tyre.observed=_epoch
	if fresh or span>1.15 or absf(point.y-start.y)>.67:return
	var mid:=(start+point)*.5
	if _soil(mid,.16).is_empty():return
	travel=point-start
	var facing:=-1. if travel.dot(car.global_basis.z)>0. else 1.
	var back:=-Vector2(travel.x,travel.z)*facing/span
	var ratio:=travel.length()/span
	var phase:=tyre.phase-facing*travel.length()/PITCH
	var overlap:=.018
	var edge:=fposmod(minf(phase,tyre.phase)-overlap*ratio/PITCH,1.)
	tyre.phase=fposmod(phase,1.)
	var length:=span+2.*overlap
	var pose:=Transform2D(Vector2(back.y,-back.x)*.556,back*length,Vector2(mid.x,mid.z))
	var slip:=clampf(car.wheel_slip[index],0.,1.)
	var strength:=clampf(.49+.34*load+.17*slip,.38,1.)
	maps.stamp(pose,mid.y,edge,length*ratio,strength)
	segments+=1
	var speed:=span/elapsed
	if speed<.7:return
	var fast:=smoothstep(.7,11.,speed)
	var kick:=.54+fast*.77+slip*.24
	# Mostly the trailing axle exposes a stream of kicked-up grains.
	var trailing:=base+index>=4 if facing>0. else base+index<2
	var amount:float=GRAINS[_level]*strength*(.38+fast*.6+slip*.6)*(1.32 if trailing else .36)
	var rear:=Vector3(back.x,0.,back.y)*facing
	_throw(point,rear,hit.normal,.167,.236,kick,roundi(amount))

func _flight_time(p:Vector3,v:Vector3)->float:
	# Short chords find the first intersected face on the streamed floor,
	# walls or a nearby deck. Solve the actual parabola against its plane.
	# Maximum chord sag is ~18 mm. The shader uses the same 1.62 m/s².
	var space:=get_world_3d().direct_space_state
	_ray.from=p
	for i in 8:
		var t:float=(i+1)*.30
		_ray.to=p+v*t-Vector3.UP*(Grains.HALF_G*t*t)
		var hit:=space.intersect_ray(_ray)
		if not hit.is_empty():
			var n:Vector3=hit.normal
			var a:=n.y*Grains.HALF_G
			var b:=n.dot(v)
			var c:=n.dot(p-hit.position)
			var d:=b*b+4.*a*c
			if a>.01 and d>=0.:return clampf((b+sqrt(d))/(2.*a),t-.3,t)
			return t-.3+.3*_ray.from.distance_to(hit.position)/maxf(.0001,_ray.from.distance_to(_ray.to))
		_ray.from=_ray.to
	return 0.

func _throw(at:Vector3,back:Vector3,normal:Vector3,width:float,offset:float,kick:float,count:int)->void:
	var away:=back.slide(normal).normalized()
	var across:=away.cross(normal)
	for i in count:
		var p:=at+across*_rng.randf_range(-width,width)+away*(offset+_rng.randf_range(-.036,.042))
		var soil:=_soil(p,.084)
		if soil.is_empty():continue
		p=soil.position+Vector3.UP*.012
		var lift:=.26+.94*pow(_rng.randf(),1.35)
		var v:Vector3=(soil.normal*lift+across*_rng.randf_range(-.5,.5)+away*_rng.randf_range(.18,1.36))*kick
		var life:=_flight_time(p,v)
		if life<.04:continue
		var radius:=lerpf(.0027,.0094,pow(_rng.randf(),1.82))
		if width<.1:radius*=.49
		dust.batches[dust.active].add(p,v,life,radius,_rng.randf_range(.11,1.))
		dust.generated+=1
		dust.last_launch=p
		dust.last_velocity=v
		dust.last_span=life

# A save may follow a terrain edit before the next physics tick.
func sync_ground()->void:
	if _revision!=_field.revision:
		for i in range(_revision,_field.revision):
			maps.erase(Geo.Bed.prepare(_field.bed.edits[i]).bounds)
		_revision=_field.revision
		for tyre in _tyres:tyre.observed=-1

func update(dt:float,view:Transform3D,rover:Rover)->void:
	if not _level:
		_revision=_field.revision
		return
	_epoch+=1
	dust.advance(dt)
	sync_ground()
	if rover and not rover.parked and dt>0. and dt<.09:
		if rover.grounded_wheels:
			for i in Rover.WHEEL_COUNT:_wheel(rover,i,dt)
		if carrier and carrier.grounded:
			for i in 2:_wheel(carrier,i,dt,Rover.WHEEL_COUNT)
	var motion:=rover.linear_velocity if rover and not rover.parked else Vector3.ZERO
	for shot in dust.batches:
		if shot.visible:shot.surface.set_shader_parameter("observer_velocity",motion)
	maps.update(view.origin-view.basis.z*1.35)
