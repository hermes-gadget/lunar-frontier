extends "res://tests/sim/yard.gd"
## Replay layout and life cycle against the same profile and traffic code as a
## live freight service. Artificial relief isolates a bend and a blind summit.
const Camp := preload("res://scripts/structures/field_works.gd")
const Marks := preload("res://scripts/structures/roadside.gd")
const Profile := preload("res://scripts/routes/profile.gd")


class Shoulder extends Region:
	var rise := false

	func height(x: float, z: float) -> float:
		return (x - 400.) * .036 + (maxf(0., 7. - absf(z - 500.) * .13) if rise else 0.)


class Course extends Yard:
	var exclusions := []

	func obstacles() -> Array:
		return exclusions


func _ribbon(start: Vector2, step: Vector2, count: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in count + 1:
		path.append(start + step * i)
	return path


func _near(pairs: PackedVector3Array, target: Vector3) -> float:
	var d := INF
	for i in range(0, pairs.size(), 2):
		d = minf(d, ((pairs[i] + pairs[i+1]) * .5).distance_to(target))
	return d


func _layout(course: Course, planner: Marks, leads := {}) -> PackedVector3Array:
	course.fleet.traffic.rebuild(course.fleet.lines)
	var pairs := planner.layout(course, leads)
	check(pairs.size() % 2 == 0, "Both shoulders or neither")
	for i in range(0, pairs.size(), 2):
		var delta := pairs[i+1] - pairs[i]
		delta.y = 0.
		check(absf(delta.length() - 2. * Marks.SHOULDER) < .0002, "Shoulder width")
		for p: Vector3 in [pairs[i], pairs[i+1]]:
			check(absf(p.y - course.field.height(p.x, p.z)) < .00001, "Planted in crossfall")
			check(not course.fleet.traffic.occupied(p, 0., Vector2.ONE * .58), "Clear of every truck sweep")
	return pairs


func _features() -> void:
	var planner := Marks.new()
	var field := Shoulder.new()
	var course := Course.new()
	course.setup(field, null, true, true)
	var path := _ribbon(Vector2(400., 800.), Vector2.UP, 600)
	var road := Profile.build(path, field)
	course.fleet.lines[1] = {"id":1, "road":road}
	var straight := _layout(course, planner)
	check(straight.size() == 16, "Eight pairs per 600 m")
	if straight.size() < 16:
		return
	for i in range(2, straight.size(), 2):
		check(is_equal_approx(straight[i-2].z - straight[i].z, 75.), "Even pitch")
	check(straight[0].z < 786. and straight[-1].z > 214., "Clear terminal lanes")
	var crossing := straight[2].z
	var other := _ribbon(Vector2(300., crossing), Vector2.RIGHT, 200)
	course.fleet.lines[2] = {"id":2, "road":Profile.build(other, field)}
	var junction := _layout(course, planner)
	check(_near(junction, Vector3(400., 0., crossing)) > 10., "No paddles in a crossing")
	course.fleet.lines.erase(2)
	course.units[7] = {"kind":"overpass"}
	course.exclusions = [
		{"id":7, "size":Vector2(48., 4.), "position":Vector3(400., 0., straight[4].z),
			"reason":"Overpass", "yaw":0.},
		{"id":8, "size":Vector2(3., 3.), "position":straight[6], "reason":"Machine", "yaw":1.09},
		{"id":9, "size":Vector2(12., 1.), "position":straight[8], "reason":"Rail", "yaw":.12}]
	var lead := PackedVector3Array([straight[10] + Vector3.LEFT * 8., straight[10] + Vector3.RIGHT * 8.])
	course.caches[11] = {"position":straight[12]}
	var bypass := _layout(course, planner, {3:{"ground_run":lead,"contact_a":lead[0],"contact_b":lead[1]}})
	check(_near(bypass, Vector3(400., 0., straight[4].z)) > 8., "Keep S13 clear under its crown")
	check(course.exclusions[0].size == Vector2(48.,4.), "Keep existing obstacle data intact")
	for i in [6, 8, 10, 12]:
		var distance := _near(bypass, Vector3(400., 0., straight[i].z))
		check(distance >= 2. and distance <= 7.01, "Move pair just clear of obstruction %d" % i)
	course.exclusions.clear()
	course.caches.clear()
	course.units.clear()
	check(_layout(course, planner) == straight, "Restore exact original stations after removal")
	field.rise = true
	road.merge(Profile.build(path, field), true)
	var crest := _layout(course, planner)
	check(_near(crest, Vector3(400., 7., 500.)) <= 4., "Mark the crown after in-place regrading")
	field.rise = false
	var bend := _ribbon(Vector2(400., 800.), Vector2.UP, 100)
	var radius := 70. / PI
	for i in range(1, 36):
		bend.append(Vector2(400.+radius, 700.) + Vector2.LEFT.rotated(i/radius) * radius)
	bend.append_array(_ribbon(bend[-1] + Vector2.RIGHT, Vector2.RIGHT, 180))
	road.merge(Profile.build(bend, field), true)
	var corner := _layout(course, planner)
	check(_near(corner, field.ground(bend[117])) < 16., "Concentrate at a blind bend")
	course.fleet.lines[1].road = {"ok":false}
	check(_layout(course, planner).is_empty(), "Invalidated service has no markers")
	check(Marks.stations(Profile.build(path.slice(0, 27), field)).is_empty(), "Short aprons stay open")


func _commission(camp: Camp) -> void:
	var a := install("dispatch", -576.8, -686.)
	var b := install("depot", -572.2, -718., PI*.5)
	var cell := install("battery", -592., -702.)
	if failures:
		return
	check(yard.wire(a, cell)>0 and yard.wire(cell, b)>0, "Supply both docks")
	yard.units[cell].energy = .93
	yard.tick(6.)
	var f = yard.fleet
	for i in 17:
		f.history.record(Vector3(-578., 0., -686.-i*2.))
	var plan: Dictionary = f.planned(a, b)
	check(plan.ok and not camp.road_guides, "A proposal does not plant stakes")
	if not plan.ok:
		return
	var id: int = f.sign_route(a, b, plan, "water", "ice")
	check(id>0 and camp.road_guides != null, "A signed route activates the group")
	if not camp.road_guides:
		return
	var g := camp.road_guides
	var saved := yard.snapshot()
	var focus := terrain.ground(Vector2(-578., -702.)) + Vector3.UP*1.7
	camp.update(0., focus, focus)
	check(g.pair_count()==1 and g._batches[0].visible, "Single pair on the short Cold Cut lane")
	var placement := g._poses.duplicate()
	check(yard.snapshot() == saved, "Visual layout leaves the simulation intact")
	check(g.find_children("*","CollisionObject3D",true,false).is_empty(), "No driving hazard")
	for pose: Transform3D in placement:
		var p := pose.origin
		check(not yard.survey.survey.rock_at(Vector2(p.x, p.z), Vector2.UP, Marks.PAD), "Real rock clearance")
		check(pose.basis.x.dot(focus - p)>3.8, "Installed optics face inward")
	var far := focus + Vector3.RIGHT * 260.
	camp.update(0., far, focus)
	check(not g._batches[2].visible, "Low culls from camp camera, even if feet stay close")
	camp.resolution(2)
	check(g._batches[2].visible and not g._pending, "High restores distant tier with no resurvey")
	rocks.cuts_changed.emit()
	check(g._pending, "Geology change requests a fresh fit")
	camp.update(0., focus, focus)
	check(g._poses==placement, "A repeat fit is deterministic")
	check(f.retire(id), "Retire the service")
	camp.update(0., focus, focus)
	check(not g.pair_count() and not g._batches[0].visible, "Clear retired lane")
	yard.restore(saved)
	camp.update(0., focus, focus)
	check(camp.road_guides==g and g._poses==placement, "Restored road reuses batches and original positions")


func _run() -> void:
	_features()
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain, 0)
	yard.setup(terrain, rocks, true, true)
	var camp := Camp.new()
	root.add_child(camp)
	camp.setup(yard, 0)
	_commission(camp)
	camp.free()
	rocks.free()
	await process_frame
	print("Roadside layout and commissioning. Checks ", checks, "  errors ", failures)
	quit(int(failures != 0))
