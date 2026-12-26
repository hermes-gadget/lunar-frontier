extends SceneTree

const Survey := preload("res://scripts/routes/survey.gd")
const Region := preload("res://scripts/world/region.gd")
const Geology := preload("res://scripts/world/geology.gd")
const Art := preload("res://scripts/vehicles/hauler_art.gd")

var field := Region.new()
var geology := Geology.new()
var survey := Survey.new()
var errors := 0
var checks := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		errors += 1


func _drive(points: PackedVector3Array) -> void:
	survey.record(points[0])
	for i in range(1, points.size()):
		var n := ceili(points[i].distance_to(points[i - 1]))
		for k in range(1, n + 1):
			survey.record(points[i - 1].lerp(points[i], float(k) / n))


func _rate(points: PackedVector3Array, obstacles: Array, label: String) -> Dictionary:
	var started := Time.get_ticks_usec()
	var road := survey.validate(points, obstacles)
	var ms := (Time.get_ticks_usec() - started) / 1000.0
	if not road.ok:
		print("%s  %.1f ms   %s / %v" % [label, ms, road.message, road.at])
		return road
	print("%s  %.1f ms   %.1f m  %.1f s  grade %.1f%%  bank %.1f%%   %d corrections" %
		[label, ms, road.distance, road.seconds, road.max_grade * 100.0, road.max_bank * 100.0, road.corrections])
	return road


func _local() -> void:
	var a := field.ground(Vector2(-31.0, 2.0))
	var b := field.ground(Vector2(31.0, 2.0))
	var points := PackedVector3Array([a, b])
	_check(not survey.validate(points, []).ok, "fabricated trip")
	_drive(points)
	var handles := survey.trace(a, b)
	_check(handles.size() == 2, "handles on the landing site")
	var obstacles := [{"id": 7, "position": a + Vector3.BACK * 5.8, "yaw": 0.0, "size": Vector2(8, 4)},
		{"id": 9, "position": b + Vector3.BACK * 5.8, "yaw": 0.0, "size": Vector2(8, 4)}]
	var road := _rate(handles, obstacles, "Bench")
	_check(road.ok, "short stop pair")
	if road.ok:
		var start := survey.sample(road, 0.0)
		var journey := survey.sample(road, road.seconds * 0.35)
		var home := survey.sample(road, road.seconds * 0.65, true)
		_check(start.speed_mps == 0.0 and start.pose.origin.distance_to(a) < 0.1, "origin and standstill")
		_check(journey.pose.is_equal_approx(home.pose) and absf(journey.speed_mps + home.speed_mps) < 0.001, "return")
		_check(journey.travel.size() == 8 and home.metres > 0, "wheel state")
		var tern := Art.new()
		root.add_child(tern)
		tern.make(0)
		tern.set_travel(journey.metres, journey.steering, journey.travel)
		tern.set_cargo(3)
		tern.set_transfer(0, 0.95)
		tern.set_tether(b)
		tern.stow_tether()
		tern.free()
	obstacles.append({"id": 19, "position": (a + b) * 0.5, "yaw": 0.67, "size": Vector2(1, 1)})
	var bad := _rate(handles, obstacles, "Blocked")
	_check(not bad.ok and bad.id == 19 and bad.code == "building", "specific building")
	var nudge := survey.correct(handles, obstacles)
	_check(nudge.ok and nudge.corrections > 0, "displace around a support")
	if not nudge.ok:
		print(nudge)
	survey.restore({})


func _polar() -> void:
	var a := field.site("Landing Bench")
	var via := field.ground(Vector2(-368.0, -335.0))
	var b := field.site("Cold Cut")
	_drive(PackedVector3Array([a, via, b]))
	var line := survey.trace(a, b)
	print("Measured handles  ", line)
	var road := _rate(line, [], "Cold Cut")
	_check(road.ok, "Cold Cut survey")
	if road.ok:
		print("Control extraction  ", Survey.Tracks.simplify(Survey._flat(road.points), 0.47))
	var start := field.ground(Vector2(-10.55, -3.7))
	var homes := survey.trace(start, b)
	var t := _rate(homes, [], "Starting near park")
	if t.ok: print("Pilot waypoints  ", Survey.Tracks.simplify(Survey._flat(t.points), 0.47))
	survey.setup(field, null)
	_rate(line, [], "Terrain only")
	survey.restore({})
	_drive(PackedVector3Array([a, b]))
	var crater := _rate(survey.trace(a, b), [], "Direct crater")
	_check(not crater.ok and crater.code in ["grade", "bank"], "crater risk")


func _run() -> void:
	if not field.read():
		quit(1)
		return
	geology.prepare(field, 0)
	survey.setup(field, geology)
	_local()
	_polar()
	geology.free()
	print("Survey tests  %d checks, %d errors" % [checks, errors])
	quit(int(errors > 0))
