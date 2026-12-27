extends Node3D
const Vehicle:=preload("res://scripts/vehicles/kestrel.gd")
const Instruments:=preload("res://scripts/vehicles/instruments.gd")
const Hands:=preload("res://scripts/crew/driver_hands.gd")
const CAPACITY:=1100.
const COCKPIT_PITCH:=-.173
var w:Node
var cards:={
	"kestrel":{"name":"Kestrel S6","era":2,"category":"Vehicles","cost":{"chassis":1,"motor":2,"traction":1},
	"size":Vector3(4.,3.5,6.8),"kw":0.,"description":"Six-wheel electric survey rover. Carry 1,100 kg and record a route for your autonomous freight fleet."}}
var transit:Node
var rover:Vehicle
var console:Instruments
var hands:Hands
var vehicle:=0
var train:=0
var cargo:={}
var trail:Array[Vector3]=[]
var recording:=false
var chase:=false
var energy:=1.
var lamps:=false
var yaw:=0.
var pitch:=0.
var charging:=false
var upgrade:=false
var riding:bool:
	get:return driving or train!=0
var driving:=false
var _last:=Vector3.ZERO
var _look_time:=0.
var _smoothed:=Transform3D.IDENTITY
var _unloaded:=false
var _tracker:=0.

func setup(owner:Node)->void:
	w=owner
	transit=load("res://scripts/frontier/transit/dispatch.gd").new()
	add_child(transit)
	transit.setup(w)
	cards.merge(transit.cards)

func check(p:Dictionary)->String:
	if p.kind=="kestrel":
		if vehicle:return "Kestrel is already in service"
		if w.geo.up(p.pos.x,p.pos.z).y<.9:return "Use a flatter vehicle bay"
		return ""
	return transit.check(p)

func install(p:Dictionary)->void:
	if p.kind!="kestrel":
		transit.install(p)
		return
	vehicle=p.id
	energy=1.
	rover=Vehicle.new()
	rover.make(w.quality)
	rover.set_meta("piece_id",vehicle)
	add_child(rover)
	rover.recover(Transform3D(Basis(Vector3.UP,p.yaw*PI*.5),p.pos+Vector3.UP*.25))
	console=Instruments.new()
	hands=Hands.new()
	add_child(console)
	add_child(hands)
	console.setup(rover,w.quality)
	hands.setup(rover,w.quality)
	hands.sample(0.,0.,false,false)
	_last=p.pos

func can_remove(id:int)->String:
	if id!=vehicle:return transit.can_remove(id)
	if driving:return "Leave the driver's seat first"
	if energy<.98:return "Recharge traction pack before dismantling"
	return ""

func remove(id:int)->Dictionary:
	if id!=vehicle:return transit.remove(id)
	vehicle=0
	rover.queue_free()
	console.queue_free()
	hands.queue_free()
	rover=null
	var stock:=cargo.duplicate()
	cargo.clear()
	if upgrade:stock.traction=stock.get("traction",0)+1
	upgrade=false
	return stock

func parked(pos:Vector3,radius:float)->Array:
	if vehicle and not driving and rover.position.distance_to(pos)<=radius and rover.parked:return [{"id":vehicle,"stock":cargo}]
	return []

func board(id:int)->void:
	if riding:return
	w.book.close()
	w.work.cancel()
	w.actor.seat(true)
	yaw=0.
	pitch=0.
	if id==vehicle and id:
		driving=true
		pitch=0. if chase else COCKPIT_PITCH
		rover.set_load(w.pilot.mass(cargo))
		_last=rover.position
		_smoothed=rover.transform
		_look_time=0.
		_camera(0.)
		w.camera.reset_physics_interpolation()
		w.audio.one("latch","Vehicles")
	else:train=id

func switch_view()->void:
	if not driving:return
	chase=not chase
	# Always anchor a cut at the current chassis. The previous chase
	# position may be kilometres away after driving from the cockpit.
	_smoothed=rover.transform
	yaw=0.
	pitch=0. if chase else COCKPIT_PITCH
	_look_time=0.
	_camera(0.)
	w.camera.reset_physics_interpolation()

func leave(force:=false)->bool:
	var landing:Vector3=w.actor.position
	if driving:
		if not force and rover.speed_mps>1.2:
			w.report("Brake before leaving","Slow below 4 km/h")
			return false
		landing=rover.exit_position()
		if not force:
			var safe:=false
			for p:Vector3 in [landing,rover.position+rover.basis.x*3.1,rover.position-rover.basis.x*3.1,rover.position+rover.basis.z*4.6]:
				p.y=rover.position.y+2.
				var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3.UP*6.,1))
				if hit.is_empty() or hit.normal.y<.67:continue
				var query:=PhysicsShapeQueryParameters3D.new()
				query.shape=w.actor.shape.shape
				query.collision_mask=5
				query.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*1.05)
				if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
					landing=hit.position+Vector3.UP*.08
					safe=true
					break
			if not safe:
				w.report("Exit obstructed","Park on open ground")
				return false
		rover.drive(0.,0.,1.,true)
		console.sample(.0,false,0.)
		hands.sample(0.,0.,false,false)
		driving=false
		if recording:record()
	elif train:
		landing=transit.platform(train)
		if not force and not landing.is_finite():
			w.report("Next stop","Remain seated until the train is at a platform.")
			return false
		train=0
	else:return true
	w.actor.seat(false)
	if not force:w.actor.warp(landing,w.actor.yaw)
	w.audio.one("latch","Vehicles")
	return true

func record()->void:
	recording=not recording
	if recording:trail.clear()
	if rover and (trail.is_empty() or trail.back().distance_to(rover.position)>.2):trail.append(rover.position)
	w.report("Recording Tern route" if recording else "Route recorded","%d survey points"%trail.size())

func instruments()->Dictionary:
	if train:return {"name":"RAIL","speed":0.,"charge":1.}
	return {"name":"RECORD" if recording else "KESTREL","speed":rover.forward_mps,"charge":energy}

func drive(dt:float,active:bool)->void:
	if not riding:return
	var look:Vector2=w.controls.look(dt) if active else Vector2.ZERO
	_look_time=1.4 if look.length()>.0001 else _look_time-dt
	yaw=wrapf(yaw-look.x,-PI,PI)
	pitch=clampf(pitch-look.y,-1.15,.29 if chase else 1.04)
	if train:
		var eye:Transform3D=transit.passenger(train)
		w.actor.position=eye.origin-Vector3.UP*1.59
		w.camera.transform=eye*Transform3D(Basis.from_euler(Vector3(pitch,yaw,0)),Vector3.ZERO)
		return
	var throttle:float=w.controls.drive_demand() if active and energy>0. else 0.
	var steer:float=w.controls.walk().x if active else 0.
	var brake:=1. if not active or w.controls.held("jump") or energy<=0 else 0.
	if _look_time<0. and rover.speed_mps>2.:
		yaw=lerp_angle(yaw,0.,1.-exp(-dt*1.5))
		pitch=lerpf(pitch,0. if chase else COCKPIT_PITCH,1.-exp(-dt*1.5))
	if maxf(absf(rover.position.x),absf(rover.position.z))>7960. and (-rover.basis.z*throttle).dot(rover.position)>0.:
		throttle=0.
		brake=1.
	rover.drive(throttle,steer,brake,false)
	console.sample(dt,not chase,throttle,w.controls.held("back"))
	hands.sample(steer,brake,throttle<0.,not chase,dt)
	energy=maxf(0.,energy-dt*(.000055+absf(throttle)*(.00018+.00012*rover.load_kg/CAPACITY)))
	_tracker+=minf(_last.distance_to(rover.position),dt*28.)
	if _tracker>=1.:
		w.career.record("drive",int(_tracker))
		_tracker-=int(_tracker)
	_last=rover.position
	if recording and (trail.is_empty() or trail.back().distance_to(rover.position)>6.):
		trail.append(rover.position)
	w.actor.position=rover.position
	w.actor.yaw=rover.rotation.y
	_camera(dt)

func _camera(dt:float)->void:
	if chase:
		_smoothed.origin=_smoothed.origin.lerp(rover.position,1.-exp(-dt*12.))
		_smoothed.basis=_smoothed.basis.slerp(rover.basis.orthonormalized(),1.-exp(-dt*6.)).orthonormalized()
		var center:=_smoothed.origin+Vector3.UP*1.6
		var offset:=Vector3(0,3.7,10.5).rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,_smoothed.basis.get_euler().y+yaw)
		var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center,center+offset,1))
		w.camera.position=center+offset if hit.is_empty() else hit.position+hit.normal*.35
		w.camera.look_at(center)
	else:
		var eye:=rover.eye_transform()
		eye.basis=eye.basis.orthonormalized()
		var heading:=Basis(Vector3.UP,rover.rotation.y)
		eye.basis=eye.basis.slerp(heading,w.stabilise*.7)*Basis.from_euler(Vector3(pitch,yaw,0))
		w.camera.transform=eye

func recover()->void:
	if not rover or driving:return
	var p:=rover.position
	p.y=w.geo.floor_at(p+Vector3.UP)+.76
	rover.recover(Transform3D(Basis(Vector3.UP,rover.rotation.y),p))

func step(dt:float)->void:
	transit.step(dt)
	if not rover:return
	w.works.sites[vehicle].pos=rover.position
	if not driving:
		rover.set_load(w.pilot.mass(cargo))
		var far:bool=w.actor.position.distance_to(rover.position)>74.
		if far!=_unloaded:
			rover.freeze=far
			_unloaded=far
	charging=false
	if not driving and energy<1.:
		for p in w.works.sites.values():
			if p.kind!="battery" or p.pos.distance_to(rover.position)>12.:continue
			var m:Dictionary=w.net.machines[p.id]
			var kwh:=minf(minf(18.*dt/3600.,(1.-energy)*18.),m.charge)
			energy+=kwh/18.
			m.charge-=kwh
			charging=kwh>0.
			break

func snapshot()->Dictionary:
	var rec:={"cargo":cargo,"trail":trail,"recording":recording,"energy":energy,"train":train,"driving":driving,"vehicle":vehicle,
		"lamps":lamps,"chase":chase,"yaw":yaw,"pitch":pitch,"upgrade":upgrade,"transit":transit.snapshot()}
	if rover:rec.merge({"pose":rover.transform,"linear":rover.linear_velocity,"angular":rover.angular_velocity,
		"low_range":rover.low_range,"distance_fraction":_tracker})
	return rec

func restore(data:Dictionary)->void:
	transit.restore(data.transit)
	trail.assign(data.trail)
	if data.vehicle:
		install(w.works.sites[data.vehicle])
		rover.recover(data.pose)
		rover.linear_velocity=data.linear
		rover.angular_velocity=data.angular
		rover.set_lights(data.lamps)
	for k in ["cargo","recording","energy","train","driving","lamps","chase","yaw","pitch","upgrade"]:set(k,data[k])
	if rover:
		rover.low_range=data.get("low_range",false)
		rover.set_load(w.pilot.mass(cargo))
		_last=rover.position
		_tracker=data.get("distance_fraction",0.)
		_smoothed=rover.transform
	if riding:w.actor.seat(true)
	if driving:
		rover.drive(0.,0.,0.,false)
		w.actor.position=rover.position
		_camera(0.)
		w.camera.reset_physics_interpolation()

func capacity()->float:return 1600. if upgrade else CAPACITY

func draw_map(chart)->void:transit.draw_map(chart)
