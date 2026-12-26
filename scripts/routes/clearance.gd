extends RefCounted
## Survey the collision population even when the player is kilometres away.
## Broad phase bins index all overlapping vehicle positions, including rocks
## spawned outside their parent sector. Decorative gravel has no collision.

const TILE := 32
const VEHICLE_RADIUS := 5.25
const HALF_WIDTH := 2.36
const HALF_LENGTH := 3.86
const APRON := 5.8
const JACK_WIDTH := 2.90

class Box:
	var center: Vector2
	var right: Vector2
	var back: Vector2
	var half: Vector2
	var portal := false
	var rock := false
	var label := ""
	var key:=Vector3i.MAX
	var summit:=Vector3.ZERO
	var id := 0
	var sample := -1

	func overlaps(at: Vector2, direction: Vector2, width: float, length: float) -> bool:
		var side := Vector2(-direction.y, direction.x)
		var u := absf(side.dot(right))
		var v := absf(side.dot(back))
		var d := center - at
		# Separating axes of the vehicle and the fixed oriented footprint.
		return absf(d.dot(side)) < width + half.x * u + half.y * v \
			and absf(d.dot(direction)) < length + half.y * u + half.x * v \
			and absf(d.dot(right)) < half.x + width * u + length * v \
			and absf(d.dot(back)) < half.y + length * u + width * v

	func reach(axis: Vector2) -> float:
		return absf(axis.dot(right)) * half.x + absf(axis.dot(back)) * half.y


var _geology
var _loaded := {}
var _ready := {}
var _rocks := {}
var _buildings := {}
var _anchors: Array[Box] = []
var _shapes: Array[PackedVector3Array] = []


func setup(geology) -> void:
	if is_instance_valid(_geology) and _geology.is_connected("cuts_changed",_reset_rocks):
		_geology.disconnect("cuts_changed",_reset_rocks)
	_geology = geology
	if _geology!=null and _geology.has_signal("cuts_changed"):
		_geology.connect("cuts_changed",_reset_rocks)
	_shapes.clear()
	_reset_rocks()
	if _geology != null:
		for hull: ConvexPolygonShape3D in _geology.hulls:
			_shapes.append(hull.points)


func _reset_rocks() -> void:
	_loaded.clear()
	_ready.clear()
	_rocks.clear()


func cache_full() -> bool:
	return _loaded.size() > 2400


func buildings(obstacles: Array) -> void:
	_buildings.clear()
	_anchors.clear()
	if cache_full():
		_reset_rocks()
	for item: Dictionary in obstacles:
		var p: Vector3 = item.position
		var yaw: float = item.get("yaw", 0.0)
		var box := Box.new()
		box.id = item.get("id", 0)
		box.label = item.get("label",item.get("reason",""))
		if box.id > 0:
			if box.label.is_empty():box.label="Structure"
			box.label+=" / %02d"%box.id
		elif box.label.is_empty():box.label="Reserved ground"
		box.half = item.size * 0.5
		box.center = Vector2(p.x, p.z)
		box.right = Vector2(cos(yaw), -sin(yaw))
		box.back = Vector2(-box.right.y, box.right.x)
		if item.get("portal", false):
			# A04 anchors are supplied at the chassis datum. Two jambs,
			# supplied separately, bound the open lane.
			box.portal = true
			_anchors.append(box)
			continue
		if item.get("berth", true):
			_anchors.append(box)
		_insert(box, _buildings)


func depot(at: Vector2) -> Box:
	for box in _anchors:
		var p := box.center if box.portal else box.center - box.back * APRON
		if p.distance_squared_to(at) < 0.04:
			return box
	return null


static func _insert(box: Box, bins: Dictionary) -> void:
	var extent := Vector2.ONE * (box.half.length() + VEHICLE_RADIUS)
	var lo := Vector2i(((box.center - extent) / TILE).floor())
	var hi := Vector2i(((box.center + extent) / TILE).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var k := Vector2i(x, z)
			if not bins.has(k):
				bins[k] = []
			bins[k].append(box)


func _sector(k: Vector2i) -> void:
	if _loaded.has(k):
		return
	_loaded[k] = true
	for item: Array in _geology._population(k):
		var pose: Transform3D = item[0]
		var box := Box.new()
		box.rock = true
		box.label = "Boulder"
		if item.size()>3:box.key=item[3]
		box.summit=pose.origin
		box.right = Vector2(pose.basis.x.x, pose.basis.x.z).normalized()
		box.back = Vector2(-box.right.y, box.right.x)
		# Project actual collision vertices, including tilt and asymmetric chips.
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for local in _shapes[item[1]]:
			var p := pose.basis * local
			if pose.origin.y+p.y>box.summit.y:box.summit=pose.origin+p
			var xz := Vector2(p.x, p.z)
			var v := Vector2(xz.dot(box.right), xz.dot(box.back))
			low = low.min(v)
			high = high.max(v)
		var mid := (low + high) * 0.5
		box.center = Vector2(pose.origin.x, pose.origin.z) + box.right * mid.x + box.back * mid.y
		box.half = (high - low) * 0.5
		_insert(box, _rocks)


func _populate(key:Vector2i) -> void:
	if _ready.has(key) or _geology==null:return
	for i in range(-1, 2):
		for j in range(-1, 2):
			_sector(key + Vector2i(i, j))
	_ready[key] = true


func inspect(window:Rect2) -> Array[Box]:
	# Return the identical oriented footprints the width check uses. A
	# boundary rock or a long conveyor can be indexed by several sectors.
	var found: Array[Box] = []
	var seen:={}
	var lo:=Vector2i((window.position/TILE).floor())
	var hi:=Vector2i((window.end/TILE).floor())
	var extent:=window.size*.5
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,y)
			_populate(key)
			for source:Dictionary in [_buildings,_rocks]:
				for box:Box in source.get(key,[]):
					if seen.has(box):continue
					seen[box]=true
					if box.overlaps(window.get_center(),Vector2.DOWN,extent.x,extent.y):
						found.append(box)
	return found


func hit(at: Vector2, direction: Vector2, parking := false) -> Box:
	# Samples are at most 1 m apart. Sweep half a step in each direction,
	# reserving 21 cm laterally for the corner swing and steering tolerance.
	var width := JACK_WIDTH if parking else HALF_WIDTH
	var length := HALF_LENGTH + (0.0 if parking else 0.51)
	var key := Vector2i((at / TILE).floor())
	for box: Box in _buildings.get(key, []):
		if box.overlaps(at, direction, width, length):
			return box
	if _geology == null:
		return null
	_populate(key)
	for box: Box in _rocks.get(key, []):
		if box.overlaps(at, direction, width, length):
			return box
	return null


func rock_at(at: Vector2, direction: Vector2, half: Vector2) -> Box:
	if _geology==null: return null
	# Use every overlapped sector for long habitat modules on a boundary.
	var extent := Vector2.ONE*half.length()
	var lo := Vector2i(((at-extent)/TILE).floor())
	var hi := Vector2i(((at+extent)/TILE).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var key := Vector2i(x,y)
			_populate(key)
			for box: Box in _rocks.get(key,[]):
				if box.overlaps(at,direction,half.x,half.y): return box
	return null
