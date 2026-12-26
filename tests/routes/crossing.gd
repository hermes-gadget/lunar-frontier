extends SceneTree
## Drive the Kestrel through the published boulder field. The control fixture
## feeds throttle/steer/brake. Only measured rover positions enter the recorder.

const Survey := preload("res://scripts/routes/survey.gd")
const Region := preload("res://scripts/world/region.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Geology := preload("res://scripts/world/geology.gd")
const Rover := preload("res://scripts/vehicles/kestrel.gd")
const RATE := 60
const MARKERS := [
	Vector2(-10.55, -3.7), Vector2(-18.5, -16.5), Vector2(-37, -34), Vector2(-45, -42.5),
	Vector2(-56, -51), Vector2(-108, -98), Vector2(-120, -116), Vector2(-124, -121),
	Vector2(-129, -124.5), Vector2(-147, -134), Vector2(-358, -326), Vector2(-367, -335.5),
	Vector2(-375, -347), Vector2(-475, -519), Vector2(-484, -532), Vector2(-488, -542),
	Vector2(-493, -557), Vector2(-497, -565), Vector2(-509, -578), Vector2(-523, -602),
	Vector2(-536, -618), Vector2(-544, -630), Vector2(-552, -651), Vector2(-583, -705)
]

const Checkpoints := preload("res://tests/routes/checkpoints.gd")

var marks := PackedVector2Array(MARKERS)
var caps := PackedFloat32Array()
var field := Region.new()
var surface := Terrain.new()
var geology := Geology.new()
var rover := Rover.new()
var survey := Survey.new()
var marker := 0
var worst := 0.0


func _init() -> void:
	call_deferred("_run")


func _target(p: Vector2, look: float) -> Vector2:
	# Pure pursuit against hand-placed pilot markers. Never move the car here.
	var a: Vector2 = marks[marker]
	var b: Vector2 = marks[marker + 1]
	while (p - b).dot(b - a) > 0.0 and marker + 2 < marks.size():
		marker += 1
		a = b
		b = marks[marker + 1]
	var q := Geometry2D.get_closest_point_to_segment(p, a, b)
	worst = maxf(worst, p.distance_to(q))
	for i in range(marker + 1, marks.size()):
		var next: Vector2 = marks[i]
		if look <= q.distance_to(next):
			return q.move_toward(next, look)
		look -= q.distance_to(next)
		q = next
	return marks[-1]


func _drive(label: String, limit := 245) -> bool:
	worst = 0.0
	marker = 0
	survey.restore({})
	var start := field.ground(marks[0])
	var end := field.ground(marks[-1])
	var f := (field.ground(marks[1]) - start).slide(Vector3.UP).normalized()
	surface.follow(start, start)
	geology.refresh(start)
	rover.recover(Transform3D(Basis.looking_at(f), start + Vector3.UP * 0.12))
	for i in 2 * RATE:
		rover.drive(0, 0, 1, true)
		await physics_frame
	var stopped := false
	for tick in RATE * limit:
		var p := rover.position
		survey.record(p)
		var left := (end - p).slide(Vector3.UP).length()
		var aim := _target(Vector2(p.x, p.z), clampf(rover.speed_mps * 1.55, 5.5, 11.0))
		var desired := (field.ground(aim) - p).slide(Vector3.UP).normalized()
		var tangent := (-rover.basis.z).slide(Vector3.UP).normalized()
		var error := -tangent.signed_angle_to(desired, Vector3.UP)
		var cruise := 8.7 if marker in [9, 12] else 5.1
		if not caps.is_empty():
			cruise = clampf(0.93 * caps[marker], 4.0, 8.5)
		if left < 1.65 or stopped:
			stopped = true
			rover.drive(0.0, 0.0, 1.0, true)
		else:
			var demand := minf(cruise, sqrt(2.0 * maxf(left - 0.3, 0.0))) - rover.speed_mps
			rover.drive(clampf(demand * 0.6, 0.0, 1.0), clampf(error * 3.2, -1.0, 1.0),
				clampf(-demand * 0.72, 0.0, 1.0), false)
		surface.follow(rover.eye_transform().origin, p)
		geology.refresh(p)
		if rover.freeze and stopped:
			print("%s, %.1f s, max marker deviation %.2f m" % [label, tick / float(RATE), worst])
			return p.distance_to(end) < 3.0
		if worst > 9.0 or rover.basis.y.y < 0.55:
			break
		await physics_frame
	push_error("Kestrel missed %s at %v near marker %d, worst %.2f m" % [label, rover.position, marker, worst])
	return false


func _run() -> void:
	if not field.read():
		quit(1)
		return
	root.add_child(surface)
	surface.setup(field, 0)
	root.add_child(geology)
	geology.prepare(field, 0)
	survey.setup(field, geology)
	rover.make(0)
	root.add_child(rover)
	if "--regional" in OS.get_cmdline_user_args():
		await _regional()
		return
	if not await _drive("Kestrel at Cold Cut"):
		quit(1)
		return
	# These stops are built *after* a manual ice run. Neither is exactly
	# on the inspected track. Their mounting faces rotate independently.
	var landing := field.ground(Vector2(-19.0, -16.0))
	var cold := field.ground(Vector2(-582.0, -704.0))
	var depots := [_depot(1, landing, -0.76), _depot(2, cold, -1.08)]
	var points := survey.trace(landing, cold)
	var route := survey.validate(points, depots)
	if not route.ok:
		push_error("%s at %v" % [route.message, route.at])
		quit(1)
		return
	print("Surveyed freight, %.1f m in %.1f s each way, %d adjustments."
		% [route.distance, route.seconds, route.corrections])
	for i in 2:
		var at := survey.sample(route, 0.0, i == 1)
		var pos: Vector3 = depots[i].position
		var tangent: Vector3 = -at.pose.basis.z
		var delta: Vector3 = (pos - at.pose.origin).slide(Vector3.UP).normalized()
		if absf(tangent.dot(delta)) > 0.04 or absf(at.speed_mps) > 0.001:
			push_error("Tern missed the sideload berth at stop %d" % i)
			quit(1)
			return
	quit(0)


func _depot(id: int, stop: Vector3, yaw: float) -> Dictionary:
	var at := stop + Vector3(sin(yaw), 0.0, cos(yaw)) * 5.8
	return {"id": id, "position": at, "yaw": yaw, "size": Vector2(8, 4)}


func _regional() -> void:
	# The pilot uses fixed QA corridors to aim around rock clusters. Start with
	# an empty live log on every run. Rate the actual drive again on arrival.
	var reference := Survey.new()
	reference.setup(field, geology)
	var failed := 0
	for label: String in Checkpoints.ROADS:
		var handles := Checkpoints.measure(field, reference, Checkpoints.ROADS[label])
		var guide := reference.validate(handles, [])
		if not guide.ok:
			push_error("No QA reference for " + label)
			failed += 1
			continue
		marks = Survey._flat(guide.points)
		caps = guide.speeds
		if not await _drive(label, ceili(guide.seconds * 1.55 + 60.0)):
			failed += 1
			continue
		var logged := survey.trace(guide.points[0], guide.points[-1])
		var result := survey.validate(logged, [])
		if "--record-trials" in OS.get_cmdline_user_args():
			var f := FileAccess.open("user://measured_"+label.replace(" -> ","_").replace(" ","_")+".bin",FileAccess.WRITE)
			if f: f.store_var({"a":guide.points[0],"b":guide.points[-1],"trip":survey.snapshot()})
		if not result.ok:
			push_error("%s recording failed. %s %v" % [label, result.message, result.at])
			failed += 1
		else:
			print("    Tern %.1f m, %.1f s, %d corrections" %
				[result.distance, result.seconds, result.corrections])
	print("Regional crossing failures  ", failed)
	quit(int(failed > 0))
