extends Node3D
## R04 Helios. External fittings for a sealed, continuous survey reserve.
## Input is the output bus state from the simulation. This rig owns no power.
const Solid := preload("res://scripts/structures/solid.gd")
const MODEL := "res://assets/field_generator/helios.glb"
const FAR := "res://assets/field_generator/helios_far.glb"
const DESCRIPTION := "res://assets/field_generator/helios.json"
const RANGES := [31., 47., 71., 94.]
const STEP_KW := .05
const CAPACITY_KW := .35
const PERIOD := 4.2

var body: StaticBody3D
var _anchors: Dictionary[String, Vector3] = {}
var _near: Node3D
var _profile: MeshInstance3D
var _bands: Array[MeshInstance3D] = []
var _witness: MeshInstance3D
var _beacon: MeshInstance3D
var _glass: StandardMaterial3D
var _wash: OmniLight3D
var _lit := -1
var _pulse := 0.


static func make(physical := true, quality := 1) -> Node3D:
	var source := load(MODEL) as PackedScene
	var distance := load(FAR) as PackedScene if physical else null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DESCRIPTION))
	if not source or (physical and not distance) or not data is Dictionary:
		push_error("R04 exterior or connection manifest is unavailable")
		return null
	var unit = new()
	unit.name = "Helios"
	unit._assemble(source, distance, data, quality)
	return unit


static func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _assemble(source: PackedScene, distance: PackedScene, data: Dictionary, quality: int) -> void:
	for key: String in data.anchors:
		_anchors[key] = _point(data.anchors[key])
	if distance:
		var far := distance.instantiate() as Node3D
		far.name = "Range"
		add_child(far)
		_profile = far.find_child("HeliosRange", true, false) as MeshInstance3D
		_solids(data.collision)
	_near = source.instantiate() as Node3D
	_near.name = "Inspection"
	add_child(_near)
	for key: String in data.gauge.bands:
		_bands.append(_near.find_child(key, true, false) as MeshInstance3D)
	_witness = _near.find_child("Continuity", true, false) as MeshInstance3D
	_beacon = _near.find_child("StatusLamp", true, false) as MeshInstance3D
	# Pulse a per-unit copy. All other surfaces and texture maps stay shared.
	_glass = _beacon.get_active_material(0).duplicate() as StandardMaterial3D
	_glass.emission_enabled = true
	_glass.emission = Color("ffb84b")
	_beacon.material_override = _glass
	if _profile:
		# One shared switch per camera, leaving the real top lens on both meshes.
		for part: MeshInstance3D in _near.find_children("*", "MeshInstance3D", true, false):
			if part != _beacon:
				part.visibility_parent = part.get_path_to(_profile)
	set_detail(quality)
	sample(false, 0., 0.)


func _solids(shapes: Array) -> void:
	body = Solid.fixed(self, "HeliosBody")
	for record: Dictionary in shapes:
		var p := _point(record.center_m)
		var shape: CollisionShape3D
		if record.has("size_m"):
			shape = Solid.box(body, p, _point(record.size_m))
		else:
			shape = Solid.column(body, p, record.radius_m, record.height_m)
		shape.name = record.id


func socket(key: String) -> Vector3:
	## World coordinates, including a build preview before tree attachment.
	var p: Vector3 = _anchors.get(key, Vector3.ZERO)
	if is_inside_tree():
		return to_global(p)
	var node: Node3D = self
	while node:
		p = node.transform * p
		node = node.get_parent_node_3d()
	return p


func set_detail(quality: int) -> void:
	if not _profile:
		return
	var q := clampi(quality, 0, 3)
	_profile.visibility_range_begin = RANGES[q]
	_profile.visibility_range_begin_margin = 1.25
	if q < 2:
		if _wash:
			_wash.free()
			_wash = null
		return
	if not _wash:
		_wash = OmniLight3D.new()
		_wash.name = "BeaconWash"
		_wash.position = _anchors.StatusLamp
		_wash.light_color = Color("ffb665")
		_wash.light_specular = .19
		_wash.omni_range = 1.13
		_wash.distance_fade_enabled = true
		_wash.distance_fade_begin = 9.
		_wash.distance_fade_length = 6.
		add_child(_wash)
		_illuminate()


func set_quality(quality: int) -> void:
	set_detail(quality)


func sample(enabled: bool, flow_kw: float, seconds: float) -> void:
	## The output switch disconnects the bus. The warm thermal pointer remains
	## visible on the sealed enclosure even with the bus disconnected.
	var flow := clampf(flow_kw, 0., CAPACITY_KW) if enabled and is_finite(flow_kw) else 0.
	var count := clampi(ceili(flow / STEP_KW - .000001), 0, _bands.size())
	if count != _lit:
		_lit = count
		for i in _bands.size():
			_bands[i].visible = i < count
		_beacon.visible = count > 0
	_witness.visible = enabled
	var phase := fposmod(seconds, PERIOD) / PERIOD if is_finite(seconds) else 0.
	_pulse = (1. - .12 * cos(TAU * phase)) * (.72 + .28 * flow / CAPACITY_KW) if count else 0.
	_illuminate()


func _illuminate() -> void:
	_glass.emission_energy_multiplier = 3.54 * _pulse
	if _wash:
		_wash.visible = _pulse > 0.
		_wash.light_energy = .53 * _pulse
