extends RefCounted
## Horizontal road geometry in X/Z. Turns are tangent circular arcs. A depot
## needs a straight side berth so the tray can extend without a 180° pivot.

const Tracks := preload("res://scripts/routes/tracks.gd")
const Clearance := preload("res://scripts/routes/clearance.gd")
const Art := preload("res://scripts/vehicles/hauler_art.gd")
const RADIUS := Art.MIN_TURN + 0.3
const EDIT_RADIUS := 12.0
const MAX_SHIFT := 8.0
const SPACING := 0.92

var path := PackedVector2Array()
var corrections := 0
var issue := {}
var _clearance: Clearance
const PORTAL_STRAIGHT := 10.65


func controls(trip: PackedVector2Array, a: Vector2, b: Vector2, tolerance := 1.35) -> PackedVector2Array:
	# Allow a little driving past a stop and attaching a newly built depot to
	# an old survey, without preserving park manoeuvres as tiny hairpin turns.
	var cut_a := minf(42.0, 5.0 + 1.5 * a.distance_to(trip[0]))
	var cut_b := minf(42.0, 5.0 + 1.5 * b.distance_to(trip[-1]))
	var i := 0
	var j := trip.size() - 1
	while i < j and a.distance_to(trip[i]) < cut_a:
		i += 1
	while j > i and b.distance_to(trip[j]) < cut_b:
		j -= 1
	var line := PackedVector2Array([a])
	if j > i:
		line.append_array(trip.slice(i, j + 1))
	line.append(b)
	line = Tracks.simplify(line, tolerance)
	# Sampling on either side of a corner can leave two pins metres apart.
	# Merge that pair before rating the radius. Never rewrite player edits.
	var k := 1
	while k + 2 < line.size():
		if line[k].distance_to(line[k + 1]) < 7.2:
			line[k] = line[k].lerp(line[k + 1], 0.5)
			line.remove_at(k + 1)
		else:
			k += 1
	# A long straight should still offer a handle to move on the map.
	var handles := PackedVector2Array([line[0]])
	for step in range(1, line.size()):
		_join(handles, line[step], 115.0)
	return handles


static func _join(line: PackedVector2Array, target: Vector2, spacing: float) -> void:
	var start := line[-1]
	var steps := ceili(start.distance_to(target) / spacing)
	for i in range(1, steps + 1):
		line.append(start.lerp(target, float(i) / steps))


func _reject(code: String, message: String, at: Vector2, id := 0) -> bool:
	issue = {"code": code, "message": message, "at": at, "id": id}
	return false


func _berth(line: PackedVector2Array) -> PackedVector2Array:
	var start := line[0]
	var depot := _clearance.depot(start)
	if depot == null:
		return line
	var forward := depot.back if depot.portal else depot.right
	var straight := PORTAL_STRAIGHT if depot.portal else 0.
	# Find a tangent compatible with the adjoining surveyed leg. Keep the
	# first useful waypoint, skipping only the yard manoeuvres close to it.
	for i in range(1, line.size()):
		var target := line[i] - start
		var axis := forward if forward.dot(target) >= 0.0 else -forward
		if absf(axis.angle_to(target)) < 0.01 and i == 1 and (not depot.portal or target.length() > straight):
			return line
		var d := 1.25 + straight
		while d < minf(37.0 + straight, target.length() * (0.82 if depot.portal else 0.60)):
			var next := target - axis * d
			var turn := absf(axis.angle_to(next))
			var take := RADIUS * tan(turn * 0.5)
			if d >= take + 0.85 + straight and next.length() > take + 0.85:
				var result := PackedVector2Array([start, start + axis * d])
				result.append_array(line.slice(i))
				return result
			d += 0.5
		if target.length() >= 54.0 + straight:
			break
	_reject("apron", "Widen the approach along the loading face.", start, depot.id)
	return PackedVector2Array()


func build(line: PackedVector2Array, clearance: Clearance, fix_buildings: bool) -> bool:
	_clearance = clearance
	line = _berth(line)
	if not issue.is_empty():
		return false
	line.reverse()
	line = _berth(line)
	if not issue.is_empty():
		return false
	line.reverse()
	if not _round(line):
		return false
	return _sweep(fix_buildings)


func _round(line: PackedVector2Array) -> bool:
	var cuts := PackedFloat32Array()
	var angles := PackedFloat32Array()
	var n := line.size()
	cuts.resize(n)
	angles.resize(n)
	for i in range(1, n - 1):
		var turn := (line[i] - line[i - 1]).angle_to(line[i + 1] - line[i])
		if absf(turn) > 2.74:
			return _reject("turn", "Remove the U-turn or drive a wider loop.", line[i])
		if absf(turn) > 0.001:
			angles[i] = turn
			cuts[i] = RADIUS * tan(absf(turn) * 0.5)
	var spare := PackedFloat32Array()
	var head := _clearance.depot(line[0])
	var tail := _clearance.depot(line[-1])
	for i in n - 1:
		var room := line[i].distance_to(line[i + 1]) - cuts[i] - cuts[i + 1]
		# Never widen a corner by taking its tangent inside an exchange.
		if i == 0 and head and head.portal: room -= PORTAL_STRAIGHT
		if i == n - 2 and tail and tail.portal: room -= PORTAL_STRAIGHT
		if room < -0.01:
			var at := i if cuts[i] > cuts[i + 1] else i + 1
			return _reject("turn", "Widen this bend to a 17 m radius.", line[at])
		spare.append(room)
	path.append(line[0])
	for i in range(1, n - 1):
		var angle := angles[i]
		if angle == 0.0:
			_join(path, line[i], SPACING)
			continue
		# Extend the radius on gentle bends when the adjoining legs permit it.
		var half := absf(angle) * 0.5
		var ideal := clampf(2.0 / (1.0 / cos(half) - 1.0), RADIUS, 95.0)
		var take := minf(ideal * tan(half), cuts[i] + 0.45 * minf(spare[i - 1], spare[i]))
		var radius := take / tan(half)
		var tangent := (line[i] - line[i - 1]).normalized()
		var entry := line[i] - tangent * take
		_join(path, entry, SPACING)
		var offset := Vector2(-tangent.y, tangent.x) * signf(angle) * radius
		var center := entry + offset
		var steps := ceili(radius * absf(angle) / SPACING)
		for k in range(1, steps + 1):
			path.append(center - offset.rotated(angle * k / steps))
	_join(path, line[-1], SPACING)
	# Equalise the spacing so a tiny last bit of an arc cannot produce bogus
	# curvature or velocity at the next metre sample.
	path = _resample(path)
	return true


static func _resample(points: PackedVector2Array) -> PackedVector2Array:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	var count := maxi(2, ceili(total / SPACING))
	var line := PackedVector2Array([points[0]])
	var j := 1
	var before := 0.0
	for i in range(1, count):
		var distance := total * i / count
		var step := points[j - 1].distance_to(points[j])
		while before + step < distance and j < points.size() - 1:
			before += step
			j += 1
			step = points[j - 1].distance_to(points[j])
		line.append(points[j - 1].lerp(points[j], (distance - before) / maxf(step, 0.0001)))
	line.append(points[-1])
	return line


static func direction(line: PackedVector2Array, i: int) -> Vector2:
	var before := maxi(0, i - 1)
	var after := mini(line.size() - 1, i + 1)
	return (line[after] - line[before]).normalized()


static func curvature(line: PackedVector2Array, i: int) -> float:
	if i < 1 or i + 1 >= line.size():
		return 0.0
	var a := line[i] - line[i - 1]
	var b := line[i + 1] - line[i]
	return a.angle_to(b) * 2.0 / maxf(0.01, a.length() + b.length())


func _sweep(fix_buildings: bool) -> bool:
	var i := 0
	while i < path.size():
		var at := path[i]
		var dir := direction(path, i)
		var parking := i == 0 or i + 1 == path.size()
		var box := _clearance.hit(at, dir, parking)
		if box == null:
			i += 1
			continue
		if not parking and (box.rock or fix_buildings) and corrections < 128 and _nudge(i, box):
			corrections += 1
			continue
		if box.rock:
			return _reject("rock", "Shift the stop clear of this rock." if parking else
				"Move the line around this boulder.", box.center)
		var reason:=" blocks the loading apron." if parking else " crosses this route."
		return _reject("building", box.label+reason, at, box.id)
	# Offsets can widen individual intervals. Sweep the final line again if so.
	if corrections > 0:
		path = _resample(path)
		for j in path.size():
			var obstacle := _clearance.hit(path[j], direction(path, j), j == 0 or j + 1 == path.size())
			if obstacle != null:
				return _reject("rock" if obstacle.rock else "building",
					obstacle.label+" needs more clearance.", obstacle.center if obstacle.rock else path[j], obstacle.id)
	return true


func _nudge(i: int, box: Clearance.Box) -> bool:
	# Shift in the local cross-track direction. Smooth the offset back to zero
	# at both ends. Never displace a depot or shift the full length of a leg.
	var dir := direction(path, i)
	var side := Vector2(-dir.y, dir.x)
	var across := (box.center - path[i]).dot(side)
	var along := (box.center - path[i]).dot(dir)
	var center := clampi(i + roundi(along / SPACING), 0, path.size() - 1)
	var reach := Clearance.HALF_WIDTH + box.reach(side) + 0.68
	var sign_side := -1.0 if across >= 0.0 else 1.0
	for extra: float in [0.0, 0.85, 1.8, 3.0, 4.5, 6.0]:
		for sign_shift: float in [sign_side, -sign_side]:
			var shift := across + sign_shift * (reach + extra)
			if absf(shift) > MAX_SHIFT:
				continue
			for scale: float in [1.0, 1.38, 1.9]:
				if _try_shift(box, side, center, shift, scale):
					return true
	return false


func _try_shift(box: Clearance.Box, side: Vector2, center: int, shift: float, scale: float) -> bool:
	var rise := sqrt(104.0 * absf(shift)) + 2.0 + box.half.length()
	var width := ceili(rise * scale / SPACING)
	var left := maxi(0, center - width)
	var right := mini(path.size() - 1, center + width)
	var need := sqrt(absf(shift) * 85.0) / SPACING
	if minf(center - left, right - center) < need:
		return false
	var trial := path.duplicate()
	for j in range(left + 1, right):
		var fraction := absf(j - center) / (center - left if j < center else right - center)
		trial[j] += side * shift * 0.5 * (1.0 + cos(PI * fraction))
	for j in range(left, right + 1):
		if absf(curvature(trial, j)) > 1.0 / (Art.MIN_TURN - 0.35):
			return false
		var hit := _clearance.hit(trial[j], direction(trial, j), j == 0 or j + 1 == path.size())
		if hit != null and (hit == box or j <= center):
			return false
	path = trial
	return true
