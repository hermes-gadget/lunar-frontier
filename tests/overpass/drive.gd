extends SceneTree
## Load the published rig, run swept clearance probes, then drive the actual
## suspension through each lane under Jolt. Only throttle, brake and steering
## are supplied after parking at the approach. Record the measured wheel path.
const Overpass := preload("res://scripts/structures/overpass.gd")
const Crossing := preload("res://scripts/sim/crossing.gd")
const Region := preload("res://scripts/world/region.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Rover := preload("res://scripts/vehicles/kestrel.gd")
const Survey := preload("res://scripts/routes/survey.gd")
const Foundation := preload("res://scripts/sim/foundation.gd")
const Footing := preload("res://scripts/structures/footing.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")

var checks := 0
var failures := 0
var field := Region.new()
var surface := Terrain.new()
var car := Rover.new()
var rig: Overpass
var u := {}


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(label)


func _machine() -> void:
	var foundation := Foundation.new()
	foundation.setup(field, null)
	var anchor := field.ground(Vector2(28, 35))
	var plan := foundation.plan("overpass", anchor, 0.24, Foundation.RESERVES)
	check(plan.ok, "Test site unavailable")
	u = {"kind":"overpass", "id":18, "yaw":plan.yaw, "position":plan.position,
		"level":1, "enabled":true, "fault":false, "powered":true, "stock":{},
		"deploy":0.0, "running":false, "shaft":0.0}
	Crossing.initialise(u)
	field.grade([Foundation.bed(u)])
	surface.setup(field, 2)
	root.add_child(surface)
	surface.follow(anchor, anchor)
	var preview := Overpass.make(false, 3) as Overpass
	preview.transform = Transform3D(Basis(Vector3.UP, u.yaw), u.position)
	check(preview.get_node_or_null("Rack") == null and preview._lamps.is_empty(), "Ghost collides or lights")
	check(preview.socket("RailLeft").distance_to(Catalog.port(u, "A")) < 0.00005, "Ghost socket")
	preview.free()
	rig = Overpass.make(true, 1) as Overpass
	rig.transform = Transform3D(Basis(Vector3.UP, u.yaw), u.position)
	root.add_child(rig)
	rig.add_child(Footing.make(u, field, 2))
	for key: String in ["RailLeft", "RailRight"]:
		var port := Catalog.port(u, "A" if key == "RailLeft" else "B")
		check(rig.socket(key).distance_to(port) < 0.00005, "Mounted socket " + key)
	check(rig.get_node("Rack").get_child_count() == Overpass._survey.godot_collision_boxes.size(),
		"Missing collision pieces")
	for key: String in Overpass._survey.godot_markers:
		var position := Overpass._vector(Overpass._survey.mesh.nodes[key])
		check(rig.to_local(rig.socket(key)).distance_to(position) < 0.00005, "Anchor " + key)
	for name: String in ["ore", "frame", "ice"]:
		u.stock[name] = 1
		Crossing.admit(u, name)
		for tick in 15:
			Crossing.advance(u, 0.25)
	for q in [0, 1, 2, 3, 1, 0, 2]:
		rig.set_quality(q)
		rig.sample(u, 0.15, anchor)
		check(rig._lamps.size() == q, "Wrong lamp count")
		for i in u.cars.size():
			var expected := Crossing.pose(u.cars[i].s + 0.15 * Crossing.speed(u))
			var pose := rig._cars[i].transform
			check(pose.is_equal_approx(expected), "Unsteady load at level %d" % q)
			check(rig._cars[i].payload == u.cars[i].item, "Payload mismatch")
	u.powered = false
	Crossing.advance(u, 0.25)
	rig.sample(u, 0.20, anchor)
	for i in u.cars.size():
		check(rig._cars[i].transform.is_equal_approx(Crossing.pose(u.cars[i].s)), "Blackout coast")
	check(not rig._nodes["SpanGuide"].visible and not rig._lamps[0].visible, "Unpowered road lights")
	u.powered = true
	Crossing.advance(u, 0.25)
	rig.sample(u, 0.20, anchor)
	check(rig._nodes["SpanGuide"].visible and rig._lamps[0].visible, "Unlit powered span")


func _sweep() -> void:
	var space := root.world_3d.direct_space_state
	var rack := rig.get_node("Rack")
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.collision_mask = 1
	var hull := BoxShape3D.new()
	probe.shape = hull
	for pair in [[-2.995, Vector3(4.29, 3.96, 7.72)], [1.925, Vector3(4.29, 3.96, 7.72)],
			[4.971, Vector3(0.87, 2.20, 0.98)], [0.0, Vector3(11.6, 4.80, 0.25)],
			[-6.50, Vector3(0.50, 2.0, 0.50)]]:
		hull.size = pair[1]
		for i in range(-42, 43):
			var local := Vector3(pair[0], 0.015 + hull.size.y * 0.5, i * 0.2)
			probe.transform = rig.transform * Transform3D(Basis.IDENTITY, local)
			var touched := false
			for hit: Dictionary in space.intersect_shape(probe, 30):
				if hit.collider == rack:
					touched = true
			if pair[0] < -6.0:
				if i == 0:
					check(touched, "Physical query missed the pier")
			else:
				check(not touched, "Opening obstructed at " + str(local))


func _drive(lane: float, direction: float, load_kg: float) -> void:
	var history := Survey.new()
	history.setup(field, null)
	var first := rig.to_global(Vector3(lane, 0, -direction * 19.5))
	var start := field.ground(Foundation.xz(first))
	var forward := rig.basis * Vector3(0, 0, direction)
	car.set_load(load_kg)
	car.recover(Transform3D(Basis.looking_at(forward), start + Vector3.UP * 0.12))
	for tick in 120:
		car.drive(0, 0, 1, true)
		await physics_frame
	var best := 0.0
	var worst := 0.0
	var below := 0
	var crossed := false
	for tick in 1600:
		var p := car.position
		var local := rig.to_local(p)
		history.record(p)
		if absf(local.z) < 2.0:
			below += 1
			best = maxf(best, car.speed_mps)
			worst = maxf(worst, absf(local.x - lane))
			check(car.basis.y.y > 0.96, "Kestrel tilted beneath span")
		if local.z * direction >= 16.5:
			crossed = true
			break
		var target := rig.to_global(Vector3(lane, local.y, local.z + 7.0 * direction))
		var nose := (-car.basis.z).slide(Vector3.UP).normalized()
		var desired := (target - p).slide(Vector3.UP).normalized()
		var turn := -nose.signed_angle_to(desired, Vector3.UP)
		var demand := 4.6 - car.speed_mps
		car.drive(clampf(demand * 0.7, 0, 1), clampf(turn * 3.2, -1, 1), clampf(-demand, 0, 1), false)
		for body in car.get_colliding_bodies():
			check(body != rig.get_node("Rack"), "Kestrel touched steel")
		await physics_frame
	check(crossed and below > 10 and best > 2.0, "Drive did not clear both sides of span")
	var pieces := Crossing.jambs(u)
	var trace := history.trace(start, car.position, pieces)
	var result := history.validate(trace, pieces)
	check(result.ok, "Kestrel trace rejected for Tern " + result.message)
	print("Kestrel %d kg load, lane %.3f, %.2f m/s at centre, peak lateral error %.3f m, Tern survey %.2f m" %
		[load_kg, lane, best, worst, result.get("distance", 0.0)])


func _run() -> void:
	if not field.read():
		quit(1)
		return
	_machine()
	car.make(2)
	car.contact_monitor = true
	car.max_contacts_reported = 16
	root.add_child(car)
	await physics_frame
	await physics_frame
	_sweep()
	await _drive(-2.995, 1.0, 0.0)
	await _drive(1.925, -1.0, 1100.0)
	car.free()
	rig.free()
	surface.free()
	if failures == 0:
		print("S13 checks passed ", checks)
	else:
		push_error("S13 failed %d of %d checks" % [failures, checks])
	quit(int(failures > 0))
