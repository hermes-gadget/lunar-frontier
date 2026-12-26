extends SceneTree
## Check the shipped GLB, independent output lamps, preview and actual collision.
const Rig := preload("res://scripts/structures/field_generator.gd")
const ANCHORS := {
	"PowerPort": Vector3(.24, .76, -.92),
	"OperatorPanel": Vector3(-.13, 1.06, -.87),
	"OperatorStand": Vector3(-.13, 0., -1.72),
	"StatusLamp": Vector3(0., 1.75, -.13),
}
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(note)


func _state(unit: Rig, on: bool, kw: float, expect: int) -> void:
	unit.sample(on, kw, 1.09)
	for i in 7:
		check(unit._bands[i].visible == (i < expect), "Sequential output band %d at %.6f" % [i, kw])
	check(unit._witness.visible == on, "Bus continuity")
	check(unit._beacon.visible == (expect > 0), "Beacon under load")
	if unit._wash:
		check(unit._wash.visible == (expect > 0), "Light follows the actual lens")
		check(is_finite(unit._wash.light_energy), "Finite panel energy")


func _exercise(unit: Rig) -> void:
	for q in range(-1, 5):
		unit.set_detail(q)
		check(unit._profile.visibility_range_begin == Rig.RANGES[clampi(q, 0, 3)], "Per-camera range")
		check(is_instance_valid(unit._wash) == (q >= 2), "Work lamp budget")
		for step in 7:
			_state(unit, true, (step + 1) * .05, step + 1)
			_state(unit, true, step * .05 + .001, step + 1)
			_state(unit, false, step * .05 + .001, 0)
		_state(unit, true, -5., 0)
		_state(unit, true, 0., 0)
		_state(unit, true, INF, 0)
		_state(unit, true, NAN, 0)
		_state(unit, true, 8., 7)
		unit.sample(true, .27, .375)
		var before := unit._glass.emission_energy_multiplier
		unit.sample(true, .27, .375 + Rig.PERIOD * .5)
		check(not is_equal_approx(before, unit._glass.emission_energy_multiplier), "Slow beacon pulse")
		unit.sample(true, .27, .375 + Rig.PERIOD)
		check(is_equal_approx(before, unit._glass.emission_energy_multiplier), "Absolute clock phase")
		unit.sample(true, .27, NAN)
		check(is_finite(unit._glass.emission_energy_multiplier), "Invalid time handled")


func _run() -> void:
	var base := Node3D.new()
	base.transform = Transform3D(Basis(Vector3.UP, .591), Vector3(5.71, .417, -18.))
	var unit := Rig.make(true, 1) as Rig
	var other := Rig.make(true, 2) as Rig
	var ghost := Rig.make(false, 3) as Rig
	if not unit or not other or not ghost or not unit._profile:
		push_error("Helios installation could not be constructed")
		quit(1)
		return
	base.add_child(unit)
	base.add_child(other)
	base.add_child(ghost)
	unit.transform = Transform3D(Basis(Vector3.UP, -1.09), Vector3(1.8, 0., 1.7))
	other.position = Vector3(-5., 0., 0.)
	ghost.position = Vector3(3., 0., -4.)
	var world := base.transform * unit.transform
	for key: String in ANCHORS:
		check(unit.socket(key).is_equal_approx(world * ANCHORS[key]), "Pre-tree " + key)
	root.add_child(base)
	for key: String in ANCHORS:
		check(unit.socket(key).is_equal_approx(world * ANCHORS[key]), "Installed " + key)
		if key != "OperatorStand":
			var part := unit._near.find_child(key, true, false) as MeshInstance3D
			check(part.global_position.is_equal_approx(unit.socket(key)), "Actual authored " + key)
	check(unit.body.collision_layer == 1 and unit.body.get_child_count() == 5, "Solid chassis")
	check(ghost.body == null and not ghost._wash and not ghost._profile, "Preview has no solid, light or duplicate")
	check(unit._bands.size() == 7 and unit._profile.mesh.get_surface_count() == 1, "Full and profile meshes")
	for part: MeshInstance3D in unit._near.find_children("*", "MeshInstance3D", true, false):
		if part == unit._beacon:
			check(part.visibility_parent.is_empty(), "Top lamp stays on both representations")
		else:
			check(part.get_node(part.visibility_parent) == unit._profile, "Unified profile swap")
	check(unit._beacon.mesh == other._beacon.mesh, "Shared geometry")
	check(unit._glass != other._glass, "Independent demand")
	other.sample(true, .074, .17)
	var energy := other._glass.emission_energy_multiplier
	_exercise(unit)
	check(energy == other._glass.emission_energy_multiplier and other._lit == 2, "Second site remains unchanged")
	unit.set_quality(0)
	check(not unit._wash and unit._beacon.visible, "Low lens independent of work light")
	await physics_frame
	await physics_frame
	var origin := unit.socket("OperatorStand")
	var ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 1.59, unit.to_global(Vector3(-.13, .92, -.56)), 1)
	var space := unit.get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	check(hit.get("collider") == unit.body, "Read cabinet from standing room")
	ray.from = origin + Vector3.UP * 1.86
	ray.to = origin
	check(space.intersect_ray(ray).is_empty(), "Clear standing line")
	base.free()
	print("Helios reserve. Checks ", checks, "  Errors ", errors)
	quit(int(errors > 0))
