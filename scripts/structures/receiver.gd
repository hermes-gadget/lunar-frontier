extends Node3D
## O11 Meridian. The simulation supplies a local vector and a link state.
## This rig owns only the physical envelope, aiming, indicators and task lights.

const MODEL := "res://assets/meridian/receiver.glb"
const UNAVAILABLE := 0
const ACQUIRING := 1
const ACTIVE := 2
const LOW_STOP := PI / 12.0
const HIGH_STOP := PI / 2.0
const AZIMUTH_RATE := 0.593412 # 34 degrees/s
const ELEVATION_RATE := 0.349066 # 20 degrees/s
const LOCK_COS := 0.9999143276 # 0.75 degrees
const SOCKET_NAMES := [
	"PowerPort", "DataPort", "OperatorPanel", "OperatorStand", "StatusLamp",
	"FieldLight", "ServiceLight", "HeadCentre", "Sightline", "GuideCamera"
]
const LAMP_NAMES := ["WaitLamp", "SeekLamp", "LinkLamp"]
const DARK_NAMES := ["DarkMarks", "YokeMarks", "FaceMarks"]

var _azimuth: Node3D
var _elevation: Node3D
var _sockets: Dictionary[String, Node3D] = {}
var _lamps: Array[Node3D] = []
var _marks: Array[Node3D] = []
var _work: SpotLight3D
var _rear: SpotLight3D
var _yaw := 0.0
var _pitch := deg_to_rad(28.0)
var _state := -1
var _shade := -1.0


static func make(physical: bool = true, quality: int = 1) -> Node3D:
	var source := load(MODEL) as PackedScene
	if source == null:
		push_error("O11 receiver model is missing at " + MODEL)
		return null
	var station = new()
	station.name = "Meridian"
	var model := source.instantiate() as Node3D
	station.add_child(model)
	if physical:
		station._add_solids()
	station.configure(model, quality if physical else 0)
	return station


func configure(model: Node3D, quality: int = 1) -> void:
	_azimuth = model.find_child("Azimuth", true, false) as Node3D
	_elevation = _azimuth.get_node("Elevation") as Node3D
	_sockets.clear()
	for key: String in SOCKET_NAMES:
		_sockets[key] = model.find_child(key, true, false) as Node3D
	_lamps.clear()
	for key: String in LAMP_NAMES:
		_lamps.append(model.find_child(key, true, false) as Node3D)
	_marks.clear()
	for key: String in DARK_NAMES:
		_marks.append(model.find_child(key, true, false) as Node3D)
	_yaw = _azimuth.rotation.y
	_pitch = _elevation.rotation.x
	_state = -1
	_shade = -1.0
	set_quality(quality)
	set_link(Vector3.ZERO, UNAVAILABLE, 0.0)


func set_link(local_direction: Vector3, state: int, shade: float, delta: float = 0.0) -> void:
	# A dropped fix holds the last safe attitude. Below-stop targets are
	# allowed for acquisition but cannot display successful power transfer.
	var next_state := state if state >= UNAVAILABLE and state <= ACTIVE else UNAVAILABLE
	var length_sq := local_direction.length_squared()
	if is_finite(length_sq) and length_sq > 1.0e-12:
		var ray := local_direction / sqrt(length_sq)
		var target_yaw := _yaw
		if ray.x * ray.x + ray.z * ray.z > 1.0e-8:
			target_yaw = atan2(-ray.x, -ray.z)
		var elevation := asin(clampf(ray.y, -1.0, 1.0))
		var target_pitch := clampf(elevation, LOW_STOP, HIGH_STOP)
		if delta > 0.0 and is_finite(delta):
			_yaw = wrapf(rotate_toward(_yaw, target_yaw, AZIMUTH_RATE * delta), -PI, PI)
			_pitch = move_toward(_pitch, target_pitch, ELEVATION_RATE * delta)
		else:
			_yaw = target_yaw
			_pitch = target_pitch
		_azimuth.rotation = Vector3(0.0, _yaw, 0.0)
		_elevation.rotation = Vector3(_pitch, 0.0, 0.0)
		if elevation < LOW_STOP - 1.0e-6:
			next_state = UNAVAILABLE
		elif next_state == ACTIVE:
			var aim := _azimuth.basis * (-_elevation.basis.z)
			if aim.dot(ray) < LOCK_COS:
				next_state = ACQUIRING
	else:
		next_state = UNAVAILABLE
	if next_state != _state:
		_state = next_state
		for i in _lamps.size():
			_lamps[i].visible = i == _state
	var light := clampf(shade, 0.0, 1.0) if is_finite(shade) else 0.0
	if not is_equal_approx(light, _shade):
		_illuminate(light)


func socket(key: String) -> Vector3:
	# A construction preview can be queried before it enters the scene tree.
	var anchor: Node3D = _sockets.get(key, self)
	if anchor.is_inside_tree():
		return anchor.global_position
	var p := anchor.position
	var ancestor := anchor.get_parent_node_3d()
	while ancestor != null:
		p = ancestor.transform * p
		ancestor = ancestor.get_parent_node_3d()
	return p


func set_quality(quality: int) -> void:
	if quality >= 1 and _work == null:
		_work = _downlight("PanelWash", "FieldLight", -103.0, 2.82, 65.0)
	if quality >= 2 and _rear == null:
		_rear = _downlight("ServiceWash", "ServiceLight", -135.0, 3.8, 49.0)
	if quality < 1 and _work != null:
		_work.free()
		_work = null
	if quality < 2 and _rear != null:
		_rear.free()
		_rear = null
	_illuminate(maxf(0.0, _shade))


func _downlight(label: String, mount: String, angle: float, reach: float, cone: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = label
	add_child(light)
	light.position = _sockets[mount].position
	light.rotation.x = deg_to_rad(angle)
	light.spot_range = reach
	light.spot_angle = cone
	light.spot_angle_attenuation = 0.72
	light.light_color = Color("ffe2bb")
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 21.0
	light.distance_fade_length = 9.0
	return light


func _illuminate(shade: float) -> void:
	_shade = shade
	var power := smoothstep(0.08, 0.84, shade)
	for mark in _marks:
		mark.visible = power > 0.03
	if _work != null:
		_work.visible = power > 0.01
		_work.light_energy = 0.62 * power
	if _rear != null:
		_rear.visible = power > 0.01
		_rear.light_energy = 1.1 * power


func _add_solids() -> void:
	var base := StaticBody3D.new()
	base.name = "ReceiverBody"
	base.collision_layer = 1
	base.collision_mask = 1
	add_child(base)
	# Conservative fixed envelopes keep every bearing angle safe without a
	# moving collider pushing a player who is using the stationary switches.
	_cylinder(base, "MovingEnvelope", Vector3(0, 4.5835, 0), 2.876, 5.333)
	_cylinder(base, "SlewBase", Vector3(0, 0.968, 0), 1.709, 1.936)
	_box(base, "Switchboard", Vector3(0, 0.911, -2.109), Vector3(3.277, 1.822, 1.638))
	_box(base, "Outrigger", Vector3(0, 0.443, -1.015), Vector3(4.103, 0.886, 1.399))
	_box(base, "RearLeg", Vector3(0, 0.591, 1.982), Vector3(1.193, 1.182, 1.702))
	_cylinder(base, "WestFoot", Vector3(-2.03, 0.375, -1.312), 0.498, 0.75)
	_cylinder(base, "EastFoot", Vector3(2.03, 0.375, -1.312), 0.498, 0.75)


func _cylinder(base: StaticBody3D, label: String, p: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_attach(base, label, p, shape)


func _box(base: StaticBody3D, label: String, p: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_attach(base, label, p, shape)


func _attach(base: StaticBody3D, label: String, p: Vector3, shape: Shape3D) -> void:
	var collider := CollisionShape3D.new()
	collider.name = label
	collider.shape = shape
	collider.position = p
	base.add_child(collider)
