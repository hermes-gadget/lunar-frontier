extends SceneTree
## Hold a heading across the actual streaming terrain. Only the test drives the
## controls here. No transform adjustments are made between departure and arrival.
const Rover := preload("res://scripts/vehicles/kestrel.gd")
const Region := preload("res://scripts/world/region.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const RATE := 60

var car: Rover
var region := Region.new()
var surface := Terrain.new()
var errors := 0


func _init() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	errors += 1
	push_error(reason)


func _crossing(from: Vector3, to: Vector3, freight: float, cruise: float) -> void:
	# The straight chord crosses a crater rim at X -335, Z -405.
	var via := region.ground(Vector2(-368.0, -335.0))
	var direction := (via - from).slide(Vector3.UP).normalized()
	var second_leg := (to - via).slide(Vector3.UP).normalized()
	var leg_two := false
	var pose := Transform3D(Basis.looking_at(direction), from + Vector3.UP * 0.12)
	var distance := from.distance_to(via) + via.distance_to(to)
	surface.follow(pose.origin, pose.origin)
	car.set_load(freight)
	car.recover(pose)
	for tick in RATE * 2:
		car.drive(0.0, 0.0, 1.0, true)
		await physics_frame
	var air_ticks := 0
	var max_air := 0
	var air := 0
	var max_speed := 0.0
	var max_roll := 0.0
	var max_pitch := 0.0
	var max_cross_track := 0.0
	var max_clearance := 0.0
	var patch_count := 0
	var previous_cell := Vector2i.ZERO
	var tick_limit := int((1.75 * distance / cruise + 25) * RATE)
	var tick := 0
	var stopped := false
	var braking := 0
	var slowest_limit := Rover.MAX_SPEED
	while tick < tick_limit:
		var p := car.position
		var delta := (to - p).slide(Vector3.UP)
		var left := delta.length()
		var first := (via - p).slide(Vector3.UP)
		if not leg_two and (first.length() < 13.0 or first.dot(direction) <= 0):
			leg_two = true
		if not leg_two:
			delta = first
		if car.assist_active:
			braking += 1
			slowest_limit = minf(slowest_limit, car.terrain_limit_mps)
		var tangent := (-car.basis.z).slide(Vector3.UP).normalized()
		var error := -tangent.signed_angle_to(delta.normalized(), Vector3.UP)
		var wanted := minf(cruise, sqrt(2.0 * maxf(left - 0.30, 0.0)))
		var brake := clampf((car.speed_mps - wanted) * .65, 0, 1)
		var throttle := clampf((wanted - car.speed_mps) * 0.55, 0, 1)
		var steer := clampf(error * 3.2, -1, 1)
		if left < 1.7 or stopped:
			car.drive(0.0, 0.0, 1.0, true)
			stopped = true
		else:
			car.drive(throttle, steer, brake, false)
		surface.follow(car.eye_transform().origin, p)
		var tile := Vector2i(roundi(p.x / Terrain.CELL), roundi(p.z / Terrain.CELL))
		if tile != previous_cell:
			previous_cell = tile
			patch_count += 1
		var clearance := p.y - region.height(p.x, p.z)
		var leg_start := via if leg_two else from
		var leg := second_leg if leg_two else direction
		max_cross_track = maxf(max_cross_track, absf((p - leg_start).dot(leg.cross(Vector3.UP))))
		max_clearance = maxf(max_clearance, clearance)
		max_roll = maxf(max_roll, absf(rad_to_deg(asin(clampf(car.basis.x.y, -1.0, 1.0)))))
		max_pitch = maxf(max_pitch, absf(rad_to_deg(asin(clampf(car.basis.z.y, -1.0, 1.0)))))
		max_speed = maxf(max_speed, car.speed_mps)
		if car.grounded_wheels == 0:
			air_ticks += 1
			air += 1
			max_air = maxi(max_air, air)
		else:
			air = 0
		if not p.is_finite() or car.basis.y.y < 0.40 or clearance < -0.66:
			_fail("bad stance at %v, up %v, clearance %.2f" % [p, car.basis.y, clearance])
			break
		if car.freeze and stopped:
			break
		await physics_frame
		tick += 1
	print("%.0f kg, %.0f m route | %.1fs, peak %.2f m/s, lateral error %.2f m, max gap %.2f m" %
			[freight, distance, tick / float(RATE), max_speed, max_cross_track, max_clearance])
	print("    roll %.1f deg, pitch %.1f deg, airborne %.2fs, longest %.2fs, patches %d, finish %v" %
			[max_roll, max_pitch, air_ticks / float(RATE), max_air / float(RATE), patch_count, car.position])
	print("    assist active %.2fs, lowest predicted entry %.2f m/s" % [braking / float(RATE), slowest_limit])
	if braking < RATE or not leg_two:
		_fail("terrain braking or route corner not exercised")
	if not stopped or not car.freeze or car.position.distance_to(to) > 3.5:
		_fail("did not park near destination %v" % to)
	if max_air > 3 * RATE or max_roll > 36 or max_pitch > 47:
		_fail("chassis control lost across terrain")
	if patch_count < 3 or max_speed < 0.65 * cruise:
		_fail("did not traverse the streaming terrain at speed")


func _run() -> void:
	if not region.read():
		quit(1)
		return
	root.add_child(surface)
	surface.setup(region, 0)
	car = Rover.new()
	car.make(0)
	root.add_child(car)
	var base := region.site("Landing Bench")
	var deposit := region.site("Cold Cut")
	await _crossing(base, deposit, 0.0, 12.5)
	await _crossing(deposit, base, 1100.0, 10.0)
	print("Kestrel polar route failures %d." % errors)
	quit(int(errors > 0))
