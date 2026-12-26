extends RefCounted
## End sweeps are made in world space. The long traverse always follows
## the region, including the protected crossings shared with Tern.
const Fitting := preload("res://scripts/structures/power_fitting.gd")
const Region := preload("res://scripts/world/region.gd")
var field: Region
var radius: float


func _init(region: Region, r: float) -> void:
	field = region
	radius = r


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0., v.z)


func _height(p: Vector3) -> float:
	return field.height(p.x, p.z) + radius - .005


func _ground(p: Vector3) -> Vector3:
	p.y = _height(p)
	return p


func _arc(points: Array[Vector3], a: Vector3, b: Vector3, c: Vector3, count: int,
		on_ground := false) -> void:
	var start := points[-1]
	for i in range(1, count + 1):
		var p := start.bezier_interpolate(a, b, c, float(i) / count)
		var level := _height(p)
		p.y = level if on_ground else maxf(p.y, level)
		points.append(p)


static func jumper_scale(a: Transform3D, b: Transform3D) -> float:
	# Facing panels with too little room for two separate boots and ground
	# bends use a short suspended jumper. Only the axial packing changes.
	var span := b.origin - a.origin
	if span.length_squared() > 1.4*1.4 or a.basis.z.dot(b.basis.z) > -.965: return 0.
	var clear := minf(-a.basis.z.dot(span), b.basis.z.dot(span))
	if clear < .14 or clear < .81 * span.length(): return 0.
	return minf(1., clear * .386 / (Fitting.AXIAL + Fitting.THROW))


func jumper(a: Fitting, b: Fitting) -> PackedVector3Array:
	var p := a.mouth.origin
	var q := b.mouth.origin
	var handle := p.distance_to(q) * .315
	var path: Array[Vector3] = [p]
	_arc(path, p - a.mouth.basis.z*handle, q - b.mouth.basis.z*handle, q, 14)
	for i in range(1,14):
		var t := float(i) / 14.
		var sag := 4.*t*(1.-t)
		path[i].y -= minf(.09, handle*handle*1.6) * sag*sag
	return PackedVector3Array(path)


func drop(end: Fitting, target: Vector3) -> Array[Vector3]:
	var start := end.mouth.origin
	var forward := -end.axis.basis.z
	var tangent := -end.mouth.basis.z
	var right := end.axis.basis.x
	var delta := _flat(target - start)
	var length := delta.length()
	var toward := delta.normalized()
	var slot := end.fan.x - .5 * (end.fan.y - 1)
	var side := clampf(slot, -1.5, 1.5)
	var points: Array[Vector3] = [start]
	var turn := toward
	if toward.dot(forward) < -.14:
		turn = right if end.lateral >= 0. else -right
	if end.high:
		# Sweep outboard, fall under the strain boot, then turn along the ground.
		# The descent of each adjacent trunk stays to its own side of the rail.
		var down := _ground(start + forward * .88 + right * (side * .46 + tangent.dot(right) * .57))
		var elbow := down + Vector3.UP * .98
		_arc(points, start + tangent * .984, elbow + Vector3.UP * 2.03, elbow, 22)
		var reach := minf(.85, length * .19)
		var run := _ground(down + turn * reach)
		_arc(points, down + Vector3.UP * .34, down + turn * (reach * .32), run, 10)
		return points
	# Facing equipment can be barely an arm's length apart. Shorten both
	# horizontal handles before bending, retaining the tangent at the gland.
	var forward_run := clampf(length * .213, .127, .495)
	# Separate adjacent rear and transverse runs before either one touches
	# down. A sharp change in depth at a 90 degree bearing made the inner
	# branch turn through its neighbour at the edge of the cabinet.
	var lateral := 1. - smoothstep(.34, .93, toward.dot(forward))
	forward_run += minf(length * .089, .216) * _lane(end, turn.dot(right)) * lateral
	var out := minf(.371, .181 * length)
	var shift := side * minf(.277, length * .13)
	var bend := _ground(start + forward * forward_run + right * shift)
	var foot := _ground(bend + turn * out)
	var h := maxf(.02, start.y - foot.y)
	var pull := minf(.36, minf(.43 * h, .93 * forward_run))
	_arc(points, start + tangent * pull, bend, foot, 17)
	return points


func service(end: Fitting, truck: Node3D, finish: Vector3) -> Array[Vector3]:
	# Pay out behind the tow bar and outside the bogie on a frontward run.
	var goal := truck.to_local(finish)
	if goal.z > 3.8: return drop(end, finish)
	var side := 1. if goal.x >= 0. else -1.
	var first := end.mouth.origin
	var points: Array[Vector3] = [first]
	var loop := _ground(truck.to_global(Vector3(2.62 * side, .07, 3.18)))
	var exit := loop.direction_to(finish)
	if goal.z < 0. and absf(goal.x) < 2.3: exit = -truck.global_basis.z
	if exit.dot(-truck.global_basis.z) < -.2: exit = truck.global_basis.x * side
	_arc(points, first - end.mouth.basis.z * 1.95, loop - exit * 1.31, loop, 25)
	if goal.z < 0. and absf(goal.x) < 2.3:
		var around := _ground(truck.to_global(Vector3(2.63 * side, .06, -3.26)))
		_arc(points, loop + exit * 2.3, around - around.direction_to(finish) * 1.1, around, 25, true)
	return points


static func _lane(end: Fitting, side: float) -> float:
	var index := end.fan.x if side < 0. else end.fan.y - 1 - end.fan.x
	return clampf(index, 0., 6.)


func _shoulder(points: Array[Vector3], end: Fitting, target: Vector3, edges: Vector3) -> Array[Vector3]:
	# Returns the two incoming samples and the continuous ground turns.
	# A rearward exit goes around the shoulder instead of through its host.
	var path: Array[Vector3] = [points[-2], points[-1]]
	if end.high or edges.is_zero_approx(): return path
	var local := end.port.affine_inverse()
	var to := local * target
	var start := local * points[-1]
	if to.z < .15 or to.z < .14*absf(to.x) or edges.z <= 0.: return path
	var side := signf((local * points[-1]).x - (local * points[-2]).x)
	if side == 0.: return path
	var wall := edges.y if side > 0. else -edges.x
	var lane := _lane(end, side)
	# Sweep concentric tracks around the widest descending strain relief
	# even on a shallow cabinet with its outlet close to the outside edge.
	var extreme := .5 * (end.fan.y - 1)
	var outer := .844 + extreme * Fitting.PITCH + minf(extreme, 1.5) * .277
	var width := maxf(side * start.x + .37, maxf(outer, wall + .283) + .222 * lane)
	var r := minf(.39 + .219 * lane, width - side * start.x)
	var x := side * width
	if width - side * start.x > 4.5: return path
	var u := end.port.basis.x * side
	var z := end.port.basis.z
	var entry := _ground(end.port * Vector3(x - side*r, 0., start.z))
	var reach := _flat(entry - path[-1]).length()
	if reach > .03:
		_arc(path, path[-1]+u*reach*.33, entry-u*reach*.33, entry, ceili(reach/.29), true)
	var corner := _ground(end.port * Vector3(x, 0., start.z + r))
	_arc(path,path[-1]+u*.552*r,corner-z*.552*r,corner,7,true)
	if to.x * side > width or to.z < edges.z - .14: return path
	var back := edges.z + .29 + lane*.22
	var shoulder := _ground(end.port * Vector3(x,0.,back-r))
	reach = _flat(shoulder - corner).length()
	if reach > .04:
		_arc(path,corner+z*reach*.33,shoulder-z*reach*.33,shoulder,ceili(reach/.32),true)
	var leave := _ground(end.port * Vector3(x - side*r,0.,back))
	_arc(path,path[-1]+z*.552*r,leave+u*.552*r,leave,7,true)
	return path


func connect_ground(head: Array[Vector3], tail: Array[Vector3], first: Fitting, last: Fitting,
		edge_a: Vector3, edge_b: Vector3) -> PackedVector3Array:
	var left := _shoulder(head, first, last.mouth.origin, edge_a)
	var right := _shoulder(tail, last, first.mouth.origin, edge_b)
	var run := PackedVector3Array()
	for i in range(1, left.size()-1): run.append(left[i])
	run.append_array(_between(left, right))
	for i in range(right.size()-2, 0, -1): run.append(right[i])
	return run


func _between(head: Array[Vector3], tail: Array[Vector3]) -> PackedVector3Array:
	var a := head[-1]
	var b := tail[-1]
	var first := _flat(a - head[-2]).normalized()
	var last := _flat(b - tail[-2]).normalized()
	var delta := _flat(b - a)
	var reach := delta.length()
	var path: Array[Vector3] = [a]
	if reach < .015: return PackedVector3Array([a, b])
	if reach < 3.4:
		var pull := reach * .315
		_arc(path, a + first * pull, b + last * pull, b, maxi(3, ceili(reach / .189)), true)
		return PackedVector3Array(path)
	var forward := delta / reach
	var side := forward.cross(Vector3.UP)
	# Isolate the small amount of paid-out slack from both strain reliefs.
	var margin := minf(1.88, reach * .28)
	var c := _ground(a + forward * margin)
	var d := _ground(b - forward * margin)
	_arc(path, a + first * margin * .475, c - forward * margin * .32, c, 9, true)
	var phase := fposmod(a.x * .47 + a.z * .33, TAU)
	var length := reach - 2. * margin
	var n := maxi(3, ceili(length / .45))
	for i in range(1, n):
		var t := float(i) / n
		var slack := .106 * sin(t * length * .88) + .048 * sin(t * length * 2. + phase)
		var p := c.lerp(d, t) + side * slack * smoothstep(0., .135, minf(t, 1. - t))
		path.append(_ground(p))
	path.append(d)
	_arc(path, d + forward * margin * .32, b + last * margin * .475, b, 9, true)
	return PackedVector3Array(path)
