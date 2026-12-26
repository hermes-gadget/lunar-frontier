extends RefCounted
## Derive passive landmarks from certified Tern profiles. Neither the survey
## history nor its saved evidence is modified. Distances are metres of road.
const PITCH := 75.
const TERMINAL := 14.
const SHOULDER := 3.95
const WINDOW := 10.
const FEATURES := 24.
const NUDGE := [0., -3., 3., -7., 7.]
const CROSSING := Vector2(6.7, 10.)
const PAD := Vector2(.56, .56)
const TILE := 32.

var _profiles := {}
var _nearby := {}


static func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func stations(road: Dictionary) -> PackedFloat32Array:
	# Find local changes of direction over a truck length on either side.
	# A steep but straight hillside needs a pair on the blind crest, not
	# dozens of stakes on the grade. Use the strongest nearby sample once.
	var result := PackedFloat32Array()
	var metres: PackedFloat32Array = road.metres
	var points: PackedVector3Array = road.points
	var length := metres[-1]
	if length < 2. * TERMINAL:
		return result
	var candidates: Array[Vector2] = []
	for s in range(int(TERMINAL), floori(length - TERMINAL) + 1, 3):
		var at := points[metres.bsearch(s)]
		var approach := points[metres.bsearch(s - WINDOW)].direction_to(at)
		var leave := at.direction_to(points[metres.bsearch(s + WINDOW)])
		var strength := absf(_xz(approach).cross(_xz(leave))) / .18
		if approach.y > 0. and leave.y < 0.:
			strength = maxf(strength, (approach.y - leave.y) / .075)
		if strength >= 1.:
			candidates.append(Vector2(s, strength))
	candidates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.y > b.y if a.y != b.y else a.x < b.x)
	var features := PackedFloat32Array()
	for candidate in candidates:
		var i := features.bsearch(candidate.x)
		if (i > 0 and candidate.x - features[i - 1] < FEATURES) or \
				(i < features.size() and features[i] - candidate.x < FEATURES):
			continue
		features.insert(i, candidate.x)
	# Fill between fixed landmarks at an even pitch. At a terminal the
	# first post is half a pitch out, well beyond the crane and stop line.
	features.append(length)
	var start := 0.
	for end: float in features:
		var first := start == 0.
		var last := end == length
		var gap := end - start
		var offset := (0. if first else .5) + (0. if last else .5)
		var count := maxi(1 if first and last else 0, roundi(gap / PITCH - offset))
		for i in count:
			result.append(start + gap * (i + (.5 if first else 1.)) / (count + offset))
		if not last:
			result.append(end)
		start = end
	return result


func _index(area: Dictionary) -> void:
	# Only pass nearby obstacles to the regular foundation clearance test.
	var centre := _xz(area.position)
	var half: Vector2 = area.size * .5
	var right := Vector2.RIGHT.rotated(-area.yaw).abs()
	var extent := right * half.x + Vector2(right.y, right.x) * half.y + Vector2.ONE
	var lo := Vector2i(((centre - extent) / TILE).floor())
	var hi := Vector2i(((centre + extent) / TILE).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var key := Vector2i(x, z)
			if not _nearby.has(key):
				_nearby[key] = []
			_nearby[key].append(area)


func _lead(a: Vector3, b: Vector3, width: float) -> void:
	var d := _xz(b - a)
	_index({"position":(a + b) * .5, "yaw":atan2(d.x, d.y),
		"size":Vector2(width, d.length() + 1.), "reason":"Lead"})


func _ground_lead(p: PackedVector3Array) -> void:
	# Keep the long straight reaches cheap. Subdivide only where the actual
	# shoulder sweep leaves this chord's 18 cm tolerance.
	var spans: Array[Vector2i] = [Vector2i(0, p.size() - 1)]
	while not spans.is_empty():
		var reach: Vector2i = spans.pop_back()
		var a := _xz(p[reach.x])
		var b := _xz(p[reach.y])
		var widest := .18 * .18
		var split := -1
		for i in range(reach.x + 1, reach.y):
			var q := _xz(p[i])
			var distance := q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, a, b))
			if distance > widest:
				widest = distance
				split = i
		if split >= 0:
			spans.append(Vector2i(split,reach.y))
			spans.append(Vector2i(reach.x,split))
		else:
			_lead(p[reach.x], p[reach.y], .6)


func _obstacles(yard, wires: Dictionary) -> void:
	_nearby.clear()
	for area: Dictionary in yard.obstacles():
		if yard.units.get(area.id, {}).get("kind") == "overpass":
			area = area.duplicate()
			area.size += Vector2(0., 12.)
		_index(area)
	for cache: Dictionary in yard.caches.values():
		_index({"position":cache.position + Vector3(.445, 0., .585), "yaw":0.,
			"size":Vector2(1.8, 2.4), "reason":"Stock"})
	for lead in wires.values():
		var p: PackedVector3Array = lead.ground_run
		if p.size() < 2:
			continue
		_ground_lead(p)
		# Reserve extra space for the boot and high-voltage drop loops.
		_lead(lead.contact_a, p[0], 1.6)
		_lead(p[-1], lead.contact_b, 1.6)


func _pair(yard, task: Dictionary, i: int, output: PackedVector3Array) -> bool:
	var center := _xz(task.road.points[i])
	var axis := _xz(task.road.bases[i].z).normalized()
	var side := Vector2(axis.y, -axis.x) * SHOULDER
	var traffic = yard.fleet.traffic
	if traffic.touch(center, axis, CROSSING, task.id):
		return false
	var a: Vector3 = yard.field.ground(center - side)
	var b: Vector3 = yard.field.ground(center + side)
	var yaw := atan2(axis.x, axis.y)
	for post: Vector3 in [a, b]:
		var p := _xz(post)
		# The self-test also protects the outside corner of a long truck
		# and the inside shoulder of a tight hairpin.
		if traffic.touch(p, axis, PAD):
			return false
		if absf(post.y - task.road.points[i].y) > 2. or yard.field.up(post.x, post.z, .4).y < .82:
			return false
		var bucket: Array = _nearby.get(Vector2i((p / TILE).floor()), [])
		if yard.survey.blocker(post, yaw, PAD * 2., bucket, 0.) != "":
			return false
	output.append(a)
	output.append(b)
	return true


func layout(yard, wires: Dictionary) -> PackedVector3Array:
	var output := PackedVector3Array()
	var next := {}
	if not yard.fleet.lines.is_empty():
		_obstacles(yard, wires)
	for task: Dictionary in yard.fleet.lines.values():
		if not task.road.ok:
			continue
		var cached: Dictionary = _profiles.get(task.id, {})
		if cached.is_empty() or cached.points != task.road.points:
			cached = {"points":task.road.points, "stations":stations(task.road)}
		next[task.id] = cached
		var metres: PackedFloat32Array = task.road.metres
		var last := -INF
		for target: float in cached.stations:
			for offset: float in NUDGE:
				var s := target + offset
				if s < TERMINAL or s > metres[-1] - TERMINAL:
					continue
				var i := metres.bsearch(s)
				if metres[i] > metres[-1] - TERMINAL or metres[i] - last < 16.:
					continue
				if _pair(yard, task, i, output):
					last = metres[i]
					break
	_profiles = next
	_nearby.clear()
	return output
