extends RigidBody3D
## Six independent electric hubs. Positive demand drives toward local -Z.
## The chassis origin is the nominal ground datum, not the centre of mass.
## Gravity is supplied by the project's physics world, including during flight.

const Art := preload("res://scripts/vehicles/kestrel_art.gd")
const RidgeAssist := preload("res://scripts/vehicles/ridge_assist.gd")
const DRY_MASS := 1750.0
const MAX_LOAD := 1600.0
const LUNAR_G := 1.62
const RADIUS := Art.RADIUS
const HALF_TRACK := 1.545
const HALF_BASE := 1.810
const DROOP := 0.245
const BUMP := 0.215
# Latch the six active struts at a higher ride height for one short crawl.
# The visible suspension arms are 566 mm long. Keep some extension in
# reserve even at full lift and never drive a tyre past the arm's reach.
const JACK_LIFT := .47
const JACK_REACH := .555
const JACK_DISTANCE := 7.
const JACK_SPEED := 1.85
const PARK_DELAY := .5
const MAX_SPEED := 16.0
const REVERSE_SPEED := 5.2
const LOW_FORWARD := 3.2
const LOW_REVERSE := 2.2
const WHEEL_COUNT := 6
const ROAD_LAYER := 1
const ROVER_LAYER := 4
const DRY_PRELOAD := DRY_MASS * LUNAR_G / WHEEL_COUNT
const MAX_STEER := 0.385
const MAX_CURVATURE := 1.0 / (HALF_TRACK + HALF_BASE / tan(MAX_STEER))
const CORNER_ACCEL := 1.66
const TREAD_GRIP := 1.34
const TRAIL_PROBE := 0.333
# Lower surface of the circular wheel at the two off-centre probes.
const TRAIL_RISE := RADIUS - sqrt(RADIUS * RADIUS - TRAIL_PROBE * TRAIL_PROBE)
const PROBES := [
	Vector3.ZERO,
	Vector3(0.0, TRAIL_RISE, TRAIL_PROBE), Vector3(0.0, TRAIL_RISE, -TRAIL_PROBE),
	Vector3(-0.169, 0.015, 0.0), Vector3(0.169, 0.015, 0.0),
]

var art: Art
var speed_mps := 0.0
var forward_mps := 0.0
var load_kg := 0.0
var grounded_wheels := 0
var _keel_rest := 0.0
var high_centered: bool:
	get:return _keel_rest >= .8
var keel_on_rock:=false
var keel_contact:CollisionShape3D
var jack_stroke:=0.
var jack_remaining:=0.
var jacked:bool:
	get:return jack_remaining>0. or jack_stroke>0.
var blocking_clast:CollisionShape3D
var blocked_by_rock := 0.0 # +1 ahead, -1 astern, 0 clear
# Mechanical power at loaded hubs. Only active electric braking is
# recoverable. Rolling resistance, suspension and tyre scrub are losses.
var propulsion_w := 0.0
var retardation_w := 0.0
var _traction_ratio := TREAD_GRIP
var _traction_ceiling := TREAD_GRIP
var parked := true
var parking_hold:bool:
	get:return parked and freeze and _park_timer>=PARK_DELAY and not _missing_tile
var assist_enabled := true
var low_range := false
var assist_active := false
var obstacle_stop:=false
var assist_brake := 0.0
var terrain_limit_mps := MAX_SPEED
var terrain_preview:RidgeAssist:
	get:return _assist
# World points and normals only have meaning for grounded wheels. Indices follow Art.WHEEL_IDS.
var contact_points := PackedVector3Array()
var contact_normals := PackedVector3Array()
var wheel_grounded: Array[bool] = []
var wheel_slip := PackedFloat32Array()
var wheel_heights := PackedFloat32Array()
var wheel_yaw := PackedFloat32Array()
var wheel_pressure := PackedFloat32Array()

var _axles := PackedVector3Array()
var _wheel_phase := PackedFloat32Array()
var _angular_rate := PackedFloat32Array()
var _wheel_forward := PackedVector3Array()
var _contact_velocity := PackedVector3Array()
var _ray := PhysicsRayQueryParameters3D.new()
var _assist := RidgeAssist.new()
var _wanted_throttle := 0.0
var _wanted_steer := 0.0
var _wanted_brake := 0.0
var _throttle := 0.0
var _steer := 0.0
var _brake := 1.0
var _park_timer := 0.0
var _missing_tile := false
var _displayed := -1
var _drive_force := 0.0
var _brake_fraction := 0.0


func roll_angle() -> float:
	return atan2(-basis.x.y,basis.y.y)


func bank_warning() -> bool:
	return absf(roll_angle())>deg_to_rad(13.) or _assist.bank_degrees>=14.


func warning_range() -> float:
	if absf(roll_angle())>deg_to_rad(13.):return 0.
	if _assist.bank_degrees>=14.:return _assist.bank_distance
	return _assist.lip_distance


func make(quality: int) -> void:
	if art != null:
		return
	name = "Kestrel"
	collision_layer = ROVER_LAYER
	collision_mask = ROAD_LAYER
	max_contacts_reported = 8
	can_sleep = false
	continuous_cd = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.40
	physics_material_override.bounce = 0.0
	_make_hull()
	art = Art.new()
	art.make()
	add_child(art)
	_ray.collision_mask = ROAD_LAYER
	_ray.collide_with_areas = false
	_ray.hit_from_inside = false
	_ray.exclude = [get_rid()]
	for i in WHEEL_COUNT:
		var x := HALF_TRACK if i % 2 else -HALF_TRACK
		_axles.append(Vector3(x, 0.0, (floori(i / 2.0) - 1) * HALF_BASE))
		contact_points.append(Vector3.ZERO)
		contact_normals.append(Vector3.UP)
		wheel_grounded.append(false)
		wheel_slip.append(0.0)
		wheel_heights.append(RADIUS)
		wheel_yaw.append(0.0)
		wheel_pressure.append(0.0)
		_wheel_forward.append(Vector3.FORWARD)
		_contact_velocity.append(Vector3.ZERO)
		_wheel_phase.append(0.0)
		_angular_rate.append(0.0)
	for beam in art.lights:
		beam.shadow_enabled = quality >= 2
	set_load(load_kg)


func _make_hull() -> void:
	# The skirt catches walls and boulders but clears ordinary trail ripples.
	# Bevelled ends avoid snagging the leading axle on sharp grade changes.
	var points := PackedVector3Array()
	for ring: Vector3 in [Vector3(1.24, 0.40, 2.01), Vector3(1.76, 0.69, 2.46),
			Vector3(1.76, 1.10, 2.46), Vector3(1.14, 1.61, 2.51)]:
		for side: float in [-1.0, 1.0]:
			for end: float in [-1.0, 1.0]:
				points.append(Vector3(ring.x * side, ring.y, end * (ring.z - 0.38)))
				points.append(Vector3((ring.x - 0.56) * side, ring.y, end * ring.z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_shape("Keel", hull, Vector3.ZERO)
	var cabin := BoxShape3D.new()
	cabin.size = Vector3(2.36, 1.40, 2.94)
	_shape("PressureShell", cabin, Vector3(0, 2.11, -0.62))
	var load_bed := BoxShape3D.new()
	load_bed.size = Vector3(2.40, 0.65, 1.49)
	_shape("FreightDeck", load_bed, Vector3(0, 1.56, 1.76))


func _shape(id: String, shape: Shape3D, offset: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.name = id
	collider.shape = shape
	collider.position = offset
	add_child(collider)


func drive(throttle: float, steer: float, brake: float, is_parked: bool) -> void:
	parked = is_parked
	_wanted_throttle = 0.0 if parked else clampf(throttle, -1.0, 1.0)
	_wanted_steer = 0.0 if parked else clampf(steer, -1.0, 1.0)
	_wanted_brake = 1.0 if parked else clampf(brake, 0.0, 1.0)
	if not parked:
		_wake()


func set_load(kg: float) -> void:
	var next := clampf(kg, 0.0, MAX_LOAD)
	if is_equal_approx(next, load_kg) and is_equal_approx(mass, DRY_MASS + next):
		return
	load_kg = next
	mass = DRY_MASS + load_kg
	var carried := load_kg / mass
	center_of_mass = Vector3(0.0, 0.94 + 0.47 * carried, 1.30 * carried)
	# Regenerative braking in reverse tips a tall load over the rear axle
	# before the tread runs out of grip. Limit tangential force by the
	# available restoring moment. Allow for strut travel and transients.
	_traction_ratio = minf(TREAD_GRIP, .74 * (HALF_BASE - center_of_mass.z) / center_of_mass.y)
	# kg m². A dense battery keel keeps the cabin's centre of gravity low.
	inertia = Vector3(2.24, 3.02, 1.22) * DRY_MASS + Vector3(1.67, 2.07, 0.72) * load_kg
	_wake()


func set_lights(on: bool) -> void:
	art.set_lights(on)


func set_hatch(amount: float) -> void:
	art.set_hatch(amount)


func eye_transform() -> Transform3D:
	return art.eye.global_transform


func exit_position() -> Vector3:
	return art.exit.global_position


func recover(at: Transform3D) -> void:
	# The caller chooses a clear landing point. Preserve heading and gentle slopes,
	# discard an inverted or singular frame, and come to rest with the brake set.
	var up := at.basis.y.normalized()
	if up.dot(Vector3.UP) < 0.80:
		up = Vector3.UP
	var forward := -at.basis.z.slide(up)
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD.slide(up)
	restore_pose(Transform3D(Basis.looking_at(forward.normalized(), up), at.origin))


func restore_pose(at: Transform3D) -> void:
	# Loading an archive must preserve an overturned shell and its drawbar.
	_wake()
	if is_inside_tree():
		global_transform = at
		reset_physics_interpolation()
	else:
		transform = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	drive(0.0, 0.0, 1.0, true)
	_throttle = 0.0
	_steer = 0.0
	_brake = 1.0
	speed_mps = 0.0
	forward_mps = 0.0
	grounded_wheels = 0
	blocking_clast=null
	blocked_by_rock = 0.0
	propulsion_w = 0.0
	retardation_w = 0.0
	_keel_rest = 0.0
	keel_on_rock=false
	keel_contact=null
	jack_remaining=0.
	jack_stroke=0.
	_assist.reset()
	assist_active = false
	obstacle_stop=false
	assist_brake = 0.0
	terrain_limit_mps = MAX_SPEED
	for i in WHEEL_COUNT:
		wheel_heights[i] = RADIUS
		wheel_grounded[i] = false
		wheel_slip[i] = 0.0
		wheel_yaw[i] = 0.0
		wheel_pressure[i] = 0.0
		_angular_rate[i] = 0.0
	_sync_art()


func deploy_jacks()->void:
	jack_remaining=JACK_DISTANCE
	_wake()


func jack_support(at:Transform3D)->bool:
	var space:=get_world_3d().direct_space_state
	for i in WHEEL_COUNT:
		var rise:=_probe(i,space,at*_axles[i],at.basis.y,-at.basis.z,JACK_REACH,false)
		if rise>=-JACK_REACH and rise<=BUMP:return true
	return false


func guide_jacks(at:Transform3D)->void:
	# The pump carries the shell during righting. Let the visible arms
	# follow the surface, but never invent spring pressure or drive torque.
	freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze=true
	global_transform=at
	grounded_wheels=0
	var space:=get_world_3d().direct_space_state
	for i in WHEEL_COUNT:
		var rise:=_probe(i,space,at*_axles[i],at.basis.y,-at.basis.z,JACK_REACH)
		wheel_grounded[i]=rise>=-JACK_REACH
		if wheel_grounded[i]:grounded_wheels+=1
		wheel_heights[i]=RADIUS+clampf(rise,-JACK_REACH,BUMP) if wheel_grounded[i] else RADIUS-DROOP
		wheel_pressure[i]=0.
		art.move_wheel(i,wheel_heights[i],0.,_wheel_phase[i],JACK_LIFT)


func parked_axles()->Dictionary:
	# A held vehicle has no running suspension solver. Keep the last real
	# contact geometry so restoring it does not require dropping it again.
	# A jack or a grounded keel must reacquire its live rock contact.
	if not parking_hold or jacked or high_centered:return {}
	return axle_record()


func axle_record()->Dictionary:
	return {"heights":wheel_heights.duplicate(),"pressure":wheel_pressure.duplicate(),
		"steer":wheel_yaw.duplicate(),"spin":_wheel_phase.duplicate(),
		"points":contact_points.duplicate(),"normals":contact_normals.duplicate(),
		"ground":wheel_grounded.duplicate()}


func restore_axles(saved:Dictionary,pumping:=false)->void:
	if saved.is_empty() or jacked or not parked:return
	wheel_heights=saved.heights.duplicate()
	wheel_pressure=saved.pressure.duplicate()
	wheel_yaw=saved.steer.duplicate()
	_wheel_phase=saved.spin.duplicate()
	contact_points=saved.points.duplicate()
	contact_normals=saved.normals.duplicate()
	wheel_grounded.assign(saved.ground)
	grounded_wheels=wheel_grounded.count(true)
	_park_timer=0. if pumping else PARK_DELAY
	linear_velocity=Vector3.ZERO
	angular_velocity=Vector3.ZERO
	if pumping:freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze=true
	_sync_art(JACK_LIFT if pumping else jack_stroke)


func _move_jacks(step:float)->void:
	if not parked:
		jack_remaining=maxf(0.,jack_remaining-speed_mps*step)
	var target:=JACK_LIFT if jack_remaining>0. else 0.
	jack_stroke=move_toward(jack_stroke,target,.205*step)


func _wake() -> void:
	_park_timer = 0.0
	_missing_tile = false
	if freeze:
		freeze = false
	if sleeping:
		sleeping = false


func _physics_process(delta: float) -> void:
	if art == null or freeze:
		return
	_sync_art()
	if grounded_wheels > 0 and speed_mps > .044:
		art.travel(speed_mps * delta)
	var stowing:=jacked and jack_stroke!=JACK_LIFT
	var settled := grounded_wheels >= 4 and not stowing and linear_velocity.length() < 0.044 \
			and angular_velocity.length() < 0.03 and (_keel_rest==0. or high_centered)
	_park_timer = _park_timer + delta if parked and settled else 0.0
	if parked and (_missing_tile or _park_timer >= PARK_DELAY):
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		speed_mps = 0.0
		forward_mps = 0.0
		freeze = true
		_sync_art()


func _sync_art(stroke:float=jack_stroke) -> void:
	for i in WHEEL_COUNT:
		art.move_wheel(i, wheel_heights[i], wheel_yaw[i], _wheel_phase[i],stroke)
	var new_speed := roundi(speed_mps * 10.0)
	if _displayed != new_speed:
		_displayed = new_speed
		art.display_speed(speed_mps)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if art == null or freeze:
		return
	var pose := state.transform
	var step := state.step
	forward_mps = -pose.basis.z.dot(state.linear_velocity)
	speed_mps = state.linear_velocity.slide(pose.basis.y).length()
	if jacked:_move_jacks(step)
	_throttle = move_toward(_throttle, _wanted_throttle, step * 3.7)
	_steer = move_toward(_steer, _wanted_steer, step * (4.8 if _wanted_steer == 0.0 else 2.7))
	_brake = move_toward(_brake, _wanted_brake, step * 8.0)
	# Countersteering rear axle and an inside/outside Ackermann correction.
	var curvature := _steer * minf(MAX_CURVATURE, CORNER_ACCEL / maxf(1.0, speed_mps * speed_mps))
	if not parked and (assist_enabled or _assist.obstacle_scan.is_valid()):
		var requested:=_assist.brake(state,_ray,speed_mps,-curvature*forward_mps,_wanted_throttle)
		assist_brake=requested if assist_enabled else 0.
	else:
		_assist.reset()
		assist_brake = 0.0
	# A near vertical step can lift the belly even at walking speed.
	# Hold only the normal wheel brakes. Reverse and low gear stay usable.
	if not assist_enabled or parked or low_range or jacked or _wanted_throttle<=.01:
		obstacle_stop=false
	elif _assist.obstruction and _assist.obstacle_distance<=4.8 and forward_mps>1. and speed_mps>=1.1:
		obstacle_stop=true
	if obstacle_stop:assist_brake=1.
	assist_active = assist_brake > _brake + 0.025 and grounded_wheels > 0
	terrain_limit_mps = _assist.limit_mps
	_powertrain()
	var space := state.get_space_state()
	var total_load := 0.0
	var com := pose * center_of_mass
	var droop:=minf(DROOP,JACK_REACH-jack_stroke)
	grounded_wheels = 0
	for i in WHEEL_COUNT:
		var hub := _axles[i]
		wheel_yaw[i] = atan(curvature * hub.z / (1.0 - curvature * hub.x))
		var forward := -pose.basis.z.rotated(pose.basis.y, wheel_yaw[i])
		_wheel_forward[i] = forward
		var axle := pose * hub
		var height := _probe(i, space, axle, pose.basis.y, forward,droop+jack_stroke)
		wheel_grounded[i] = height >= -(droop+jack_stroke)
		var target := RADIUS + clampf(height, -(droop+jack_stroke), BUMP)
		wheel_heights[i] = maxf(target, move_toward(wheel_heights[i], target, step * 2.30))
		if wheel_grounded[i]:
			grounded_wheels += 1
			var offset := contact_points[i] - com
			_contact_velocity[i] = state.linear_velocity + state.angular_velocity.cross(offset)
			var compression_rate := -_contact_velocity[i].dot(contact_normals[i])
			# Hydraulic relief yields first if an extended tyre meets a high
			# step. The ordinary bump stop still protects the chassis.
			var deflection:=minf(height+jack_stroke,maxf(.14,height))
			wheel_pressure[i] = _support(deflection, compression_rate,droop)
			total_load += wheel_pressure[i]
		else:
			wheel_pressure[i] = 0.0
	blocked_by_rock = _rock_contact(state)
	_detect_keel_rest(state,total_load)
	# A parked save may restore outside the player's collision tile. Distinguish
	# unloaded relief from an actual airborne vehicle before letting it settle.
	_missing_tile = false
	if parked and grounded_wheels == 0:
		_ray.from = pose.origin + Vector3.UP * 2.0
		_ray.to = pose.origin - Vector3.UP * 256.0
		_missing_tile = space.intersect_ray(_ray).is_empty()
	# The six motors apportion torque by instantaneous wheel pressure. Do not
	# apply the entire chassis demand to a lone cleat on takeoff or landing.
	var reference := maxf(total_load, mass * LUNAR_G * 0.68)
	# Cross a hollow or a lip on the tail tyres alone and even normal
	# regenerative torque can keep the nose in the air. Unwind the brake
	# until the middle bogies carry weight again.
	var tail_share := (wheel_pressure[4] + wheel_pressure[5]) / reference
	_traction_ceiling = _traction_ratio * (1. - .68 * smoothstep(.84, .98, tail_share))
	if jacked:_traction_ceiling*=center_of_mass.y/(center_of_mass.y+jack_stroke)
	propulsion_w = 0.0
	retardation_w = 0.0
	for i in WHEEL_COUNT:
		if wheel_grounded[i]:
			_contact(i, state, wheel_pressure[i] / reference)
		else:
			# Airborne wheels coast. No propulsion or artificial levelling in flight.
			_angular_rate[i] = move_toward(_angular_rate[i], 0.0, step * (0.4 + 6.0 * _brake))
			wheel_slip[i] = 0.0
		_wheel_phase[i] = fposmod(_wheel_phase[i] + _angular_rate[i] * step, TAU)


func _clast(state:PhysicsDirectBodyState3D,i:int)->CollisionShape3D:
	var body:=state.get_contact_collider_object(i) as StaticBody3D
	if not body:return null
	var owner_id:=body.shape_find_owner(state.get_contact_collider_shape(i))
	var shape:=body.shape_owner_get_owner(owner_id) as CollisionShape3D
	return shape if shape and shape.has_meta(&"clast") else null


func _detect_keel_rest(state:PhysicsDirectBodyState3D,load_n:float)->void:
	# Two or more wheels can brush the regolith at full droop yet support
	# almost no weight. Require a settled hull contact to exclude lunar hops.
	keel_on_rock=false
	keel_contact=null
	var resting:=false
	if (grounded_wheels<2 or load_n<mass*LUNAR_G*.5) and state.linear_velocity.length_squared()<.12*.12 \
			and state.angular_velocity.length_squared()<.08*.08:
		for i in state.get_contact_count():
			if state.get_contact_local_normal(i).y<.35:continue
			resting=true
			keel_contact=_clast(state,i)
			if keel_contact:
				keel_on_rock=true
				break
	_keel_rest=_keel_rest+state.step if resting else 0.


func _rock_contact(state: PhysicsDirectBodyState3D) -> float:
	blocking_clast=null
	# A terrain ray also hits ramps and the ground under a tyre. Only a
	# chassis contact opposing the powered direction can be a blocked path.
	if parked or speed_mps>.22 or grounded_wheels<2 or _brake_fraction>.05 or absf(_throttle)<.4:
		return 0.
	var direction:=signf(_throttle)
	var back:=state.transform.basis.z * direction
	for i in state.get_contact_count():
		if state.get_contact_local_normal(i).dot(back)<.50:continue
		blocking_clast=_clast(state,i)
		if blocking_clast:return direction
	return 0.


func _powertrain() -> void:
	var direction := signf(_throttle)
	var limit := MAX_SPEED if direction >= 0.0 else REVERSE_SPEED
	# Steering requests a slower corner before the tyres run out of grip.
	if low_range:
		limit = LOW_REVERSE if direction<0. else LOW_FORWARD
	if jacked:limit=JACK_SPEED
	limit *= 1.0 - (.18 if low_range else .50) * _steer * _steer
	var rate := direction * forward_mps
	var torque := 1.0 - smoothstep(limit * 0.79, limit * 1.045, rate)
	var motor := _throttle * torque * DRY_MASS * 1.53
	if jacked:motor*=.63
	if direction < 0.0:
		motor *= 0.79
	_brake_fraction = maxf(_brake, smoothstep(limit, limit + 3.0, rate) * absf(_throttle) * 0.49)
	if low_range or jacked:
		# Hold a low descent speed even with the trigger released. The
		# retarders still share the measured wheel loads and grip limits.
		var gear_limit:=LOW_REVERSE if forward_mps<0. else LOW_FORWARD
		if jacked:gear_limit=JACK_SPEED
		_brake_fraction=maxf(_brake_fraction,smoothstep(gear_limit*.94,gear_limit*1.17,speed_mps))
	_brake_fraction = maxf(_brake_fraction, assist_brake)
	if rate < -0.32:
		# Regenerate to a stop before applying reverse torque.
		_brake_fraction = maxf(_brake_fraction, absf(_throttle))
		motor = 0.0
	_drive_force = motor * (1.0 - _brake_fraction)


func _probe(i: int, space: PhysicsDirectSpaceState3D, axle: Vector3, up: Vector3,
		forward: Vector3,reach:float=DROOP,store:=true) -> float:
	# Sample the contact arc so a crest reaches the leading cleats before the hub.
	var travel := -INF
	var right := forward.cross(up)
	for probe: Vector3 in PROBES:
		var base := axle + forward * probe.z + right * probe.x
		var rise := probe.y
		_ray.from = base + up * 1.03
		_ray.to = base - up * (reach - rise)
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit.normal
		if normal.dot(up) < 0.44 or normal.y < 0.34:
			continue
		var point: Vector3 = hit.position
		var contact_height := (point - axle).dot(up) - rise
		if contact_height > travel:
			travel = contact_height
			if store:
				contact_points[i] = point
				contact_normals[i] = normal
	return travel


func _support(height: float, down_speed: float,droop:float=DROOP) -> float:
	# Progressive bump stop under a compressed, precharged strut. The extension
	# curve falls to zero at full droop, retaining useful travel over hollows.
	var spring := 10300.0
	var pressure := DRY_PRELOAD + spring * height
	if height < 0.0:
		var compression := maxf(0.0, 1.0 + height / droop)
		pressure = DRY_PRELOAD * pow(compression, 2.5)
		spring = 2.5 * DRY_PRELOAD / droop
	var taper := smoothstep(-droop, -droop * 0.39, height)
	var damping := 1.51 * sqrt(spring * mass / WHEEL_COUNT) * taper
	pressure += damping * down_speed
	pressure += 31000.0 * maxf(0.0, height - 0.132)
	return clampf(pressure, 0.0, mass * 2.7)


func _contact(i: int, state: PhysicsDirectBodyState3D, load_fraction: float) -> void:
	var normal := contact_normals[i]
	var relative := contact_points[i] - state.transform.origin
	var velocity := _contact_velocity[i]
	var pressure := wheel_pressure[i]
	var along := _wheel_forward[i].slide(normal).normalized()
	var across := along.cross(normal)
	var longitudinal := velocity.dot(along)
	var lateral := velocity.dot(across)
	var share := mass * load_fraction
	# Static hold and regenerative drag transition smoothly through zero speed.
	var roll := 0.098 + (1.0 - absf(_throttle)) * 0.19
	var stop := roll + _brake_fraction * 2.30
	var demand_x := _drive_force * load_fraction - share * clampf(longitudinal * 10.0, -stop, stop)
	var demand_y := -share * lateral * 8.6
	var hold := (1.0 - smoothstep(0.03, 0.75, absf(longitudinal))) * (1.0 - absf(_throttle))
	demand_x += hold * share * LUNAR_G * along.y
	demand_y += share * LUNAR_G * across.y
	# The motor, brakes and lateral correction share the same contact patch.
	# Feedback is local to each contact. The remaining traction circle
	# still governs turns, and no force is applied to an airborne wheel.
	demand_x = minf(demand_x, pressure * _traction_ceiling)
	var grip := pressure * TREAD_GRIP
	var side_force := clampf(demand_y, -grip, grip)
	var available := sqrt(maxf(0.0, grip * grip - side_force * side_force))
	var drive_force := clampf(demand_x, -available, available)
	# Force x speed at the moving contact. Clamp both contributions to
	# the realised patch force plus passive drag, never to pedal position.
	var motion := signf(longitudinal)
	var along_motion := drive_force * motion
	var passive := share * minf(roll, absf(longitudinal) * 10.0)
	var powered := minf(_drive_force * load_fraction * motion, along_motion + passive)
	propulsion_w += maxf(0.0, powered) * absf(longitudinal)
	var slowing := minf(share * _brake_fraction * 2.30, -along_motion - passive)
	retardation_w += maxf(0.0, slowing) * absf(longitudinal) * smoothstep(.25, 1.2, absf(longitudinal))
	var skid := clampf((demand_x - drive_force) / maxf(DRY_PRELOAD, pressure), -1.0, 1.0)
	wheel_slip[i] = clampf(absf(skid) + absf(lateral) * 0.46, 0.0, 1.0)
	_angular_rate[i] = (longitudinal + skid * minf(1.4, absf(longitudinal))) / RADIUS
	var force := normal * pressure + along * drive_force + across * side_force
	state.apply_force(force, relative)
