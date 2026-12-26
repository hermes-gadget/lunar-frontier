class_name KestrelPilot
extends RefCounted
const Car := preload("res://scripts/vehicles/kestrel.gd")
const Suit := preload("res://scripts/actors/eva.gd")
const Controls := preload("res://scripts/input/bindings.gd")
const Mix := preload("res://scripts/audio/mix.gd")
const Region := preload("res://scripts/world/region.gd")
const Inverter := preload("res://scripts/sim/shore.gd")

const PARK := Vector3(-10.55,.043,-3.7)
const EXIT_LIMIT := .48
const BATTERY := Inverter.CAPACITY

signal alert(message: String)
signal board(value: bool)
var rover := Car.new()
var field: Region
var audio: Mix
var actor: Suit
var driving := false
var overturned: bool:
	get:return rover.basis.y.y<.49
var needs_jacks: bool:
	get:return overturned or rover.high_centered
var seat_action: String:
	get:
		if overturned:return "Right rover"
		return "Use jacks" if rover.high_centered else "Dismount"
var _exit_prompt := 0.
var exit_hint: String:
	get:
		if not driving:return ""
		if overturned:return "Use the recovery jacks to set Kestrel upright"
		if rover.high_centered:return "Wheels clear. Use the jacks to free Kestrel."
		if _exit_prompt<=0.:return ""
		if rover.grounded_wheels<2:return "Let Kestrel settle before leaving the cab."
		if rover.speed_mps>EXIT_LIMIT:return "Brake to a stop before leaving the cab."
		return ""
var chase := false
var looking_back := false
var unlocked := false
var headlamps := false
var automatic_lighting:=true
var yaw := 0.
var pitch := -.145
var door := 0.
var door_timer := 0.
var throttle := 0.
var steering := 0.
var brake := 0.
var service:=Inverter.new()
var charge: float:
	get:return service.charge
	set(value):service.charge=clampf(value,0.,BATTERY)
var _spring := .0
var _chase_anchor := Vector3.ZERO
var _cam_heading := 0.
var _look_hold := .0
var _fov_scale := 1.
var _power_pulse := false
var _blocked_for := 0.
var _last_block := Vector3.INF

func setup(parent: Node3D, operator: Suit, audio_mix: Mix, region: Region, quality: int) -> void:
	actor = operator
	audio = audio_mix
	field = region
	rover.make(quality)
	parent.add_child(rover)
	rover.recover(Transform3D(Basis.IDENTITY,PARK))


func record() -> Dictionary:
	return {"frame":rover.transform,"v":rover.linear_velocity,"spin":rover.angular_velocity,
			"cleared":unlocked,"charge":charge,"chase":chase,"seat":driving,
			"lights":headlamps,"yaw":yaw,"pitch":pitch,"load":rover.load_kg,
			"plug":service.station,"inverter":service.mode,"auto_lamps":automatic_lighting,"low_range":rover.low_range}


func restore(data: Dictionary) -> void:
	_exit_prompt = 0.
	_blocked_for = 0.
	_last_block = Vector3.INF
	rover.recover(data.frame)
	rover.set_load(data.load)
	rover.low_range=data.get("low_range",false)
	unlocked = data.cleared
	charge = data.charge
	service.attach(data.get("plug",0),data.get("inverter",0))
	chase = data.chase
	driving = data.seat
	headlamps = data.lights
	automatic_lighting=data.get("auto_lamps",true)
	yaw = data.yaw
	pitch = data.pitch
	rover.set_lights(headlamps)
	actor.seat(driving)
	if driving:
		rover.drive(0.,0.,0.,false)
		rover.linear_velocity = data.v
		rover.angular_velocity = data.spin
		actor.position = rover.eye_transform().origin
	_reset_camera()


func offer() -> String:
	if driving:return seat_action
	if needs_jacks:
		return "Recover Kestrel" if actor.position.distance_to(rover.position)<5.6 else ""
	if actor.position.distance_to(rover.art.entry.global_position) < 3.25:
		var gaze:=actor.eye_transform()
		var handle:=rover.art.entry.global_position+Vector3.UP*.6
		if (-gaze.basis.z).dot(gaze.origin.direction_to(handle))<.2:return ""
		return "Board Kestrel" if unlocked else "Check deployment"
	return ""


func facing_service_panel() -> bool:
	if driving or needs_jacks:return false
	var p:=rover.to_local(actor.position)
	var entry:=rover.art.entry.position
	# The service panel is opposite the gull-wing on the starboard side.
	if p.x<.9 or p.x>4.8 or absf(p.z-entry.z)>2.4 or absf(p.y-entry.y)>1.8:return false
	var gaze:=actor.eye_transform()
	var door:=rover.to_global(Vector3(.64,1.55,entry.z))
	return (-gaze.basis.z).dot(gaze.origin.direction_to(door))>.42


func toggle_seat() -> void:
	if driving:
		if needs_jacks:
			recover()
			return
		if rover.grounded_wheels<2 or rover.speed_mps>EXIT_LIMIT:
			_exit_prompt=4.
			return
		var point := _find_step()
		if not point.is_finite():
			alert.emit("No clear ground beside the cab. Move off the obstruction.")
			return
		driving = false
		actor.seat(false)
		actor.warp(point,rover.rotation.y,-.17)
		rover.drive(0.,0.,1.,true)
		audio.one("latch","Vehicles")
	elif not offer().is_empty():
		if needs_jacks:
			recover()
			return
		if not unlocked:
			alert.emit("Deliver three newly pressed frames at Hearth to release Kestrel.")
			return
		driving = true
		actor.seat(true)
		actor.position = rover.eye_transform().origin
		_reset_camera()
		audio.one("lock","Vehicles")
	else:
		return
	door_timer = .68
	door = 1.
	rover.set_hatch(door)
	board.emit(driving)


func _find_step() -> Vector3:
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = actor.shape.shape
	test.collision_mask = 5
	var space := rover.get_world_3d().direct_space_state
	for offset: Vector3 in [rover.art.exit.position,Vector3(-2.58,.03,-1.67),Vector3(-2.53,.03,.15),
			Vector3(2.59,.03,-.86),Vector3(0,.03,3.76),Vector3(0,.03,-3.93)]:
		var start := rover.to_global(offset)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start + Vector3.UP*1.2,start-Vector3.UP*2.15,1))
		if hit.is_empty() or hit.normal.y<.78 or absf(hit.position.y-start.y)>1.05: continue
		var feet: Vector3 = hit.position+Vector3.UP*.092
		test.transform = Transform3D(Basis.IDENTITY,feet+actor.shape.position)
		if space.intersect_shape(test,1).is_empty(): return feet
	return Vector3.INF


func _reset_camera() -> void:
	_chase_anchor = rover.position+Vector3.UP*1.88
	_cam_heading = rover.rotation.y
	_spring = 0.
	_look_hold = 0.
	looking_back = false


func reset_gaze() -> void:
	yaw = 0.
	pitch = -.248 if chase else -.143
	_reset_camera()


func toggle_camera() -> void:
	chase = not chase
	reset_gaze()


func toggle_lights() -> void:
	automatic_lighting=false
	set_beams(not headlamps)


func set_beams(enabled:bool) -> void:
	headlamps=enabled
	rover.set_lights(headlamps)


func _control(inputs: Controls, dt: float) -> void:
	var axis := inputs.walk()
	steering = axis.x
	brake = 1. if inputs.held("jump") else 0.
	throttle=inputs.drive_demand()
	if charge<=0.:
		throttle = 0.
	if (absf(rover.position.x)>region_limit() or absf(rover.position.z)>region_limit()):
		var dir := -rover.basis.z*signf(throttle)
		if rover.position.dot(dir)>0.:
			brake = 1.
			throttle = 0.
	rover.drive(throttle,steering,brake,false)
	var delta := inputs.look(dt)
	if delta.length_squared()>.000001:
		_look_hold = 1.45
	_look_hold -= dt
	yaw -= delta.x
	pitch = clampf(pitch-delta.y,-1.17 if not chase else -1.04,.8 if not chase else .34)
	if not chase: yaw = clampf(yaw,-2.11,2.11)
	else: yaw = wrapf(yaw,-PI,PI)
	if _look_hold<0 and rover.speed_mps>2.5:
		yaw = lerp_angle(yaw,0.,1.-exp(-dt*1.8))
		pitch = lerpf(pitch,-.245 if chase else -.147,1.-exp(-dt*1.6))


static func region_limit() -> float:
	return Region.SAFE_LIMIT - 60.


func _check_rock(dt: float, inputs: Controls, can_split: bool) -> void:
	# Once per stop, including brief releases or changes of input device.
	if _last_block.is_finite() and rover.position.distance_squared_to(_last_block)>25.:
		_last_block=Vector3.INF
	var direction:=rover.blocked_by_rock
	if _last_block.is_finite() or needs_jacks or brake>0. or throttle*direction<.4:
		_blocked_for=0.
		return
	_blocked_for+=dt
	if _blocked_for<.9:return
	_last_block=rover.position
	var move_key:="LT" if direction>0. else "RT"
	if not inputs.pad:move_key=inputs.key_name("south" if direction>0. else "north")
	var note:=("Boulder ahead. Reverse (%s)." if direction>0. else "Boulder behind. Pull forward (%s).")%move_key
	if can_split:
		note+=" Or stop, exit (%s) and choose Dismantle in Build (%s). Hold to split."%[inputs.hint("use"),inputs.hint("build")]
	alert.emit(note)


func tick(dt: float, inputs: Controls, can_drive: bool, can_split:=false) -> void:
	if _exit_prompt>0.:
		if not driving or needs_jacks or (rover.grounded_wheels>=2 and rover.speed_mps<=EXIT_LIMIT):
			_exit_prompt=0.
		else:_exit_prompt=maxf(0.,_exit_prompt-dt)
	if door>0.:
		door_timer -= dt
		door = move_toward(door,0.,dt*1.85) if door_timer<0. else 1.
		rover.set_hatch(smoothstep(.0,1.,door))
	if not driving:
		_blocked_for=0.
		rover.drive(0.,0.,1.,true)
		return
	looking_back = can_drive and chase and inputs.held("back")
	if can_drive:
		_control(inputs,dt)
		_check_rock(dt,inputs,can_split)
	else:
		_blocked_for=0.
		throttle = 0.
		steering = 0.
		rover.drive(0.,0.,1.,false)
	actor.position = rover.eye_transform().origin
	_cam_heading = lerp_angle(_cam_heading,rover.rotation.y,1.-exp(-dt*5.2))
	_chase_anchor = _chase_anchor.lerp(rover.position+Vector3.UP*1.88,1.-exp(-dt*12.))
	_spring = lerpf(_spring,clampf(-rover.linear_velocity.y*.012,-.044,.044),1.-exp(-dt*9.))
	var traction:=12.+rover.speed_mps*1.50
	if rover.low_range:traction=4.+2.*minf(rover.speed_mps,rover.LOW_FORWARD)
	var use_kw := .84 + absf(throttle)*traction*(1.+rover.load_kg*.00036)
	charge = maxf(0.,charge-use_kw*dt/3600.)
	if charge<=4.0 and not _power_pulse:
		_power_pulse = true
		alert.emit("Kestrel traction battery low. Return to a service bay or use rescue.")
	if charge>6.: _power_pulse = false


static func cabin_basis(full: Basis, stabilise: float) -> Basis:
	# DriverEye looks through -22.8° to +12.7° of glass at neutral head
	# height. The resting gaze is already 8.4° below the vehicle axis.
	# Follow a steep grade smoothly before levelling would look into the
	# dash or headliner. Roll and the player's own look stay independent.
	var slope:=asin(clampf(-full.z.y,-1.,1.))
	var onset:=deg_to_rad(9. if slope>0. else 13.)
	var excess:=maxf(0.,absf(slope)-onset)
	var follow:=signf(slope)*excess*excess/(excess+deg_to_rad(3.))
	var level:=Basis(Vector3.UP,full.get_euler().y)*Basis(Vector3.RIGHT,follow)
	return full.slerp(level,stabilise)


func view(dt: float, stabilise: float) -> Transform3D:
	if not chase:
		var head := rover.eye_transform()
		var full := head.basis.orthonormalized()
		stabilise=clampf(stabilise,0.,.9)
		var damp := cabin_basis(full,stabilise)
		head.basis = damp * Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
		head.origin += head.basis.y*_spring*(1.-stabilise)
		return head
	# Momentary rear glance. Keep the driver's orbit intact on release.
	var angle:=PI if looking_back else yaw
	var elevation:=-.32 if looking_back else pitch
	var turn := Basis(Vector3.UP,_cam_heading+angle) * Basis(Vector3.RIGHT,elevation)
	var anchor := _chase_anchor + Vector3.UP*.50
	var end := anchor + turn.z*(9.3 + rover.speed_mps*.092)
	var space := rover.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(anchor,end,1)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		end = hit.position-turn.z*.245
	end.y = maxf(end.y,field.height(end.x,end.z)+.52)
	_fov_scale = lerpf(_fov_scale,1.+rover.speed_mps*.0025,1.-exp(-dt*3.))
	return Transform3D(turn,end)


func recover() -> bool:
	if rover.speed_mps>1. and not needs_jacks:
		alert.emit("Bring the rover to rest before deploying the recovery jacks.")
		return false
	var probe := PhysicsShapeQueryParameters3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(4.22,2.92,6.98)
	probe.shape = hull
	probe.collision_mask = 3
	var space := rover.get_world_3d().direct_space_state
	for i in 129:
		var p := rover.position + Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*sqrt(float(i))*1.72
		var up := field.up(p.x,p.z,2.1)
		if up.y<.952: continue
		p.y = field.height(p.x,p.z)
		var turn := Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rover.rotation.y)
		probe.transform = Transform3D(turn,p+up*1.88)
		if not space.intersect_shape(probe,1).is_empty(): continue
		rover.recover(Transform3D(turn,p+up*.093))
		reset_gaze()
		alert.emit("Recovery jacks retracted. Payload secured.")
		return true
	alert.emit("No safe berth here. Use field recovery to return to Landing Bench.")
	return false
