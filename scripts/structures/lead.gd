class_name PowerLead
extends MeshInstance3D
## A physical lead between two installation contacts. Metered power and
## switching live in StationPower. The mesh never changes the circuit.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Region := preload("res://scripts/world/region.gd")
const Route := preload("res://scripts/structures/power_route.gd")
const Fitting := preload("res://scripts/structures/power_fitting.gd")
const COAT := preload("res://shaders/cable.gdshader")
const RADIUS := .047
const ORANGE := Color("e86b25")
const RIB := Color("28313a")
const BRASS := Color("d99961")
const BAND := Color("d9dbd5")
# Distance along jacket, relative diameter, material station.
const COLLAR := [Vector3(.157,.972,0),Vector3(.163,1.107,0),Vector3(.178,1.124,0),
	Vector3(.18,1.123,2),Vector3(.187,1.123,2),Vector3(.191,1.096,0),Vector3(.206,1.098,0),
	Vector3(.209,1.143,1),Vector3(.244,1.143,1),Vector3(.247,1.092,0),Vector3(.265,1.091,0),
	Vector3(.273,.972,0)]
const SINGLE := Vector2i(0, 1)
const SIDES := [8,10,12,16]
enum { OPEN, COLD, LIVE }


class Connection:
	var a: Transform3D
	var b: Transform3D
	var high: bool
	var edge_a := Vector3.ZERO
	var edge_b := Vector3.ZERO
	var left := SINGLE
	var right := SINGLE
	var extra := false
	var tap_depth := 0.


	func _init(src: Transform3D, dst: Transform3D, trunk: bool) -> void:
		a = src
		b = dst
		high = trunk


var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var finish := PackedVector2Array()
var indices := PackedInt32Array()
var tangent := Vector3.RIGHT
var count := 12
var cable_length := 0.
var jacket_radius := RADIUS
var coat := ShaderMaterial.new()
var contact_a: Vector3
var contact_b: Vector3
var socket_a := Fitting.new()
var socket_b := Fitting.new()
var buried := PackedInt32Array()
var ground_run := PackedVector3Array()
var ground_start := 0
var sweep := PackedVector3Array()
var _seated := PackedVector3Array()
var _survey_revision := -1
var circuit := -1
var rover: Node3D
var _mount := Transform3D.IDENTITY


static func terminal(machine: Node3D, kind: String, toward: Vector3, trunk:=false) -> Transform3D:
	var point: Vector3
	var up := machine.global_basis.y
	var nose := -machine.global_basis.z
	if trunk and kind=="pylon":
		var right:=machine.to_local(toward).x>=0.
		var tip:Vector3=machine.socket("FeederRight" if right else "FeederLeft")
		return Transform3D(Basis.looking_at(machine.global_basis.x*(1. if right else -1.),up),tip)
	match kind:
		"hearth":
			var side := machine.to_local(toward).x>=0.
			point=machine.find_child("HabServiceStarboard" if side else "HabServicePort",true,false).global_position
			nose=machine.global_basis.x*(1. if side else -1.)
		"crew_wing","workshop":
			var side := machine.to_local(toward).x>=0.
			point=machine.at("ServiceR" if side else "ServiceL")
			nose=machine.global_basis.x*(1. if side else -1.)
		_:
			point=machine.socket("PowerPort")
			if kind in ["digger","press","smelter","assembler","dispatch"]: nose=-nose
			if kind=="junction": nose=machine.global_basis.x
	return Transform3D(Basis.looking_at(nose,up),point)



static func layout(leads: Dictionary, units: Dictionary, rigs: Dictionary) -> Dictionary:
	# Each actual socket has its own ordered, one-dimensional branch rail.
	# Sort by bearing, then stable wire ID. Generation and breaker changes
	# never move a plug or alter its place on the rail.
	var fans := {}
	var plan := {}
	for wire: Dictionary in leads.values():
		if wire.mode == "internal": continue
		var a: Dictionary = units[wire.a]
		var b: Dictionary = units[wire.b]
		var high: bool = wire.mode == "trunk"
		var src := terminal(rigs[a.id], a.kind, b.position, high)
		var dst := terminal(rigs[b.id], b.kind, a.position, high)
		var connection := Connection.new(src, dst, high)
		connection.edge_a = _footprint(a,src)
		connection.edge_b = _footprint(b,dst)
		plan[wire.id] = connection
		_add_branch(fans, src, dst.origin, wire.id, "left")
		_add_branch(fans, dst, src.origin, wire.id, "right")
	for row: Array in fans.values():
		if row.size() <= 1: continue
		row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.angle == b.angle: return a.id < b.id
			return a.angle < b.angle)
		for i in row.size():
			var side: Dictionary = row[i]
			plan[side.id][side.end] = Vector2i(i, row.size())
	return plan


static func _footprint(unit: Dictionary, port: Transform3D) -> Vector3:
	# Left, right and rear of the equipment in this plug's frame. S13
	# only has an intake cabinet and opening legs here. Don't wrap a
	# service wire around the entire 48 m suspended track.
	if unit.kind == "overpass": return Vector3(-1.087, 3.205, 3.34)
	var size: Vector2 = Catalog.CARDS[unit.kind].size * .5
	var center := Catalog.footprint_center(unit.kind,unit.position,unit.yaw)
	var local := port.affine_inverse() * center
	var axes := port.basis.transposed() * Basis(Vector3.UP,unit.yaw)
	var half := axes.x.abs() * size.x + axes.z.abs() * size.y
	return Vector3(local.x - half.x, local.x + half.x, local.z + half.z)


static func _add_branch(fans: Dictionary, port: Transform3D, toward: Vector3, id: int, key: String) -> void:
	var p := port.origin
	if not fans.has(p): fans[p] = []
	var delta := port.basis.transposed() * (toward - p)
	fans[p].append({"id":id,"end":key,"angle":atan2(delta.x, -delta.z)})


func fits(spec: Connection, region: Region) -> bool:
	if socket_a.fan != spec.left or socket_b.fan != spec.right or socket_a.high != spec.high: return false
	if socket_a.port != spec.a or socket_b.port != spec.b: return false
	if region.revision != _survey_revision:
		# A new foundation can change the ground under an older lead.
		# Keep all distant reaches whose relief is still current.
		for p: Vector3 in ground_run:
			if absf(region.height(p.x,p.z) + jacket_radius - .005 - p.y) > .009: return false
		_survey_revision = region.revision
	return true


func make(a: Transform3D, b: Transform3D, region: Region, detail := 2, vehicle: Node3D = null,
		traffic = null, high := false) -> void:
	rover = vehicle
	if rover and get_parent() and get_parent().has_method("bind_reel"):
		_mount = rover.global_transform.affine_inverse() * a
		if get_parent().bind_reel(self): return
	install(Connection.new(a,b,high),region,detail,traffic)
	lay(sweep)


func pickup() -> Transform3D:
	return rover.global_transform * _mount


func remount(source: Transform3D, target: Transform3D, unit: Dictionary, occupied: int,
		region: Region, quality: int, traffic, tap_depth := 0.) -> void:
	# Expand the existing rail at just one end. This leaves every permanent
	# contact seated. A virtual empty slot opposite keeps the old centre.
	var side := target.affine_inverse() * source.origin
	var spec := Connection.new(source,target,false)
	spec.edge_b = _footprint(unit,target)
	if occupied:
		spec.right = Vector2i(occupied + 1 if side.x >= 0. else 0, occupied + 2)
		spec.extra = true
		spec.tap_depth = tap_depth
	install(spec,region,quality,traffic)


## Prepare both real bearings and the unloaded sweep. CableBed resolves
## support between neighbouring jackets before the final surface is built.
func install(spec: Connection, region: Region, detail: int, traffic) -> void:
	var high := spec.high
	name = "Kestrel service lead" if rover else "DC trunk" if high else "Field lead"
	buried.clear()
	contact_a = spec.a.origin
	contact_b = spec.b.origin
	position = contact_a
	_survey_revision = region.revision
	coat.shader = COAT
	material_override = coat
	set_circuit(true, false)
	count = SIDES[clampi(detail,0,3)]
	jacket_radius = RADIUS * (Fitting.HV_SCALE if high else 1.)
	if not socket_a.get_parent():
		add_child(socket_a)
		add_child(socket_b)
	var jumper := 0.
	if not high and not rover and spec.left == SINGLE and spec.right == SINGLE:
		jumper = Route.jumper_scale(spec.a,spec.b)
	socket_a.place(spec.a, contact_b, spec.left, high, position, coat, detail, false, jumper)
	socket_b.place(spec.b, contact_a, spec.right, high, position, coat, detail, spec.extra, maxf(jumper,spec.tap_depth))
	# Keep vertices near a local origin for stable normals on the far ridge.
	var route := Route.new(region, jacket_radius)
	if jumper > 0.:
		ground_run.clear()
		ground_start = 0
		sweep = route.jumper(socket_a,socket_b)
		set_detail(detail)
		return
	var tail := route.drop(socket_b, socket_a.mouth.origin)
	var head := route.service(socket_a, rover, tail[-1]) if rover else route.drop(socket_a, socket_b.mouth.origin)
	ground_run = route.connect_ground(head, tail, socket_a, socket_b, spec.edge_a, spec.edge_b)
	var path := PackedVector3Array(head)
	path.resize(path.size() - 1)
	ground_start = path.size()
	for i in ground_run.size():
		var p := ground_run[i]
		if traffic:
			var depth := cover(traffic,p)
			if depth > 0.:
				p.y -= depth
				buried.append(i)
		path.append(p)
	for i in range(tail.size() - 2, -1, -1): path.append(tail[i])
	sweep = path
	set_detail(detail)


func lay(path: PackedVector3Array, force := false) -> void:
	if not force and path == _seated: return
	_seated = path
	_tube(path)
	if not ground_run.is_empty():
		_ferrule(path, false)
		_ferrule(path, true)
	_core(socket_a)
	_core(socket_b)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = finish
	arrays[Mesh.ARRAY_INDEX] = indices
	var armour := ArrayMesh.new()
	armour.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = armour
	vertices.clear()
	normals.clear()
	colors.clear()
	uv.clear()
	finish.clear()
	indices.clear()
	visibility_range_end = 220. + .6 * cable_length
	visibility_range_end_margin = 12.


func set_detail(quality: int) -> void:
	var n: int = SIDES[clampi(quality,0,3)]
	if n != count:
		count = n
		if not _seated.is_empty(): lay(_seated, true)
	socket_a.set_detail(quality)
	socket_b.set_detail(quality)
	lod_bias = .9 + .29 * clampi(quality, 0, 3)


func set_circuit(conducts: bool, supplied: bool) -> void:
	var mode := OPEN if not conducts else LIVE if supplied else COLD
	if circuit == mode: return
	circuit = mode
	coat.set_shader_parameter("circuit", circuit)


static func cover(traffic, p: Vector3) -> float:
	if traffic.blocks.is_empty(): return 0.
	var dot := Vector2(p.x,p.z)
	if traffic.touch(dot, Vector2.RIGHT, Vector2(.24,.24)): return .26
	if traffic.touch(dot, Vector2.RIGHT, Vector2(.68,.68)): return .13
	return 0.


func requires_trench(traffic) -> bool:
	if traffic.blocks.is_empty(): return false
	for p: Vector3 in ground_run:
		if cover(traffic,p) > 0.: return true
	return false


func _tube(points: PackedVector3Array) -> void:
	var distance := 0.
	tangent = socket_a.mouth.basis.x
	var tint := ORANGE.srgb_to_linear()
	var finish_code := Vector2(.139, 5.541 * .125)
	for i in points.size():
		var here := points[i]
		var axis: Vector3
		if i == 0:
			axis = -socket_a.mouth.basis.z
		elif i == points.size()-1:
			axis = socket_b.mouth.basis.z
		else:
			axis = (points[i-1].direction_to(here) + here.direction_to(points[i+1])).normalized()
			if axis.length_squared() < .1: axis = points[i-1].direction_to(here)
		if i > 0:
			var step := points[i-1].distance_to(here)
			if step < .00015: continue
			distance += step
		if axis.length_squared() > .1:
			_ring(here-position, axis, jacket_radius, tint, finish_code, distance, i>0)
	cable_length = distance
	for end: Fitting in [socket_a, socket_b]:
		cable_length += end.port.origin.distance_to(end.axis.origin) + end.axis.origin.distance_to(end.mouth.origin)


func _ferrule(path: PackedVector3Array, rear: bool) -> void:
	# An ivory witness ring and locking bands immediately behind each boot.
	# Sample along the curve so the cuff follows short and steep service runs.
	var scale_factor := socket_a.size
	var i := path.size()-1 if rear else 0
	var direction := -1 if rear else 1
	var s := 0.
	tangent = socket_b.mouth.basis.x if rear else socket_a.mouth.basis.x
	var prev := path[i]
	var tint := RIB.srgb_to_linear()
	for j in COLLAR.size():
		var step: Vector3 = COLLAR[j]
		var at := step.x * scale_factor
		while i+direction >= 0 and i+direction < path.size():
			var length := prev.distance_to(path[i+direction])
			if s + length > at: break
			s += length
			i += direction
			prev = path[i]
		if i+direction < 0 or i+direction >= path.size(): return
		var next := path[i+direction]
		var axis := prev.direction_to(next)
		var here := prev + axis*(at-s)
		var t := (at-s)/maxf(.00001,prev.distance_to(next))
		var before := i-direction
		var after := i+direction*2
		var a := path[before].direction_to(next) if before>=0 and before<path.size() else axis
		var b := prev.direction_to(path[after]) if after>=0 and after<path.size() else axis
		axis = a.lerp(b, t).normalized()
		if step.z > 1.5: tint = BRASS.srgb_to_linear()
		elif step.z > .5: tint = BAND.srgb_to_linear()
		else: tint = RIB.srgb_to_linear()
		_ring(here-position, axis, step.y*jacket_radius, tint, Vector2(.4,.558), step.x, j>0)


func _spindle(a: Vector3, b: Vector3, r: float, tint: Color) -> void:
	var axis := a.direction_to(b)
	tangent = Vector3.UP
	var pigment := tint.srgb_to_linear()
	_ring(a-position, axis, r, pigment, Vector2(.33,.068), 0., false)
	_ring(b-position, axis, r, pigment, Vector2(.33,.068), a.distance_to(b), true)


func _core(end: Fitting) -> void:
	# A solid low-detail core remains when the detailed clamps have culled.
	var k := end.size
	var stem := end.axis.origin
	var front := -end.axis.basis.z
	var arm := stem - front * .048 * k * end.depth
	if end.fan.x == (end.fan.y >> 1):
		var hub := end.port.origin
		_spindle(hub - front * .009, hub + front * end.depth * (Fitting.TOWER if end.high else Fitting.AXIAL), .056*k, BRASS)
	if end.link_sign:
		_spindle(arm + end.axis.basis.x * end.link_sign * Fitting.PITCH * k, arm, .036*k, RIB)
	_spindle(arm, stem, .055*k, BAND)
	var collar := stem.lerp(end.mouth.origin, .142 / Fitting.THROW)
	_spindle(stem, collar, .059*k, RIB)
	_spindle(collar, end.mouth.origin + end.mouth.basis.z * .003, .046*k, ORANGE)


func _ring(center: Vector3, axis: Vector3, radius: float, tint: Color,
		channel: Vector2, s: float, stitch: bool) -> void:
	var v := axis.cross(tangent)
	if v.length_squared() < .0001: v = axis.cross(Vector3.UP)
	if v.length_squared() < .0001: v = axis.cross(Vector3.LEFT)
	v = v.normalized()
	tangent = v.cross(axis).normalized()
	var first := vertices.size()
	for j in count + 1:
		var fraction := float(j) / count
		var angle := TAU * fraction
		var normal := tangent * cos(angle) + v * sin(angle)
		vertices.append(center + radius * normal)
		normals.append(normal)
		colors.append(tint)
		uv.append(Vector2(fraction, s))
		finish.append(channel)
		if stitch and j < count:
			var a := first - count - 1 + j
			var b := a + count + 1
			indices.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))
