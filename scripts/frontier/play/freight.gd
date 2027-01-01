extends Node3D
const Vehicle:=preload("res://scripts/vehicles/kestrel.gd")
const Contacts:=preload("res://scripts/frontier/play/tyre_contacts.gd")
const JackPlan:=preload("res://scripts/frontier/play/jack_plan.gd")
const JackArc:=preload("res://scripts/frontier/sim/jack_arc.gd")
const Carrier:=preload("res://scripts/frontier/play/carrier.gd")
const Instruments:=preload("res://scripts/vehicles/instruments.gd")
const Hands:=preload("res://scripts/crew/driver_hands.gd")
const Pallet:=preload("res://scripts/structures/freight.gd")
const CRATES:={"cast":"plate","electronics":"processor","refractory":"ceramic","reservoir":"drum","dewar":"tank","cable":"cable"}
const CAPACITY:=1100.
const PACK_KWH:=18.
const AUX_KW:=1.45 # cabin circulation, avionics and thermal control
const LIGHT_KW:=.18
const EFFICIENCY:=.86
const REGEN:=.65
const MAX_REGEN_KW:=18.
const CELL_KWH:=.94
const JACK_KWH:=.01 # Hydraulic pump cycle including recovery and stowing.
# Stream retains relief for 67 m, with up to 9 m between anchor updates.
# Bring the full 8 m drawbar assembly inside the live tiles before release.
const PARK_RANGE:=48.
const COCKPIT_PITCH:=-.212
const CabMap:=preload("res://scripts/frontier/ui/cab_map.gd")
var w:Node
var cards:={
	"kestrel":{"name":"Kestrel S6","era":2,"category":"Vehicles","cost":{"chassis":1,"motor":2,"traction":1},
	"size":Vector3(4.,3.5,6.8),"kw":0.,"description":"Six-wheel electric survey rover. Carry 1,100 kg and record a route for your autonomous freight fleet."}}
var transit:Node
var rover:Vehicle
var _contacts:Contacts
var carrier:Carrier
var console:Instruments
var hands:Hands
var vehicle:=0
var train:=0
var cargo:={}
var _displayed:={}
var trail:Array[Vector3]=[]
var trail_id:=0
var trace:=preload("res://scripts/frontier/play/track_log.gd").new()
var recording:=false
var stretch:=preload("res://scripts/frontier/play/drive_stretch.gd").new()
var terrain_assist:=true
var chase:=false
var energy:=1.
var lamps:=false
var yaw:=0.
var pitch:=0.
var charging:=false
var swing:=JackArc.new()
var _jack:=JackPlan.new()
var use_reserve:=false
var pack_kw:=0.
var indicated_kw:=0.
var _blocked_for:=0.
var _blocked_at:=Vector3.INF
var _stall_time:=0.
var stall_direction:int:
	get:return int(signf(_stall_time)) if absf(_stall_time)>=1. else 0
var upgrade:=false
var upgrade_paid:=false
var riding:bool:
	get:return driving or train!=0
var driving:=false
var _last:=Vector3.ZERO
var _look_time:=0.
var _smoothed:=Transform3D.IDENTITY
var _road_view:=0.
var _unloaded:=false
var _tracker:=0.

func setup(owner:Node)->void:
	w=owner
	transit=load("res://scripts/frontier/transit/dispatch.gd").new()
	add_child(transit)
	transit.setup(w)
	transit.road_obstacles=road_obstacles
	cards.merge(transit.cards)
	cards["wayfarer"]=preload("res://scripts/frontier/range/reliefs.gd").VEHICLE.duplicate(true)

func road_obstacles()->Array:
	if not rover:return []
	var bodies:=[transit.Road.shape(rover.transform,transit.Road.CAB,"Kestrel")]
	if carrier:
		bodies.append(transit.Road.shape(carrier.transform,Carrier.BED,"Outrider"))
		bodies.append(transit.Road.shape(carrier.transform,Carrier.DRAWBAR,"Outrider"))
	return bodies

func check(p:Dictionary)->String:
	if p.kind=="wayfarer":return w.expeditions.check(p)
	if p.kind=="kestrel":
		if vehicle:return "Kestrel is already in service"
		if w.geo.up(p.pos.x,p.pos.z).y<.9:return "Use a flatter vehicle bay"
		return ""
	return transit.check(p)

func install(p:Dictionary)->void:
	if p.kind=="wayfarer":
		w.expeditions.install(p)
		return
	if p.kind!="kestrel":
		transit.install(p)
		return
	vehicle=p.id
	_unloaded=false
	swing=JackArc.new()
	energy=1.
	lamps=false
	charging=false
	use_reserve=false
	pack_kw=0.
	indicated_kw=0.
	_blocked_at=Vector3.INF
	_tracker=0.
	rover=Vehicle.new()
	if w.geo.has_method("driving_hazard"):rover.terrain_preview.obstacle_scan=w.geo.driving_hazard
	_displayed.clear()
	rover.make(w.quality)
	rover.set_meta("piece_id",vehicle)
	add_child(rover)
	_contacts=Contacts.new()
	rover.add_child(_contacts)
	_contacts.setup(rover,w.quality)
	rover.recover(Transform3D(Basis(Vector3.UP,p.yaw*PI*.5),p.pos+Vector3.UP*.25))
	console=Instruments.new()
	hands=Hands.new()
	add_child(console)
	add_child(hands)
	if console.setup(rover,w.quality,true) and DisplayServer.get_name()!="headless":
		var plot:=CabMap.new()
		plot.setup(w,w.quality)
		console.mount_plot(plot)
	hands.setup(rover,w.quality)
	apply_vehicle_settings()
	hands.sample(0.,0.,false,false)
	_last=p.pos

func apply_vehicle_settings()->void:
	if not rover:return
	rover.assist_enabled=terrain_assist
	rover.art.set_detail(w.quality)
	if _contacts:_contacts.set_detail(w.quality)
	if carrier:carrier.art.set_detail(w.quality)
	console.set_detail(w.quality)
	hands.set_detail(w.quality)
	hands.set_gloves(w.show_hands)
	for light in rover.art.lights:light.shadow_enabled=w.lamp.shadow_enabled

func can_remove(id:int)->String:
	if w and w.get("expeditions") and w.expeditions.car.get("id",-1)==id:return w.expeditions.can_remove()
	if id!=vehicle:return transit.can_remove(id)
	if swing.active:return "Finish the jack cycle first"
	if driving:return "Leave the driver's seat first"
	if recording:return "Stop the recorder before dismantling Kestrel"
	if stretch.active():return "Finish or discard the selected stretch first"
	if carrier:return "Pack the Outrider trailer before dismantling Kestrel"
	if energy<.98:return "Recharge traction pack before dismantling"
	return ""

func remove(id:int)->Dictionary:
	if w and w.get("expeditions") and w.expeditions.car.get("id",-1)==id:return w.expeditions.remove()
	if id!=vehicle:return transit.remove(id)
	w.net.grid.dock(0,0.,false)
	charging=false
	use_reserve=false
	pack_kw=0.
	vehicle=0
	rover.queue_free()
	console.queue_free()
	hands.queue_free()
	rover=null
	_contacts=null
	var stock:=cargo.duplicate()
	cargo.clear()
	if upgrade_paid:stock.traction=stock.get("traction",0)+1
	if carrier:
		if carrier.paid:stock.chassis=stock.get("chassis",0)+1
		_uncouple()
	upgrade=false
	upgrade_paid=false
	return stock

func parked(pos:Vector3,radius:float)->Array:
	if not vehicle or driving or swing.active or not rover.parked:return []
	if rover.position.distance_to(pos)<=radius or carrier and carrier.position.distance_to(pos)<=radius:
		return [{"id":vehicle,"stock":cargo}]
	return []

func _couple(pose:Transform3D,paid:bool)->void:
	carrier=Carrier.new()
	carrier.set_meta("piece_id",vehicle)
	add_child(carrier)
	carrier.couple(rover,pose,paid,w.quality)
	console.set_rear_mount(carrier,Carrier.LENS,Carrier.BUMPER)
	w.traces.carrier=carrier

func _uncouple()->void:
	w.traces.carrier=null
	console.set_rear_mount(null)
	carrier.queue_free()
	carrier=null

func change_carrier()->String:
	if swing.active:return "Finish the jack cycle first"
	if not rover or not rover.parked or riding:return "Park and step out first"
	if parked(w.actor.position,10.).is_empty():return "Stand beside the rover or trailer"
	if rover.linear_velocity.length()>.2 or rover.angular_velocity.length()>.15:return "Wait for Kestrel to settle"
	if carrier:
		var excess:float=w.pilot.mass(cargo)-deck_capacity()
		if excess>.001:return "Unload %.1f kg before packing the trailer"%excess
		if carrier.paid:w.refund(Carrier.COST,w.actor.position)
		_uncouple()
		_update_deck()
		return "Outrider packed"
	if rover.jacked or rover.basis.y.y<.91 or rover.high_centered:
		return "Park upright on clear ground with jacks stowed"
	var site:=Carrier.fit(rover)
	if site.error!="":return site.error
	if not w.works.spend(w.actor.position,Carrier.COST):return "Need one modular rover chassis"
	_couple(site.pose,not w.unlimited)
	_update_deck()
	return "Outrider coupled   /   %.0f kg capacity"%capacity()

func fit_suspension()->String:
	if swing.active:return "Finish the jack cycle first"
	if not rover or driving or not rover.parked:return "Park and step out first"
	if upgrade:return "Suspension already upgraded"
	if not w.works.spend(w.actor.position,{"traction":1}):return "Need a rim upgrade"
	upgrade=true
	upgrade_paid=not w.unlimited
	_update_deck()
	return "Suspension fitted   /   %.0f kg capacity"%capacity()

func _update_deck()->void:
	# Construction can withdraw from a parked truck without opening its
	# manifest. Always use the same item definitions for suspension and art.
	var art=rover.art
	if _displayed==cargo and art.gauge.rated_kg==capacity():return
	_displayed=cargo.duplicate()
	var total:float=w.pilot.mass(cargo)
	# One stock ledger, two real sprung masses. Repack onto the rover as
	# transfer or nearby construction removes the overflow from the axle.
	rover.set_load(minf(total,deck_capacity()))
	if carrier:carrier.set_payload(total-rover.load_kg)
	var lead:=""
	var biggest:=0.
	for key:String in cargo:
		if not w.net.items.has(key):continue
		var kg:float=w.net.items[key].kg*cargo[key]
		if kg>biggest:
			lead=key
			biggest=kg
	var title:String=art.gauge.SHORT.get(lead,lead.to_upper().replace("_"," "))
	if title.length()>9:title=title.left(8)+"…"
	art.gauge.weigh(lead,title,cargo.size()>1,total,capacity())
	if lead==art.current_cargo:return
	if lead=="":
		art.stow("",null)
		return
	if lead in Pallet.Catalog.CARGO:
		art.stow(lead,Pallet.item(lead))
		return
	var proxy:String=CRATES.get(w.net.items[lead].group,"plate")
	var packed:=load(Pallet.Catalog.crate(proxy)) as PackedScene
	var box:=packed.instantiate() as Node3D
	box.set_meta(&"product",lead)
	Pallet.mark(box,lead,{"tone":Pallet.Catalog.CARGO[proxy].tone,"code":title.left(7)})
	art.stow(lead,box)

func board(id:int)->void:
	if riding:return
	if id==vehicle and swing.active:
		w.report("Jacks in use","Hold or retract at Kestrel")
		return
	w.book.close()
	w.work.cancel()
	w.actor.seat(true)
	yaw=0.
	pitch=0.
	if id==vehicle and id:
		if w.pilot.pin.get("site")==vehicle:w.pilot.pin={}
		driving=true
		pitch=0. if chase else COCKPIT_PITCH
		_update_deck()
		_last=rover.position
		_smoothed=rover.transform
		_road_view=0.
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
		_stall_time=0.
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
	if stretch.active():
		if not recording:return
		stretch.trace.survey(rover.position,true)
		recording=false
		w.report("Stretch recorded",stretch.trace.measure()+"  ·  Review in Kestrel before replacing")
		return
	recording=not recording
	if recording:
		if w.pilot.pin.has("trace"):w.pilot.pin={}
		trail_id+=1
		trail.clear()
		trace.load_path(trail)
	if rover:trace.survey(rover.position,not recording)
	if recording:w.report("Recording Tern route","Step out at the destination to finish")
	else:
		if has_recording() and _pinned():w.pilot.pin=trail_pin(w.pilot.pin.trace<0)
		w.report("Route recorded",trace.measure()+"  ·  %d survey point%s"%[trail.size(),"" if trail.size()==1 else "s"])

func resume_reason(id:int)->String:
	if swing.active:return "Finish the jack cycle first"
	if stretch.active():return "Finish or discard the selected stretch first"
	if not rover or recording or trail.is_empty() or id!=trail_id:return "No stopped drive here"
	var end:Vector3=trail.back()
	if rover.position.distance_to(end)>trace.RESUME_RADIUS:
		return "Park within %.0f m of the recorded end"%trace.RESUME_RADIUS
	if absf(rover.position.y-end.y)>1.2:return "Return to the level of the last sample"
	if rover.linear_velocity.length()>1.2:return "Brake below 4 km/h to resume"
	return ""

func resume_recording(id:int)->String:
	var reason:=resume_reason(id)
	if not reason.is_empty():return reason
	recording=true
	trace.join_at=rover.position
	w.report("Drive %02d resumed"%id,trace.measure()+("  ·  Step out to finish" if driving else "  ·  Board Kestrel to continue"))
	return ""

func _pinned()->bool:
	return w.pilot.pin.has("trace") and w.pilot.pin.get("trail_id",trail_id)==trail_id

func has_recording()->bool:
	return not recording and trace.length>=trace.INTERVAL and trail.size()>1

func trail_pin(back:bool)->Dictionary:
	if not has_recording():return {}
	var destination:Vector3=trail.front() if back else trail.back()
	var stop:int=w.works.nearest("terminal",destination,40.)
	var title:String=("Trail start" if back else "Trail end") if not stop else transit.label(stop)
	return {"name":title,"pos":destination,"trace":-1 if back else 1,"trail_id":trail_id}

func trail_reading()->Dictionary:
	if not driving or not has_recording() or not _pinned():return {}
	return trace.read(rover.global_position,w.pilot.pin.trace<0,rover.forward_mps)

func instruments()->Dictionary:
	if train:return transit.instruments(train)
	var mode:="REC  "+trace.measure() if recording else "KESTREL"
	if recording and stretch.active():mode="REC  "+stretch.trace.measure()
	if carrier and not recording:mode="TOW  %d°"%roundi(absf(rad_to_deg(carrier.bend())))
	if rover.low_range:mode+="  ·  L"
	if rover.jacked:mode="JACKS  %d m"%ceili(rover.jack_remaining) if rover.jack_remaining>0. else "LOWERING"
	return {"name":mode,"speed":rover.forward_mps,"charge":energy,"limit":9. if carrier else Vehicle.MAX_SPEED}

func _consume(kw:float,dt:float)->void:
	pack_kw=kw
	energy=clampf(energy-kw*dt/(PACK_KWH*3600.),0.,1.)
	if energy<=0. and lamps:
		lamps=false
		rover.set_lights(false)

func fit_cell()->String:
	if (1.-energy)*PACK_KWH<CELL_KWH-.00001:return "Need room for a whole cell · 0.94 kWh"
	if not w.pilot.consume("cell",1):return "Carry an emergency cell"
	energy=minf(1.,energy+CELL_KWH/PACK_KWH)
	return "Cell fitted · %.2f kWh on board"%(energy*PACK_KWH)

func _obstruction(dt:float,throttle:float,brake:float)->void:
	# A climb can leave only the rear tyres on the ground, without any
	# rock contact or lateral roll. Require a sustained, unbraked demand
	# in one direction on a settled hull, excluding starts and jumps.
	if absf(throttle)<.4 or brake>0. or rover.obstacle_stop or rover.blocked_by_rock!=0. \
			or rover.linear_velocity.length_squared()>.24*.24 or rover.angular_velocity.length_squared()>.10*.10 \
			or (rover.high_centered and rover.keel_on_rock) or (rover.jacked and rover.jack_stroke<Vehicle.JACK_LIFT) \
			or (rover.grounded_wheels>=4 and rover.basis.y.y>.91 and not rover.high_centered):
		_stall_time=0.
	else:
		if _stall_time*throttle<0.:_stall_time=0.
		_stall_time+=signf(throttle)*dt
	if _blocked_at.is_finite() and _blocked_at.distance_squared_to(rover.position)>25.:_blocked_at=Vector3.INF
	if not _blocked_at.is_finite() and rover.high_centered and rover.keel_on_rock and absf(throttle)>.4 and brake==0.:
		if rover.jacked and rover.jack_stroke<Vehicle.JACK_LIFT:return
		_blocked_at=rover.position
		if rover.jacked:w.report("Jacks at full travel","Step out   /   Kestrel   /   Split trapped boulder")
		else:w.report("Boulder under chassis","Step out, deploy jacks at the rover, then crawl straight clear")
		return
	var contact:=rover.blocked_by_rock
	if _blocked_at.is_finite() or contact*throttle<.4 or brake>.0:
		_blocked_for=0.
		return
	_blocked_for+=dt
	if _blocked_for<.8:return
	_blocked_at=rover.position
	w.report("Boulder ahead" if contact>0. else "Boulder behind","Back clear or dismount and split the rock with the cutter")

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
	if carrier:
		var was_folded:=carrier.folded
		var combined:=carrier.controls(throttle,brake)
		if carrier.folded and not was_folded:w.report("Drawbar limit","Pull forward to straighten the trailer")
		throttle=combined.x
		brake=combined.y
	rover.drive(throttle,steer,brake,false)
	console.sample(dt,not chase,throttle,w.controls.held("back"))
	hands.sample(steer,brake,throttle<0.,not chase,dt)
	var motor:=rover.propulsion_w/(1000.*EFFICIENCY)
	var regen:=minf(MAX_REGEN_KW,rover.retardation_w*REGEN/1000.)
	_consume(motor-regen+AUX_KW+(LIGHT_KW if lamps else 0.),dt)
	indicated_kw=lerpf(indicated_kw,pack_kw,1.-exp(-dt*5.))
	_obstruction(dt,throttle,brake)
	_tracker+=minf(_last.distance_to(rover.position),dt*28.)
	if _tracker>=1.:
		w.career.record("drive",int(_tracker))
		_tracker-=int(_tracker)
	_last=rover.position
	if recording:
		var recorder:=stretch.trace if stretch.active() else trace
		recorder.survey(rover.position)
	w.actor.position=rover.position
	w.actor.yaw=rover.rotation.y
	_camera(dt)

func _camera(dt:float)->void:
	if chase:
		_smoothed.origin=_smoothed.origin.lerp(rover.position,1.-exp(-dt*12.))
		_smoothed.basis=_smoothed.basis.slerp(rover.basis.orthonormalized(),1.-exp(-dt*6.)).orthonormalized()
		var center:=_smoothed.origin+Vector3.UP*1.6
		if carrier:center+=_smoothed.basis.z*2.45
		# Look over the load at low speed when the operator needs a close
		# view of a stone or a grounded wheel. Let manual orbit take over.
		var hazard:=rover.terrain_preview.obstacle_distance
		var rise:=1. if rover.obstacle_stop or rover.high_centered else 0.
		if hazard>=0. and rover.forward_mps>0.:
			rise=1.-smoothstep(7.,23.,hazard)
		if absf(yaw)>.42 or absf(pitch)>.18:rise=0.
		_road_view=lerpf(_road_view,rise,1.-exp(-dt*(2.6 if rise>_road_view else 1.4)))
		var boom:=Vector3(0,3.7+_road_view*5.8,10.5-_road_view*1.6)
		if carrier:boom+=Vector3(0,1.52,2.8)
		var offset:=boom.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,_smoothed.basis.get_euler().y+yaw)
		var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center,center+offset,1))
		w.camera.position=center+offset if hit.is_empty() else hit.position+hit.normal*.35
		var ahead:=-_smoothed.basis.z.slide(Vector3.UP).normalized()
		w.camera.look_at(center+ahead*(_road_view*1.9))
	else:
		var eye:=rover.eye_transform()
		eye.basis=eye.basis.orthonormalized()
		# Lean slightly towards the centre console on narrow displays.
		# Keep the same forward axis and the player's chosen field of view.
		var aspect:float=w.camera.get_viewport().get_visible_rect().size.aspect()
		var lean:=clampf((1.73-aspect)*.44,0.,.185)
		eye.origin+=eye.basis*Vector3(lean,.070,-.125)
		var heading:=Basis(Vector3.UP,rover.rotation.y)
		eye.basis=eye.basis.slerp(heading,w.stabilise*.7)*Basis.from_euler(Vector3(pitch,yaw,0))
		w.camera.transform=eye

func tipped()->bool:
	return rover!=null and rover.basis.y.y<JackArc.TIP_UP

func recover()->String:
	if not rover or riding or not rover.parked:return "Park and step out first"
	if swing.active:return "Jacks already engaged"
	if carrier:return "Pack the Outrider trailer before deploying the jacks"
	if rover.jacked and not tipped():return "Struts raised · drive straight to clear the chassis"
	if rover.linear_velocity.length()>.2 or rover.angular_velocity.length()>.15:return "Wait for the rover to settle"
	if energy*PACK_KWH<JACK_KWH:return "Fit a cell before using the jacks"
	if tipped():
		var plan:=_jack.plan(rover)
		if not plan.error.is_empty():return plan.error
		if plan.axle:
			swing.begin(rover.global_transform,plan)
			rover.restore_pose(swing.start)
			rover.guide_jacks(swing.start)
		else:rover.recover(plan.pose)
	elif rover.high_centered:
		rover.deploy_jacks()
		_blocked_at=Vector3.INF
	else:return "Wheels supporting the chassis · check for a blocked path"
	energy-=JACK_KWH/PACK_KWH
	return ""

func control_jacks(reverse:bool)->void:
	if not swing.active:return
	if reverse:
		swing.returning=not swing.returning
		swing.held=false
	else:swing.held=not swing.held

func _physics_process(dt:float)->void:
	if not swing.active or not rover or swing.held:return
	# Unlike a colony shift, a jack stroke runs on physical time. Never
	# advance the arm against a missing tile, a new obstacle or a person.
	if _unloaded or w and w.actor.position.distance_to(rover.position)>PARK_RANGE:return
	var target:=0. if swing.returning else 1.
	var next:=move_toward(swing.phase,target,dt/JackArc.SECONDS)
	var blocked:=_jack.obstruction(rover,swing,next)
	if blocked!=swing.obstacle:
		swing.obstacle=blocked
		if w and not blocked.is_empty():w.report("Jacks on hold",blocked)
	if not blocked.is_empty():return
	swing.phase=next
	if next!=target:
		rover.guide_jacks(JackArc.pose(swing.start,swing.landing,next))
		return
	rover.freeze_mode=RigidBody3D.FREEZE_MODE_STATIC
	# Retraction restores the original tilted frame. The pump was used,
	# so neither reversing nor finishing can credit energy to the pack.
	rover.restore_pose(swing.start if swing.returning else swing.landing)
	if w:
		if swing.returning:w.report("Jacks retracted","Returned to original footing")
		else:w.report("Kestrel upright","Let the suspension settle")
	swing.axle=0

func prepare_charge()->void:
	if not rover:
		if w.net.grid.plug:w.net.grid.dock(0,0.,false)
		return
	var banks:=[]
	var distances:={}
	if not driving and not swing.active and rover.parked and energy<1.:
		for p in w.works.sites.values():
			if p.kind!="battery" or not w.net.machines.has(p.id):continue
			var m:Dictionary=w.net.machines[p.id]
			if not m.enabled or not m.commissioned or m.tripped:continue
			var dist:float=p.pos.distance_squared_to(rover.position)
			if dist>144.:continue
			banks.append(p.id)
			distances[p.id]=dist
	if banks.size()>1:
		banks.sort_custom(func(a:int,b:int):return a<b if distances[a]==distances[b] else distances[a]<distances[b])
	var bank:int=banks.pop_front() if not banks.is_empty() else 0
	w.net.grid.dock(bank,(1.-energy)*PACK_KWH,use_reserve,banks)

func step(dt:float)->void:
	transit.step(dt)
	if not rover:return
	w.works.sites[vehicle].pos=rover.position
	if _contacts:_contacts.set_detail(w.quality)
	if carrier:carrier.art.set_detail(w.quality)
	_update_deck()
	if not driving:
		var far:bool=w.actor.position.distance_to(rover.position)>PARK_RANGE
		if far!=_unloaded or (far and not rover.freeze):
			# Crossing a stream boundary must not release an engaged
			# parking brake. Board, loading and the jacks wake the rig.
			rover.freeze=far or swing.active or rover.parking_hold
			if carrier:carrier.freeze=rover.freeze
			_unloaded=far
		_consume(LIGHT_KW if lamps else 0.,dt)
		var grid=w.net.grid
		energy=minf(1.,energy+grid.shore_kwh/PACK_KWH)
		charging=grid.shore_kw>.001 and grid.plug!=0
		pack_kw-=grid.shore_kw
	else:charging=false

func snapshot()->Dictionary:
	var rec:={"cargo":cargo.duplicate(),"trail":trail.duplicate(),"trail_id":trail_id,"recording":recording,
		"energy":energy,"train":train,"driving":driving,"vehicle":vehicle,
		"lamps":lamps,"chase":chase,"yaw":yaw,"pitch":pitch,"upgrade":upgrade,"use_reserve":use_reserve,"transit":transit.snapshot()}
	if stretch.active():rec.stretch=stretch.snapshot()
	elif recording and trace.join_at.is_finite():rec.trail_join=trace.join_at
	if rover:rec.merge({"pose":rover.transform,"linear":rover.linear_velocity,"angular":rover.angular_velocity,
		"jack_stroke":rover.jack_stroke,"jack_remaining":rover.jack_remaining,
		"low_range":rover.low_range,"distance_fraction":_tracker})
	if swing.active:
		rec.jack_arc=swing.snapshot()
		rec.jack_axles=rover.axle_record()
		rec.linear=Vector3.ZERO
		rec.angular=Vector3.ZERO
	elif rover and not driving:
		var axles:=rover.parked_axles()
		if not axles.is_empty():rec.parked_axles=axles
	if upgrade:rec["upgrade_paid"]=upgrade_paid
	if carrier:rec["carrier"]=carrier.snapshot()
	return rec

func restore(data:Dictionary)->void:
	transit.restore(data.transit)
	trail.assign(data.trail)
	trail_id=data.get("trail_id",int(not trail.is_empty()))
	trace.load_path(trail)
	trace.join_at=data.get("trail_join",Vector3.INF)
	stretch.restore(data.get("stretch",{}))
	if data.vehicle:
		install(w.works.sites[data.vehicle])
		rover.restore_pose(data.pose)
		rover.jack_stroke=clampf(data.get("jack_stroke",0.),0.,Vehicle.JACK_LIFT)
		rover.jack_remaining=clampf(data.get("jack_remaining",0.),0.,Vehicle.JACK_DISTANCE)
		rover.linear_velocity=data.linear
		rover.angular_velocity=data.angular
		rover.set_lights(data.lamps)
	for k in ["cargo","recording","energy","train","driving","lamps","chase","yaw","pitch","upgrade"]:set(k,data[k])
	upgrade_paid=upgrade and data.get("upgrade_paid",not w.unlimited)
	use_reserve=data.get("use_reserve",false)
	if rover:
		if data.has("carrier"):
			var saved:Dictionary=data.carrier
			_couple(saved.pose,saved.paid)
			carrier.linear_velocity=saved.linear
			carrier.angular_velocity=saved.angular
			carrier.heights=saved.heights.duplicate()
			carrier.spin=saved.spin.duplicate()
			carrier.rate=saved.rate.duplicate()
		rover.low_range=data.get("low_range",false)
		_update_deck()
		if not driving:
			rover.restore_axles(data.get("parked_axles",{}))
			_unloaded=w.actor.position.distance_to(rover.position)>PARK_RANGE
			if data.has("jack_arc"):
				swing.restore(data.jack_arc)
				# Region.follow publishes the collision tiles after restore.
				# Preserve actual arm travel even on a held or remote lift.
				rover.restore_axles(data.jack_axles,true)
			if _unloaded:rover.freeze=true
			if carrier and rover.freeze:
				carrier.freeze=true
				carrier.art.sync(carrier)
		_last=rover.position
		_tracker=data.get("distance_fraction",0.)
		_smoothed=rover.transform
	if riding:w.actor.seat(true)
	if driving:
		rover.drive(0.,0.,0.,false)
		w.actor.position=rover.position
		_camera(0.)
		w.camera.reset_physics_interpolation()

func deck_capacity()->float:return 1600. if upgrade else CAPACITY
func capacity()->float:return deck_capacity()+(Carrier.CAPACITY if carrier else 0.)

func draw_map(chart)->void:
	transit.draw_map(chart)
	if trail.size()<2:return
	var interval:=maxi(1,ceili(trail.size()/500.))
	for i in range(0,trail.size()-1,interval):
		chart._line(trail[i],trail[mini(trail.size()-1,i+interval)],Color("7cebdd"))
	chart._spot(trail.front(),"REC  01",Color("7cebdd"),5,chart.metres<.5,trail_pin(true))
	chart._spot(trail.back(),"REC" if recording else "REC  02",Color("7cebdd"),5,chart.metres<.5,trail_pin(false))
