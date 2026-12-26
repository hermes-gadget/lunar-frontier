extends SceneTree
## Imported assets and live polar grading, no in-game data or saved state.

const Footing := preload("res://scripts/structures/footing.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Region := preload("res://scripts/world/region.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")

var _tests := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_check")


func verify(ok: bool, message: String) -> void:
	_tests += 1
	if not ok:
		_failures += 1
		if _failures <= 12:
			push_error(message)


func evaluate(kind: String, contact: Footing, expected: int) -> int:
	verify(contact.mesh != null, "No contour for " + kind)
	if contact.mesh == null:
		return 0
	verify(contact.mesh.get_surface_count() == 1, "Multiple surfaces on " + kind)
	var arrays := contact.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var shape: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := indices.size() / 3
	var bury := 0
	var rim := 0
	var chips := 0
	# The original support budgets excluded the S13 and L01 grade taper.
	# Count the surveyed toe and the separate displaced banks independently.
	var bearings:=contact.bearing_triangles
	var banks:=count-bearings
	var budget:=0
	if Catalog.CARDS.has(kind):
		var span:Vector2=Catalog.CARDS[kind].size
		var steps:=2*(maxi(7,ceili(span.x/.21))+maxi(7,ceili(span.y/.21)))
		# Seven ribbon vertices per tap give 12 triangles per segment.
		# Allow another 12 on average for the scattered chips.
		budget=24*steps
	verify(bearings>0 and bearings<11000,"Bearing budget on "+kind)
	verify(banks>=0 and banks<=budget,"Grade taper budget on "+kind)
	if kind in ["launch","overpass"]:
		print("Survey ",kind,"  shoe ",bearings,"  earthworks ",banks," / ",budget)
		verify(banks>0,"Survey grade missing on "+kind)
	else:
		verify(count<11000,"Combined geometry budget on "+kind)
	verify(contact.transform == Transform3D.IDENTITY, "Local alignment on " + kind)
	for i in points.size():
		verify(points[i].is_finite() and absf(points[i].y) <= 0.075, "Contour offset on " + kind)
		verify(normals[i].is_normalized() and normals[i].y > 0.0, "Normal on " + kind)
		verify(shape[i].y >= 1.99 and shape[i].y <= 3.01, "Surface mask on " + kind)
		verify(shape[i].x > 0.0 and shape[i].x <= 1.3, "Luminance on " + kind)
		verify(uv[i].x >= 0.0 and uv[i].x <= 1.0, "Unsupported vertex on " + kind)
		if points[i].y < -0.01 and uv[i].x > 0.99:
			bury += 1
		if points[i].y > 0.006 and uv[i].x > 0.6:
			rim += 1
		if shape[i].y > 2.95:
			chips += 1
	verify(bury >= 8 * expected and rim >= 8 * expected, "Missing lip on " + kind)
	verify(chips >= 15, "No displaced fragments on " + kind)
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		verify((c - a).cross(b - a).y > 0.0, "Reversed facet on " + kind)
	return count


func seam_points(surface: ArrayMesh, side: int) -> PackedFloat32Array:
	var points: PackedVector3Array = surface.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var edge := {}
	for p in points:
		if p.y < 0.0:
			continue
		if (side == 0 and p.z == 0.0) or (side == 2 and p.z == 1.0):
			edge[p.x] = true
		elif (side == 1 and p.x == 1.0) or (side == 3 and p.x == 0.0):
			edge[p.z] = true
	var result := PackedFloat32Array(edge.keys())
	result.sort()
	return result


func check_edges() -> void:
	var dense := Terrain._make_grid(64)
	for pitch: int in [24, 32]:
		var coarse := Terrain._make_grid(pitch)
		for mask in range(1, 16):
			var surface := Terrain._join_edges(pitch, mask)
			var arrays := surface.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var area := 0.0
			var skirt := 0
			for i in range(0, indices.size(), 3):
				var a := points[indices[i]]
				var b := points[indices[i + 1]]
				var c := points[indices[i + 2]]
				var n := (c - a).cross(b - a)
				if minf(a.y, minf(b.y, c.y)) < 0.0:
					verify(n.y == 0.0 and n.length() > 0.0, "Bad terrain skirt")
					skirt += 1
				else:
					verify(n.y > 0.0, "Folded seam triangle")
					area += n.y * 0.5
			verify(absf(area - 1.0) < 0.00001, "Seam does not cover a tile")
			var edges := 0
			for side in 4:
				var other := dense if mask & (1 << side) else coarse
				var wanted := seam_points(other, (side + 2) % 4)
				var actual := seam_points(surface, side)
				verify(wanted.size() == actual.size(), "Mismatched seam count")
				for i in mini(wanted.size(), actual.size()):
					verify(absf(wanted[i] - actual[i]) < 0.0000001, "Mismatched seam point")
				edges += wanted.size() - 1
			verify(skirt == edges * 2, "Missing edge skirt")


func triangle_height(field: Region, point: Vector2, divisions: int) -> float:
	var step := 64.0 / divisions
	var base := (point / step).floor() * step
	var f := (point - base) / step
	if f.x + f.y > 1.0:
		base += Vector2.ONE * step
		step = -step
		f = Vector2.ONE - f
	return ((1.0 - f.x - f.y) * field.height(base.x, base.y)
			+ f.x * field.height(base.x + step, base.y)
			+ f.y * field.height(base.x, base.y + step))


func exchange(terrain: Terrain, field: Region) -> void:
	# Low's original 24 divisions can cover the southwest apron corner
	# by almost 70 mm on this legal placement. Regression site in PolarRegion.
	var pos := Vector3(-24.27, 0.24, -11.39)
	var u := {"kind":"dispatch", "position":pos, "yaw":-0.2}
	var toe := Vector2(pos.x, pos.z) + Vector2(-4.4806, 5.952).rotated(-u.yaw)
	field.grade([{"center":pos, "size":Vector2(9.0,12.0), "yaw":u.yaw}])
	terrain.change_quality(0)
	terrain.follow(pos, pos)
	var original := triangle_height(field, toe, 24) - pos.y
	var detail := Footing.make(u, field, 0) as Footing
	detail.position = pos
	detail.rotation.y = u.yaw
	root.add_child(detail)
	var tile: ArrayMesh = terrain._chunks[Vector3i(-64, 64, -64)].mesh
	var n := seam_points(tile, 0).size() - 1
	var after := triangle_height(field, toe, n) - pos.y
	verify(original > 0.05 and n == 64 and absf(after) < 0.005, "A04 buried on Low")
	print("A04 Low corner, coarse to installed  ", original * 1000.0, " to ", after * 1000.0, " mm")
	detail.free()


func lifecycle(terrain: Terrain, field: Region) -> void:
	# Put one depot on a four-tile junction, then share and release its
	# terrain reservation across rebuilds, quality switches and streaming.
	var pos := field.ground(Vector2(-64.17, -63.42))
	var plan := {"kind":"depot", "position":pos, "yaw":0.713}
	var key := Vector3i(-64, 64, -64)
	field.grade([{"center":pos, "size":Vector2(5.0, 4.0), "yaw":plan.yaw}])
	var rev := field.revision
	terrain.change_quality(0)
	terrain.follow(pos, pos)
	verify(terrain._chunks[key].mesh == terrain._grid, "Unoccupied detail tile")
	var depot := Node3D.new()
	depot.transform = Transform3D(Basis(Vector3.UP, plan.yaw), pos)
	root.add_child(depot)
	var first := Footing.make(plan, field, 0) as Footing
	var second := Footing.make(plan, field, 0) as Footing
	depot.add_child(first)
	verify(terrain._beds.size() == 4, "Cross-tile footprint")
	for tile in terrain._beds:
		verify(terrain._chunks[tile].mesh == terrain._detail, "Coarse occupied tile")
	var east := key + Vector3i(64, 0, 0)
	var outer: ArrayMesh = terrain._chunks[east].mesh
	verify(seam_points(outer, 3).size() == 65, "Missing dense edge")
	verify(seam_points(outer, 1).size() == 25, "Extra dense edge")
	depot.add_child(second)
	first.free()
	verify(terrain._beds.get(key) == 1, "Shared tile lost its detail")
	var away := pos + Vector3(1650.0, 0.0, 1380.0)
	terrain.follow(away, away)
	verify(not terrain._chunks.has(key) and terrain._beds.has(key), "Stream-out registration")
	terrain.follow(pos, pos)
	verify(terrain._chunks[key].mesh == terrain._detail, "Stream-in lost detail")
	for q in [1, 3, 0, 2, 1]:
		terrain.change_quality(q)
		second.set_quality(q)
		terrain.follow(pos, pos)
		verify(terrain._chunks[key].mesh == terrain._detail, "Quality lost detail")
		verify(seam_points(terrain._chunks[east].mesh, 3).size() == 65, "Quality broke seam")
	verify(field.revision == rev, "Presentation changed the height field")
	depot.remove_child(second)
	verify(terrain._beds.is_empty(), "Dismantled site still registered")
	verify(terrain._chunks[key].mesh == terrain._grid, "Stale high resolution tile")
	verify(terrain._chunks[east].mesh == terrain._grid, "Stale seam tile")
	depot.add_child(second)
	verify(terrain._beds.get(key) == 1, "Rebuild did not restore detail")
	depot.free()
	verify(terrain._beds.is_empty(), "Freed node leaked its reservation")


func moving_contact(field:Region) -> void:
	var terrain:=Terrain.new()
	terrain.setup(field,0,true)
	root.add_child(terrain)
	var grade:=Rect2(-35.,-37.,4.,4.)
	# The workshop and camera may occupy the same square. Moving away
	# releases just the camera's detail, including its neighbour seams.
	for quality in [0,1,2,3,0]:
		terrain.change_quality(quality)
		var home:=Vector3i(-64,64,-64)
		var first:=Vector3(-33.,1.,-35.)
		var far:=Vector3(65.,1.,-35.)
		terrain.follow(first,first)
		verify(terrain._chunks[home].mesh==terrain._detail,"Standing on the exact grade")
		terrain.reserve_grade(grade,1)
		terrain.follow(far,far)
		verify(terrain._chunks[home].mesh==terrain._detail,"Preserve independent foundation")
		terrain.reserve_grade(grade,-1)
		verify(terrain._beds.is_empty(),"No artificial grading record")
		if quality<2:verify(terrain._chunks[home].mesh!=terrain._detail,"Release distant grade")
		for k in 36:
			var p:=Vector2(65.-k*9.,-35.+cos(k*.19)*52.)
			var at:=field.ground(p)
			terrain.follow(at,at)
			var dense:=0
			for i in 16:
				var toe:=p+Vector2.from_angle(i*TAU/16.)*29.99
				var key:=Vector3i(floori(toe.x/64.)*64,64,floori(toe.y/64.)*64)
				verify(terrain._chunks[key].mesh==terrain._detail,"Nearby triangle lost contact resolution")
			if quality>=2:continue
			for key:Vector3i in terrain._chunks:
				if key.y!=64:continue
				var mesh:ArrayMesh=terrain._chunks[key].mesh
				if mesh==terrain._detail:dense+=1
				verify(mesh==terrain._mesh_for(key),"Stale contact seam")
			verify(dense<=9,"Keep the occupied mesh local")
	terrain.free()


func _check() -> void:
	check_edges()
	var survey: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Footing.CONTACTS))
	var field := Region.new()
	if not field.read():
		quit(1)
		return
	var center := field.ground(Vector2(-13.1, -16.5))
	var unit := {"kind":"depot", "position":center, "yaw":0.462}
	var null_ground := Footing.make(unit, field, 1) as Footing
	verify(null_ground.mesh == null, "Headless planner built a render surface")
	null_ground.free()
	var terrain := Terrain.new()
	terrain.setup(field, 2)
	root.add_child(terrain)
	var samples := 0
	var maximum := 0
	var total := 0
	var construction := 0
	var n := 0
	for kind: String in survey.profiles:
		unit.kind = kind
		unit.yaw = n * 0.73
		n += 1
		if Catalog.CARDS.has(kind):
			var card: Dictionary = Catalog.CARDS[kind]
			field.grade([{"center":Catalog.footprint_center(kind, center, unit.yaw),
					"size":card.size, "yaw":unit.yaw}])
		var before := Time.get_ticks_usec()
		var instance := Footing.make(unit, field, 2) as Footing
		construction += Time.get_ticks_usec() - before
		verify(instance.material_override == terrain.material, "Separate terrain material")
		var count := evaluate(kind, instance, survey.profiles[kind].size())
		total += count
		maximum = maxi(count, maximum)
		var original := instance.mesh
		var second := Footing.make(unit, field, 0) as Footing
		verify(instance.mesh.surface_get_arrays(0) == second.mesh.surface_get_arrays(0),
				"Changed after reconstruction " + kind)
		for q in [0, 2, 3, 1, 0]:
			instance.set_quality(q)
			verify(instance.mesh == original, "Quality change rebuilt the mesh")
			verify(instance.visibility_range_end == Footing.DISTANCE[q], "Culling distance")
		instance.free()
		second.free()
		samples += 1
	var unknown := Footing.make({"kind":"unknown"}, field, 1) as Footing
	verify(unknown.mesh == null, "Unexpected geometry for missing footprint")
	unknown.free()
	lifecycle(terrain, field)
	exchange(terrain, field)
	field.restore_terrain()
	terrain.free()
	moving_contact(field)
	print(samples, " installations  ", total, " triangles combined  ", maximum, " peak")
	print("Construction on this host  ", construction / 1000.0, " ms combined")
	if _failures == 0:
		print("Contact checks passed ", _tests)
	quit(1 if _failures else 0)
