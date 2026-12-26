extends SceneTree
## Exercise the real Jolt body, full art, suspension rays and collision geometry.
## tools/lf --headless --fixed-fps 60 -s tests/vehicles/drive.gd
const Rover := preload("res://scripts/vehicles/kestrel.gd")
const TICKS := 60

var car: Rover
var errors := 0
var checks := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(why)


func _box(dims: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	body.position = at
	body.collision_layer = 1
	root.add_child(body)
	return body


func _step(frames: int, throttle := 0.0, steering := 0.0, brake := 0.0, park := false) -> void:
	for f in frames:
		car.drive(throttle, steering, brake, park)
		await physics_frame


func _metric(label: String) -> void:
	print("%s | p %v  vel %v  pitch/yaw/roll %v  contacts %d  h %.3f..%.3f" % [
			label, car.position, car.linear_velocity, car.rotation_degrees, car.grounded_wheels,
			car.wheel_heights[0], car.wheel_heights[5]])


func _reset(kg := 0.0, at := Transform3D.IDENTITY) -> void:
	car.set_load(kg)
	car.recover(at)
	await _step(TICKS, 0.0, 0.0, 1.0)


func _datum() -> void:
	await _reset()
	_metric("unladen")
	check(car.grounded_wheels == 6 and absf(car.position.y) < 0.008, "nominal six-wheel datum")
	check(car.collision_layer == 4 and car.collision_mask == 1, "vehicle layers")
	check(car.eye_transform().origin.distance_to(Vector3(-0.38, 2.29, -0.72)) < 0.01, "driver marker")
	check(car.exit_position().distance_to(Vector3(-2.32, 0.03, -0.875)) < 0.01, "exit marker")
	check(car.art.bogies.size() == 6 and car.art.arms.size() == 6, "wheel art axes")
	for i in 6:
		check(absf(car.art.wheels[i].global_position.y - Rover.RADIUS) < 0.01, "wheel centre %d" % i)
		check(absf(car.contact_points[i].y) < 0.003 and car.contact_normals[i].y > .99, "floor %d" % i)
	car.set_hatch(1)
	car.set_lights(true)
	check(is_equal_approx(rad_to_deg(car.art.door.rotation.z), -102.0), "port swing angle")
	check(car.art.lights[0].visible and car.art.lights[1].visible, "lamps on")
	car.set_hatch(0)
	car.set_lights(false)
	check(not car.art.lights[0].visible and car.art.door.rotation.z == 0.0, "sealed hatch, lamps off")


func _freefall_and_recovery() -> void:
	await _reset(0.0, Transform3D(Basis.IDENTITY, Vector3.UP * 4.0))
	var v0 := car.linear_velocity
	await _step(TICKS / 2, 1, 1)
	var fall_rate := (v0 - car.linear_velocity).y * 2.0
	print("freefall %.3f m/s²" % fall_rate)
	check(car.grounded_wheels == 0 and absf(fall_rate - 1.62) < 0.03, "lunar freefall")
	check(car.speed_mps < 0.02 and car.angular_velocity.length() < 0.005, "no mid-air thrust or yaw")
	await _step(4 * TICKS, 0, 0, 1)
	_metric("touchdown")
	check(car.grounded_wheels == 6 and absf(car.position.y) < 0.025, "suspension recovers after drop")
	var tilted := Basis(Vector3.RIGHT, PI)
	car.recover(Transform3D(tilted, Vector3(7, 0, -8)))
	await _step(TICKS * 2, 0, 0, 1, true)
	check(car.global_basis.y.y > 0.999 and car.position.distance_to(Vector3(7, 0, -8)) < 0.02,
			"inverted recovery restores upright stance")
	check(car.freeze and car.parked, "park freezes a settled vehicle")
	await _step(TICKS, 1)
	check(not car.freeze and car.forward_mps > 0.6, "release from frozen park")
	var away := Vector3(560, 63, 40)
	car.recover(Transform3D(Basis.IDENTITY, away))
	await _step(TICKS, 0, 0, 1, true)
	check(car.freeze and car.position.distance_to(away) < 0.01, "restore beyond terrain tile")


func _traction_and_load() -> void:
	await _reset()
	await _step(TICKS * 8, 1)
	_metric("eight seconds forward")
	var dry := car.forward_mps
	check(dry > 10.1 and dry < 12.5, "dry acceleration")
	check(absf(car.position.x) < 0.08 and car.position.z < -38.0, "straight tracking")
	check(car.rotation_degrees.x > 0.2 and car.rotation_degrees.x < 4.5, "acceleration pitches chassis")
	check(car.wheel_heights[0] < car.wheel_heights[4], "rearward transfer on throttle")
	check(car.art.arms[0].rotation.z > 0 and car.art.arms[1].rotation.z < 0, "mirrored arms")
	var at := car.position
	await _step(TICKS * 7, 0, 0, 1, true)
	var stop := car.position.distance_to(at)
	print("dry brake %.2f m from %.2f m/s, frozen=%s" % [stop, dry, car.freeze])
	check(car.speed_mps < 0.065 and stop > 24 and stop < 38, "service braking")
	check(car.freeze, "settles into parking brake")
	var rest := car.position
	await _step(TICKS, 0, 0, 1, true)
	check(car.position.distance_to(rest) < 0.001, "park does not drift")
	await _step(TICKS * 7, -1)
	_metric("reverse")
	check(car.forward_mps < -4.0 and car.forward_mps > -5.8, "reverse limit")
	await _reset(1300.0)
	_metric("loaded")
	check(car.mass == Rover.DRY_MASS + 1300 and car.center_of_mass.z > 0.4, "load affects mass and centre")
	check(car.position.y < -0.011 and car.wheel_heights[4] > car.wheel_heights[0], "rear squats with freight")
	await _step(TICKS * 8, 1)
	_metric("laden acceleration")
	check(car.forward_mps > 4.2 and car.forward_mps < 0.77 * dry, "payload inertia at unchanged torque")
	check(car.grounded_wheels >= 4, "loaded handling")
	car.set_load(-10)
	check(car.mass == Rover.DRY_MASS, "no negative payload")
	await _reset()
	await _step(TICKS * 17, 1)
	_metric("cruise")
	check(car.forward_mps > 14.0 and car.forward_mps < 17.2, "drive limits speed in vacuum")
	check(not car.assist_active, "no terrain brake on flat cruise")
	var high := car.forward_mps
	await _step(TICKS, 0, 0, 0.3)
	var partial := high - car.forward_mps
	await _step(TICKS, 0, 0, 1)
	var full := high - partial - car.forward_mps
	print("brakes 30%% %.3f vs full %.3f m/s²" % [partial, full])
	check(partial > 0.25 and full > partial * 1.6, "proportional brake input")


func _steer() -> void:
	var results := PackedFloat32Array()
	for side: float in [-1, 1]:
		await _reset()
		await _step(TICKS * 2, 0.72, side)
		check(car.wheel_yaw[0] * side < -0.12 and car.wheel_yaw[4] * side > 0.12, "rear countersteer")
		check(absf(car.wheel_yaw[0]) <= Rover.MAX_STEER + 0.001 and
				absf(car.wheel_yaw[1]) <= Rover.MAX_STEER + 0.001, "steering stops")
		check(absf(car.wheel_yaw[2]) < 0.001, "middle axle remains straight")
		await _step(TICKS * 2, 0.72, side)
		_metric("turn %+.1f" % side)
		check(car.position.x * side > 1.0 and car.rotation.y * side < -0.18, "turn toward requested side")
		check(absf(car.rotation.z) < 0.18 and car.grounded_wheels >= 4, "no low-speed rollover")
		results.append(absf(car.position.x))
	check(absf(results[0] - results[1]) < 0.09, "left and right steering symmetry")
	await _reset()
	await _step(TICKS * 8, 1)
	await _step(TICKS * 3, 1, 1)
	_metric("fast right")
	check(car.forward_mps > 6.0 and car.forward_mps < 10.5, "turn speed management")
	check(car.position.x > 3 and car.rotation.y < -0.25 and car.rotation.y > -0.85, "steering at speed")
	check(absf(car.rotation_degrees.z) < 6 and car.grounded_wheels >= 4, "fast turn retains contact")


func _time_scaling() -> void:
	var xs: Array[Vector3] = []
	var speeds: Array[float] = []
	for factor in [1.0, 0.2]:
		Engine.time_scale = factor
		await _reset()
		await _step(roundi(TICKS * 4 / factor), 1.0, 0.32)
		_metric("time %.1fx" % factor)
		xs.append(car.position)
		speeds.append(car.forward_mps)
	Engine.time_scale = 1.0
	check(xs[0].distance_to(xs[1]) < 0.55 and absf(speeds[0] - speeds[1]) < 0.13,
			"60 Hz and 0.2x agree over four simulation seconds")


func _preview_brake() -> void:
	# Deliberate lip beyond the driving line. Same controls with both settings.
	var table := _box(Vector3(45, 1, 75), Vector3(130, 6.5, 11.0))
	var entries := PackedFloat32Array()
	for enabled: bool in [false, true]:
		car.assist_enabled = enabled
		await _reset(0, Transform3D(Basis.IDENTITY, Vector3(130, 7, 0)))
		var peak_brake := 0.0
		var indicated := false
		for i in 350:
			await _step(1, 1)
			peak_brake = maxf(peak_brake, car.assist_brake)
			indicated = indicated or car.assist_active
		entries.append(car.speed_mps)
		print("ridge assist %s, approach %.2f m/s, peak intervention %.2f" %
				[enabled, car.speed_mps, peak_brake])
		check(indicated == enabled, "terrain indicator follows assist selection")
		check(peak_brake > 0.2 if enabled else peak_brake == 0.0, "assist applies real brake")
	check(entries[0] - entries[1] > 2.0, "assist slows the crest approach")
	table.queue_free()


func _grade_and_barrier() -> void:
	var grade := Basis(Vector3.RIGHT, deg_to_rad(11.0)) * Basis(Vector3.BACK, deg_to_rad(7.0))
	var start := Vector3(215, 22, 0)
	var ramp := _box(Vector3(100, 1, 150), start - grade.y * 0.5)
	ramp.basis = grade
	await _reset(0, Transform3D(Basis.IDENTITY, start + Vector3.UP * 0.54))
	await _step(TICKS * 3, 0, 0, 1)
	_metric("compound grade")
	check(car.global_basis.y.dot(grade.y) > 0.998 and car.grounded_wheels == 6, "conforms to bank and pitch")
	check(car.speed_mps < 0.1, "brake holds grade")
	var before := car.position
	await _step(TICKS * 4, 1)
	check(car.position.y > before.y + 0.75 and car.forward_mps > 2.0, "climbs grade")
	var wall := _box(Vector3(25, 5, 0.5), Vector3(-200, 2.5, -23.0))
	await _reset(0, Transform3D(Basis.IDENTITY, Vector3(-200, 0, 0)))
	await _step(TICKS * 8, 1)
	_metric("solid barrier")
	check(car.position.z > -22.0 and car.position.z < -15, "physical hull stops at obstruction")
	wall.queue_free()
	ramp.queue_free()


func _run() -> void:
	check(Engine.physics_ticks_per_second == TICKS, "project physics tick rate")
	_box(Vector3(700, 2, 700), Vector3(0, -1, 0))
	car = Rover.new()
	car.make(0)
	root.add_child(car)
	await physics_frame
	await _datum()
	await _freefall_and_recovery()
	await _traction_and_load()
	await _steer()
	await _time_scaling()
	await _preview_brake()
	await _grade_and_barrier()
	print("Kestrel driving checks %d, failures %d." % [checks, errors])
	quit(int(errors > 0))
