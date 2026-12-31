extends Node3D
## Controlled, silent downlink of the uncrewed Cairn deployment. No clock,
## ownership or save data live here. begin() prepares a hidden flight stage.
## Only an explicit sample() can take the screen.
const Cabin:=preload("res://scripts/frontier/orbit/structure_module.gd")
const Station:=preload("res://scripts/frontier/orbit/architecture.gd")
const Mechanism:=preload("res://scripts/frontier/orbit/deployment_frame.gd")
const Ship:=preload("res://scripts/frontier/orbit/oriole.gd")
const Dome:=preload("res://scripts/frontier/orbit/ride_sky.gd")
const Orbit:=preload("res://scripts/world/orbit.gd")
const DURATION:=12.
const CARD:=11.64
const STAGE:=Transform3D(Basis.IDENTITY,Vector3(0.,4096.,0.))
var station_factory:Callable
var limb:Orbit
var eye:Camera3D
var craft:Ship
var core:Cabin
var shot:=""
var pressure:=0.
var gap:=0.
var _world:Node
var _tier:=0
var _stage:Node3D
var _dome:Dome
var _mechanism:Mechanism
var _previous:Camera3D
var _last:=-1.
var _motion:=1.
var _nose:=Vector3.ZERO


func _single(root:Node3D)->Cabin:
	if not root or root.get_parent()!=null:return null
	# A later gallery replay may supply an expanded station. Use only its
	# private, nonphysical first cabin and keep the original room untouched.
	var candidates:Array[Node]=[root]
	candidates.append_array(root.find_children("*","Node3D",true,false))
	for node in candidates:
		var unit:=node as Cabin
		if not unit or unit.kind!="core" or unit.body:continue
		if unit!=root:
			unit.get_parent().remove_child(unit)
			root.free()
		for child in unit.get_children():
			if child is Cabin:child.free()
		unit.transform=Transform3D.IDENTITY
		return unit
	root.free()
	return null


func begin(world:Node,pad:Vector3,quality:int)->void:
	if _stage:end()
	_world=world
	_tier=quality
	_stage=Node3D.new()
	_stage.name="DeploymentDownlink"
	_stage.hide()
	add_child(_stage)
	_stage.top_level=true
	_stage.global_transform=STAGE
	_dome=Dome.new()
	_stage.add_child(_dome)
	_dome.mount(world,quality,pad,limb)
	limb=_dome.limb
	if station_factory.is_valid():core=_single(station_factory.call(quality) as Node3D)
	if not core:core=Station.make("core",quality,false) as Cabin
	_stage.add_child(core)
	_mechanism=Mechanism.new()
	_mechanism.bind(core)
	craft=Ship.new()
	craft.name="Oriole"
	craft.riding=true
	_stage.add_child(craft)
	craft.make(quality)
	_dome.isolate(core)
	_dome.isolate(craft)
	eye=Camera3D.new()
	eye.name="Inspection"
	eye.cull_mask=Dome.LAYER
	eye.environment=_dome.environment
	eye.near=.035
	eye.far=450.
	# A newly entered Camera3D can become current if a viewport has no
	# active camera. Defer attaching it until an actual downlink frame.
	_last=-1.
	shot=""
	pressure=0.
	gap=0.


func _carrier(t:float)->void:
	var age:=maxf(0.,t-2.889)
	gap=.21*age+.126*age*age
	var drift:=smoothstep(3.54,CARD,t)
	_nose=Vector3(6.016*drift,2.635*drift,6.+gap)
	var axis:=Basis(Vector3.UP,.144*drift)*Basis(Vector3.BACK,-.051*drift)
	axis*=Basis(Vector3.RIGHT,-PI*.5-.044*drift)
	craft.transform=Transform3D(axis,_nose-axis.y*Ship.NOSE)
	craft.capture(1.-smoothstep(1.793,2.884,t))
	var impulse:=smoothstep(3.386,3.563,t)-smoothstep(3.775,4.126,t)
	impulse-=smoothstep(8.663,8.945,t)-smoothstep(9.108,9.434,t)
	craft.trim(.79*impulse)
	craft.sample(.414*(1.-smoothstep(.281,1.68,t)),0.,t)


func _take(label:String,at:Vector3,target:Vector3,degrees:float,roll:=0.)->void:
	var aspect:=maxf(.75,get_viewport().get_visible_rect().size.aspect())
	var span:=tan(deg_to_rad(degrees)*.5)*maxf(1.,16./(9.*aspect))
	var lens:=Basis.looking_at(target-at)*Basis(Vector3.BACK,deg_to_rad(roll)*_motion)
	eye.transform=Transform3D(lens,at)
	eye.fov=clampf(rad_to_deg(2.*atan(span)),12.,119.)
	shot=label


func _camera(t:float)->void:
	if t<2.22:
		var p:=t/2.22
		var at:=Vector3(29.93,10.64,17.92).lerp(Vector3(23.827,10.03,15.63),p)
		var aim:=Vector3(0.,.374,10.932-3.442*smoothstep(.267,.863,p))
		_take("Delivery",at,aim,46.2-.42*p,-5.6+3.6*p)
	elif t<3.47:
		var p:=(t-2.22)/1.25
		var at:=Vector3(6.325,4.54,9.052).lerp(Vector3(5.954,3.295,8.713),p)
		_take("Release",at,Vector3(1.531,1.705,6.077+gap*.305),35.2,2.)
	elif t<5.972:
		var p:=(t-3.47)/2.502
		var at:=Vector3(13.56,4.77,8.7).lerp(Vector3(15.98,6.274,6.458),p)
		_take("Vestibules",at,Vector3(1.693,.839,.123),48.6-3.36*p,-7.+2.7*p)
	elif t<7.842:
		var p:=(t-5.972)/1.87
		var at:=Vector3(-7.6,14.85,10.912).lerp(Vector3(-8.86,13.7,11.38),p)
		_take("Collectors",at,Vector3.UP*2.448,42.7,8.-4.*p)
	elif t<9.233:
		var p:=(t-7.842)/1.391
		var at:=Mechanism.LAMP+Vector3(1.641-.346*p,.72-.116*p,1.982-.292*p)
		var aim:=Mechanism.LAMP+Vector3(-.147,-.252,.114)
		_take("Pressure",at,aim,37.9,2.)
	elif t<10.454:
		var p:=(t-9.233)/1.221
		var at:=Vector3(-.442,.05,-.979).lerp(Vector3(-.242,.099,-.781),p)
		var aim:=Vector3(.202,-1.471,3.937).lerp(Vector3(.07,-1.446,3.883),p)
		_take("Dock 01",at,aim,81.6,-2.+3.*p)
	else:
		# The ring lip remains in the foreground. At CARD the station,
		# optics and the atlas all settle on this one end-card composition.
		var at:=craft.transform*Vector3(2.573,13.062,3.618)
		_take("Ready",at,Vector3(-.831,.935,0.),47.8,-6.4)


func sample(u:float)->void:
	if not _stage:return
	var t:=minf(CARD,DURATION*clampf(u,0.,1.)) if is_finite(u) else 0.
	if _last<0.:
		_previous=get_viewport().get_camera_3d()
		_stage.add_child(eye)
		_stage.show()
	if _tier!=_world.quality:
		_tier=_world.quality
		_dome.refresh(_tier)
	_motion=clampf(_world.actor.view_motion,0.,1.)
	_dome.stage(Dome.ALTITUDE,Dome.RANGE+Dome.RATE*(t-CARD))
	_mechanism.sample(t)
	pressure=_mechanism.pressure
	_carrier(t)
	var old:=shot
	_camera(t)
	if not eye.current:eye.make_current()
	if old!=shot or absf(t-_last)>.242:
		eye.reset_physics_interpolation()
		craft.reset_physics_interpolation()
		core.reset_physics_interpolation()
	_last=t


func detach_limb()->Orbit:
	if not _stage:return null
	limb=null
	return _dome.detach_limb()


func end()->void:
	if not _stage:return
	_stage.hide()
	if eye.is_inside_tree() and eye.current:
		if is_instance_valid(_previous) and _previous.is_inside_tree():
			_previous.make_current()
			_previous.reset_physics_interpolation()
		else:eye.clear_current(false)
	eye.environment=null
	if not eye.get_parent():eye.free()
	_stage.free()
	_stage=null
	_dome=null
	_mechanism=null
	_previous=null
	_world=null
	core=null
	craft=null
	eye=null
	limb=null
	station_factory=Callable()



func _exit_tree()->void:
	# A cancelled prewarm may free the owner without ever mounting a lens.
	if is_instance_valid(eye) and not eye.get_parent():
		eye.free()
		eye=null
