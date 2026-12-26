extends RefCounted
## Replay a flight-ready colony. Each scene starts from a private copy.
## All timed terrain, traffic, construction, power and vehicle steps are live.
const Grid:=preload("res://scripts/sim/grid.gd")
const Jobs:=preload("res://scripts/sim/work_orders.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
const FIXTURE:=preload("res://scenes/profiling/landing_bench.tres")
const CASES:={
	"habitat":["Crew quarters",16.],
	"factory":["Landing Bench works",21.],
	"construction":["Solar construction",24.],
	"crossing":["Loaded crossing",54.],
	"ignition":["Harrier departure",30.]
}
const ROUTE:=[Vector2(-470.,-510.),Vector2(-375.,-347.),Vector2(-367.,-335.5),
	Vector2(-358.,-326.),Vector2(-147.,-134.),Vector2(-129.,-124.)]
const BUILDINGS:=12
const WARM:=4.
var id:=""
var game:Node
var duration:=0.
var error:=""
var marker:=0
var worst_error:=0.
var last_point:=Vector3.ZERO
var distance:=0.
var peak:=0.
var next_build:=0
var sites:=PackedVector2Array()
var start_units:=0
var smoke:=false


func state(key:String,short_run:bool) -> Dictionary:
	id=key
	smoke=short_run
	duration=CASES[id][1]
	var data:Dictionary=FIXTURE.get_meta("state").duplicate(true)
	if not Archive._valid(data):
		error="The campaign reference could not be loaded"
		return {}
	if id=="ignition":return data
	var landing:Dictionary=data.yard.units
	landing[100].conditioning=false
	landing[100].chilled=0.
	data.actor.v=Vector3.ZERO
	data.actor.lamp=false
	data.pilot.lights=false
	data.actor.yaw=0.
	data.actor.pitch=-.05
	var light:=.075
	match id:
		"habitat":
			data.actor.p=landing[45].position+Vector3(.36,.907,-1.7)
			data.actor.yaw=PI
			light=.84
		"factory":
			data.actor.p=Vector3(-4.,2.4,-25.)
			data.actor.yaw=-.92
			light=.038
			# Recommission the existing six-tool production line.
			landing[22].stock={"ice":22,"ore":30,"silica":10,"ilmenite":6}
		"construction":
			data.actor.p=Vector3(9.,.52,-6.75)
			# The campaign has 17 portable frames. Collect seven of the
			# nine cassettes already on the workshop rack for this build.
			var needed:int=BUILDINGS*2-data.yard.frames
			if needed>0:
				var rack:Dictionary=landing[22].stock
				if rack.get("frame",0)<needed:
					error="Insufficient frames in the construction fixture"
					return {}
				rack.frame-=needed
				data.yard.frames+=needed
				data.frames=data.yard.frames
		"crossing":
			data.pilot.seat=true
			data.pilot.chase=false
			data.pilot.load=1050.
			data.pilot.charge=44.
			data.pilot.auto_lamps=true
			data.pilot.lights=true
			data.pilot.yaw=0.
			data.pilot.pitch=-.145
			data.yard.truck={"ice":10}
			light=.11
	data.yard.clock=(floorf(data.yard.clock/Grid.CYCLE)+1.+light)*Grid.CYCLE
	if not Archive._valid(data):
		error="Invalid scenario state for "+id
		return {}
	return data


func prepare(world:Node) -> bool:
	game=world
	start_units=game.yard.units.size()
	match id:
		"factory":
			if not Jobs.start(game.yard,22,{"frame":6,"water":6,"glass":4},"Flight stores"):
				error="Could not start the workshop. "+game.yard.last_error
		"construction":
			if not game.fabricator.use_mast(12):
				error="Survey mast offline"
			else:
				_find_sites()
				if sites.size()<BUILDINGS:
					error="Only %d clear sites"%sites.size()
				else:
					game.fabricator.equip("solar")
					game.fabricator.height=49.
					game.fabricator._tilt=-.86
					game.fabricator.pivot=game.field.ground(sites[0])
		"crossing":
			var pose:Dictionary=game.pilot.record()
			last_point=game.field.ground(ROUTE[0])+Vector3.UP*.16
			var heading:Vector2=(ROUTE[1]-ROUTE[0]).normalized()
			pose.frame=Transform3D(Basis.looking_at(Vector3(heading.x,0.,heading.y)),last_point)
			pose.v=Vector3.ZERO
			pose.spin=Vector3.ZERO
			game.pilot.restore(pose)
			game.valley.update_view(last_point,last_point)
			game.camera.reset_physics_interpolation()
		"ignition":
			game.depart()
			if not game.flight:error="Could not depart. "+game.orders.block_reason()
	return error.is_empty()


func _find_sites() -> void:
	# Select clear locations on the west extension. Placement is still
	# checked by the survey tool when it receives the install action.
	for z in [-21.,-12.,-3.,6.,15.,24.]:
		var odd:=sites.size()%2
		for j in 6:
			var x:float=-21.-9.*(j if not odd else 5-j)
			var p:=Vector2(x,z)
			var plan:Dictionary=game.yard.preview("solar",game.field.ground(p),Grid.face_sun(game.yard.time))
			if plan.ok:sites.append(p)
			if sites.size()>=BUILDINGS:return


func _construct(t:float) -> void:
	var tool=game.fabricator
	var limit:=1 if smoke else BUILDINGS
	var interval:=duration/limit
	var phase:=clampf(t/interval-next_build,0.,1.)
	var i:=mini(next_build,limit-1)
	var p:Vector2=sites[maxi(0,i-1)].lerp(sites[i],smoothstep(0.,.66,phase) if next_build<limit else 1.)
	tool.pivot=game.field.ground(p)
	tool.heading=lerpf(-2.19,-1.17,smoothstep(-WARM,duration,t))
	if next_build>=limit or t<0. or (not smoke and phase<.78):return
	tool._repeat_confirm=next_build+1<limit
	tool._confirm=true
	next_build+=1


func _drive(t:float) -> void:
	var rover=game.pilot.rover
	var at:Vector3=rover.position
	var here:=Vector2(at.x,at.z)
	distance+=last_point.distance_to(at)
	last_point=at
	var speed:float=rover.speed_mps
	peak=maxf(peak,speed)
	# Steer with a speed-dependent lookahead on the driven northern track.
	while marker+2<ROUTE.size() and (here-ROUTE[marker+1]).dot(ROUTE[marker+1]-ROUTE[marker])>0.:
		marker+=1
	var ahead:=Geometry2D.get_closest_point_to_segment(here,ROUTE[marker],ROUTE[marker+1])
	worst_error=maxf(worst_error,ahead.distance_to(here))
	var look:=clampf(speed*1.44,5.25,12.)
	for i in range(marker+1,ROUTE.size()):
		var span:=ahead.distance_to(ROUTE[i])
		ahead=ahead.move_toward(ROUTE[i],look)
		look-=span
		if look<=0.:break
	var heading:=Vector2(-rover.basis.z.x,-rover.basis.z.z).normalized()
	var steer:=clampf(heading.angle_to(ahead-here)*3.3,-1.,1.)
	var power:=clampf((10.4-speed)*.72,0.,1.)
	var wait:=t< -1.
	var dead:float=game.inputs.deadzone
	var event:=InputEventJoypadMotion.new()
	event.axis=JOY_AXIS_TRIGGER_RIGHT
	event.axis_value=0. if wait else dead+(1.-dead)*power
	game.inputs.observe(event,true)
	for action:String in ["lf_west","lf_east","lf_jump"]:Input.action_release(action)
	if wait or speed>11.:Input.action_press("lf_jump")
	if not wait and absf(steer)>.001:
		Input.action_press("lf_east" if steer>0. else "lf_west",dead+(1.-dead)*absf(steer))
	if t>duration*.5 and not game.pilot.chase:game.pilot.toggle_camera()


func simulate(t:float) -> void:
	var ratio:=clampf((t+WARM)/(duration+WARM),0.,1.)
	match id:
		"habitat":
			game.actor.yaw=PI+1.36*sin(ratio*TAU)
			game.actor.pitch=-.09-.18*sin(PI*ratio)
		"factory":
			game.actor.yaw=lerpf(-.21,-1.56,smoothstep(0.,1.,ratio))
			game.actor.pitch=.045-.13*sin(PI*ratio)
		"construction":_construct(t)
		"crossing":_drive(t)


func result() -> Dictionary:
	var details:={"installations":game.yard.units.size(),"power_leads":game.yard.leads.size(),
		"conveyors":game.yard.lines.size(),"crew":game.orders.residents,"routes":game.yard.fleet.lines.size()}
	match id:
		"habitat":
			details.room=game.camp.cabin
			if details.room!=45:error="Operator left the crew wing"
		"factory":
			var job:Dictionary=game.yard.jobs.get(22,{})
			details.transfers=job.get("transfers",0)
			details.operations=job.get("runs",0)
			if not smoke and not details.transfers:error="Workshop is stalled"
		"construction":
			details.built=game.yard.units.size()-start_units
			if details.built!=(1 if smoke else BUILDINGS):error="Only %d installations commissioned"%details.built
		"crossing":
			details.distance_m=distance
			details.peak_mps=peak
			details.section=marker
			details.speed_mps=game.pilot.rover.speed_mps
			details.chase=game.pilot.chase
			details.cross_track_m=worst_error
			details.payload_kg=game.pilot.rover.load_kg
			if not smoke and (distance<250. or worst_error>5. or game.pilot.needs_jacks or not details.chase):
				error="Kestrel missed the loaded crossing"
		"ignition":
			if not game.flight:error="Launch was interrupted"
	return details


func release() -> void:
	for action:String in ["lf_west","lf_east","lf_jump"]:Input.action_release(action)
	game=null
