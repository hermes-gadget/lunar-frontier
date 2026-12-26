extends SceneTree
## Check the actual published hierarchy and dynamic controls at normal pace.
const Iris := preload("res://scripts/structures/iris.gd")
const Polar := preload("res://scripts/world/lighting.gd")
const PORTS := {
	"PowerPort": Vector3(.62,.87,-4.84),
	"OperatorPanel": Vector3(-.29,1.24,-4.79),
	"OperatorStand": Vector3(-.29,0.,-5.72),
	"Collector": Vector3(0.,6.86,0.),
}
var checks := 0
var errors := 0
var worst := 0.


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 6:
			push_error(note)


func _aim(unit: Iris, target: Vector3, sunlit: bool) -> void:
	var local := unit.global_basis.inverse() * target
	unit.sample(1., local, sunlit, 11.2, .316, 5.406)
	var center := unit.socket("Collector")
	check((unit.alignment() - local.normalized()).length() < .000003, "Local optical axis")
	for head in unit._heads:
		var miss := (-head.global_basis.z - target).length()
		worst = maxf(worst, miss)
		check(miss < .000004, "Actual aperture and predicted bearing")
		check((head.global_position - center).length() < .00001, "Rotating axle on datum")
	var focus := unit.socket("Focus")
	check((focus - center - target * 4.41).length() < .00001, "Focal point")
	check((unit._lens.global_position - focus - target * .45).length() < .000014, "Real lens location")
	check(unit._shadow.visible != sunlit and unit._tracking.visible == sunlit, "Shadow and track states")
	check(not unit._parked.visible and unit._lens.visible == sunlit, "Receiver continuity")


func _sky(unit: Iris) -> void:
	for i in 257:
		_aim(unit, Polar.solar_direction(i / 256.), i % 5 != 0)
	for deg: float in [0., .001, 3., 10., 21.4, 43., 64., 89., 89.999, 90.]:
		for az in range(-180,181,12):
			var ray := Basis(Vector3.UP, deg_to_rad(az)) * (Basis(Vector3.RIGHT, deg_to_rad(deg)) * Vector3.FORWARD)
			_aim(unit, ray, true)
	# Wraparound in the world ephemeris must not make a half-turn in a
	# partially erected installation. Exercise both sides of the branch cut.
	for t: float in [0., .2, .39, .73, .99, 1.]:
		unit.sample(t, Vector3(.00001,.14,1.), true, 8., 1., t)
		var before := unit.alignment()
		unit.sample(t, Vector3(-.00001,.14,1.), true, 8., 1., t)
		check((before - unit.alignment()).length() < .000025, "Smooth bearing wrap")


func _erect(unit: Iris) -> void:
	var ray := Vector3(.72,0.,-.45).normalized()
	var prior_raise := 0.
	var prior_pitch := 1.0001
	for step in 201:
		var t := step * .005
		unit.sample(t, ray, true, 4., .62, t)
		var y := unit.to_local(unit.socket("Pivot")).y
		check(y + .00001 >= prior_raise and y >= 5.20999 and y <= 6.86001, "Monotonic lift")
		if t <= Iris.ERECTED:
			check(unit.alignment().dot(Vector3.UP) > .99999, "Erect before slewing")
		else:
			check(absf(y-6.86) < .00001, "Full clearance before tilting")
		var pitch := unit.alignment().y
		check(pitch <= prior_pitch + .000001 and pitch > -.00001, "Monotonic trunnion")
		check(unit._parked.visible == (step < 200), "Park indication until lock")
		check(unit._heads[0].global_transform.is_equal_approx(unit._heads[1].global_transform),
			"Profile follows full model throughout lift")
		prior_pitch = pitch
		prior_raise = y
	unit.sample(.727, ray, false, 1.6, .42, .8)
	var sample_pose := unit._lens.global_transform
	unit.sample(1., Vector3.LEFT, true, 16., 1.4, 9.)
	unit.sample(.727, ray, false, 1.6, .42, .8)
	check(sample_pose.is_equal_approx(unit._lens.global_transform), "Load an interrupted deployment")


func _dials(unit: Iris, other: Iris) -> void:
	other.sample(1., Vector3.UP, false, 0., 0., 0.)
	for level in range(-1,5):
		unit.set_quality(level)
		for profile in unit._profiles:
			check(profile.visibility_range_begin == Iris.RANGES[clampi(level,0,3)], "Quality distance")
		for i in 21:
			unit.sample(1., Vector3.FORWARD, (i%2)==0, .8*i, (20-i)*.07, .55)
			check(unit._power.visible == (i>0), "Output zero lamp")
			check(unit._heat.visible == (i<20), "Charge zero lamp")
			check(absf(unit._power.scale.x-maxf(.0001,i/20.)) < .00001, "Output length")
			check(absf(unit._heat.scale.x-maxf(.0001,1.-i/20.)) < .00001, "Reserve length")
			check(not other._power.visible and other._shadow.visible, "Independent gauges")
			check(other._collar.emission_energy_multiplier == 0., "Independent dark receiver")
	unit.set_detail(1)
	unit.sample(1., Vector3.DOWN, true, 23., 20., .55)
	check(unit._power.scale.x == 1. and unit._heat.scale.x == 1., "Protect both scale maxima")
	check(unit._shadow.visible and unit.alignment().y > -.000001, "Below the horizon")
	unit.sample(NAN, Vector3(NAN,0.,0.), true, NAN, INF, NAN)
	check(unit.alignment().is_finite() and unit._parked.visible, "Invalid direction parks safely")
	check(not unit._power.visible and not unit._heat.visible, "No stale nonfinite gauge length")
	check(unit._heat.basis.determinant() > 0., "No singular transform on empty meter")


func _collision(unit: Iris) -> void:
	var physics := root.world_3d.direct_space_state
	var suit := CapsuleShape3D.new()
	suit.radius = .348
	suit.height = 1.95
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = suit
	query.collision_mask = 1
	for xz: Vector2 in [Vector2(-.29,-5.72), Vector2(0.,-5.38), Vector2(.967,-2.814),
			Vector2(3.27,-3.016), Vector2(4.53,-.304), Vector2(-4.68,1.124), Vector2(1.2,3.217)]:
		query.transform = Transform3D(Basis.IDENTITY,unit.to_global(Vector3(xz.x,1.,xz.y)))
		check(physics.intersect_shape(query,1).is_empty(), "Clear suit route at " + str(xz))
	query.transform = Transform3D(Basis.IDENTITY,unit.to_global(Vector3(.14,1.122,-2.814)))
	check(physics.intersect_shape(query,1).is_empty(), "Clear over the raised lead cover")
	var aim := unit.socket("OperatorPanel")
	var ray := PhysicsRayQueryParameters3D.create(unit.socket("OperatorStand")+Vector3.UP*1.65,
		aim+unit.global_basis.z*.206,1)
	var hit := physics.intersect_ray(ray)
	check(hit.get("collider") == unit.body, "Cabinet accessible from operating datum")
	var contact := unit.socket("PowerPort")
	ray = PhysicsRayQueryParameters3D.create(contact,contact-unit.global_basis.z*1.45,1)
	check(physics.intersect_ray(ray).is_empty(), "Unobstructed physical output")
	var origin := unit.to_global(Vector3(1.126,1.7,-2.98))
	ray = PhysicsRayQueryParameters3D.create(origin,origin+Vector3.UP*3.,1)
	hit = physics.intersect_ray(ray)
	check(hit.get("collider") == unit.body, "Protected overhead sweep")
	if hit.has("position"):
		check(unit.to_local(hit.position).y >= 2.2, "Overhead guard clears a suited specialist")


func _run() -> void:
	var base := Node3D.new()
	base.transform = Transform3D(Basis(Vector3.UP, .496), Vector3(8.1,.456,-18.22))
	var unit := Iris.make() as Iris
	var other := Iris.make(true,3) as Iris
	var preview := Iris.make(false,2) as Iris
	if not unit or not other or not preview:
		push_error("Unable to build a C16 rig")
		quit(1)
		return
	base.add_child(unit)
	base.add_child(other)
	base.add_child(preview)
	unit.transform = Transform3D(Basis(Vector3.UP, -1.472), Vector3(2.103,.37,1.74))
	other.position.x = 18.
	preview.position.z = -18.
	for key: String in PORTS:
		var expected: Vector3 = base.transform * unit.transform * PORTS[key]
		check(unit.socket(key).is_equal_approx(expected), "Pre-tree " + key)
	root.add_child(base)
	check(unit.body and unit.body.collision_layer == 1, "Static layer 1 collision")
	check(not preview.body and preview._profiles.is_empty(), "Lightweight preview")
	check(unit._profiles.size()==3 and unit._heads.size()==2, "Complete HLOD pair")
	check(unit._collar != other._collar, "Per-unit state")
	for key: String in PORTS:
		check(unit.socket(key).is_equal_approx(unit.to_global(PORTS[key])), "Installed " + key)
	for p: MeshInstance3D in unit._near.find_children("*", "MeshInstance3D", true, false):
		if p == unit._lens:
			check(p.visibility_parent.is_empty() and p.get_parent()==unit._near, "Receiver stays outside both profile switches")
		else:
			check(p.get_node(p.visibility_parent) in unit._profiles, "Independent range parent")
	_sky(unit)
	_erect(unit)
	_dials(unit, other)
	preview.sample(.325, Vector3.FORWARD, false, 0., 0., .34)
	check(preview.alignment().dot(Vector3.UP) > .99999, "Preview lift pose")
	await physics_frame
	await physics_frame
	_collision(unit)
	base.free()
	print("C16 collector. Checks ", checks, "  errors ", errors, "  worst optical vector error ", worst)
	quit(int(errors>0))
