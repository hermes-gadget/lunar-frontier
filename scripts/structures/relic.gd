class_name SurveyRelic
extends Node3D
## Legacy polar survey hardware. A game save owns the scan and recovery state.
## Placement is at ground level, with the recorder facing local -Z.

const Solid := preload("res://scripts/structures/solid.gd")
const DIRECTORY := "res://assets/relics/"
const KINDS := ["hopper", "crawler", "array"]
const RANGES := [51.0, 77.0, 106.0, 138.0]

var kind := ""
var manifest: Dictionary
var body: StaticBody3D
var _parts: Dictionary
var _rest: Dictionary
var _visit: Node3D
var _approach: Node3D
var _light: StandardMaterial3D
var _halo: MeshInstance3D
var _glint: StandardMaterial3D
var _range := 77.0
var _motion := 1.0
var _time := 0.0
var _floor: Callable
var _tray_offset := Vector3.ZERO


static func _vec(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func site_data(id: String) -> Dictionary:
	if not KINDS.has(id):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + id + ".json"))


func make(id: String, physical := true, quality := 1) -> SurveyRelic:
	assert(kind.is_empty() and KINDS.has(id))
	kind = id
	manifest = site_data(id)
	name = manifest.name
	set_meta("relic_kind", kind)
	_visit = (load("res://" + manifest.asset) as PackedScene).instantiate()
	_visit.name = "Visit"
	add_child(_visit)
	_approach = (load("res://" + manifest.profile.asset) as PackedScene).instantiate()
	_approach.name = "Approach"
	add_child(_approach)
	_approach.hide()
	for entry: Dictionary in manifest.nodes:
		var part := _visit.find_child(entry.name, true, false) as MeshInstance3D
		assert(part != null, "Missing survey mechanism " + str(entry.name))
		_parts[entry.name] = part
		_rest[entry.name] = part.transform
	# Keep actual lamp geometry identical on the approach and close meshes.
	var lamp := _parts.Indicator as MeshInstance3D
	lamp.owner = null
	lamp.reparent(self, false)
	_light = StandardMaterial3D.new()
	_light.emission_enabled = true
	_light.metallic = .06
	_light.roughness = .29
	lamp.material_override = _light
	_make_glint()
	if physical:
		_make_body()
	set_detail(quality)
	sample(false, 0., 0., 0.)
	return self


func _make_body() -> void:
	body = Solid.fixed(self, "SurveyHull")
	body.set_meta("relic_kind", kind)
	for member: Dictionary in manifest.collision:
		if member.has("center_m"):
			var box := Solid.box(body, _vec(member.center_m), _vec(member.size_m))
			if member.has("axes"):
				var axes: Array = member.axes
				box.basis = Basis(_vec(axes[0]), _vec(axes[1]), _vec(axes[2])).orthonormalized()
		else:
			Solid.strut(body, _vec(member.from_m), _vec(member.to_m), member.radius_m)


func _make_glint() -> void:
	# Distance-limited optical glint, depth tested so hills can hide a site.
	var curve := Gradient.new()
	curve.offsets = PackedFloat32Array([0., .16, .42, 1.])
	curve.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.66),
			Color(1,1,1,.17), Color(1,1,1,0.)])
	var falloff := GradientTexture2D.new()
	falloff.width = 64
	falloff.height = 64
	falloff.gradient = curve
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(.5,.5)
	falloff.fill_to = Vector2(1.,.5)
	_glint = StandardMaterial3D.new()
	_glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glint.billboard_keep_scale = true
	_glint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glint.albedo_texture = falloff
	_halo = MeshInstance3D.new()
	_halo.name = "ReceiverGlint"
	_halo.position = _vec(manifest.anchors.Indicator)
	_halo.mesh = QuadMesh.new()
	_halo.material_override = _glint
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.visibility_range_end = 408.
	add_child(_halo)


func set_detail(quality: int) -> void:
	_range = RANGES[clampi(quality, 0, 3)] * (1.35 if kind == "array" else 1.)
	if is_inside_tree():
		_process(0.)


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not _visit:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var d := global_position.distance_to(camera.global_position)
	# All components swap together. Hysteresis keeps the pair stable while
	# walking or driving parallel to the visibility boundary.
	var near := d <= _range + (2. if _visit.visible else -2.)
	if _visit.visible != near:
		_visit.visible = near
		_approach.visible = not near
	_motion = 1. - smoothstep(.52 * _range, .94 * _range, d)
	_halo.scale = Vector3.ONE * clampf(d * .013, .29, 2.56)
	if kind == "array" and near:
		_point_dishes()


func _point_dishes() -> void:
	var drives: Dictionary = manifest.drives
	_parts.DishWest.rotation.x = deg_to_rad(drives.DishWest.end_deg) * _motion * (.5 - .5*cos(.178*_time))
	_parts.DishEast.rotation.x = deg_to_rad(drives.DishEast.end_deg) * _motion * (.5 - .5*cos(.147*_time))


func sample(scanned: bool, open_fraction: float, recovery: float, seconds: float) -> void:
	var open := clampf(open_fraction, 0., 1.)
	var lift := clampf(recovery, 0., 1.)
	var drives: Dictionary = manifest.drives
	_parts.ServiceHatch.rotation.x = deg_to_rad(drives.ServiceHatch.end_deg) * open
	# Refuse to push the cartridge into a closed door, even on a skipped frame.
	_tray_offset = _vec(drives.SampleCassette.travel_m) * (lift if open >= .999 else 0.)
	_parts.SampleCassette.position = _rest.SampleCassette.origin + _tray_offset
	_parts.SampleCassette.visible = lift < 1.
	_time = seconds
	if kind == "array" and _visit.visible:
		_point_dishes()
	var pulse := .5 + .5*cos(seconds * 2.84)
	var tint := Color("80f4dc") if scanned else Color("ffae32")
	var power := 1.95 if scanned else .74 + 3.04*pulse*pulse
	if lift >= 1.:
		tint = Color("334049")
		power = 0.
	_light.albedo_color = tint
	_light.emission = tint
	_light.emission_energy_multiplier = power
	_glint.albedo_color = Color(tint, clampf(power * .26, 0., 1.))
	_halo.visible = lift < 1.


func socket(key: String) -> Vector3:
	assert(manifest.anchors.has(key))
	var local := _vec(manifest.anchors[key])
	if key == "Sample":
		local += _tray_offset
	var world := to_global(local)
	if key == "Stand" and _floor.is_valid():
		world.y = _floor.call(world.x, world.z)
	return world


func _plane(flat: Basis, trial: Basis, ground: Callable) -> Basis:
	# Least squares y = ax + bz + c, using actual pad locations. The second
	# pass accounts for horizontal shortening after pitching and rolling.
	var samples: Array[Vector3] = []
	var mean := Vector3.ZERO
	for contact: Dictionary in manifest.contacts:
		var delta := trial * _vec(contact.position_m)
		var p := global_position + delta
		var v := Vector3(delta.dot(flat.x), ground.call(p.x,p.z), delta.dot(flat.z))
		samples.append(v)
		mean += v
	mean /= float(samples.size())
	var xx := 0.
	var zz := 0.
	var xz := 0.
	var xy := 0.
	var zy := 0.
	for v in samples:
		var w := v - mean
		xx += w.x*w.x
		zz += w.z*w.z
		xz += w.x*w.z
		xy += w.x*w.y
		zy += w.z*w.y
	var det := xx*zz - xz*xz
	if absf(det) < .000001:
		return flat
	var a := (xy*zz - zy*xz)/det
	var b := (zy*xx - xy*xz)/det
	var right := flat * Vector3(1., a, 0.).normalized()
	var up := flat * Vector3(-a, 1., -b).normalized()
	return Basis(right, up, right.cross(up).normalized())


func fit_ground(ground: Callable) -> void:
	assert(ground.is_valid() and is_inside_tree())
	_floor = ground
	var flat := Basis(Vector3.UP, atan2(-global_basis.x.z, global_basis.x.x))
	var tilt := _plane(flat, _plane(flat, flat, ground), ground)
	var y := 0.
	for contact: Dictionary in manifest.contacts:
		var offset := tilt * _vec(contact.position_m)
		var sample_at := global_position + offset
		y += float(ground.call(sample_at.x, sample_at.z)) - offset.y
	global_transform = Transform3D(tilt, Vector3(global_position.x,
			y / float(manifest.contacts.size()), global_position.z))
	# Retract each pad along the local suspension axis. One continuous track
	# has several samples and rests on its lowest support rather than hovering.
	var stops := {}
	for contact: Dictionary in manifest.contacts:
		var offset := _vec(contact.position_m)
		var stroke := 0.
		for pass_index in 3:
			var q := to_global(offset + Vector3.UP * stroke)
			stroke += (float(ground.call(q.x, q.z)) - q.y) / tilt.y.y
		var key: String = contact.node
		stops[key] = minf(stroke, stops.get(key, stroke))
	for key in stops:
		var part := _parts[key] as MeshInstance3D
		part.position = _rest[key].origin + Vector3.UP * clampf(stops[key] - .005, -.102, .102)
