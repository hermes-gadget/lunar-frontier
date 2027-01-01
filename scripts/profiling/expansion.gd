extends RefCounted
## Each scene has a private colony. Ignition pairs the surface checkpoint
## with a separate shipyard run. No player archives or inputs are used.
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const Flight:=preload("res://scripts/frontier/port/flight.gd")
const CASES:={
	"habitat":["Hearth science wing",16.,"transfer_fuel"],
	"factory":["Transfer workshop",21.,"transfer_order"],
	"construction":["Sundial field",24.,"transfer_order"],
	"crossing":["Western ore train",54.,"ore_express"],
	"ignition":["Mars tanker",36.,"transfer_fuel"]
}
const COUNT:=8
var id:=""
var duration:=0.
var error:=""
var _game:Node
var _clock:=0.
var _travel:=0.
var _last:=Vector3.ZERO
var _smoke:=false
var _solar:=0
var _added:=0
var _places:Array[Vector3]=[]
var _output:=0
var _angle:=0.
var _pitch:=0.

func state(key:String,short_run:bool)->Dictionary:
	id=key
	_smoke=short_run
	duration=CASES[key][1]
	var source:=load("res://scenes/profiling/%s.tres"%CASES[key][2]) as Resource
	var save:Dictionary=source.get_meta("state",{}).duplicate(true) if source else {}
	if id=="ignition" and save:
		# Two legacy flights predate Halcyon. Keep their receipts and use
		# the actual paid third load for the newly assembled ship.
		var orbital:=load("res://scenes/profiling/halcyon.tres") as Resource
		if not orbital or not orbital.has_meta("orbit") or not orbital.has_meta("rack"):
			error="Missing Cairn benchmark data"
			return {}
		save.orbit=orbital.get_meta("orbit").duplicate(true)
		save.port.orbital_store=orbital.get_meta("rack").duplicate()
	if not Manifest.valid(save) or save.seed!=115810 or save.sandbox:
		error="Missing or invalid South Pole benchmark data"
		return {}
	# Only this disposable, scripted construction run has an unlimited
	# material supply. Terrain, physics, placement and power stay active.
	if id=="construction":save.unlimited=true
	return save

func _produced()->int:
	var total:=0
	for amount in _game.net.produced.values():total+=amount
	return total

func _position(at:Vector3,yaw:float,pitch:float)->void:
	_game.actor.warp(at,yaw,pitch)
	_game.camera.transform=_game.actor.eye_transform()
	_game.camera.reset_physics_interpolation()
	_game.geo.follow(at,_game.camera.position)
	_game.net_view.refresh(at)

func _aim(i:int)->void:
	_game.work.locked=true
	_game.work.fixed=_places[i]
	_game.work.yaw=2
	_game.work.preview(.25)

func _layout()->void:
	_position(_game.geo.ground(Vector2(151.,79.))+Vector3.UP*.15,.62,-.09)
	_angle=.62
	_pitch=-.09
	_solar=_game.works.count("solar")
	_game.work.select("place","solar")
	for i in COUNT:
		_places.append(_game.geo.ground(Vector2(142.+6.*(i%4),63.+7.*(i/4))))
	_aim(0)

func prepare(world:Node)->bool:
	_game=world
	_clock=world.elapsed
	_output=_produced()
	if world.career.crew!=3 or not world.works.sites.has(75):
		error="Reference science wing incomplete"
		return false
	match id:
		"habitat":
			var lab:Vector3=world.works.sites[75].pos
			_position(lab+Vector3(.0,.08,1.2),.59,-.15)
			if not world.hab.breathable(world.actor.position):error="The science wing lost pressure"
		"factory":
			# Look across the service lane, away from the overhead trunk
			# beside the preflight checkpoint.
			_position(world.geo.ground(Vector2(154.,56.))+Vector3.UP*.15,-.93,-.03)
		"construction":_layout()
		"crossing":
			if world.freight.train not in world.freight.transit.fleet:
				error="Missing passenger train"
				return false
			var train:Dictionary=world.freight.transit.fleet[world.freight.train]
			if train.load<=0 or train.speed<=0.:error="The ore express is not in motion"
		"ignition":error=world.port.launch(157)
	_last=world.actor.position
	return error.is_empty()

func _construct(t:float,ratio:float)->void:
	var count:=1 if _smoke else COUNT
	if _added>=count:return
	var dt:=duration/float(COUNT)
	var phase:=maxf(0.,t/dt-_added)
	var target:Vector3=_places[_added]
	var next:Vector3=target-_game.actor.position-Vector3.UP*1.64
	var yaw:=atan2(-next.x,-next.z)
	_game.actor.yaw=lerp_angle(_angle,yaw,smoothstep(0.,.48,phase))
	_game.actor.pitch=lerpf(_pitch,-.08-.10*ratio,smoothstep(0.,.45,phase))
	if t<0. or (not _smoke and phase<.7):return
	_aim(_added)
	if _game.work.problem!="":
		error="Position %d · %s"%[_added+1,_game.work.problem]
		return
	_game.work.apply()
	if _game.works.count("solar")!=_solar+_added+1:
		error="Construction did not commission array %d"%(_added+1)
		return
	_added+=1
	_angle=_game.actor.yaw
	_pitch=_game.actor.pitch
	if _added<count:_aim(_added)
	else:_game.work.cancel()

func simulate(t:float)->void:
	if error!="" or not _game:return
	var fraction:=clampf(t/duration,0.,1.)
	match id:
		"habitat":
			_game.actor.yaw=.59+1.31*sin(TAU*fraction)
			_game.actor.pitch=-.15-.19*sin(fraction*PI)
		"factory":
			_game.actor.yaw=-.93-1.38*smoothstep(0.,1.,fraction)
			_game.actor.pitch=-.03+.13*sin(TAU*fraction)
		"construction":_construct(t,fraction)
		"crossing":
			_travel+=_last.distance_to(_game.actor.position)
			_last=_game.actor.position

func result()->Dictionary:
	var elapsed:float=_game.elapsed-_clock
	var delta:=_produced()-_output
	var voyage:Dictionary=_game.port.snapshot().voyage
	var flight_time:=float(voyage.get("seconds",0.))
	if elapsed<=0.:error="The reference colony did not advance"
	if id=="habitat" and not _game.actor.comfortable:error="Science wing is in vacuum"
	if id=="factory" and not _smoke and delta<=0:error="No workshop production during the sample"
	if id=="construction" and _added!=(1 if _smoke else COUNT):error="Incomplete construction pass · "+error
	if id=="crossing" and (_game.freight.train==0 or _travel<(.02 if _smoke else 900.)):
		error="The express failed to carry its passenger"
	if id=="ignition":
		if not _game.port.live_voyage() or flight_time<=0.:error="The flight did not start"
		elif not _smoke and flight_time<=Flight.IGNITION:error="The tanker did not reach ignition"
	return {"region_km":16,"seed":_game.world_seed,"source":CASES[id][2],"seconds_simulated":elapsed,
		"crew":_game.career.crew,"sites":_game.works.sites.size(),"links":_game.net.links.size(),
		"new_parcels":delta,"new_arrays":_added,"rail_m":_travel,"flights":_game.port.flights,
		"launch_active":_game.port.live_voyage(),"flight_seconds":flight_time,
		"ignited":flight_time>=Flight.IGNITION,"breathable":_game.actor.comfortable}

func release()->void:
	_game=null
