extends Node3D
## Local pressure history is purely visual. There is no hidden traction,
## inventory, grade or collision change, and no terrain-wide decal mesh.
const Maps:=preload("res://scripts/world/impressions.gd")
const Grains:=preload("res://scripts/world/soil_grains.gd")
const Region:=preload("res://scripts/world/region.gd")
const Kestrel:=preload("res://scripts/vehicles/kestrel.gd")
const Tern:=preload("res://scripts/vehicles/tern.gd")
const PITCH_K:=TAU*Kestrel.RADIUS/32.
const PITCH_H:=TAU*Tern.Art.RADIUS/30.
const BAND:=[0.,.48,.38,.31,.26]
const THROWN:=[0,2,5,10,17]

class Axle:
	var foot:=Vector3.INF
	var phase:=0.
	var observed:=0
	var span:=0.

var maps:=Maps.new()
var grains:=Grains.new()
var field:Region
var level:=-1
var tick:=0
var footsteps:=0
var wheel_segments:=0
var tern_segments:=0
var _last:={}
var _eye:=Vector3.ZERO


func setup(surface:ShaderMaterial,region:Region,detail:int) -> void:
	name="Traffic"
	field=region
	add_child(maps)
	add_child(grains)
	level=clampi(detail,0,4)
	maps.setup(surface,level)
	grains.setup(field,level)


func set_detail(detail:int) -> void:
	var q:=clampi(detail,0,4)
	if q==level:return
	level=q
	maps.set_detail(q)
	grains.set_detail(q)
	_last.clear()


func _soil(p:Vector3,limit:float) -> bool:
	return absf(p.y-field.height(p.x,p.z))<=limit


func foot(p:Vector3,normal:Vector3,left:bool,metal:bool,force:float,yaw:float) -> void:
	if level<=0 or metal or normal.y<.63 or not _soil(p,.105):return
	var leg:=-1. if left else 1.
	var back:=Vector3.BACK.rotated(Vector3.UP,yaw-leg*.082)
	var rear:=Vector2(back.x,back.z)
	var right:=Vector2(rear.y,-rear.x)
	var pressure:=clampf(.52+force*.36,.43,1.)
	var pose:=Transform2D(right*.227,rear*.382,Vector2(p.x,p.z))
	maps.stamp(pose,Color(0.,leg,1.,pressure))
	footsteps+=1
	grains.scatter(p+back*.106,normal,back,.074,.32+force*.36,roundi(THROWN[level]*pressure*3.))


func _roll(id:int,p:Vector3,forward:Vector3,normal:Vector3,truck:bool,dt:float,
		pressure:float,slip:float) -> void:
	# The contact point of a five-ray tyre can jump from its front probe
	# to its rear probe. Trace the hub projection between supported samples.
	if pressure<.055 or not _soil(p,.19):return
	if not _last.has(id):_last[id]=Axle.new()
	var axle:Axle=_last[id]
	var gap:=tick-axle.observed
	axle.observed=tick
	var delta:=p-axle.foot
	var planar:=Vector2(delta.x,delta.z)
	var length:=planar.length()
	if gap>1 or not axle.foot.is_finite() or length>1.6 or dt>.09:
		axle.foot=p
		axle.span=0.
		return
	axle.span+=dt
	if length<BAND[level]:return
	var v:=length/maxf(axle.span,.001)
	var direction:=planar/length
	var facing:=-1. if delta.dot(forward)<0. else 1.
	var back:=-direction*facing
	var across:=Vector2(back.y,-back.x)
	var tile:=.683 if truck else .556
	var pitch:=PITCH_H if truck else PITCH_K
	var mid:=(p+axle.foot)*.5
	var overlap:=.021
	var slope:=minf(1.22,delta.length()/length)
	var next:=axle.phase-facing*length*slope/pitch
	var start:=fposmod(minf(next,axle.phase)-overlap*slope/pitch,1.)
	var path:=length+2.*overlap
	var pose:=Transform2D(across*tile,back*path,Vector2(mid.x,mid.z))
	var strength:=clampf(.43+.36*pressure+.19*slip,.4,1.)
	maps.stamp(pose,Color(2. if truck else 1.,start,path*slope,strength))
	axle.phase=fposmod(next,1.)
	axle.foot=p
	axle.span=0.
	if truck:tern_segments+=1
	else:wheel_segments+=1
	if v<.82 or _eye.distance_squared_to(p)>1089.:return
	var speed:=smoothstep(.65,12.,v)
	var kick:=clampf(.42+speed*.57+slip*.42,.25,1.44)
	var rear:=Vector3(-direction.x,0.,-direction.y)
	var amount:=roundi(THROWN[level]*strength*(.35+speed*.55+slip*.72))
	grains.scatter(p+rear*tile*.44,normal,rear,tile*.33,kick,amount)


func _rover(car:Kestrel,dt:float) -> void:
	if car.parked or not car.grounded_wheels or car.global_position.distance_squared_to(_eye)>8100.:return
	for i in Kestrel.WHEEL_COUNT:
		if not car.wheel_grounded[i] or not _soil(car.contact_points[i],.11):continue
		var hub:=car.art.wheels[i].global_position
		var n:=car.contact_normals[i]
		var p:=hub-n*Kestrel.RADIUS
		var load:=car.wheel_pressure[i]/Kestrel.DRY_PRELOAD
		_roll(i,p,-car.global_basis.z,n,false,dt,load,car.wheel_slip[i])


func _freight(trucks:Dictionary,dt:float) -> void:
	for id:int in trucks:
		var truck:Tern=trucks[id]
		if not truck.visible or not truck.road_lights or truck.global_position.distance_squared_to(_eye)>8100.:continue
		for i in truck.art.wheels.size():
			var hub:=truck.art.wheels[i].global_position
			var n:=field.up(hub.x,hub.z,.36)
			var p:=hub-n*Tern.Art.RADIUS
			_roll(8+id*8+i,p,-truck.global_basis.z,n,true,dt,1.03,.05)


func update(seconds:float,view:Transform3D,car:Kestrel,trucks:Dictionary) -> void:
	if level<=0:return
	tick+=1
	_eye=view.origin
	grains.advance(seconds)
	if seconds<=.09:
		_rover(car,seconds)
		_freight(trucks,seconds)
	if tick%180==0:
		for id:int in _last.keys():
			if _last[id].observed<tick-120:_last.erase(id)
	var look:=_eye-view.basis.z*1.8
	maps.update(Vector2(look.x,look.z))
