extends RefCounted
## Physical Kestrel passages. Never join two journeys across a recovery or teleport.
## The route editor receives a copy. Moving a waypoint never modifies this log.

const STEP := 2.0
const MAX_GAP := 32.0
const KEEP := 16384
const PRUNE := 1024
const CAPTURE := 30.0
const TOLERANCE := 1.1

var dots := PackedVector2Array()
var saw_a := false
var saw_b := false
var _cuts := PackedInt32Array()
var _gap := false
var _selected := -1
var _anchor := Vector2.ZERO


func record(p: Vector2) -> void:
	if not p.is_finite():
		_gap = true
		return
	if not dots.is_empty():
		var gap := p.distance_squared_to(dots[-1])
		if _gap or gap > MAX_GAP * MAX_GAP:
			_cuts.append(dots.size())
		elif gap < STEP * STEP:
			return
	_gap = false
	dots.append(p)
	if dots.size() >= KEEP + PRUNE:
		dots = dots.slice(PRUNE)
		var cuts := PackedInt32Array()
		for i in _cuts:
			if i > PRUNE:
				cuts.append(i - PRUNE)
		_cuts = cuts
		if _selected >= 0:
			_selected = maxi(0, _selected - PRUNE)


func break_trace() -> void:
	_gap = true


func select_start(at: Vector2) -> void:
	_anchor = at
	_selected = maxi(0, dots.size() - (0 if _gap else 1))


func clear_start() -> void:
	_selected = -1


func armed(at: Vector2) -> bool:
	return _selected >= 0 and _anchor.distance_to(at) <= CAPTURE


func paths() -> Array[PackedVector2Array]:
	var trails:Array[PackedVector2Array]=[]
	var first:=0
	for cut:int in _cuts:
		if cut-first>=2: trails.append(dots.slice(first,cut))
		first=cut
	if dots.size()-first>=2: trails.append(dots.slice(first))
	return trails


static func pack(points: PackedVector2Array) -> Array:
	var data := []
	data.resize(2 * points.size())
	for i in points.size():
		data[2 * i] = points[i].x
		data[2 * i + 1] = points[i].y
	return data


static func unpack(data: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	if data.size() % 2 or data.size() > 2 * (KEEP + PRUNE):
		return points
	for i in range(0, data.size(), 2):
		if typeof(data[i]) not in [TYPE_FLOAT, TYPE_INT] or typeof(data[i + 1]) not in [TYPE_FLOAT, TYPE_INT]:
			return PackedVector2Array()
		var p := Vector2(data[i], data[i + 1])
		if not p.is_finite():
			return PackedVector2Array()
		points.append(p)
	return points


func snapshot() -> Dictionary:
	return {"xz": pack(dots), "cuts": Array(_cuts), "gap": _gap, "selected": _selected,
		"anchor": [_anchor.x, _anchor.y]}


func restore(data: Dictionary) -> void:
	dots = unpack(data.get("xz", []))
	_cuts.clear()
	_gap = data.get("gap", false)
	_selected = clampi(int(data.get("selected", -1)), -1, dots.size())
	var anchor := unpack(data.get("anchor", []))
	_anchor = Vector2.ZERO if anchor.is_empty() else anchor[0]
	var cuts := PackedInt32Array(data.get("cuts", []))
	cuts.sort()
	var j := 0
	for i in range(1, dots.size()):
		while j < cuts.size() and cuts[j] < i:
			j += 1
		if (j < cuts.size() and cuts[j] == i) or dots[i - 1].distance_to(dots[i]) > MAX_GAP:
			_cuts.append(i)


func between(a: Vector2, b: Vector2) -> PackedVector2Array:
	# Group each visit to an apron. Keep its closest sample, and the newest
	# complete trip. A later partial trip must not erase a successful delivery.
	var capture := minf(CAPTURE, a.distance_to(b) * 0.34)
	var selected := armed(a)
	var window := Vector2i(-1, -1)
	var last_end := -1
	var here := -1
	var there := -1
	var closest := INF
	var new_visit := true
	var completing := false
	var cut := 0
	saw_a = false
	saw_b = false
	for i in dots.size():
		if cut < _cuts.size() and _cuts[cut] == i:
			cut += 1
			last_end = -1
			here = -1
			there = -1
			new_visit = true
		if selected and i < _selected:
			continue
		var p := dots[i]
		var da := p.distance_squared_to(a)
		var db := p.distance_squared_to(b)
		var dist := minf(da, db)
		if dist > capture * capture:
			new_visit = true
			continue
		var end := 0 if da < db else 1
		saw_a = saw_a or end == 0
		saw_b = saw_b or end == 1
		if new_visit or end != last_end:
			completing = last_end >= 0 and end != last_end
			there = here
			last_end = end
			new_visit = false
			closest = INF
		if dist >= closest:
			continue
		here = i
		closest = dist
		if completing:
			if end == 1:
				window = Vector2i(there, here)
			elif not selected:
				window = Vector2i(here, there)
	if window.x < 0:
		return PackedVector2Array()
	var trip := dots.slice(mini(window.x, window.y), maxi(window.x, window.y) + 1)
	if window.x > window.y:
		trip.reverse()
	return trip


static func simplify(points: PackedVector2Array, tolerance := TOLERANCE) -> PackedVector2Array:
	# Iterative Ramer–Douglas–Peucker. Distance to a segment catches U-turns
	# extending past the chord endpoints. Iteration avoids script recursion limits.
	if points.size() < 3:
		return points.duplicate()
	var keep := PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[-1] = 1
	var stack: Array[Vector2i] = [Vector2i(0, points.size() - 1)]
	while not stack.is_empty():
		var span: Vector2i = stack.pop_back()
		var best := tolerance * tolerance
		var at := -1
		for i in range(span.x + 1, span.y):
			var q := Geometry2D.get_closest_point_to_segment(points[i], points[span.x], points[span.y])
			var d := q.distance_squared_to(points[i])
			if d > best:
				best = d
				at = i
		if at > 0:
			keep[at] = 1
			stack.append(Vector2i(span.x, at))
			stack.append(Vector2i(at, span.y))
	var result := PackedVector2Array()
	for i in points.size():
		if keep[i]:
			result.append(points[i])
	return result
