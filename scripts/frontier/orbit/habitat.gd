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
const ANCHOR:=Vector3(1.21,5.52,-.82)
const SPOOL:=86.
var hull:=preload("res://scripts/frontier/orbit/hull.gd").new()
var hand:=preload("res://scripts/frontier/orbit/gantry_hand.gd").new()
var rim:=preload("res://scripts/frontier/orbit/rim_motion.gd").new()
var eva:=false
var _returning:=false
var _burn:=false
var destination:=0
var survey:=preload("res://scripts/frontier/orbit/survey.gd").new()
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
	return {"at":at,"v":velocity,"yaw":yaw,"pitch":pitch,"assisted":assisted,
		"eva":eva,"route":destination,"returning":_returning,"rim":rim.snapshot()}

func restore(p:Dictionary)->void:
	if p.is_empty():return
	at=p.at
	velocity=p.v
	yaw=p.yaw
	pitch=p.pitch
	assisted=p.get("assisted",true)
	eva=p.get("eva",false)
	destination=p.get("route",0)
	_returning=p.get("returning",false)
	rim.clear()
	rim.restore(p.get("rim",{}))

func entry(dock:=0)->void:
	var socket:Transform3D=o.station.collar(dock)
	rim.clear()
	eva=false
	_returning=false
	_burn=false
	at=socket*Vector3(0.,.22,-1.86)
	velocity=Vector3.ZERO
	yaw=atan2(socket.basis.z.x,socket.basis.z.z)
	pitch=-.059

func spin_angle()->float:
	var l=o.station.life
	return fposmod(l.phase+l.speed*(l.service+o._clock),TAU)

func plan(design:String)->String:return hand.choose(self,design)

func fill_tank()->String:
	if o.where!="orbit" or not safe():return "Use the station manifold inside"
	var p=o.w.pilot
	if p.reserve>=p.capacity()-.001:return "Tank full"
	var life=o.station.life
	if life.water<1.:life.refill()
	var amount:=minf(maxf(0.,life.water-60.*life.crew),p.capacity()-p.reserve)
	if amount<=0.:return "Deliver air or oxygen packs to Cairn"
	p.reserve+=amount
	life.water-=amount
	o.w.audio.one("latch","Vehicles",-6.,1.3)
	return "Transferred %ds of air"%roundi(amount)

func airlock()->String:
	if o.where!="orbit" or o.station.project or o.boarding():return "Finish passage or assembly first"
	if eva:
		_returning=true
		return ""
	if rim.active or at.length()>9.:return "Return to Cairn's core airlock"
	if o.w.pilot.reserve<45.:return "Fill the suit to at least 45s"
	at=ANCHOR+Vector3(0.,1.26,-.56)
	person.position=at
	velocity=Vector3.ZERO
	yaw=0.
	pitch=-.38
	eva=true
	o.w.audio.one("latch","Vehicles",-5.,.78)
	_camera()
	person.reset_physics_interpolation()
	eye.reset_physics_interpolation()
	return ""

func air_seconds()->int:
	var w=o.w
	return ceili(w.pilot.reserve/(w.pilot.air_rate(w.career.has("life"),false,true)*(2. if _burn else 1.)))

func breathe(dt:float)->void:
	if not eva:return
	var p=o.w.pilot
	var cost:float=p.air_rate(o.w.career.has("life"),false,true)*(2. if _burn else 1.)
	p.reserve=maxf(0.,p.reserve-cost*dt)
	if p.reserve<26. and not _returning:
		hand.cancel(self)
		_returning=true
		o.station.signal_event("Automatic recovery","Low suit reserve   ·   Hauling in the tether")

func _winch(dt:float)->void:
	var deck:=ANCHOR+Vector3.UP*2.45
	var sky:=Vector3(at.x,maxf(at.y,deck.y+1.5),at.z)
	var target:=sky if at.y<deck.y and Vector2(at.x-deck.x,at.z-deck.z).length()>1.25 else deck
	var travel:=ANCHOR+(at.move_toward(target,dt*13.)-ANCHOR).limit_length(SPOOL)
	velocity=(travel-at)/maxf(dt,.0001)
	at=travel
	person.position=at
	if at.distance_to(deck)<.02 or o.w.pilot.reserve<7.:
		entry()
		person.position=at
		person.reset_physics_interpolation()
		eye.reset_physics_interpolation()
		o.w.audio.one("latch","Vehicles",-6.,1.1)
		o.station.signal_event("Back inside","Airlock secure   ·   Check suit reserve before going out")
	_camera()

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

func compact(level:int)->Node3D:return assemble(level,false)

func showcase(level:int)->Node3D:
	if o.station.modules.size()<2:return compact(level)
	var service:Dictionary=o.routes.fleet.get(o.boarding_pad,{})
	return hull.external(self,level,int(service.get("dock",0)) if o.where!="escape" else 0)

func _kit(level:int)->void:
	hand.reset()
	hull.reset()
	_level=level
	hull.sync(self,level)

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
	survey.stop(self)
	hand.stop()
	hand.reset()
	hull.reset()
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
	_burn=eva and enabled and wanted.length_squared()>.01 and not stop and c.held("run")
	if stop or (not wanted and assisted):velocity=velocity.move_toward(Vector3.ZERO,dt*(5. if stop else 2.85))
	elif wanted:velocity=(velocity+wanted*dt*2.15).limit_length(3.55 if c.held("run") else 1.95)
	person.velocity=velocity
	person.move_and_slide()
	velocity=person.velocity
	at=person.position
	if eva and at.distance_to(ANCHOR)>SPOOL:
		var line:=(at-ANCHOR).normalized()
		at=ANCHOR+line*SPOOL
		velocity-=line*maxf(0.,line.dot(velocity))
		person.position=at
	if not eva:
		if o.station.first("wheel"):rim.enter(self)
		if not rim.active and not _pressurised():
			entry()
			person.position=at
	_camera()

func _pressurised()->bool:
	var p:=Vector3i((at/hull.P.STEP).round())
	var id:int=o.station._occupied.get(p,0)
	if id:
		var m:Dictionary=o.station.modules[id]
		if m.cell==p and m.kind in hull.P.PRESSURE and absf(at.y)<6.22:return true
		if m.kind=="wheel" and m.cell==p:return true
	# The collar spans the seam between the last pressure frame and bearing.
	return at.distance_to(rim.centre(o.station))<6.36 and o.station.count("wheel")>0

func tick(dt:float,enabled:=true)->void:
	if not scene:return
	_resize()
	if _level!=o.w.quality:
		if dome:dome.refresh(o.w.quality)
		_kit(o.w.quality)
	_time+=dt
	if destination and not destination in o.station.modules:destination=0
	hull.sync(self,_level)
	hull.animate(self,dt)
	var steer:=enabled and (eva or not hand.active()) and not survey.active
	if _returning:_winch(dt)
	elif rim.active:rim.tick(self,dt,steer)
	else:_move(dt,steer)
	hand.view(self,steer)
	if survey.active:survey.tick(self,dt,enabled)

func safe()->bool:return not eva and not rim.rail

func at_gate(dock:=-1)->bool:
	if not safe() or rim.active:return false
	if dock>=0:return at.distance_to(o.station.collar(dock).origin)<3.35
	for i in o.docks():
		if at.distance_to(o.station.collar(i).origin)<3.35:return true
	return false

func stow()->String:
	if not safe():return "Step into a cabin to open the racks"
	var bag:Dictionary=o.w.pilot.cargo
	if not bag:return "Pack empty"
	var stock:Dictionary=o.M.stowable(o.w.net.items,bag)
	if not stock:return "Personal items stay in your pack   ·   "+o.w.goods(bag)
	var all:Dictionary=o.dry().duplicate()
	o.M.add(all,o.routes.inbound().stock)
	o.M.add(all,stock)
	if not o.M.Holds.fits(o.w.net.items,all,o.cells(),o.limit()):return "Clear an orbital rack"
	for k in stock:o.w.pilot.take(k,stock[k])
	o.M.add(o.dry(),stock)
	if o.w.pilot.cargo:return "Freight stowed   ·   Kept "+o.w.goods(o.w.pilot.cargo)
	return "Bag stowed in Cairn"

func prompt()->String:
	if _returning:return "Reeling in"
	if eva:return "Reel in tether"
	if rim.active:
		if rim.prompt():return rim.prompt()
		if rim.radius>3.:return "Wheel controls"
		return "Float to spoke centre"
	if at_gate():return "Boarding collar"
	if at.distance_to(RETURN)<2.52 and at.x<0.:return "Return capsule"
	if at.distance_to(BUILD)<2.52:return "Station controls"
	return "Station log"

func handle(event:InputEvent)->void:
	var w=o.w
	var c=w.controls
	if survey.active:
		survey.handle(self,event)
		return
	if _returning or hand.handle(self,event):return
	if c.pressed(event,"use") and eva:
		_returning=true
		_burn=false
		return
	if rim.active:
		if c.pressed(event,"use") and rim.grab():return
		if c.pressed(event,"left") and rim.next_spoke(-1):return
		if c.pressed(event,"right") and rim.next_spoke(1):return
	if c.pressed(event,"camera"):assisted=not assisted
	elif c.pressed(event,"inventory"):w.book.open("orbit",{"mode":"stock"})
	elif c.pressed(event,"log") or c.pressed(event,"build") or c.pressed(event,"use"):
		var mode:="port"
		if c.pressed(event,"build"):mode="construction"
		if c.pressed(event,"use") and prompt()=="Station controls":mode="station"
		if c.pressed(event,"use") and rim.active:mode="utilities"
		if c.pressed(event,"use") and prompt()=="Return capsule":mode="escape"
		w.book.open("orbit",{"mode":mode})
