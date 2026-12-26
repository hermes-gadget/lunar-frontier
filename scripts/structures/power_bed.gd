extends RefCounted
## Crossing protection for loose surface leads. A newer run can lie over
## an existing jacket. Where an end is already rising, retain that order.
const Lead := preload("res://scripts/structures/lead.gd")
const MARGIN := .014


class Run:
	var id: int
	var wire: Lead
	var path: PackedVector3Array
	var lift := PackedFloat32Array()
	var protected := PackedByteArray()


	func _init(index: int, item: Lead) -> void:
		id = index
		wire = item
		path = item.sweep
		lift.resize(path.size())
		# Parallel travel beside a long road can cover thousands of rings.
		# Protect both adjacent segments once, then query in constant time.
		if not item.buried.is_empty():
			protected.resize(path.size())
			for i in item.buried:
				protected[item.ground_start + i - 1] = 1
				protected[item.ground_start + i] = 1


	func clear(j: int) -> bool:
		return protected.is_empty() or protected[j] == 0


	func landing(q: Vector3) -> float:
		var ground := wire.ground_run
		return minf(.45, minf(q.distance_to(ground[0]), q.distance_to(ground[-1])))


	func support(j: int) -> float:
		# Include the height already needed for lower crossings. Taking the
		# larger sample also supports a lead which hits the edge of a pile.
		return maxf(lift[j], lift[j+1])


	func mark(j: int, h: float) -> void:
		# Lay the jacket over its support with a soft landing to either side.
		# Keep both conductor mouths and every road crossing unchanged.
		var reach := .46 + maxf(0., h - .12) * 1.73
		for direction: int in [-1, 1]:
			var i := j if direction < 0 else j + 1
			var travel := 0.
			while travel < reach and i > 1 and i < path.size()-2 and clear(i):
				lift[i] = maxf(lift[i], h * (1. - smoothstep(.066, reach, travel)))
				travel += path[i].distance_to(path[i+direction])
				i += direction


	func place() -> void:
		var points := path.duplicate()
		for i in path.size():
			if lift[i] > 0.: points[i].y += lift[i]
		wire.lay(points)


class Segment:
	var run: Run
	var i: int


	func _init(r: Run, j: int) -> void:
		run = r
		i = j


static func _cross(current: Run, j: int, previous: Segment, order: Dictionary) -> void:
	var prior := previous.run
	var i := previous.i
	var a := current.path
	var b := prior.path
	var radius := current.wire.jacket_radius + prior.wire.jacket_radius + MARGIN
	var closest := Geometry3D.get_closest_points_between_segments(a[j], a[j+1], b[i], b[i+1])
	var delta := closest[0] - closest[1]
	if delta.length_squared() >= radius*radius: return
	# Nearby segment pairs at one crossing share the same over/under choice.
	if not order.has(prior.id):
		var leg := current.landing(closest[0]) - prior.landing(closest[1])
		# Near a vertical descent, lift the descending cable. Raising the
		# flat pass instead would thread it through the upright jacket.
		order[prior.id] = leg < 0. if absf(leg) > .13 else delta.y >= -.016
	var upper: bool = current.id < 0 or order[prior.id]
	var height := sqrt(maxf(0., radius*radius - delta.x*delta.x - delta.z*delta.z))
	if upper: current.mark(j, prior.support(i) + height - delta.y)
	else: prior.mark(i, current.support(j) + height + delta.y)


static func _test(run: Run, grid: Dictionary, fixed: bool) -> void:
	if run.wire.ground_run.is_empty(): return
	var order := {}
	var margin := run.wire.jacket_radius + MARGIN
	var points := run.path
	for i in range(1, points.size() - 2):
		if not run.clear(i): continue
		var a := points[i]
		var b := points[i+1]
		var segment := Segment.new(run,i) if fixed else null
		var lo := (a.min(b) - Vector3.ONE * margin).floor()
		var hi := (a.max(b) + Vector3.ONE * margin).floor()
		for x in range(int(lo.x), int(hi.x) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var cell := Vector2i(x,z)
				if not grid.has(cell):
					if not fixed:continue
					grid[cell] = []
				var pile: Array = grid[cell]
				for prior: Segment in pile:
					if prior.run != run: _cross(run, i, prior, order)
				if fixed: pile.append(segment)


static func plug(grid: Dictionary, reel: Lead) -> void:
	# The reel is temporary. Its removal must never move an installed lead.
	var run := Run.new(-1,reel)
	_test(run,grid,false)
	run.place()


static func seat(wires: Dictionary) -> Dictionary:
	# Small 1 m buckets keep this local even across a 1.4 km transmission run.
	var grid := {}
	var runs: Array[Run] = []
	var ids := wires.keys()
	ids.sort()
	for id: int in ids:
		var run := Run.new(id,wires[id])
		runs.append(run)
		_test(run,grid,true)
	for run in runs:
		run.place()
		run.path = run.wire._seated
		run.lift.fill(0.)
	return grid
