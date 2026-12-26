extends RefCounted
## S13 powered rack. The stock dictionary owns each pallet. The queue records
## its order and arc distance along the steel, including during a blackout.
const Catalog := preload("res://scripts/sim/catalog.gd")
const END := 24.0
const ROAD := 5.8
const BED := 1.05
const CROWN := 5.722
const SLOPE := 0.292
const AXLE := 0.482
const DRUM := 0.238
const GAP := 2.25
const LEAD := 0.12
# Distances surveyed in art/overpass/route.py. The two easements on each
# ramp are parabolas. Their arc length includes the rise, even on the tips.
const TRANSITION := 2.028068467338023
const RAMP := 18.640777622742377
const LENGTH := 2.0 * RAMP + 12.0
const EXIT := LENGTH - LEAD


static func initialise(u: Dictionary) -> void:
	u.cars = []
	u.accepting = true
	u.exit_s = EXIT


static func speed(u: Dictionary) -> float:
	return 2.45 + 0.50 * (clampi(u.level, 1, 3) - 1)


static func admit(u: Dictionary, item: String) -> void:
	u.cars.append({"item":item, "s":LEAD})
	u.accepting = false


static func ready(u: Dictionary, item: String) -> bool:
	return not u.cars.is_empty() and u.cars[0].s >= EXIT and u.cars[0].item == item


static func release(u: Dictionary) -> void:
	u.cars.pop_front()
	u.exit_s = EXIT - GAP


static func inlet_limit(u: Dictionary, length: float) -> float:
	# A stalled car can occupy either side of a socket. Its follower
	# must stop one pitch away, even when owned by a different track.
	if u.cars.is_empty():
		return length
	return length - maxf(0.0, GAP + LEAD - u.cars[-1].s)


static func outlet(u: Dictionary, line: Dictionary) -> void:
	if line.cars.is_empty():
		return
	u.exit_s = EXIT - maxf(0.0, GAP - line.cars[-1].s)
	if u.exit_s < EXIT and _can_drive(u.cars, EXIT) and not _can_drive(u.cars, u.exit_s):
		# A waiting conveyor keeps its guidance lamps on.
		if u.enabled and not u.fault and u.deploy <= 0.0:
			u.draw = maxf(0.06, u.draw - 0.34)


static func _can_drive(cars: Array, limit: float) -> bool:
	for car: Dictionary in cars:
		if car.s < limit - 0.000001:
			return true
		limit = car.s - GAP
	return false


static func demand(u: Dictionary) -> float:
	u.exit_s = EXIT
	return 0.40 if _can_drive(u.cars, EXIT) else 0.06


static func advance(u: Dictionary, dt: float) -> void:
	u.accepting = false
	u.running = false
	if not u.powered or not u.enabled or u.fault or u.deploy > 0.0:
		return
	var cars: Array = u.cars
	var limit: float = u.exit_s
	var distance := speed(u) * dt
	var delta := 0.0
	for car: Dictionary in cars:
		var here: float = car.s
		car.s = minf(limit, here + distance)
		delta = maxf(delta, car.s - here)
		limit = car.s - GAP
	if delta > 0.0:
		u.shaft = fposmod(u.shaft + delta, TAU * DRUM)
	u.accepting = cars.size() < Catalog.CARDS.overpass.capacity and limit >= LEAD
	u.running = _can_drive(cars, u.exit_s)
	u.duty = "moving" if u.running else ("waiting" if cars.is_empty() else "blocked")


static func valid(u: Dictionary) -> bool:
	if not u.get("cars") is Array or not u.get("accepting") is bool or not u.get("stock") is Dictionary:
		return false
	if u.has("exit_s") and (not u.exit_s is float or not is_finite(u.exit_s)
			or u.exit_s < EXIT - GAP or u.exit_s > EXIT):
		return false
	if u.cars.size() > Catalog.CARDS.overpass.capacity:
		return false
	var stock := {}
	var limit := EXIT
	for car in u.cars:
		if not car is Dictionary or not car.get("item") is String or not Catalog.CARGO.has(car.item):
			return false
		if not car.get("s") is float or not is_finite(car.s) or car.s < LEAD or car.s > limit + 0.000001:
			return false
		stock[car.item] = stock.get(car.item, 0) + 1
		limit = car.s - GAP
	return stock == u.stock


static func jambs(u: Dictionary) -> Array:
	# The yard and other rail links keep the entire pad clear. The Tern
	# sweep sees only the two approaches, leaving 11.60 m between piers.
	var sides := []
	var axis := Vector3.RIGHT.rotated(Vector3.UP, u.yaw)
	for side: float in [-1.0, 1.0]:
		sides.append({"id":u.get("id", 0), "position":u.position + axis * side * (END + ROAD) * 0.5,
			"yaw":u.yaw, "size":Vector2(END - ROAD, 4.0), "berth":false})
	sides[0].passage = Transform3D(Basis(Vector3.UP, u.yaw), u.position).inverse()
	return sides


static func blocked(road: Dictionary, i: int, passage: Transform3D) -> bool:
	# The usual flat sweep already guards the ramp piers. Here project the
	# upper corners of H8 using its fitted wheel plane on a bank or crest.
	var foot: Vector3 = passage * road.points[i]
	if absf(foot.z) > 9.0 or absf(foot.x) > 13.0:
		return false
	var frame: Basis = passage.basis * road.bases[i]
	var stop: bool = i == 0 or i == road.points.size() - 1
	var centre := foot + frame.y * 2.02
	var half := frame.x.abs() * (2.9 if stop else 2.15) + frame.y.abs() * 2.02
	half += frame.z.abs() * (3.86 if stop else 4.37)
	if absf(centre.z) > half.z + 1.75 or absf(centre.x) > half.x + ROAD:
		return false
	return stop or centre.y + half.y > 4.8 or absf(centre.x) + half.x > ROAD


static func height(x: float) -> float:
	var q := clampf(END - absf(x), 0.0, 18.0)
	if q < 2.0:
		return BED + 0.073 * q * q
	if q < 16.0:
		return BED + SLOPE * (q - 1.0)
	return CROWN - 0.073 * (18.0 - q) * (18.0 - q)


static func _transition_x(m: float) -> float:
	# Invert the first 2 m by Newton iteration. The far end is its mirror.
	var q := m
	for step in 2:
		var f := 0.146 * q
		var ds := sqrt(1.0 + f * f)
		q -= (0.5 * (q * ds + asinh(f) / 0.146) - m) / ds
	return q


static func coordinate(s: float) -> float:
	var m := minf(s, LENGTH - s)
	var x := m - END
	if m >= RAMP:
		x = m - RAMP - 6.0
	elif m > RAMP - TRANSITION:
		x = -6.0 - _transition_x(RAMP - m)
	elif m > TRANSITION:
		x = -22.0 + (m - TRANSITION) / sqrt(1.0 + SLOPE * SLOPE)
	elif m > 0.0:
		x = _transition_x(m) - END
	return x if s <= LENGTH * 0.5 else -x


static func pose(s: float) -> Transform3D:
	var x := coordinate(s)
	var dx := AXLE
	var tangent := 0.0
	for step in 2:
		tangent = (height(x + dx) - height(x - dx)) / (2.0 * dx)
		dx = AXLE / sqrt(1.0 + tangent * tangent)
	var y := 0.5 * (height(x + dx) + height(x - dx))
	var frame := Basis.looking_at(Vector3(1.0, tangent, 0.0), Vector3.UP)
	return Transform3D(frame, Vector3(x, y, 0) - frame.y * BED)
