extends Node3D
## S13 raises a short convoy above a live road. Render the same station
## distances seen by the simulation. No switches or cargo are owned here.
const Crossing := preload("res://scripts/sim/crossing.gd")
const Sled := preload("res://scripts/structures/sled.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const MODEL := "res://assets/overpass/overpass.glb"
const SURVEY := "res://assets/overpass/overpass.json"
const SIGNALS := ["InboundSignal", "SpanSignal", "OutboundSignal", "InboundPortalLight",
	"OutboundPortalLight", "SpanGuide", "SpanRoadLight"]
const NEAR := [21.0, 36.0, 58.0, 88.0]
const STATES := [Color("242526"), Color("63cbf8"), Color("64ffe3"), Color("ffa137")]
static var _survey: Dictionary = {}
var _nodes: Dictionary[String, Node3D] = {}
var _lamps: Array[SpotLight3D] = []
var _cars: Array[Sled] = []
var _beacon: StandardMaterial3D
var _state := -1
var _quality := -1
var _physical := true


static func make(physical: bool = true, quality: int = 1) -> Node3D:
	if _survey.is_empty():
		_survey = JSON.parse_string(FileAccess.get_file_as_string(SURVEY))
	var scene := load(MODEL) as PackedScene
	var rig = new()
	rig.name = "SledCrossing"
	rig._physical = physical
	var model := scene.instantiate()
	rig.add_child(model)
	for key: String in _survey.mesh.nodes:
		rig._nodes[key] = model.find_child(key, true, false)
	if physical:
		rig._solids()
	var status := rig._nodes["OverpassStatus"] as MeshInstance3D
	rig._beacon = status.get_active_material(0).duplicate()
	status.set_surface_override_material(0, rig._beacon)
	rig._indicate(0)
	rig.set_quality(quality)
	return rig


static func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _solids() -> void:
	var body := Solid.fixed(self, "Rack")
	for shape: Dictionary in _survey.godot_collision_boxes:
		var part := Solid.box(body, _vector(shape.centre), _vector(shape.size))
		part.name = shape.name
		if shape.has("rotation_degrees"):
			part.rotation_degrees = _vector(shape.rotation_degrees)


func socket(key: String) -> Vector3:
	var marker: Node3D = _nodes.get(key, self)
	if marker.is_inside_tree():
		return marker.global_position
	var point := marker.position
	var parent := marker.get_parent_node_3d()
	while parent != null:
		point = parent.transform * point
		parent = parent.get_parent_node_3d()
	return point


func _add_lamp(key: String, broad: bool) -> void:
	var entry: Dictionary = _survey.lights[key]
	var light := SpotLight3D.new()
	light.name = "Wash" + key
	light.position = _vector(entry.position)
	light.rotation.x = -PI * 0.5
	# Extend the lit road beyond the roof line so approaching traffic is
	# distinguishable in shadow before it reaches the height gauge.
	light.spot_range = float(entry.radius) + (4.20 if broad else 3.30)
	light.spot_angle = 65.0 if broad else 54.0
	light.spot_angle_attenuation = 0.68
	light.spot_attenuation = 1.36
	light.light_energy = float(entry.energy) * (4.25 if broad else 3.05)
	light.light_specular = 0.46
	light.light_color = Color(entry.colour_srgb)
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 33.0
	light.distance_fade_length = 12.0
	light.visible = _state > 0
	add_child(light)
	_lamps.append(light)


func set_quality(level: int) -> void:
	var q := clampi(level, 0, 3)
	if q == _quality:
		return
	_quality = q
	for car in _cars:
		car._threshold = NEAR[q]
	for light in _lamps:
		light.free()
	_lamps.clear()
	if not _physical or q == 0:
		return
	if q == 1:
		_add_lamp("RoadLight1", true)
	else:
		_add_lamp("RoadLight0", false)
		_add_lamp("RoadLight1", false)
		if q == 3:
			_add_lamp("RoadLight2", false)


func _indicate(state: int) -> void:
	if state == _state:
		return
	_state = state
	for key: String in SIGNALS:
		_nodes[key].visible = state > 0
	for light in _lamps:
		light.visible = state > 0
	_beacon.albedo_color = STATES[state]
	_beacon.emission = STATES[state]
	_beacon.emission_enabled = state > 0
	_beacon.emission_energy_multiplier = 2.25 if state == 2 else 1.42


func sample(u: Dictionary, partial: float, eye: Vector3) -> void:
	var live: bool = u.powered and u.enabled and not u.fault and u.deploy <= 0.0
	var moving: bool = live and u.running
	var cars: Array = u.cars
	_indicate(0 if not live else (2 if moving else (1 if cars.is_empty() else 3)))
	while _cars.size() < cars.size():
		var car := Sled.new()
		car.name = "Shuttle%d" % _cars.size()
		car.make({}, NEAR[_quality])
		add_child(car)
		_cars.append(car)
	var limit: float = u.get("exit_s", Crossing.EXIT)
	var travel := Crossing.speed(u) * maxf(0.0, partial) if moving else 0.0
	var motion := 0.0
	for i in _cars.size():
		var sled := _cars[i]
		if i >= cars.size():
			sled.hide()
			continue
		var item: Dictionary = cars[i]
		var s := minf(limit, item.s + travel)
		motion = maxf(motion, s - item.s)
		limit = s - Crossing.GAP
		var reset: bool = not sled.visible or sled.payload != item.item
		sled.show()
		sled.load_carrier(item.item)
		sled.transform = Crossing.pose(s)
		if reset:
			sled.reset_physics_interpolation()
		sled.observe(eye)
		if not sled._distant:
			var angle := fmod(-s / 0.095, TAU)
			for roller in sled.wheels:
				roller.rotation.x = angle
	var phase := fmod(-(u.shaft + motion) / Crossing.DRUM, TAU)
	_nodes["InboundDrum"].rotation.z = phase
	_nodes["OutboundDrum"].rotation.z = phase
