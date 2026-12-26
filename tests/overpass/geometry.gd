extends SceneTree
## Compare Godot against the manufacturing drawings, test a powered FIFO
## under load, and certify both orders of construction with a real wheel fit.
const Crossing := preload("res://scripts/sim/crossing.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Foundation := preload("res://scripts/sim/foundation.gd")
const Rail := preload("res://scripts/sim/guideway.gd")
const Region := preload("res://scripts/world/region.gd")
const Road := preload("res://scripts/routes/road.gd")
const Survey := preload("res://scripts/routes/survey.gd")
const Traffic := preload("res://scripts/routes/traffic.gd")
const SAMPLE := Vector2(28, 35)
const PAD := Vector2(48, 4)
var checks := 0
var failures := 0
var field := Region.new()


class Yard:
	var units := {}
	var fleet := {"traffic":Traffic.new(), "lines":{}}
	var field: Region

	func obstacles() -> Array:
		var result := []
		for u: Dictionary in units.values():
			result.append(Foundation.collision_area(u))
		return result


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(label)
	return ok


func _arc() -> void:
	var samples: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/overpass/arc.json"))
	var worst := 0.0
	for sample: Array in samples:
		var pose := Crossing.pose(sample[0])
		var expected := Vector3(sample[1], sample[2], sample[3])
		var tangent := Vector3(cos(sample[4]), sin(sample[4]), 0.0)
		check(pose.origin.distance_to(expected) < 0.00001, "Incorrect T01 axle chord")
		check(pose.basis.z.distance_to(-tangent) < 0.00001, "Pitch disagrees with survey")
		for sign_x: float in [-1.0, 1.0]:
			var roller := pose * Vector3(0, Crossing.BED, sign_x * Crossing.AXLE)
			var error := absf(roller.y - Crossing.height(roller.x))
			worst = maxf(worst, error)
			check(error < 0.00001, "Roller above or below railhead")
	print("T01 rail contact over %d positions, maximum %.4f mm" % [samples.size(), worst * 1000.0])


func _new_unit() -> Dictionary:
	var u := {"kind":"overpass", "id":18, "yaw":0.0, "level":1, "enabled":true, "fault":false,
		"powered":true, "stock":{}, "deploy":0.0, "running":false, "shaft":0.0}
	Crossing.initialise(u)
	return u


func _hold(u: Dictionary, item: String) -> void:
	u.stock[item] = u.stock.get(item, 0) + 1
	Crossing.admit(u, item)


func _take(u: Dictionary, item: String) -> void:
	u.stock[item] -= 1
	if u.stock[item] == 0:
		u.stock.erase(item)
	Crossing.release(u)


func _queue() -> void:
	var u := _new_unit()
	var products := ["ore", "ice", "frame", "ore", "ore", "ice"]
	var next := 0
	for tick in 110:
		Crossing.advance(u, 0.25)
		if u.accepting and next < products.size():
			_hold(u, products[next])
			next += 1
		check(Crossing.valid(u), "FIFO diverged from stock")
		if not u.cars.is_empty():
			var tail: float = u.cars[-1].s
			check(5.0 - Crossing.inlet_limit(u, 5.0) + tail - Crossing.LEAD >= Crossing.GAP - 0.0001,
				"Upstream pallet entered held rack")
		if tick == 29:
			var saved := var_to_bytes(u)
			var before: Array = u.cars.duplicate(true)
			u.powered = false
			for moment in 50:
				Crossing.advance(u, 0.25)
			check(before == u.cars, "Power loss moved the convoy")
			u = bytes_to_var(saved)
			check(Crossing.valid(u) and u.cars == before, "Load lost rack queue")
			var damaged := u.duplicate(true)
			damaged.cars[1].s = damaged.cars[0].s
			check(not Crossing.valid(damaged), "Overlapping saved positions")
			damaged = u.duplicate(true)
			damaged.stock.ice += 1
			check(not Crossing.valid(damaged), "Phantom saved stock")
			damaged = u.duplicate(true)
			damaged.cars[0].s = NAN
			check(not Crossing.valid(damaged), "Nonfinite saved sample")
			damaged = u.duplicate(true)
			damaged.exit_s = "closed"
			check(not Crossing.valid(damaged), "Invalid exit limit")
	check(next == 6 and not u.running and not u.accepting, "Full rack did not settle")
	check(Crossing.demand(u) == 0.06, "Idle load")
	check(not Crossing.ready(u, "ice"), "Filter reordered the convoy")
	for item: String in products:
		check(Crossing.ready(u, item), "Dropped or reordered a pallet")
		_take(u, item)
		for i in 5:
			u.draw = Crossing.demand(u)
			Crossing.outlet(u, {"cars":[{"s":0.0}]})
			Crossing.advance(u, 0.25)
			if not u.cars.is_empty():
				check(u.cars[0].s <= Crossing.EXIT - Crossing.GAP + 0.0001,
					"Outgoing pallet overlaps stopped car")
		for i in 5:
			u.draw = Crossing.demand(u)
			Crossing.advance(u, 0.25)
	check(u.cars.is_empty() and u.stock.is_empty(), "Departure left stale inventory")
	for level in range(1, 4):
		u = _new_unit()
		u.level = level
		_hold(u, "frame")
		check(Crossing.demand(u) == 0.40, "Loaded demand")
		var count := 0
		while not Crossing.ready(u, "frame") and count < 130:
			Crossing.advance(u, 0.25)
			count += 1
		check(count == ceili(4.0 * (Crossing.EXIT - Crossing.LEAD) / (1.95 + 0.5 * level)),
			"Service level speed")


func _site(yaw: float) -> Dictionary:
	var foundation := Foundation.new()
	foundation.setup(field, null)
	var info := foundation.plan("overpass", field.ground(SAMPLE), yaw, Foundation.RESERVES)
	check(info.ok, "Crossing footprint failed on sample bed " + info.message)
	info.id = 17
	return info


func _rails(u: Dictionary) -> void:
	var frame := Transform3D(Basis(Vector3.UP, u.yaw), u.position)
	var left := {"kind":"depot", "id":1, "yaw":u.yaw, "position":frame * Vector3(-34, 0, 0)}
	var right := {"kind":"depot", "id":2, "yaw":u.yaw, "position":frame * Vector3(34, 0, 0)}
	var a := Rail.plan(left, u, field)
	var b := Rail.plan(u, right, field)
	if not check(a.ok and b.ok, "Both rail interfaces " + a.message + " / " + b.message):
		return
	for pair in [[Rail.sample(a, a.length), frame * Crossing.pose(Crossing.LEAD)],
			[Rail.sample(b, 0), frame * Crossing.pose(Crossing.EXIT)]]:
		var p: Transform3D = pair[0]
		var q: Transform3D = pair[1]
		check(p.origin.distance_to(q.origin) < 0.00005 and p.basis.z.distance_to(q.basis.z) < 0.00005,
			"Rail handoff jumped between tracks")
	var other := {"kind":"overpass", "id":22, "yaw":u.yaw, "position":frame * Vector3(50, 0, 0)}
	check(not Rail.plan(u, other, field).ok, "No room to queue at next crossing")


func _path(u: Dictionary, lane: float, start := -27.0, end := 27.0) -> PackedVector2Array:
	var result := PackedVector2Array()
	var centre := Foundation.xz(u.position)
	for i in 65:
		result.append(centre + Vector2(lane, lerpf(start, end, i / 64.0)).rotated(-u.yaw))
	return result


func _travel(u: Dictionary, lane: float, reverse: bool) -> void:
	var game := Yard.new()
	game.field = field
	var history := Survey.new()
	var planner := Road.new()
	history.setup(field, null)
	planner.setup(game, history)
	var points := _path(u, lane)
	var guide := Survey.Profile.build(points, field)
	if not check(guide.ok, "No approach profile"):
		return
	var task := {"id":21, "stage":"moving", "road":guide, "at":guide.seconds * 0.45, "reverse":reverse}
	game.fleet.lines[21] = task
	var traffic: Traffic = game.fleet.traffic
	traffic.rebuild(game.fleet.lines)
	var ok := traffic.occupied(u.position, u.yaw, PAD, "overpass")
	check(ok == 0, "Tern rejected beneath span at " + str(lane))
	check(traffic.occupied(u.position, u.yaw, PAD) == 21, "Normal building accepted on road")
	var d: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, u.yaw)
	check(traffic.occupied(u.position + d * (lane - 5.2), u.yaw, PAD, "overpass") == 21,
		"Obstructed pier crossed an existing road")
	var before := history.pose(task.road, task.at, reverse)
	game.units[u.id] = u
	field.grade(Foundation.beds(game.units))
	planner.regrade()
	if not check(task.road.ok, "Regrading invalidated route"):
		return
	var fitted := history.pose(task.road, task.at, reverse)
	check(Foundation.xz(before.origin - fitted.origin).length() < 0.0001, "Regrade moved the Tern")
	_rails(u)
	for p: Vector2 in points:
		history.record(field.ground(p))
	var route := PackedVector3Array([field.ground(points[0]), field.ground(points[-1])])
	var clear := planner.obstacles(0, 0)
	var result := history.validate(route, clear)
	check(result.ok, "New road blocked at raised span " + result.message)
	if result.ok:
		result.waypoints = route
		check(history.restore_route(history.pack_route(result), clear).ok, "Load lost passage")
	var bad := _path(u, 4.9)
	var rejected := history.validate(PackedVector3Array([field.ground(bad[0]), field.ground(bad[-1])]),
		clear, {"evidence":bad})
	check(not rejected.ok and rejected.code == "building", "Side pier unprotected")
	var parked := _path(u, 0.0, 0.0)
	var stopped := history.validate(PackedVector3Array([field.ground(parked[0]), field.ground(parked[-1])]),
		clear, {"evidence":parked})
	check(not stopped.ok and stopped.code == "building", "Loading stop allowed below crossing")
	traffic.rebuild({21:{"id":21, "road":Survey.Profile.build(parked, field)}})
	check(traffic.occupied(u.position, u.yaw, PAD, "overpass") == 21, "Built onto a loading stop")
	traffic.rebuild(game.fleet.lines)
	game.units.clear()
	field.grade([])
	planner.regrade()
	var after := history.pose(task.road, task.at, reverse)
	check(Foundation.xz(before.origin - after.origin).length() < 0.0001, "Removing crossing moved Tern")
	check(absf(before.origin.y - after.origin.y) < 0.0001, "Reclaim left a floating wheel plane")


func _run() -> void:
	if not field.read():
		quit(1)
		return
	_arc()
	_queue()
	for yaw: float in [0.0, 0.24, 1.15]:
		var u := _site(yaw)
		_travel(u, -2.995, false)
		_travel(u, 1.925, true)
	if failures == 0:
		print("S13 checks passed ", checks)
	else:
		push_error("S13 failed %d of %d checks" % [failures, checks])
	quit(int(failures > 0))
