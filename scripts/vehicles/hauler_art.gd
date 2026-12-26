extends Node3D
## Visual-only Tern H8. The route, timetable and inventory live outside this rig.
## All animated inputs are absolute, so the fleet can scrub either direction.
const MODEL_PATH := "res://assets/hauler/tern_h8.glb"
const REAR_OPTICS := preload("res://shaders/tern_lenses.gdshader")
const STRIP_Z := 3.5
const RADIUS := 0.694
const TRACK := 1.714
const AXLES := [-2.61, -0.87, 0.87, 2.61]
const MAX_YAW := 0.167
const MIN_TURN := TRACK + 2.61 / tan(MAX_YAW)
const ORDER := [4, 3, 5, 1, 7, 0, 8, 2, 6]
const SLIDE := 1.846
const LIFT := 0.268
const TETHER_LENGTH := 64.0
const TETHER_PITCH := 0.12
const TETHER_TIP := 0.149
const SIDES := ["L", "R"]
const JACKS := ["FL", "FR", "RL", "RR"]

var model: Node3D
var wheels: Array[Node3D] = []
var pivots: Array[Node3D] = []
var springs: Array[Node3D] = []
var slots: Array[Node3D] = []
var road_lamps: Array[SpotLight3D] = []
var reverse_lamps: Array[SpotLight3D] = []
var _rear_optics: ShaderMaterial
var work_lamps: Array[SpotLight3D] = []
var _nodes: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _substitutions: Dictionary[int, Node3D] = {}
var _lens_slots: Array[Dictionary] = []
var _transfers := PackedFloat32Array([0.0, 0.0, 0.0])
var _tether: MultiMeshInstance3D
var _plug: Node3D
var _drum: Node3D


func make(quality := 1) -> void:
	if model != null:
		return
	name = "TernH8"
	var scene := load(MODEL_PATH) as PackedScene
	assert(scene != null, "Import the Tern H8 GLB before using its rig.")
	model = scene.instantiate() as Node3D
	add_child(model)
	for child: Node3D in model.find_children("*", "Node3D", true, false):
		_nodes[child.name] = child
		_rest[child.name] = child.position
		if child is MeshInstance3D:
			_find_lenses(child)
	for axle in 4:
		for side: String in SIDES:
			var key := str(axle + 1) + side
			wheels.append(_nodes["Wheel_" + key])
			pivots.append(_nodes["Steer_" + key])
			springs.append(_nodes["Suspension_" + key])
	for i in 9:
		slots.append(_nodes["Cargo_%02d" % (i + 1)])
	for side: String in SIDES:
		var sign_x := -1.0 if side == "L" else 1.0
		_lamp("Beam_" + side, Vector3(0.11 * sign_x, -0.19, -1), 29, 59, 26, false, quality)
		_lamp("Reverse_" + side, Vector3(0.14 * sign_x, -0.19, 1), 31, 52, 23, false, quality, true)
		_lamp("Work_" + side, Vector3(0.16 * sign_x, -0.47, -1), 43, 32, 22, true, quality)
		_lamp("Apron_" + side, Vector3(sign_x, -0.53, -1.3), 55, 13, 9, true, quality)
	_plug = _nodes["TetherPlug"]
	_drum = _nodes["Drum"]
	_nodes["TetherSection"].visible = false
	set_lights(false)
	set_work_lights(false)
	set_cargo(0)


func _find_lenses(part: MeshInstance3D) -> void:
	for index in part.mesh.get_surface_count():
		var mat := part.mesh.surface_get_material(index) as BaseMaterial3D
		if not mat or mat.resource_name not in ["H8_Lamp", "H8_Exchange"]:
			continue
		if part.name == "FairleadFrame":
			_rear_strips(part, index)
			continue
		var unlit := mat.duplicate() as BaseMaterial3D
		unlit.emission_enabled = false
		unlit.albedo_color = Color("464f58")
		var work := part.name in ["NavigationHead", "ServiceBridge"]
		_lens_slots.append({"mesh": part, "index": index, "work": work, "off": unlit})


func _rear_strips(frame: MeshInstance3D, surface: int) -> void:
	# Each rear cluster has four red bars and one clear window. The white
	# windows are offset to the right within both clusters, not mirrored.
	_rear_optics = ShaderMaterial.new()
	_rear_optics.shader = REAR_OPTICS
	_rear_optics.set_shader_parameter("strip_z", STRIP_Z)
	frame.set_surface_override_material(surface, _rear_optics)
	var points: PackedVector3Array = frame.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	for side: String in SIDES:
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for point in points:
			if point.z < STRIP_Z or (point.x < 0.) != (side == "L"):
				continue
			lo = lo.min(point)
			hi = hi.max(point)
		assert(lo.is_finite(), "Missing H8 reverse strip " + side)
		var socket := Marker3D.new()
		socket.name = "Reverse_" + side
		socket.position = frame.transform * Vector3((lo.x+hi.x)*.5, (lo.y+hi.y)*.5, hi.z+.045)
		model.add_child(socket)
		_nodes[socket.name] = socket


func _lamp(key: String, direction: Vector3, angle: float, reach: float, energy: float,
		work: bool, quality: int, reverse := false) -> void:
	var beam := SpotLight3D.new()
	beam.name = key + "_Light"
	beam.position = _nodes[key].position
	beam.basis = Basis.looking_at(direction.normalized())
	beam.spot_range = reach
	beam.spot_angle = angle
	beam.spot_angle_attenuation = 1.42
	beam.spot_attenuation = 1.26
	beam.light_energy = energy
	beam.light_color = Color("e3f4ff") if work else Color("fff4de")
	beam.shadow_enabled = quality >= 3 and not work
	add_child(beam)
	if work:
		work_lamps.append(beam)
	elif reverse:
		reverse_lamps.append(beam)
	else:
		road_lamps.append(beam)


func _lenses(work: bool, on: bool) -> void:
	for item: Dictionary in _lens_slots:
		if item.work == work:
			item.mesh.set_surface_override_material(item.index, null if on else item.off)


func set_lights(on: bool, reverse := false) -> void:
	for lamp in road_lamps:
		lamp.visible = on and not reverse
	for lamp in reverse_lamps:
		lamp.visible = on and reverse
	_lenses(false, on and not reverse)
	_rear_optics.set_shader_parameter("rear_on", on and reverse)


func set_work_lights(on: bool) -> void:
	for lamp in work_lamps:
		lamp.visible = on
	_lenses(true, on)
	_rear_optics.set_shader_parameter("apron_on", on)


func set_light_quality(level: int) -> void:
	for light in road_lamps:
		light.shadow_enabled = level >= 3
	for light in reverse_lamps:
		light.shadow_enabled = level >= 3


func set_scanner(yaw: float) -> void:
	_nodes["Scanner"].rotation.y = yaw


func move_wheel(index: int, height: float, steer: float, phase: float) -> void:
	springs[index].position.y = clampf(height, RADIUS - 0.16, RADIUS + 0.069)
	pivots[index].rotation.y = clampf(steer, -MAX_YAW, MAX_YAW)
	wheels[index].rotation.x = -phase
	var front := (index & 1) + (4 if index >= 4 else 0)
	var a := springs[front].position.y
	var b := springs[front + 2].position.y
	var key := "Bogie_" + ("F" if index < 4 else "R") + str(SIDES[index % 2])
	_nodes[key].position.y = _rest[key].y + (a + b) * 0.5 - RADIUS
	_nodes[key].rotation.x = atan2(a - b, 1.74)


func set_travel(metres: float, steering := 0.0, travel := PackedFloat32Array()) -> void:
	# Positive steering turns right. Optional travel values are signed metres.
	var curvature := clampf(steering, -1.0, 1.0) / MIN_TURN
	for i in 8:
		var z: float = AXLES[i >> 1]
		var x := TRACK if i % 2 else -TRACK
		var yaw := atan(curvature * z / (1.0 - curvature * x))
		var height := RADIUS + (travel[i] if i < travel.size() else 0.0)
		move_wheel(i, height, yaw, fposmod(metres / RADIUS, TAU))


func set_cargo(amount: int, capacity := 9) -> void:
	# Distribute partial loads symmetrically about the centre of the hauler.
	var count := clampi(ceili(9.0 * amount / maxi(1, capacity)), 0, 9)
	for i in 9:
		slots[ORDER[i]].visible = i < count


func set_bay_cargo(bay: int, count: int) -> void:
	for j in 3:
		slots[bay * 3 + [1, 0, 2][j]].visible = j < count


func set_slot_scene(index: int, scene: PackedScene) -> void:
	# Supply an industrial cargo scene rooted at its underside. Pass null to
	# return to the embedded sealed pod. Ownership remains with this instance.
	if _substitutions.has(index):
		_substitutions[index].queue_free()
		_substitutions.erase(index)
	var suffix := "%02d" % (index + 1)
	_nodes["Pod_" + suffix].visible = scene == null
	_nodes["Manifest_" + suffix].visible = scene == null
	if scene:
		var replacement := scene.instantiate() as Node3D
		slots[index].add_child(replacement)
		_substitutions[index] = replacement


func slot_transform(index: int) -> Transform3D:
	return slots[index].global_transform


func set_transfer(bay: int, progress: float, side := -1, reach:=SLIDE*2.,
		height_at := Callable()) -> void:
	# One table per exchange. 0 = secure, 1 = presented at the dock. Reverse to
	# retrieve the tray after the caller has transferred inventory and visuals.
	var t := clampf(progress, 0.0, 1.0)
	_transfers[bay] = t
	var suffix := str(bay + 1)
	var clear := smoothstep(0.19, 0.34, t)
	var rise := smoothstep(0.30, 0.43, t) * (1.0 - smoothstep(0.84, 1.0, t))
	var slide := smoothstep(0.44, 0.83, t) * .5 * clampf(reach,0.,SLIDE*2.) * (-1.0 if side < 0 else 1.0)
	for letter: String in SIDES:
		_nodes["Lock_" + suffix + letter + "A"].rotation.x = -PI * 0.5 * clear
		_nodes["Lock_" + suffix + letter + "F"].rotation.x = PI * 0.5 * clear
	_nodes["Lift_" + suffix].position.y = LIFT * rise
	_nodes["StageA_" + suffix].position.x = slide
	_nodes["StageB_" + suffix].position.x = slide
	var farthest := maxf(_transfers[0], maxf(_transfers[1], _transfers[2]))
	var extension := smoothstep(0.0, 0.15, farthest)
	var lower := smoothstep(0.15, 0.30, farthest)
	for key: String in JACKS:
		var arm := "Outrigger_" + key
		var sign_x := -1.0 if key.ends_with("L") else 1.0
		_nodes[arm].position.x = _rest[arm].x + sign_x * 0.852 * extension
		# The origin of a fully extended shoe sits 109 mm above its tread.
		# Fit along the inclined ram axis. Two samples account for its small
		# horizontal displacement as it extends on a banked apron.
		var contact := 0.
		if lower > 0. and height_at.is_valid():
			var foot := _nodes[arm].position
			for pass_index in 2:
				foot.y = contact
				var at := to_global(foot)
				contact += (float(height_at.call(at.x, at.z)) - at.y) / global_basis.y.y
			# Retain overlap in the telescoping tubes at full extension.
			contact = clampf(contact, -.19, .64)
		for prefix: String in ["Ram1_", "Ram2_", "Shoe_"]:
			var part := prefix + key
			var stroke := 0.288 if prefix == "Ram1_" else (0.575 if prefix == "Ram2_" else 0.865)
			_nodes[part].position.y = _rest[part].y - stroke * lower * (1. - contact / .865)


func stow_tether() -> void:
	if _tether:
		_tether.visible = false
	_plug.position = _rest["TetherPlug"]
	_plug.basis = Basis.IDENTITY
	_drum.rotation.x = 0.0


func set_tether(target_world: Vector3, amount := 1.0) -> void:
	# Modelled fittings and repeated cable sections, sagging under their own
	# weight. Call again when a docking endpoint moves.
	var outlet := _nodes["Fairlead"].position
	var delta := to_local(target_world) - outlet
	var distance := minf(delta.length() - TETHER_TIP, TETHER_LENGTH) * clampf(amount, 0.0, 1.0)
	if distance < 0.01:
		stow_tether()
		return
	if _tether == null:
		var span := MultiMesh.new()
		span.transform_format = MultiMesh.TRANSFORM_3D
		span.mesh = (_nodes["TetherSection"] as MeshInstance3D).mesh
		span.instance_count = ceili(TETHER_LENGTH / TETHER_PITCH)
		_tether = MultiMeshInstance3D.new()
		_tether.name = "DockingCable"
		_tether.multimesh = span
		add_child(_tether)
	_tether.visible = true
	var line := delta.normalized() * distance
	var sag := minf(minf(distance * 0.10, 0.62), maxf(0.0, minf(outlet.y, outlet.y + line.y) - 0.085))
	var count := maxi(1, ceili(distance / TETHER_PITCH))
	_tether.multimesh.visible_instance_count = count
	var last := outlet
	var length := 0.0
	for i in count:
		var t := float(i + 1) / count
		var cursor := outlet + line * t - Vector3.UP * (4.0 * sag * t * (1.0 - t))
		var segment := cursor - last
		var axis := segment.normalized()
		var up := Vector3.RIGHT if absf(axis.y) > 0.98 else Vector3.UP
		var rot := Basis.looking_at(axis, up)
		rot.z *= segment.length() / TETHER_PITCH
		_tether.multimesh.set_instance_transform(i, Transform3D(rot, last))
		last = cursor
		length += segment.length()
	var tip := line.normalized()
	var tip_up := Vector3.RIGHT if absf(tip.y) > 0.98 else Vector3.UP
	_plug.transform = Transform3D(Basis.looking_at(-tip, tip_up), last)
	_drum.rotation.x = -length / 0.471
