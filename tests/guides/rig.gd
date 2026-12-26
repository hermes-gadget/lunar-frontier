extends SceneTree
## Verify both directions, embankments, shared mesh counts and far culling.
const Guides := preload("res://scripts/structures/road_guides.gd")
var checks := 0
var errors := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 8:
			push_error(message)


func _initialize() -> void:
	call_deferred("_run")


func _levels(g: Guides) -> Array[int]:
	var amounts: Array[int] = []
	for part in g._batches:
		amounts.append(part.multimesh.visible_instance_count)
	return amounts


func _crossfall(g: Guides) -> void:
	var pairs := PackedVector3Array()
	for step in 37:
		var angle := TAU * step / 36.
		var near := Vector3(29.,.22,-9.) + Vector3(.2,0.,-.1)*step
		var across := Vector3(cos(angle),0.,sin(angle))
		pairs.append(near - across*3.5 + Vector3.UP*.19)
		pairs.append(near + across*3.5 - Vector3.UP*.23)
	g.set_pairs(pairs)
	check(g.pair_count()==37, "All valid shoulder pairs")
	for i in pairs.size():
		var t := g._poses[i]
		var other := pairs[i^1]
		var delta := other-pairs[i]
		delta.y = 0.
		check(t.basis.is_conformal() and absf(t.basis.determinant()-1.) < .00001, "Rigid stake")
		check(t.basis.x.dot(delta.normalized()) > .99999, "Inward optic on both shoulders")
		check(t.origin==pairs[i], "Independent ground contact")
		check(t.basis.y==Vector3.UP, "Upright paddle across sloped grade")
		var tip := g.to_global(t*Vector3(.154,1.105,0.))
		var ground := g.to_global(t*Vector3(0.,1.105,0.))
		var target := g.to_global(Vector3(other.x,t.origin.y+1.105,other.z))
		check(tip.distance_to(target)<ground.distance_to(target), "The world apex faces the road")


func _ranges(g: Guides) -> void:
	var points := PackedVector3Array()
	var metres := [0., 26., 50., 72., 102., 132., 175., 241., 305., 370., 427.]
	for d: float in metres:
		points.append(Vector3(-3.5,0.,-d))
		points.append(Vector3(3.5,0.,-d))
	g.set_pairs(points)
	for q in range(-1,5):
		g.set_quality(q)
		var radii: Vector3 = Guides.DISTANCES[clampi(q,0,3)]
		var expected: Array[int] = [0,0,0]
		for d: float in metres:
			if d <= radii.z:
				var index := 0 if d <= radii.x else (1 if d <= radii.y else 2)
				expected[index] += 2
		check(_levels(g) == expected, "Coherent profile changes at all quality levels")
		for part in g._batches:
			var mm := part.multimesh
			check(mm.visible_instance_count <= mm.instance_count, "No allocation overrun")
			check(mm.visible_instance_count%2==0, "Never cull a single shoulder")
			check(mm.custom_aabb.size.y>1.64, "Full head and toe culling bounds")
	g.update_focus(Vector3(0.,0.,-4.956))
	check(g._last_eye==Vector3.ZERO, "Ignore small camera movements")
	g.update_focus(Vector3(0.,0.,-5.01))
	check(g._last_eye.z < -5., "Refresh after five metres")
	g.update_focus(Vector3.INF)
	check(g._last_eye.is_finite(), "Reject invalid view origins")
	g.update_focus(Vector3(1198., 32., 41.))
	check(_levels(g)==[0,0,0], "Cull the entire unoccupied district")
	g.update_focus(Vector3.ZERO)
	check(_levels(g)[0]>0, "Return to the road")
	g.set_pairs(PackedVector3Array([Vector3.ZERO,Vector3.ZERO,
		Vector3.ONE,Vector3.INF,Vector3.LEFT*3.5,Vector3.RIGHT*3.5,Vector3.UP]))
	check(g.pair_count()==1 and _levels(g)==[2,0,0], "Degenerate and incomplete pairs")
	g.clear()
	check(g.pair_count()==0 and _levels(g)==[0,0,0], "Cleared with capacity retained")
	g.set_pairs(PackedVector3Array())
	check(g.get_child_count()==3, "Reuse exactly three batches")


func _long_route(g: Guides) -> void:
	var points := PackedVector3Array()
	for i in 81:
		var z := (i-40)*75.
		var x := 30. * sin(z*.008)
		points.append(Vector3(x-3.5,.1,z))
		points.append(Vector3(x+3.5,-.1,z))
	g.set_pairs(points)
	check(g.pair_count()==81 and g.get_child_count()==3, "Six kilometre corridor in three groups")
	for i in 81:
		var p := (points[2*i]+points[2*i+1])*.5
		g.update_focus(p)
		var counts := _levels(g)
		check(counts[0]==2,"One inspection pair at the camera")
		check(counts[0]+counts[1]+counts[2]<=22, "Bound long-range count")
		check(g._batches[0].multimesh.custom_aabb.has_point(points[2*i]+Vector3.UP*1.46),
			"The marker is inside its current bounds")


func _run() -> void:
	var g := Guides.make(2) as Guides
	if not g:
		quit(1)
		return
	root.add_child(g)
	g.position = Vector3(91.,-.433,232.)
	g.rotation.y = .651
	check(not g.is_processing() and not g.is_physics_processing(), "No per-frame loop")
	check(g.find_children("*","CollisionObject3D",true,false).is_empty(), "No impact hazards")
	check(g.find_children("*","Light3D",true,false).is_empty(), "No powered marker lamps")
	check(g.get_child_count()==3, "One batch per range")
	for part in g._batches:
		var mesh := part.multimesh.mesh
		var inserts := 0
		check(mesh.get_surface_count()==2, "One body and one return")
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) is ShaderMaterial:
				inserts += 1
		check(inserts==1, "Only the optical patch responds to beams")
	_crossfall(g)
	_ranges(g)
	_long_route(g)
	g.free()
	print("Passive road guides. Checks ", checks, "  errors ", errors)
	quit(int(errors!=0))
