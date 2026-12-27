extends RefCounted
## Vertical radar and terminal guidance for one field suit. Fuel is stored
## in seconds of hover. A free fall costs no gas, including during auto-land.
const GRAVITY:=1.62
const EMPTY_KG:=124.
const LIMIT_KG:=90.
const MIN_RESERVE:=12.
const APPROACH:=1.25
const SEARCH:=3000.
var automatic:=false
var warned:=false
var height:=0.
var reserve:=MIN_RESERVE
var radar:=PhysicsRayQueryParameters3D.new()

func reset()->void:
	automatic=false
	warned=false
	height=0.
	reserve=MIN_RESERVE

static func acceleration(load_kg:float)->float:
	return 5.7*EMPTY_KG/(EMPTY_KG+load_kg)

func sense(body:CharacterBody3D)->float:
	if body.is_on_floor():return 0.
	var foot:=body.global_position
	radar.from=foot+Vector3.UP*.14
	radar.to=foot+Vector3.DOWN*SEARCH
	radar.collision_mask=body.collision_mask
	radar.exclude=[body.get_rid()]
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(radar)
	return maxf(0.,foot.y-hit.position.y) if hit else INF

static func landing_reserve(h:float,velocity:Vector3,a:float)->float:
	# At the coast-to-brake transition the remaining distance equals the
	# stopping distance at net upward acceleration. Budget a separate
	# impulse for all lateral drift, with 3 hover seconds for approach.
	var brake:=a-GRAVITY
	var peak:=sqrt((2.*GRAVITY*minf(h,SEARCH)+velocity.y*velocity.y)*brake/a)
	var vertical:=maxf(peak,-velocity.y)*a/brake
	var horizontal:=Vector2(velocity.x,velocity.z).length()
	return maxf(MIN_RESERVE,3.+(vertical+horizontal)/GRAVITY)

static func guide(v:Vector3,height_m:float,a:float,dt:float,budget:float)->Vector3:
	# v already includes this tick's gravity. Coast to the braking point.
	# Prioritise vertical braking, then spend remaining thrust on drift.
	var control:=maxf(0.,height_m-.18-maxf(0.,-v.y)*dt*2.)
	var limit:=sqrt(APPROACH*APPROACH+2.*(a-GRAVITY)*control)
	var rise:=clampf(-limit-v.y,0.,budget)
	var side:=sqrt(maxf(0.,budget*budget-rise*rise))
	return v.slide(Vector3.UP).move_toward(Vector3.ZERO,side)+Vector3.UP*(v.y+rise)

func step(w:Node,dt:float,axis:Vector2,active:bool)->void:
	var body:CharacterBody3D=w.actor
	var payload:float=w.pilot.load_kg()
	var fuel:float=w.pilot.propellant
	if fuel<=0. or payload>LIMIT_KG or w.actor.comfortable:
		w.thrust=false
		reset()
		return
	height=sense(body)
	var a:=acceleration(payload)
	reserve=landing_reserve(height,body.velocity,a)
	var climb:=0.
	if active:climb=float(w.controls.held("jump"))-float(w.controls.held("slow"))
	if body.is_on_floor() and (climb<=0. or automatic or fuel<=MIN_RESERVE):
		if automatic or fuel<=MIN_RESERVE:
			w.thrust=false
			if not automatic:w.report("Flight reserve","Refuel before takeoff")
			reset()
		w.actor.travel(dt,axis,false,false)
		return
	if not w.unlimited and not automatic:
		if fuel<=reserve:
			automatic=true
			w.report("Auto-land","Braking for the surface below · %.0f s in reserve"%fuel)
		elif fuel<=maxf(25.,reserve+7.) and not warned:
			warned=true
			w.report("Flight reserve","Find clear ground · auto-land needs about %.0f hover seconds"%reserve)
	var v:=body.velocity-Vector3.UP*GRAVITY*dt
	var impulse:=a*dt if w.unlimited else minf(a*dt,fuel*GRAVITY)
	var powered:Vector3
	if automatic:
		powered=guide(v,height,a,dt,impulse)
	else:
		var wish:=Vector3(axis.x,0.,axis.y).rotated(Vector3.UP,w.actor.yaw)*12.
		wish.y=climb*6.
		powered=v.move_toward(wish,impulse)
	if not w.unlimited:w.pilot.propellant=maxf(0.,fuel-v.distance_to(powered)/GRAVITY)
	body.velocity=powered
	body.floor_snap_length=.01
	var flying:=not body.is_on_floor()
	body.move_and_slide()
	if body.is_on_floor():
		if flying and powered.y<-.61:w.actor.impact.emit(-powered.y)
		if automatic:
			w.thrust=false
			w.report("Landed","Flight pack off · %.1f s in reserve"%w.pilot.propellant)
			reset()
		w.actor.airborne=0.
	else:w.actor.airborne+=dt
