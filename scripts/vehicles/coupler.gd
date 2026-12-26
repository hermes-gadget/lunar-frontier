extends Node3D
## The sealed transfer hardware at Harrier 01 / Halcyon. One assembly follows
## the existing DockRing, the incoming plate rides the extended CaptureRing.
## This rig never commands a spacecraft, changes the manifest or advances time.
const Craft := preload("res://scripts/vehicles/flight_art.gd")
const MODEL := "res://assets/coupler/coupler.glb"
const MANIFEST := "res://assets/coupler/coupler.json"
const RANGES := [15., 20., 27., 34.]
const LINES := ["Oxygen", "Hydrogen"]
const FACE_TOLERANCE := .00015
const DRUM_STEP := PI / 5.
const LATCHES := ["CaptureLatch01","CaptureLatch02","CaptureLatch03","CaptureLatch04"]

var camera_mounts: Dictionary = {}
var parts: Dictionary[String, MeshInstance3D] = {}
var contact := false
var latched := false
var engaged := false

var _source: Craft
var _receiver: Craft
var _fixed: Node3D
var _incoming: Node3D
var _lamps: Array[SpotLight3D] = []
var _latch_ends: Array[Vector3] = []
var _camera_poses: Dictionary[String, Transform3D] = {}
var _travels: Dictionary[String, Vector3] = {}
var _angles: Dictionary[String, float] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _station := Transform3D.IDENTITY
var _ring_end := Vector3.ZERO
var _capacity := 24.
var _stroke_end := .78
var _q := 1
var _light_level := 0.


func setup(harrier: Craft, halcyon: Craft, quality := 1) -> bool:
	if not harrier or not halcyon or harrier.kind != "tanker" or halcyon.kind != "halcyon":
		return false
	var packed := load(MODEL) as PackedScene
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not packed or not data is Dictionary:
		return false
	clear()
	name = "Port01"
	_source = harrier
	_receiver = halcyon
	_fixed = packed.instantiate() as Node3D
	_fixed.name = "Manifold"
	add_child(_fixed)
	_incoming = Node3D.new()
	_incoming.name = "FlyingSeat"
	add_child(_incoming)
	_stroke_end = data.stroke_end
	_capacity = data.ports.Oxygen.capacity_units
	camera_mounts = data.cameras
	for key: String in camera_mounts:
		var meta: Dictionary = camera_mounts[key]
		var pos := Craft.vector(meta.position_m)
		var aim := Craft.vector(meta.aim_m)
		var pose := Basis.looking_at(aim - pos, Craft.vector(meta.up))
		_camera_poses[key] = Transform3D(pose, pos)
	for record: Dictionary in data.nodes:
		var key: String = record.name
		var part := _fixed.find_child(key, true, false) as MeshInstance3D
		if not part:
			push_error("Missing fluid connection part " + key)
			clear()
			return false
		parts[key] = part
		_rest[key] = part.transform
		if key in data.mounts.CaptureRing:
			part.owner = null
			part.reparent(_incoming, false)
		if record.has("drive"):
			var drive: Dictionary = record.drive
			if drive.has("travel_m"):
				_travels[key] = Craft.vector(drive.travel_m)
				_angles[key] = deg_to_rad(float(drive.get("end_deg", 0.)))
	for key: String in LATCHES:
		_latch_ends.append(_receiver.origins[key].origin + Craft.vector(_receiver.drives[key].travel_m))
	_ring_end = _source.origins.CaptureRing.origin + Craft.vector(_source.drives.CaptureRing.travel_m)
	for v: Array in data.lights_m:
		var light := SpotLight3D.new()
		var p := Craft.vector(v)
		var aim := Vector3(p.x*.66, .002, .044)
		light.name = "OxygenTask" if p.x > 0. else "HydrogenTask"
		light.transform = Transform3D(Basis.looking_at(aim - p), p)
		light.light_color = Color("ffdeb2" if p.x > 0. else "c7ddff")
		light.spot_range = .702
		light.spot_angle = 45.
		light.spot_angle_attenuation = .54
		light.light_specular = .48
		light.shadow_enabled = false
		_fixed.add_child(light)
		_lamps.append(light)
	# Soft axial fill from the inspection lens reaches the drums. No
	# luminous beam is drawn between the two enclosed end plates.
	var fill := SpotLight3D.new()
	fill.name = "InspectionLight"
	fill.transform = _camera_poses["ports"]
	fill.light_color = Color("f2f6ff")
	fill.spot_range = .81
	fill.spot_angle = 45.
	fill.spot_angle_attenuation = .84
	fill.light_specular = .115
	fill.shadow_enabled = false
	_fixed.add_child(fill)
	_lamps.append(fill)
	set_quality(quality)
	_placement()
	_light(0.)
	_joint(0.)
	for key: String in LINES:
		_counter(key, 0.)
	return true


func clear() -> void:
	## The two ships are independent of the rig. No children or references
	## are installed on either craft, including during a close shot.
	for item in [_fixed, _incoming]:
		if is_instance_valid(item):
			item.free()
	_fixed = null
	_incoming = null
	_source = null
	_receiver = null
	contact = false
	latched = false
	engaged = false
	_station = Transform3D.IDENTITY
	camera_mounts = {}
	parts.clear()
	_travels.clear()
	_rest.clear()
	_angles.clear()
	_camera_poses.clear()
	_latch_ends.clear()
	_lamps.clear()


func set_quality(q: int) -> void:
	_q = clampi(q, 0, 3)
	for part: MeshInstance3D in parts.values():
		part.visibility_range_end = RANGES[_q]
		part.visibility_range_end_margin = .5
		# Recessed parts are enclosed by the opaque collar. Sub-centimetre
		# shadows through the jaw would add shimmer at orbital sun angles.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lamp in _lamps:
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = RANGES[_q] - 1.5
		lamp.distance_fade_length = 1.25


static func _frame(node: Node3D) -> Transform3D:
	if node.is_inside_tree():
		return node.global_transform
	var t := Transform3D.IDENTITY
	while node:
		t = node.transform * t
		node = node.get_parent_node_3d()
	return t


func _placement() -> void:
	var seat: MeshInstance3D = _source.parts.CaptureRing
	var dock: MeshInstance3D = _receiver.parts.DockRing
	_station = _frame(dock)
	var inlet := _frame(seat)
	var here := _frame(self).affine_inverse()
	_fixed.transform = here * _station
	_incoming.transform = here * inlet
	_fixed.visible = dock.visible and _receiver.visible
	_incoming.visible = seat.visible and _source.visible and _source.built.get("Transfer", false)
	var join := _station.affine_inverse() * inlet
	contact = _fixed.visible and _incoming.visible and join.origin.length() < FACE_TOLERANCE
	contact = contact and (join.basis.x-Vector3.RIGHT).length() < .0001
	contact = contact and (join.basis.y-Vector3.UP).length() < .0001
	contact = contact and (join.basis.z-Vector3.BACK).length() < .0001
	contact = contact and seat.position.distance_to(_ring_end) < FACE_TOLERANCE
	latched = contact
	if latched:
		for i in LATCHES.size():
			var clamp_arm: MeshInstance3D = _receiver.parts[LATCHES[i]]
			if not clamp_arm.visible or clamp_arm.position.distance_to(_latch_ends[i]) >= FACE_TOLERANCE:
				latched = false
				break
	_light_level = 1. - smoothstep(1.36, 3.2, join.origin.length())
	for lamp in _lamps:
		lamp.visible = _incoming.visible and _light_level > 0.


func _joint(stroke: float) -> void:
	var safe := clampf(stroke,0.,1.) if latched and is_finite(stroke) else 0.
	var reach := smoothstep(0., _stroke_end, safe)
	var turn := smoothstep(_stroke_end, 1., safe)
	for key: String in _travels:
		var rest := _rest[key]
		parts[key].transform = Transform3D(Basis(Vector3.UP, _angles[key]*turn) * rest.basis,
			rest.origin + _travels[key]*reach)
	engaged = safe == 1.
	parts.Verified.visible = engaged


func _counter(key: String, units: float) -> void:
	# A pawl advances a number wheel in the last fifth of each delivered
	# unit. The tens wheel moves only on the two carry transitions.
	var whole := floori(units)
	var step := smoothstep(.79, 1., units - whole)
	var carry := step if whole % 10 == 9 else 0.
	parts[key+"Ones"].rotation.x = DRUM_STEP * (whole % 10 + step)
	parts[key+"Tens"].rotation.x = DRUM_STEP * (floorf(whole*.1) + carry)
	var scale_bar := parts[key+"Scale"]
	scale_bar.scale.x = maxf(.0001, units / _capacity)
	scale_bar.visible = units > 0.


func sample(stroke: float, oxygen_received: float, hydrogen_received: float, seconds: float) -> void:
	## Stroke is independent of the latches and cannot move without all four.
	## The two absolute counters persist on retraction, release and departure.
	if not is_instance_valid(_source) or not is_instance_valid(_receiver):
		clear()
		return
	_placement()
	_joint(stroke)
	for key: String in LINES:
		var input := oxygen_received if key == "Oxygen" else hydrogen_received
		var units := clampf(input, 0., _capacity) if is_finite(input) else 0.
		_counter(key, units)
		var present := bool(_source.built.get(key+"Tank", false))
		for i in range(1,9):
			_source.parts[key+"%02d"%i].visible = present and _capacity - units >= 3. * i
	_light(seconds)


func _light(seconds: float) -> void:
	var phase := fposmod(seconds, 2.8) / 2.8 if is_finite(seconds) else 0.
	_lamps[0].light_energy = .35 * _light_level
	_lamps[1].light_energy = .35 * _light_level
	_lamps[2].light_energy = (.45 + .019*sin(TAU*phase) if engaged else .45) * _light_level


func field_of_view(key: String, aspect := 16. / 9.) -> float:
	## At 16:10 or 4:3 retain both witness marks and the two shoulders.
	var degrees: float = camera_mounts[key].vertical_fov_deg
	if not is_finite(aspect) or aspect >= 16. / 9.:
		return degrees
	var f := tan(deg_to_rad(degrees) * .5) * 16. / (9. * maxf(aspect, .75))
	return rad_to_deg(2. * atan(f))


func view(key: String) -> Transform3D:
	## World camera transform. Pair with the near plane and vertical field
	## of view in camera_mounts[key]. Call after sample() for a moving frame.
	return _station * _camera_poses.get(key, Transform3D.IDENTITY)
