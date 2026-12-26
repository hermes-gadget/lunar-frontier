extends SceneTree
## Isolated headless regression. Uses final GLBs and the real survey, no saves.
const Relic := preload("res://scripts/structures/relic.gd")
const Region := preload("res://scripts/world/region.gd")
const Geology := preload("res://scripts/world/geology.gd")
var failed := 0
var count := 0
var field := Region.new()
var rocks := Geology.new()
var eye := Camera3D.new()


func check(condition: bool, message: String) -> void:
	count += 1
	if not condition:
		failed += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("trial")


func _slope(x: float, z: float) -> float:
	return .133*x - .087*z + 3.871


func _test_plane(find: Relic) -> void:
	find.global_position = Vector3(5.4, 0., -9.1)
	find.rotation.y = 1.113
	find.fit_ground(_slope)
	var expected := Vector3(-.133,1.,.087).normalized()
	check(find.global_basis.y.distance_to(expected) < .0001, "Plane normal")
	check(absf(find.global_position.y - _slope(5.4,-9.1)) < .0001, "Plane intercept")
	var first := find.global_transform
	for i in 4:
		find.fit_ground(_slope)
	check(find.global_transform.is_equal_approx(first), "Idempotent fit")
	for record: Dictionary in find.manifest.contacts:
		var point := Relic._vec(record.position_m)
		point.y += find._parts[record.node].position.y
		var world := find.to_global(point)
		var gap := world.y - _slope(world.x, world.z)
		check(gap >= -.006 and gap < .0, "Shoes seated on sloping ground")


func _test_motion(find: Relic) -> void:
	var k := find.kind
	var closed := find.socket("Sample")
	var cap := find._parts.ServiceHatch as Node3D
	var tray := find._parts.SampleCassette as Node3D
	var all_far := find._approach.find_children("*", "MeshInstance3D", true, false)
	check(all_far.size() == 1 and all_far.front().mesh.get_surface_count() == 1, k+" compact profile")
	var amber: Color = find._light.emission
	for i in 25:
		var t := i / 24.
		find.sample(true,t,0.,t)
		check(is_equal_approx(cap.rotation.x, deg_to_rad(-110.)*t), k+" hinge sweep")
		check(find.socket("Sample").distance_to(closed) < .0001, k+" latched")
		if k == "array":
			check(find._parts.DishWest.rotation.x >= 0., "Positive elevation")
			check(find._parts.DishEast.rotation.x <= 0., "Negative elevation")
	check(amber != find._light.emission, k+" distinct scan signal")
	find.sample(true,.6,.81,0.)
	check(find.socket("Sample").distance_to(closed)<.0001, k+" cannot extract through lid")
	for i in 25:
		var t := i / 24.
		find.sample(true,1.,t,1.7+t)
		var expected := closed - find.global_basis.z*.399*t
		check(find.socket("Sample").distance_to(expected) < .0003, k+" slide stroke")
		check(tray.visible == (i<24), k+" recovered")
	check(not find._halo.visible and is_zero_approx(find._light.emission_energy_multiplier), k+" beacon off")
	find.sample(false,0.,0.,0.)
	check(find._halo.visible and find._light.emission == amber and tray.visible, k+" restore")
	check(find.socket("Sample").distance_to(closed) < .0001, k+" cassette restore")
	for quality in range(-1,5):
		find.set_detail(quality)
		eye.global_position = find.global_position + Vector3(0.,1.7,-3.4)
		find._process(0.)
		check(find._visit.visible and not find._approach.visible, k+" near")
		eye.global_position += Vector3(0.,0.,-240.)
		find._process(0.)
		check(not find._visit.visible and find._approach.visible, k+" distant")
		check(find._parts.Indicator.is_visible_in_tree(), k+" live distant beacon")
		check(find.body.collision_layer == 1 and find.body.get_meta("relic_kind")==k, k+" hull active")
	find.set_detail(1)


func _test_access(find: Relic) -> void:
	var k := find.kind
	var site: Dictionary = find.manifest.site
	var xz := Vector2(site.xz[0],site.xz[1])
	var origin := Vector2(Region.SITES[site.field])
	var road := Vector2(site.walk_from[0],site.walk_from[1])
	var reach := xz.distance_to(origin)
	check(reach >= 90. and reach <= 140., k+" seam offset")
	check(absf(reach - site.range_m) < .01, k+" seam distance")
	check(site.route_edge_m > 20., k+" keep the corridor clear")
	var rect: Array = find.manifest.keepout_xz_m
	check(rect.size()==4 and is_zero_approx(rect[0]) and is_zero_approx(rect[1]), k+" local keepout")
	var clearance := Vector2(rect[2], rect[3]).length()*.5 + 3.7
	var nearest := INF
	var walking := INF
	var center := Vector2i((xz/32.).floor())
	for z in range(center.y-4,center.y+5):
		for x in range(center.x-4,center.x+5):
			for row: Array in rocks._population(Vector2i(x,z)):
				var tr: Transform3D = row[0]
				var bb: AABB = tr * rocks.meshes[row[1]*4].get_aabb()
				var c := Vector2(bb.get_center().x,bb.get_center().z)
				var r := Vector2(bb.size.x,bb.size.z).length()*.5
				var hit := Geometry2D.get_closest_point_to_segment(c,road,xz)
				nearest = minf(nearest,xz.distance_to(c)-r)
				walking = minf(walking,hit.distance_to(c)-r)
	check(nearest > clearance, k+" boulder setback")
	check(walking > 1.47, k+" clear approach")
	find.global_position = field.ground(xz)
	find.rotation = Vector3(0.,site.yaw,0.)
	find.fit_ground(field.height)
	var feet := find.socket("Stand")
	var lamp := find.socket("Indicator")
	var recorder := find.socket("Recorder")
	var approach := field.ground(road)+Vector3.UP*1.68
	check(absf(feet.y - field.height(feet.x,feet.z)) < .001, k+" standing level")
	check(recorder.y - feet.y > .58 and recorder.y - feet.y < 1.7, k+" recorder reach")
	check(lamp.y > recorder.y and find.socket("Survey").y > feet.y, k+" visible find")
	check((feet-find.global_position).normalized().dot((approach-find.global_position).normalized()) > .89, k+" approach heading")
	var ray := INF
	for i in 161:
		var spot := lamp.lerp(approach, i/160.)
		ray = minf(ray, spot.y-field.height(spot.x,spot.z))
	check(ray >= .42, k+" aerial visible over terrain")
	var deep := 0.
	var air := 0.
	for record: Dictionary in find.manifest.contacts:
		var point := Relic._vec(record.position_m)
		point.y += find._parts[record.node].position.y
		var world := find.to_global(point)
		var gap := world.y-field.height(world.x,world.z)
		deep = minf(deep,gap)
		air = maxf(air,gap)
		check(gap > -.064 and gap <= .004, k+" actual support %.4f" % gap)
	print(k," line of sight %.3f m, rock clearance %.3f m, approach %.3f m, contact %.3f…%.3f m" %
			[ray,nearest,walking,deep,air])
	await physics_frame
	await physics_frame
	var eye_at := feet + Vector3.UP*1.674
	var query := PhysicsRayQueryParameters3D.create(eye_at, recorder + eye_at.direction_to(recorder)*.689, 1)
	var space := find.get_world_3d().direct_space_state
	var result := space.intersect_ray(query)
	check(not result.is_empty() and result.collider == find.body, k+" physical recorder")
	var shape := CapsuleShape3D.new()
	shape.radius = .367
	shape.height = 1.925
	var path := PhysicsShapeQueryParameters3D.new()
	path.shape = shape
	path.collision_mask = 1
	for i in 16:
		var at := feet.lerp(approach-Vector3.UP*1.68, i/15.)
		at.y = field.height(at.x,at.z) + .965
		path.transform = Transform3D(Basis.IDENTITY, at)
		check(space.intersect_shape(path, 1).is_empty(), k+" clear EVA route")


func trial() -> void:
	if not field.read():
		push_error("Missing polar survey")
		quit(1)
		return
	root.add_child(eye)
	eye.current = true
	rocks.prepare(field,0)
	for id: String in Relic.KINDS:
		var visit := Relic.new().make(id, true, 1)
		root.add_child(visit)
		var ghost := Relic.new().make(id, false, 0)
		root.add_child(ghost)
		ghost.sample(true,1.,1.,0.)
		check(not ghost.body and visit.body != null, "Preview has no collision")
		check(visit._light.emission_energy_multiplier > 0., "Independent indicator state")
		ghost.free()
		_test_plane(visit)
		_test_motion(visit)
		await _test_access(visit)
		visit.free()
	rocks.free()
	print("RELICS ",count," checks, ",failed," failures")
	quit(1 if failed else 0)
