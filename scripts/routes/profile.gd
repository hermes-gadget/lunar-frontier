extends RefCounted
## Rate the fully laden Tern in both directions. Fit a support plane to the
## wheel tracks, then limit speed before applying acceleration/braking passes.

const Art := preload("res://scripts/vehicles/hauler_art.gd")
const Alignment := preload("res://scripts/routes/alignment.gd")
const Region := preload("res://scripts/world/region.gd")
const MAX_GRADE := 0.47
const MAX_BANK := 0.40
const APRON_GRADE := 0.18
const CRUISE := 10.4
const TRACTION := 1.12
const GRAVITY := 1.62
const CORNER := 0.83
const WHEELBASE := 2.61
const INNER_AXLE := 0.87
const SECOND_MOMENT := 4.0 * (WHEELBASE * WHEELBASE + INNER_AXLE * INNER_AXLE)


static func build(line: PackedVector2Array, field: Region) -> Dictionary:
	var n := line.size()
	var path := PackedVector3Array()
	var bases: Array[Basis] = []
	var speeds := PackedFloat32Array()
	var slopes := PackedFloat32Array()
	var metres := PackedFloat32Array()
	var steering := PackedFloat32Array()
	var clock := PackedFloat32Array()
	var grade_peak := 0.0
	var bank_peak := 0.0
	var distance := 0.0
	for i in n:
		var p := line[i]
		var f := Alignment.direction(line, i)
		var r := Vector2(-f.y, f.x)
		var h := 0.0
		var grade := 0.0
		var bank := 0.0
		for z: float in Art.AXLES:
			var axle := p - f * z
			var left := axle - r * Art.TRACK
			var right := axle + r * Art.TRACK
			var a := field.height(left.x, left.y)
			var b := field.height(right.x, right.y)
			h += a + b
			grade -= (a + b) * z
			bank += b - a
		h *= 0.125
		grade /= SECOND_MOMENT
		bank /= 8.0 * Art.TRACK
		grade_peak = maxf(grade_peak, absf(grade))
		bank_peak = maxf(bank_peak, absf(bank))
		var slope := Vector2(grade, bank).length()
		if (i == 0 or i + 1 == n) and slope > APRON_GRADE:
			return _fail("apron", "Move the stop to flatter ground.", p)
		if absf(grade) > MAX_GRADE or slope > 0.51:
			return _fail("grade", "Skirt this %.0f%% slope along the rim." % (100.0 * slope), p)
		if absf(bank) > MAX_BANK:
			return _fail("bank", "Cross the %.0f%% bank more directly." % (100.0 * absf(bank)), p)
		var point := Vector3(p.x, h, p.y)
		if i > 0:
			distance += point.distance_to(path[-1])
		var normal := -(f * grade + r * bank)
		var basis := Basis.looking_at(Vector3(f.x, grade, f.y), Vector3(normal.x, 1.0, normal.y))
		path.append(point)
		bases.append(basis)
		slopes.append(grade)
		metres.append(distance)
		var bend := Alignment.curvature(line, i)
		var limit := minf(CRUISE, sqrt(CORNER / maxf(0.0001, absf(bend))))
		limit *= 1.0 - minf(0.55, 1.02 * slope)
		speeds.append(limit)
		steering.append(clampf(bend * Art.MIN_TURN, -1.0, 1.0))
	# Keep the same travel time in either direction. At a crest use roughly
	# half of lunar gravity as allowable normal acceleration. Retain contact.
	speeds[0] = 0.0
	speeds[-1] = 0.0
	for i in range(1, n - 1):
		var before := maxi(0, i - 2)
		var after := mini(n - 1, i + 2)
		var rate := absf(slopes[after] - slopes[before]) / (metres[after] - metres[before])
		var crest := sqrt(0.5 * GRAVITY / maxf(0.0001, rate))
		speeds[i] = minf(speeds[i], crest)
	for i in range(1, n):
		speeds[i] = minf(speeds[i], _reachable(i - 1, i, metres, speeds, slopes))
	for i in range(n - 2, -1, -1):
		speeds[i] = minf(speeds[i], _reachable(i + 1, i, metres, speeds, slopes))
	var elapsed := 0.0
	clock.append(0.0)
	for i in range(1, n):
		elapsed += 2.0 * (metres[i] - metres[i - 1]) / (speeds[i] + speeds[i - 1])
		clock.append(elapsed)
	return {"ok": true, "distance": distance, "seconds": elapsed, "points": path,
		"bases": bases, "clock": clock, "metres": metres, "speeds": speeds,
		"steering": steering, "max_grade": grade_peak, "max_bank": bank_peak}


static func _fail(code: String, message: String, at: Vector2) -> Dictionary:
	return {"ok": false, "code": code, "message": message, "at": at}


static func _reachable(i: int, j: int, metres: PackedFloat32Array,
		speeds: PackedFloat32Array, slopes: PackedFloat32Array) -> float:
	var acceleration := TRACTION - GRAVITY * maxf(absf(slopes[i]), absf(slopes[j]))
	return sqrt(speeds[i] * speeds[i] + 2.0 * acceleration * absf(metres[j] - metres[i]))


static func sample(route: Dictionary, time_s: float, reverse: bool, field: Region) -> Dictionary:
	if not route.get("ok", false):
		return {}
	var clock: PackedFloat32Array = route.clock
	var s: PackedFloat32Array = route.speeds
	var at := clampf(time_s, 0.0, route.seconds)
	if reverse:
		at = route.seconds - at
	var j := clampi(clock.bsearch(at), 1, clock.size() - 1)
	var i := j - 1
	var t := clampf((at - clock[i]) / (clock[j] - clock[i]), 0.0, 1.0)
	if at >= route.seconds:
		t = 1.0
	# Constant acceleration inside the interval. Linear distance sampling
	# would move instantly through the first metre and snap at a stop.
	var u := t * (2.0 * s[i] + t * (s[j] - s[i])) / (s[i] + s[j])
	var pos: Vector3 = route.points[i].lerp(route.points[j], u)
	var basis: Basis = route.bases[i].slerp(route.bases[j], u)
	var pose := Transform3D(basis, pos)
	if field == null:
		return {"pose": pose}
	var travel := PackedFloat32Array()
	for axle: float in Art.AXLES:
		for sign_side: float in [-1.0, 1.0]:
			var foot := pose * Vector3(Art.TRACK * sign_side, 0.0, axle)
			var dy := (field.height(foot.x, foot.z) - foot.y) * basis.y.y
			travel.append(clampf(dy, -0.16, 0.069))
	return {"pose": pose, "travel": travel, "metres": lerpf(route.metres[i], route.metres[j], u),
		"speed_mps": lerpf(s[i], s[j], t) * (-1.0 if reverse else 1.0),
		"steering": lerpf(route.steering[i], route.steering[j], u)}
