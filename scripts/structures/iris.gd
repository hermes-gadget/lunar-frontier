extends Node3D
## C16 Iris solar-dynamic collector. All public inputs are absolute samples.
## The simulation owns illumination, the electrical bus and the thermal reserve.
const Solid := preload("res://scripts/structures/solid.gd")
const MODEL := "res://assets/iris/iris.glb"
const FAR := "res://assets/iris/iris_far.glb"
const DESCRIPTION := "res://assets/iris/iris.json"
const RANGES := [63., 92., 134., 172.]
const ERECTED := .36
const CAPACITY_KW := 16.
const CAPACITY_KWH := 1.4

var body: StaticBody3D
var _near: Node3D
var _anchors: Dictionary[String, Vector3] = {}
var _profiles: Array[MeshInstance3D] = []
var _bases: Array[MeshInstance3D] = []
var _heads: Array[MeshInstance3D] = []
var _lift := 0.
var _focal_offset := 0.
var _heat: MeshInstance3D
var _power: MeshInstance3D
var _parked: MeshInstance3D
var _tracking: MeshInstance3D
var _shadow: MeshInstance3D
var _lens: MeshInstance3D
var _lens_rest := Transform3D.IDENTITY
var _collar: StandardMaterial3D
var _axis := Vector3.UP


static func make(physical := true, quality := 1) -> Node3D:
	var source := load(MODEL) as PackedScene
	var far := load(FAR) as PackedScene if physical else null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DESCRIPTION))
	if not source or (physical and not far) or not data is Dictionary:
		push_error("Missing C16 collector or connection manifest")
		return null
	var unit = new()
	unit.name = "Iris"
	unit._assemble(source, far, data, quality)
	return unit


static func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _part(key: String) -> MeshInstance3D:
	return _near.find_child(key, true, false) as MeshInstance3D


func _assemble(source: PackedScene, far: PackedScene, data: Dictionary, quality: int) -> void:
	for key: String in data.anchors:
		_anchors[key] = _point(data.anchors[key])
	_lift = data.sweep.lift_m
	_focal_offset = data.aperture.vertex_from_pivot_m + data.aperture.focal_m
	_near = source.instantiate() as Node3D
	_near.name = "Inspection"
	add_child(_near)
	_matte_print(_part("Footplate"))
	_bases.append(_part("Azimuth"))
	_heads.append(_part("Elevation"))
	_heat = _part(data.gauges.heat)
	_power = _part(data.gauges.output)
	_parked = _part(data.gauges.park)
	_tracking = _part(data.gauges.lit)
	_shadow = _part(data.gauges.shadow)
	_lens = _part(data.gauges.receiver)
	# An empty Visibility Parent path still inherits an ancestor's range
	# parent. Keep the single live telltale on a sibling of the close head.
	_lens_rest = _lens.transform
	_lens.owner = null
	_lens.reparent(_near, false)
	# A separate collar brightness per machine. Shared glass and tray
	# materials otherwise remain untouched, including in a placement ghost.
	_collar = _lens.get_active_material(0).duplicate() as StandardMaterial3D
	_collar.emission_enabled = true
	_collar.emission = Color("ffad40")
	_lens.material_override = _collar
	if far:
		var distance := far.instantiate() as Node3D
		distance.name = "Range"
		add_child(distance)
		var pairs: Dictionary = data.profile_pairs
		for key: String in ["Footplate", "Azimuth", "Elevation"]:
			var profile := distance.find_child(pairs[key], true, false) as MeshInstance3D
			_profiles.append(profile)
			var panel := _part(key)
			panel.visibility_parent = panel.get_path_to(profile)
		_bases.append(_profiles[1])
		_heads.append(_profiles[2])
		for panel: MeshInstance3D in [_heat, _power, _parked, _tracking, _shadow]:
			panel.visibility_parent = panel.get_path_to(_profiles[0])
		_solids(data.collision)
	set_detail(quality)
	sample(1., Vector3.FORWARD, false, 0., 0., 0.)


func _matte_print(panel: MeshInstance3D) -> void:
	# At polar incidence a glossy decal can wash out the fixed legend.
	# Limit this override to the ink. The reflector keeps its real glint.
	for index in panel.mesh.get_surface_count():
		var base := panel.get_active_material(index) as StandardMaterial3D
		if base and base.resource_name == "LF_Field_stencil":
			var ink := base.duplicate() as StandardMaterial3D
			ink.metallic_specular = .06
			ink.roughness = .77
			panel.set_surface_override_material(index, ink)
			break


func _solids(shapes: Array) -> void:
	body = Solid.fixed(self, "IrisBody")
	for record: Dictionary in shapes:
		var p := _point(record.center_m)
		var shape: CollisionShape3D
		if record.has("size_m"):
			shape = Solid.box(body, p, _point(record.size_m))
		else:
			shape = Solid.column(body, p, record.radius_m, record.height_m)
		shape.name = record.id


func socket(key: String) -> Vector3:
	## World coordinates. Collector is the deployed irradiance datum.
	## Pivot and Focus share the real lifting and pointing transformations.
	var p: Vector3 = _anchors.get(key, Vector3.ZERO)
	if key == "Pivot" or key == "Focus":
		p = _bases[0].position + _heads[0].position
		if key == "Focus":
			p += _axis * _focal_offset
	if is_inside_tree():
		return to_global(p)
	var node: Node3D = self
	while node:
		p = node.transform * p
		node = node.get_parent_node_3d()
	return p


func alignment() -> Vector3:
	## Optical-axis unit vector in machine space, also valid before tree entry.
	return _axis


func set_quality(quality: int) -> void:
	set_detail(quality)


func set_detail(quality: int) -> void:
	var q := clampi(quality, 0, 3)
	for profile in _profiles:
		profile.visibility_range_begin = RANGES[q]
		profile.visibility_range_begin_margin = 1.75


static func _bar(panel: MeshInstance3D, amount: float, capacity: float) -> void:
	var charge := clampf(amount / capacity, 0., 1.) if is_finite(amount) else 0.
	panel.visible = charge > 0.
	# Avoid a singular basis while hiding an empty gauge.
	panel.scale.x = maxf(charge, .0001)


func sample(deployment: float, local_sun: Vector3, illuminated: bool, output_kw: float,
		reserve_kwh: float, seconds: float) -> void:
	## Lift face up, then slew down. Ignore terrain occlusion for pointing so
	## a shadow never sends the heavy collector hunting for another bearing.
	var travel := clampf(deployment, 0., 1.) if is_finite(deployment) else 0.
	var valid := local_sun.is_finite() and local_sun.length_squared() > 1e-12
	var ray := local_sun.normalized() if valid else Vector3.UP
	var horizontal := Vector2(ray.x, ray.z).length()
	var bearing := atan2(-ray.x, -ray.z) if horizontal > .000001 else 0.
	var target := atan2(maxf(ray.y, 0.), horizontal)
	var pitch := lerpf(PI * .5, target, smoothstep(ERECTED, 1., travel))
	var pivot: Vector3 = _anchors.Azimuth
	pivot.y -= _lift * (1. - smoothstep(0., ERECTED, travel))
	var yaw := Basis(Vector3.UP, bearing)
	var tilt := Basis(Vector3.RIGHT, pitch)
	_axis = -(yaw * tilt).z
	for i in _bases.size():
		_bases[i].transform = Transform3D(yaw, pivot)
		_heads[i].basis = tilt
	_lens.transform = _bases[0].transform * _heads[0].transform * _lens_rest
	var deployed := travel >= 1.
	var collected := deployed and valid and ray.y >= 0. and illuminated
	_parked.visible = not deployed
	_tracking.visible = collected
	_shadow.visible = deployed and not collected
	_lens.visible = collected
	var phase := fposmod(seconds, 4.8) / 4.8 if is_finite(seconds) else 0.
	_collar.emission_energy_multiplier = 2.45 + .13 * sin(TAU * phase) if collected else 0.
	_bar(_heat, reserve_kwh, CAPACITY_KWH)
	_bar(_power, output_kw, CAPACITY_KW)
