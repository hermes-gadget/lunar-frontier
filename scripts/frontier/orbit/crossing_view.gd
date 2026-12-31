extends Node3D
## A passenger crossing is a view of one accepted service. Every cut,
## gear stroke and valve is sampled from the saved journey fraction.
## Nothing here dispatches vehicles, advances the shift or moves the pilot.
enum { DIRECTOR, PASSENGER }

const Ship:=preload("res://scripts/frontier/orbit/oriole.gd")
const Station:=preload("res://scripts/frontier/orbit/architecture.gd")
const Dome:=preload("res://scripts/frontier/orbit/ride_sky.gd")
const Seat:=preload("res://scripts/frontier/orbit/ride_window.gd")
const Orbit:=preload("res://scripts/world/orbit.gd")
const Optics:=preload("res://scripts/world/field_optics.gd")
const UP_TIME:=26.
const DOWN_TIME:=22.
const LIMB:=.32
const FINAL:=.55
const CONTACT:=.955
const PORT:=Vector3(0.,0.,6.)
const CRADLE:=Vector3(0.,3.30,0.)
const STAGE:=Transform3D(Basis.IDENTITY,Vector3(0.,4096.,0.))

## Supply the actual non-physical station assembly and optional warm
## terrain before begin(). The caller still owns every surface rig.
var station_factory:Callable
var limb:Orbit
var mode:=DIRECTOR
var shot:=""
var throttle:=0.
var altitude:=0.
var gap:=INF
var eye:Camera3D
var craft:Ship
var _world:Node
var _up:=true
var _source:=Transform3D.IDENTITY
var _capsule:=false
var _tier:=0
var _active:=false
var _previous:Camera3D
var _resources:Node3D
var _cover:Environment
var _space:Node3D
var _dome:Dome
var _station:Node3D
var _window:Seat
var _guide:Array[SpotLight3D]=[]
var _roofs:Array[AABB]=[]
var _mask:=1
var _side:=1.
var _door:=1.
var _porthole:=1.
var _aspect:=16./9.
var _motion:=1.
var _time:=0.
var _last:=-1.
var _cut:=""
var _frame:=Transform3D.IDENTITY
var _local:=Transform3D.IDENTITY


func begin(world:Node,up:bool,source:Transform3D,quality:int,capsule:bool)->void:
	_world=world
	_up=up
	_source=source.orthonormalized()
	_tier=quality
	_capsule=capsule
	_previous=get_viewport().get_camera_3d()
	_mask=world.camera.cull_mask
	if not _mask:_mask=(1<<20)-1
	_resources=Node3D.new()
	_resources.name="Crossing"
	add_child(_resources)
	_resources.top_level=true
	_resources.global_transform=Transform3D.IDENTITY
	eye=Camera3D.new()
	eye.name="Passenger"
	_resources.add_child(eye)
	_cover=world.lighting.env.duplicate()
	_cover.ambient_light_energy=1.02
	_cover.ambient_light_color=Color("8694ad")
	_pad_view()
	_space=Node3D.new()
	_space.name="FlightStage"
	_space.transform=STAGE
	_space.hide()
	_resources.add_child(_space)
	_dome=Dome.new()
	_space.add_child(_dome)
	_dome.mount(world,quality,source.origin,limb)
	limb=_dome.limb
	_build_station()
	craft=Ship.new()
	craft.name="Lifeboat" if capsule else "Oriole"
	craft.riding=true
	craft.capsule=capsule
	_resources.add_child(craft)
	craft.make(quality)
	_window=Seat.new()
	_resources.add_child(_window)
	_window.make(capsule)
	_active=true


func _pad_view()->void:
	# The two diagonals stay inside the apron. Put the lit nameplate
	# towards the spectator and choose the busier window for the passengers.
	var solar:Vector3=_source.basis.transposed()*_world.lighting.direction
	_side=1. if solar.x>=0. else -1.
	_door=1. if solar.z>=0. else -1.
	_porthole=_door
	var weighted:=0.
	for site:Dictionary in _world.works.sites.values():
		var point:Vector3=_source.affine_inverse()*site.pos
		if point.length_squared()>140.*140.:continue
		if site.kind=="pad" and point.length_squared()<36.:continue
		if site.kind not in ["pad","power","pylon","junction"]:
			weighted+=point.z/(point.length_squared()+64.)
		if point.length_squared()<66.*66.:
			_roofs.append(_world.works.box(site))
	if absf(weighted)>.001:_porthole=signf(weighted)


func _build_station()->void:
	if station_factory.is_valid():_station=station_factory.call(_tier)
	if not _station:_station=Station.make("core",_tier,false)
	_space.add_child(_station)
	if _capsule:
		# The fired capsule leaves the real retention ring behind it.
		var spare:=_station.find_child("ReturnCapsule",true,false) as Node3D
		if spare:spare.hide()
	else:
		for s:float in [-1.,1.]:
			var lamp:=SpotLight3D.new()
			lamp.position=PORT+Vector3(2.204*s,0.,.056)
			lamp.basis=Basis.looking_at(Vector3(.27*s,.08,1.))
			lamp.spot_angle=57.
			lamp.spot_range=13.
			lamp.light_color=Color("ffe1c4" if s<0. else "c6e4ff")
			lamp.light_specular=.47
			lamp.hide()
			_station.add_child(lamp)
			_guide.append(lamp)
	_dome.isolate(_station)


func _clearance(point:Vector3)->Vector3:
	# Survey the actual observation point. On emergency return the old
	# pad may be gone and a rooftop may now occupy the intended sightline.
	var p:=_source*point
	p.y=maxf(p.y,_world.geo.height(p.x,p.z)+1.6)
	for box:AABB in _roofs:
		var dx:=maxf(box.position.x-p.x,p.x-box.end.x)
		var dz:=maxf(box.position.z-p.z,p.z-box.end.z)
		var rise:=box.end.y+1.-p.y
		if rise>0.:p.y+=rise*(1.-smoothstep(.2,4.,maxf(dx,dz)))
	return _source.affine_inverse()*p


func _refresh()->void:
	_motion=clampf(_world.actor.view_motion,0.,1.)
	_aspect=maxf(.5,get_viewport().get_visible_rect().size.aspect())
	if _tier!=_world.quality:
		_tier=_world.quality
		_dome.refresh(_tier)
	Optics.copy_lens(_world.lighting.env,_cover)


func _take(key:String,pose:Transform3D,angle:float,onboard:=false)->void:
	shot=key
	var lens:=_frame*pose
	if onboard:
		lens=_window.seat(lens,_aspect,_time,_motion,throttle)
		eye.fov=Seat.FOV
	else:
		_window.hide()
		var width:=maxf(1.,(16./9. if key=="Cairn" else 1.57)/_aspect)
		eye.fov=clampf(rad_to_deg(2.*atan(tan(deg_to_rad(angle)*.5)*width)),13.,117.)
	eye.global_transform=lens
	if not eye.current:eye.make_current()


func _look(key:String,at:Vector3,focus:Vector3,fov:float,roll:=0.)->void:
	var basis:=Basis.looking_at(focus-at)*Basis(Vector3.BACK,deg_to_rad(roll)*_motion)
	_take(key,Transform3D(basis,at),fov)


func _seat(key:String,at:Vector3,forward:Vector3,roll:=0.)->void:
	var basis:=Basis.looking_at(forward)*Basis(Vector3.BACK,deg_to_rad(roll)*_motion)
	_take(key,Transform3D(basis,at),Seat.FOV,true)


func _set_stage(orbital:bool)->void:
	_frame=STAGE if orbital else _source
	if _space.visible==orbital and _last>=0.:return
	_space.visible=orbital
	_dome.isolate(craft,Dome.LAYER if orbital else 1)
	eye.cull_mask=(Dome.LAYER if orbital else (_mask & ~Dome.LAYER)) | Seat.LAYER
	eye.environment=_dome.environment if orbital else _cover
	eye.near=.047
	eye.far=450. if orbital else maxf(8500.,_world.camera.far)


func _pose(local:Transform3D,extension:float,lock:=0.,trim:=0.)->void:
	_local=local
	craft.global_transform=_frame*local
	craft.above_deck=INF if _space.visible else altitude
	craft.capture(lock)
	craft.trim(trim)
	craft.sample(throttle,extension,_time)


func _surface(s:float)->void:
	# The only terrain in this sequence is the player's actual survey,
	# including their machinery, rail stock and accumulated earthworks.
	if _up and s>.027:_dome.prepare(false)
	var run:=s*(UP_TIME if _up else DOWN_TIME)
	altitude=Ship.lift(run)
	throttle=Ship.burn(run)
	gap=INF
	_pose(Transform3D(Basis.IDENTITY,Vector3.UP*altitude),Ship.gear(run))
	if mode==PASSENGER or (s>=.146 and s<.221):
		var dip:=deg_to_rad(19.+35.*smoothstep(.047,.254,s))
		var port:=Vector3.BACK*_porthole
		var cabin:=Vector3.UP*(1.67 if _capsule else 11.27)+port*(2.07 if _capsule else 3.04)
		var look:=port*cos(dip)-Vector3.UP*sin(dip)
		_seat("Ground window",_local*cabin,look,1.7*_porthole)
		return
	if s<.146:
		var advance:=smoothstep(0.,.146,s)*_motion
		var offset:=Vector3(_side*(8.36-1.06*advance),4.16+2.63*advance,_door*11.62)
		var focus:=_local.origin+Vector3.UP*6.065
		# The four nearest shoes, not the axis through the cargo decks,
		# set the lower limit while the lens is inside the apron.
		var fov:=82.5-12.*smoothstep(5.,24.,altitude)
		if _capsule:
			offset=Vector3(_side*(4.57-.53*advance),1.93+.71*advance,_door*5.04)
			focus=_local.origin+Vector3.UP*(.754+.314*smoothstep(4.,15.,altitude))
			fov=46.6-4.*smoothstep(3.,18.,altitude)
		offset.y+=altitude*(.85 if _capsule else .62)
		_look("Apron",_clearance(offset),focus,fov)
		return
	var u:=smoothstep(.221,LIMB,s)*_motion
	var lift:=Vector3.UP*(7.33 if _capsule else 19.77)
	var boom:=Vector3(.521*_side,0.,.854*_porthole).rotated(Vector3.UP,.31*(u-.5))
	var range_m:=(5.43+2.24*u) if _capsule else (18.52+5.19*u)
	var target:=_local.origin+Vector3.UP*(.42 if _capsule else 8.1-.29*u)
	var at:=_local.origin+boom*range_m+lift
	_look("Over the yard",_clearance(at),target,40. if _capsule else 53.,2.7-3.8*u)


func _high(s:float)->void:
	_station.hide()
	var p:=clampf((s-LIMB)/(FINAL-LIMB),0.,1.)
	var travel:=p*p*(3.-2.*p)
	var slide:=lerpf(.43,travel,_motion)
	var range_m:=lerpf(23200.,Dome.RANGE-(1.-FINAL)*UP_TIME*Dome.RATE,p)
	altitude=lerpf(18400.,Dome.ALTITUDE,travel)
	_dome.stage(altitude,range_m)
	gap=INF
	throttle=lerpf(.97,.61,smoothstep(.66,1.,p))
	# A new interval of the compressed trajectory, not a 98 km movement
	# of the surface camera. Match the Moon's local direction of travel.
	var basis:=Basis(Vector3.FORWARD,deg_to_rad(49.+31.*travel))
	basis=basis*Basis(Vector3.UP,deg_to_rad(8.-14.*slide))
	var origin:=-basis.y*(1.29 if _capsule else 7.38)
	_pose(Transform3D(basis,origin),0.)
	if mode==PASSENGER:
		var window:=_local*Vector3(0.,1.67 if _capsule else 11.27,-2.18 if _capsule else -3.18)
		var look:=Vector3(-.376,lerpf(-.456,-.061,slide),-1.)
		_seat("Limb window",window,look,lerpf(6.,-3.,slide))
		return
	var bearing:=deg_to_rad(lerpf(-19.,31.,slide))
	var elevation:=deg_to_rad(lerpf(27.,6.1,slide))
	var side:=Vector3(sin(bearing)*cos(elevation),sin(elevation),cos(bearing)*cos(elevation))
	var distance:=(6.86 if _capsule else 18.77)*(1.-.09*sin(PI*slide))
	var look_at_point:=Vector3.UP*(-.25 if _capsule else .29-.67*smoothstep(.45,.95,slide))
	var fov:=49. if _capsule else 56.-10.*smoothstep(.27,.79,slide)
	_look("Lunar limb",side*distance,look_at_point,fov,lerpf(-5.,3.,slide))


func _align(s:float)->void:
	# Axial closing rate tends to 21 cm/s at contact. Trim jets face
	# outboard and cease well before the two pressure seals meet.
	var left:=maxf(0.,CONTACT-s)*24.
	gap=.21*left+.046*left*left*left
	var settling:=1.-smoothstep(FINAL,.786,s)
	var misalignment:=Vector3(1.38,.824,0.)*settling
	var roll:=Basis(Vector3.BACK,-.09*settling)
	var yaw:=Basis(Vector3.UP,.084*settling)
	var axis:=roll*yaw*Basis(Vector3.RIGHT,-PI*.5)
	var nose:=PORT+Vector3.BACK*gap+misalignment
	var trim:=smoothstep(.584,.608,s)-smoothstep(.621,.635,s)
	trim-=.65*(smoothstep(.693,.705,s)-smoothstep(.716,.731,s))
	var locks:=smoothstep(CONTACT,.992,s)
	_pose(Transform3D(axis,nose-axis.y*Ship.NOSE),0.,locks,trim*.82)
	for lamp in _guide:
		lamp.visible=gap<13.
		if lamp.visible:lamp.light_energy=1.43*(1.-smoothstep(4.,13.,gap))


func _station_view(s:float)->void:
	_align(s)
	if mode==PASSENGER or (s>=.683 and s<.796):
		# Look over the raised forward blister. The actual capture ring
		# enters the bottom of the glass as the +Z vestibule fills the view.
		var window:=_local*Vector3(.374,11.079,3.334)
		var target:=Vector3(-.23,2.19,3.48)
		_seat("Arrival window",window,target-window,-2.84*(1.-smoothstep(.64,.946,s)))
		return
	var side:=1. if _dome.day.x>=0. else -1.
	if s<.683:
		var sweep:=smoothstep(FINAL,.683,s)*_motion
		var target:=Vector3(0.,.51,(15.+gap)*.5+(.053-.037*sweep)*(27.+gap))
		var radial:=Vector3(side,.42-.16*sweep,.51-.23*sweep).normalized()
		var eye_at:=target+radial*(.851*(27.+gap)+5.)
		_look("Cairn",eye_at,target,42.7,side*(7.3-3.4*sweep))
	elif s<.906:
		var u:=smoothstep(.796,.906,s)*_motion
		var eye_at:=Vector3(side*(15.25-3.55*u),6.97-1.68*u,12.55+.28*gap-3.*u)
		_look("Final approach",eye_at,PORT+Vector3(0.,-.363-.275*u,.5*gap),37.7-3.4*u,-3.4*side)
	else:
		# Centre the forward diagonal register and its moving locking shoe.
		var u:=smoothstep(.906,1.,s)*_motion
		var diagonal:=Vector3(side,1.,0.).normalized()
		var target:=PORT+diagonal*1.817+Vector3.BACK*(.324+.5*gap)
		var lens:=PORT+diagonal*(7.94-.832*u)+Vector3.BACK*(2.431-u)
		_look("Capture",lens,target,35.,side*3.)


func _rescue(s:float)->void:
	# The emergency cabin springs clear of its own roof collar. Start
	# powered departure only when the compact jets clear the mother ship.
	var run:=maxf(.976-s,0.)*DOWN_TIME
	gap=run*.72+run*run*.179
	throttle=.62*smoothstep(2.25,4.7,gap)
	var turn:=smoothstep(.6,7.9,run)
	var frame:=Basis(Vector3.FORWARD,.451*turn)
	var where:=CRADLE+Vector3(.065*gap*turn,gap,.311*gap*turn)
	_pose(Transform3D(frame,where),0.)
	if mode==PASSENGER:
		var window:=_local*Vector3(0.,1.67,2.084)
		_seat("Release window",window,Vector3(4.2,1.6,5.4)-window)
		return
	if s>.82:
		var eye_at:=Vector3(7.2,7.54,7.871)+Vector3.UP*gap*.54
		var aim:=where+Vector3.UP*(1.17-gap*.18)
		_look("Roof release",eye_at,aim,34.+gap*2.)
	else:
		var target:=where*.51+Vector3.UP
		var eye_at:=target+Vector3(16.+gap*.58,10.+gap*.115,13.+gap*.73)
		_look("Escape",eye_at,target,44.,-5.3)


func _orbit(s:float)->void:
	if s<FINAL:
		_high(s)
		return
	_station.show()
	altitude=Dome.ALTITUDE
	throttle=0.
	var t:=(_time-UP_TIME) if _up else _time
	_dome.stage(altitude,Dome.RANGE+t*Dome.RATE)
	Station.animate(_station,"core",_time,true)
	if _capsule:_rescue(s)
	else:_station_view(s)


func sample(u:float)->void:
	if not _active:return
	u=clampf(u,0.,1.)
	_time=u*(UP_TIME if _up else DOWN_TIME)
	var s:=u if _up else 1.-u
	_refresh()
	_set_stage(s>=LIMB)
	if _space.visible:_orbit(s)
	else:_surface(s)
	if _cut!=shot or absf(_last-u)>.024:
		eye.reset_physics_interpolation()
		craft.reset_physics_interpolation()
		_window.reset_physics_interpolation()
		_cut=shot
	_last=u


func cycle()->int:
	mode=PASSENGER if mode==DIRECTOR else DIRECTOR
	if _last>=0.:sample(_last)
	return mode


func detach_limb()->Orbit:
	if not _active:return null
	limb=null
	return _dome.detach_limb()


func end()->void:
	if not _active:return
	_active=false
	# Do not steal the screen from a newly restored camera if a late
	# teardown lands on the same frame. No property of the pilot camera
	# was changed by this sequence, including its own compositor.
	_resources.hide()
	if eye.current:
		if is_instance_valid(_previous) and _previous.is_inside_tree():
			_previous.make_current()
			_previous.reset_physics_interpolation()
		else:eye.clear_current(false)
	eye.environment=null
	_resources.free()
	_cover=null
	_guide.clear()
	limb=null
	station_factory=Callable()
