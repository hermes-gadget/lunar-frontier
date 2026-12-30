extends "res://scripts/vehicles/plume.gd"
## Nadir arrives under its own power. In local metres the four bell lips
## are the last dark rings of pod() in art/nadir/build.py, not the feet.
const BELLS:=["NE","SE","SW","NW"]
const RING:=.806
const SKIRT:=.691-.523
const EXIT_RADIUS:=.223
const CONTACT:=9.5
const HOLD:=2.
const LUNAR:=1.62
const THRUST:=4.82
const BRAKING:=THRUST-LUNAR
const SPRAY_START:=CONTACT-1.94
var _enabled:=true
var _shot:=-1
var _landing_eye:=Vector3.ZERO

static func velocity(seconds_left:float)->float:
	return BRAKING*maxf(0.,seconds_left-HOLD)

static func height(seconds_left:float)->float:
	var s:=maxf(0.,seconds_left-HOLD)
	return .5*BRAKING*s*s

# The landing site is fixed by the same district survey after a reload.
# Leave the print on the terrain when this short-lived burn is freed.
static func ground_pass(terrain:ShaderMaterial,site:Vector3,t:=CONTACT)->void:
	var erosion:=smoothstep(SPRAY_START,CONTACT,t)
	terrain.set_shader_parameter("bell_wash",Vector4(site.x,site.y,site.z,erosion))
	terrain.set_shader_parameter("bell_lip",Vector2(RING*sqrt(.5),EXIT_RADIUS))


func _directions()->Array[Vector3]:
	var axes:Array[Vector3]=[]
	for i in 4:
		var az:=PI*.25+i*PI*.5
		axes.append(Vector3(sin(az),0.,-cos(az)))
	return axes

func mount(w:Node)->void:
	name="Landing burn"
	position=w.geo.spawn
	_pad=self
	_height=w.geo.bed.top
	_bank=Node3D.new()
	_bank.name="Nadir engines"
	add_child(_bank)
	var axes:=_directions()
	for i in 4:
		var at:=axes[i]*RING+Vector3.UP*SKIRT
		_attach(BELLS[i],at,Vector3.DOWN,Vector3.ONE*EXIT_RADIUS,15.8,.48,Kind.BELL)
		var jet:Outlet=outlets[BELLS[i]]
		jet.lamp.omni_range=2.12
	_grains=MeshInstance3D.new()
	_grains.name="Surface grains"
	_grains.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var powder:=ShaderMaterial.new()
	powder.shader=GRAIN
	_grains.material_override=powder
	add_child(_grains)
	_landing_eye=Vector3(4.96,1.47,-9.53)
	var ground:=_floor_at(_landing_eye)
	_landing_eye.y=maxf(ground+1.38,_landing_eye.y)
	configure(w.particles)

func configure(density:int)->void:
	_enabled=density>0
	if _enabled:set_detail(density-1)
	elif detail<0:
		# Keep engine light and gas even when loose particles are off.
		# Defer all surface sampling until the setting is raised.
		for jet:Outlet in outlets.values():
			jet.field.mesh=_envelope(jet.run,jet.flare,SECTORS[0])
			jet.material.set_shader_parameter("taps",TAPS[0])
	_grains.visible=_enabled and _grains.mesh!=null

func _eject(i:int,rng:RandomNumberGenerator,axes:Array[Vector3])->Array:
	# A thin outward sheet, with the last grains leaving as the valves
	# close. There is no atmosphere to hold up a cloud after shutdown.
	var chip:=rng.randf()<.096
	var radius:=rng.randf_range(.009,.021) if chip else rng.randf_range(.004,.012)
	var fraction:=sqrt(rng.randf())
	var nozzle:=axes[i%4]
	var axis:=nozzle.rotated(UP,rng.randf_range(-.82,.82))
	var start:=nozzle*RING+axis*rng.randf_range(.14,1.46)*(1.36-fraction*.64)
	start.y=_floor_at(start)+radius+.006
	var speed:=rng.randf_range(2.2,6.) if chip else rng.randf_range(6.4,21.2)
	speed*=lerpf(.46,1.,fraction)
	var rise:=minf(1.39,speed*rng.randf_range(.039,.105))
	var v:=axis.rotated(UP,rng.randf_range(-.16,.16))*speed+UP*rise
	return [chip,radius,start,v,fraction*(CONTACT-SPRAY_START)]

func frame(w:Node,t:float,h:float)->void:
	_bank.position=UP*h
	ground_pass(w.geo.material,position,t)
	for jet:Outlet in outlets.values():
		var p:=jet.field.position
		var clearance:=maxf(0.,h+p.y-_floor_at(p))
		_fire(jet,.79 if t<CONTACT else 0.,t,clearance)
	_grains.visible=_enabled and t>=SPRAY_START and t<SPRAY_START+_last
	if _grains.visible:(_grains.material_override as ShaderMaterial).set_shader_parameter("age",t-SPRAY_START)
	_frame_camera(w,t,h)

func _frame_camera(w:Node,t:float,h:float)->void:
	var motion:float=w.actor.view_motion
	var pod:Vector3=w.pod.position
	var eye:Vector3
	var aim:Vector3
	var fov:float
	var shot:int
	if motion<=.01:
		shot=0
		eye=pod+Vector3(3.45,1.29,11.2)
		aim=pod+Vector3(.82,1.15,0.)
		fov=35.
	elif t<4.25:
		# Downrange, just off the Earth line.
		shot=1
		var u:=motion*t/4.25
		eye=pod+Vector3(3.12+.78*u,.08+1.07*u,11.37-1.3*u)
		aim=pod+Vector3(.26+.66*u,1.05,0.)
		fov=36.5-2.1*u
	elif t<8.06:
		shot=2
		var u:=motion*(t-4.25)/3.81
		eye=pod+Vector3(7.6-3.8*u,7.8-3.1*u,-7.9-.9*u)
		aim=pod+Vector3(-.44,.62+.29*u,.26)
		fov=39.5-3.8*u
	else:
		# Fixed ground camera tracks the last metres. Keep the contact
		# point and compressed landing gear in the same frame.
		shot=3
		eye=position+_landing_eye
		aim=pod+Vector3(.12,1.37-.27*h,0.)
		fov=32.+.9*h
	w.camera.fov=fov
	w.camera.look_at_from_position(eye,aim)
	if _shot!=shot:
		_shot=shot
		w.camera.reset_physics_interpolation()
