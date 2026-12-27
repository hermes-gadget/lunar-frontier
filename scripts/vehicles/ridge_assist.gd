extends RefCounted
## Preview the terrain beneath both wheel lines and the keel. The driver still
## chooses the line. Only the existing brakes can reduce the approach speed.

const INTERVAL := 0.12
const SPACING := 3.0
const HALF_WIDTH := 1.545
const MOON_G := 1.62
const CRUISE := 16.0
const CRAWL := 2.35
const ROCK_CRAWL:=1.55
# A 1.25 m wheel can traverse the low, sloped shoulder of many clasts.
# Reserve the latched hold for a wall close to a wheel diameter high.
const STOP_RISE:=1.12
const APPROACH_DECEL := 1.42

var limit_mps := CRUISE
var bank_degrees:=0.
var bank_distance:=0.
var lip_distance:=-1.
var obstacle_scan:=Callable()
var contact:Dictionary={}
var obstacle_distance:=-1.
var obstacle_rise:=0.
var obstruction:=false
var _next_sample := 0.0
var _idle_sample:=0.
var _backing:=false


func reset() -> void:
	_idle_sample=0.
	_next_sample = 0.0
	limit_mps = CRUISE
	_clear_preview()


func _clear_preview() -> void:
	bank_degrees=0.
	bank_distance=0.
	lip_distance=-1.
	contact={}
	obstacle_distance=-1.
	obstacle_rise=0.
	obstruction=false


func _rocks(at:Vector3,direction:Vector3,speed:float,sweep:float)->void:
	var hit:Vector3=obstacle_scan.call(at,direction,speed,sweep)
	if hit.x<0.:return
	var source:=obstacle_scan.get_object()
	var detailed:bool=source and source.has_method(&"driving_contact")
	if detailed:contact=source.driving_contact()
	var cap:=ROCK_CRAWL if hit.z>=.48 and hit.z<STOP_RISE else CRAWL
	# Retain the conservative speed envelope at the shoulder of a bend.
	# Never mark, latch or hide a measured impact behind an empty corner.
	if detailed and contact.is_empty():
		if speed>=1.1:limit_mps=minf(limit_mps,_approach(cap,hit.x,hit.y,speed))
		return
	obstacle_distance=hit.x
	obstacle_rise=contact.get("rise",hit.z)
	obstruction=obstacle_rise>=STOP_RISE
	if speed<1.1:return
	# A small crown between the tyres can strand the pan if we brake
	# to walking pace on top of it. Preserve the driver's momentum only
	# below the 690 mm bevel, with both wheel lines clear and little bank.
	# The normal gear, grade and grip limits still apply. Never add torque.
	if not contact.is_empty() and obstacle_rise>=.55 and obstacle_rise<=.86 and bank_degrees<13.:
		var tyres:Vector2=contact.wheels
		var higher:=maxf(tyres.x,tyres.y)
		if contact.keel-higher>.35:
			cap=4.15 if obstacle_rise<=.69 and higher<.24 else CRAWL
	limit_mps=minf(limit_mps,_approach(cap,hit.x,hit.y,speed))


func brake(state: PhysicsDirectBodyState3D, ray: PhysicsRayQueryParameters3D,
		speed: float,steer_rate:=0.,demand:=0.) -> float:
	if speed < 1.1:
		# Maintain a usable warning at rest, including after the driver
		# releases the accelerator. Do not brake against a reversing driver.
		_next_sample=0.
		limit_mps=CRUISE
		_idle_sample-=state.step
		var backing:=demand<-.05 or (absf(demand)<.05 and state.linear_velocity.dot(state.transform.basis.z)>.12)
		if _idle_sample<=0. or _backing!=backing:
			_backing=backing
			_idle_sample=INTERVAL
			_clear_preview()
			var heading:=(state.transform.basis.z if backing else -state.transform.basis.z).slide(Vector3.UP).normalized()
			if obstacle_scan.is_valid() and not heading.is_zero_approx():_rocks(state.transform.origin,heading,speed,0.)
		return 0.0
	_idle_sample=0.
	_next_sample -= state.step
	if _next_sample <= 0.0:
		_next_sample = INTERVAL
		var direction := state.linear_velocity.slide(Vector3.UP).normalized()
		if direction.length_squared() > 0.5:
			var space:=state.get_space_state()
			limit_mps = _survey(space, ray, state.transform.origin, direction, speed)
			var turn:=state.angular_velocity.y
			if absf(turn)>.115:
				_on_bend(space,ray,state.transform.origin,direction,speed,turn)
			if obstacle_scan.is_valid():
				var sweep:=turn if absf(turn)>absf(steer_rate) else steer_rate
				# Keep a boulder in view across the steering transient.
				_rocks(state.transform.origin,direction,speed,sweep)
	if limit_mps >= CRUISE:
		return 0.0
	return smoothstep(limit_mps - 0.75, limit_mps + 0.53, speed)


# The vehicle can turn across a steep bank while its current tangent still
# points down a level road. Extend the measured yaw rate for up to 2.4 s.
# This ray sample informs the inclinometer. Braking uses the terrain on
# course and a separate, continuous sweep against loose boulders.
func _on_bend(space:PhysicsDirectSpaceState3D,ray:PhysicsRayQueryParameters3D,
		origin:Vector3,direction:Vector3,speed:float,turn:float) -> void:
	for seconds:float in [1.2,1.8,2.4]:
		var angle:=turn*seconds
		var distance:=speed*seconds
		if absf(angle)>PI*.5 or distance>32.:break
		var chord:=2.*speed*sin(angle*.5)/turn
		var centre:=origin+direction.rotated(Vector3.UP,angle*.5)*chord
		var offset:=direction.rotated(Vector3.UP,angle).cross(Vector3.UP)*HALF_WIDTH
		var span:=Vector3.UP*(4.5+distance*.95)
		ray.from=centre-offset+span
		ray.to=centre-offset-span
		var left:=space.intersect_ray(ray)
		if left.is_empty():continue
		ray.from=centre+offset+span
		ray.to=centre+offset-span
		var right:=space.intersect_ray(ray)
		if right.is_empty():continue
		var height:=absf(right.position.y-left.position.y)
		var degrees:=rad_to_deg(atan2(height,2.*HALF_WIDTH))
		if degrees>bank_degrees:
			bank_degrees=degrees
			bank_distance=distance


func _survey(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D,
		origin: Vector3, direction: Vector3, speed: float) -> float:
	_clear_preview()
	var side := direction.cross(Vector3.UP)
	var previous_ground := 0.0
	var previous_slope := 0.0
	var previous_bank := 0.0
	var allowance := CRUISE
	# Stay within the guaranteed collision patch, even just before it shifts.
	var count := clampi(ceili((speed * speed / (2.0 * APPROACH_DECEL) + 12.0) / SPACING), 6, 20)
	for i in range(count + 1):
		var distance := i * SPACING
		var centre := origin + direction * distance
		var reach := 4.5 + distance * 0.95
		var samples := Vector3.ZERO
		for column in 3:
			var p := centre + side * ((column - 1) * HALF_WIDTH)
			ray.from = p + Vector3.UP * reach
			ray.to = p - Vector3.UP * reach
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				return minf(allowance, _approach(CRAWL, distance, -0.4 * distance, speed))
			var point: Vector3 = hit.position
			samples[column] = point.y
		var ground := (samples.x + 2.0 * samples.y + samples.z) * 0.25
		var slope := (ground - previous_ground) / SPACING if i > 0 else 0.0
		var bank := (samples.z - samples.x) * 0.5 / HALF_WIDTH
		var grade := maxf(absf(slope), absf(bank))
		if distance<=clampf(3.*speed+6.,12.,32.):
			var crossfall:=rad_to_deg(atan(absf(bank)))
			if crossfall>bank_degrees:
				bank_degrees=crossfall
				bank_distance=distance
			if i>=2 and lip_distance<0. and previous_slope-slope>.25:
				lip_distance=distance-SPACING
		var safe := lerpf(CRUISE, CRAWL, smoothstep(0.17, 0.73, grade))
		# A diagonal rut can pitch the belly into the opposite lip even
		# when the averaged crest and all three grades look passable.
		var twist := absf(samples.y - (samples.x + samples.z) * 0.5)
		if twist > 0.16:
			safe = minf(safe, lerpf(5.25, CRAWL, smoothstep(0.16, 0.28, twist)))
		if i >= 2:
			# Convex crests unload the suspension at v²/r equal to gravity. A
			# hollow can tolerate higher v²/r until it reaches the bump stops.
			var curvature := (slope - previous_slope) / SPACING
			var budget := 1.10 if curvature < 0 else 4.20
			var magnitude := maxf(0.001, absf(curvature) - 0.004)
			safe = minf(safe, sqrt(budget / magnitude))
			safe = minf(safe, 0.52 * SPACING / maxf(0.001, absf(bank - previous_bank)))
		var approach := _approach(maxf(safe, CRAWL), distance - SPACING, ground - origin.y, speed)
		allowance = minf(allowance, approach)
		previous_bank = bank
		previous_ground = ground
		previous_slope = slope
	return allowance


func _approach(target: float, distance: float, rise: float, speed: float) -> float:
	# v² = u² + 2as. Leave space for the nose, a sample period and actuator lag.
	var available := maxf(0.0, distance - 3.10 - speed * (INTERVAL + 0.12))
	var work := APPROACH_DECEL * available + MOON_G * minf(0.0, rise)
	return sqrt(target * target + 2.0 * maxf(0.0, work))
