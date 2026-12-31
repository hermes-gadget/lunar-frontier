extends RefCounted
## All positions and velocities are station-local. Fly the active camera
## in the native window, sharing the seat's private render layer. A remote
## stage keeps the walkable hull clear of the Moon's streaming colliders.
const Structure:=preload("res://scripts/frontier/orbit/architecture.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Kit:=preload("res://scripts/frontier/industry/fittings.gd")
const SKY:="res://scripts/frontier/orbit/ride_sky.gd"
const BUILD:=Vector3(2.32,-.52,-3.1)
const RETURN:=Vector3(-2.32,-.52,-3.1)
const GATE:=Vector3(0.,0.,5.78)
var o
var scene:Node3D
var dome
var eye:Camera3D
var person:CharacterBody3D
var vessel:Node3D
var at:=Vector3.ZERO
var velocity:=Vector3.ZERO
var yaw:=0.
var pitch:=0.
var assisted:=true
var _time:=0.
var _level:=-1

func snapshot()->Dictionary:
	return {"at":at,"v":velocity,"yaw":yaw,"pitch":pitch,"assisted":assisted}

func restore(p:Dictionary)->void:
	if p.is_empty():return
	at=p.at
	velocity=p.v
	yaw=p.yaw
	pitch=p.pitch
	assisted=p.get("assisted",true)

func entry()->void:
	at=Vector3(0.,.22,4.14)
	velocity=Vector3.ZERO
	yaw=0.
	pitch=-.059

func _label(root:Node3D,text:String,p:Vector3,turn:float,size:float)->void:
	var tag:=Label3D.new()
	tag.text=text
	tag.font_size=66
	tag.pixel_size=size
	tag.modulate=Color("c3f1e1")
	tag.outline_size=0
	tag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tag.position=p
	tag.rotation.y=turn
	root.add_child(tag)

func cap(node:Node3D,index:int,solid:bool,label:String)->void:
	var door:=Node3D.new()
	door.name="Seal"+str(index)
	node.add_child(door)
	door.rotation.y=index*PI*.5
	door.position=-door.basis.z*5.89
	var t:=Kit.new()
	for signum:float in [-1.,1.]:
		t.put("box","shell",Vector3(.746*signum,0.,-.064),Vector3(1.478,3.17,.147))
		t.put("box","alloy",Vector3(.181*signum,0.,.047),Vector3(.32,3.038,.092))
		t.put("box","dark",Vector3(.03*signum,0.,.091),Vector3(.05,3.044,.03))
		for edge:float in [-1.,1.]:
			t.put("box","cold",Vector3(.836*signum,.962*edge,.023),Vector3(.907,.044,.04))
			t.put("box","amber",Vector3(.495*signum,1.192*edge,.037),Vector3(.218,.098,.064))
		t.rod(Vector3(.759*signum,-.315,.112),Vector3(.759*signum,.315,.112),.05,"amber")
		for part:float in [-.316,.316]:
			t.rod(Vector3(.759*signum,part,-.019),Vector3(.759*signum,part,.123),.062,"dark")
	t.put("box","index",Vector3(0.,.566,.136),Vector3(1.97,.414,.096))
	t.flush(door)
	_label(door,label,Vector3(0.,.566,.195),0.,.00336)
	if solid:
		var wall:=Solid.fixed(door,"PressureSeal")
		wall.collision_layer=1
		wall.collision_mask=0
		Solid.box(wall,Vector3.ZERO,Vector3(3.21,3.33,.22))

func assemble(level:int,solid:bool)->Node3D:
	var core:=Structure.make("core",level,solid)
	for i in 4:cap(core,i,solid,["SPINE   /   01","PORT   /   02","DOCK   /   01","FIELD   /   04"][i])
	return core

func showcase(level:int)->Node3D:
	return assemble(level,false)

func _kit(level:int)->void:
	if vessel:
		scene.remove_child(vessel)
		vessel.queue_free()
	vessel=assemble(level,true)
	scene.add_child(vessel)
	if dome:dome.isolate(vessel)
	_level=level

func _background(limb:Node3D)->void:
	if DisplayServer.get_name()!="headless" and ResourceLoader.exists(SKY):
		var script=load(SKY)
		if script and script.can_instantiate():
			dome=script.new()
			scene.add_child(dome)
			dome.mount(o.w,o.w.quality,o.home,limb)
			dome.stage(98000.,112000.)
			eye.cull_mask=dome.LAYER
			eye.environment=dome.environment
			return
	# Headless QA and renderers without a chart still require cabin light.
	if limb:limb.queue_free()
	var fallback:=Environment.new()
	fallback.background_mode=Environment.BG_COLOR
	fallback.background_color=Color.BLACK
	fallback.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	fallback.ambient_light_color=Color("b0cae4")
	fallback.ambient_light_energy=.35
	eye.environment=fallback
	var sun:=DirectionalLight3D.new()
	scene.add_child(sun)
	sun.rotation=Vector3(-.56,1.7,0.)
	sun.shadow_enabled=o.w.quality>0

func mount(limb:Node3D)->void:
	if scene:return
	var w=o.w
	scene=Node3D.new()
	scene.name="OccupiedCairn"
	o.add_child(scene)
	scene.top_level=true
	scene.global_position=Vector3.UP*4096.
	eye=Camera3D.new()
	eye.near=.045
	eye.far=3200.
	scene.add_child(eye)
	eye.make_current()
	_resize()
	person=CharacterBody3D.new()
	person.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	person.wall_min_slide_angle=.001
	person.safe_margin=.002
	person.collision_layer=2
	person.collision_mask=1
	scene.add_child(person)
	var sphere:=SphereShape3D.new()
	sphere.radius=.308
	var shape:=CollisionShape3D.new()
	shape.shape=sphere
	person.add_child(shape)
	person.position=at
	person.reset_physics_interpolation()
	_background(limb)
	_kit(w.quality)
	_camera()
	eye.reset_physics_interpolation()

func _resize()->void:
	var w=o.w
	eye.fov=w.fov

func unmount()->Node3D:
	var limb:Node3D=dome.detach_limb() if dome else null
	if scene:
		o.w.camera.make_current()
		o.w.camera.reset_physics_interpolation()
		eye.environment=null
		scene.hide()
		scene.queue_free()
	dome=null
	scene=null
	vessel=null
	eye=null
	person=null
	return limb

func _camera()->void:
	eye.position=at
	eye.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func _move(dt:float,enabled:bool)->void:
	var c=o.w.controls
	var wanted:=Vector3.ZERO
	var stop:bool=not enabled or c.held("action")
	if enabled:
		var turn:Vector2=c.look(dt)
		yaw=wrapf(yaw-turn.x,-PI,PI)
		pitch=clampf(pitch-turn.y,-1.548,1.548)
		_camera()
		var move:Vector2=c.walk()
		var vertical:=float(c.held("jump"))-float(c.held("slow"))
		wanted=(eye.basis*Vector3(move.x,0.,move.y)+Vector3.UP*vertical).limit_length(1.)
	if stop or (not wanted and assisted):velocity=velocity.move_toward(Vector3.ZERO,dt*(5. if stop else 2.85))
	elif wanted:velocity=(velocity+wanted*dt*2.15).limit_length(3.55 if c.held("run") else 1.95)
	person.velocity=velocity
	person.move_and_slide()
	velocity=person.velocity
	at=person.position
	if at.length()>12.:
		entry()
		person.position=at
	_camera()

func tick(dt:float,enabled:=true)->void:
	if not scene:return
	_resize()
	if _level!=o.w.quality:
		if dome:dome.refresh(o.w.quality)
		_kit(o.w.quality)
	_move(dt,enabled)
	Structure.animate(vessel,"core",o.age(),true)

func safe()->bool:return true
func at_gate()->bool:return at.distance_to(GATE)<3.35

func stow()->String:
	var stock:Dictionary=o.w.pilot.cargo.duplicate()
	if not stock:return "Pack empty"
	var all:Dictionary=o.dry().duplicate()
	o.M.add(all,o.routes.inbound().stock)
	o.M.add(all,stock)
	if not o.M.Holds.fits(o.w.net.items,all,o.cells(),o.limit()):return "Clear an orbital rack"
	for k in stock:o.w.pilot.take(k,stock[k])
	o.M.add(o.dry(),stock)
	return "Bag stowed in Cairn"

func prompt()->String:
	if at_gate():return "Boarding collar"
	if at.distance_to(RETURN)<2.52 and at.x<0.:return "Return capsule"
	if at.distance_to(BUILD)<2.52:return "Station controls"
	return "Station log"

func handle(event:InputEvent)->void:
	var w=o.w
	var c=w.controls
	if c.pressed(event,"camera"):assisted=not assisted
	elif c.pressed(event,"inventory"):w.book.open("orbit",{"mode":"stock"})
	elif c.pressed(event,"log") or c.pressed(event,"build") or c.pressed(event,"use"):
		var mode:="port"
		if c.pressed(event,"use") and prompt()=="Return capsule":mode="escape"
		w.book.open("orbit",{"mode":mode})
