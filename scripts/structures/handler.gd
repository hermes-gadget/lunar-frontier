extends Node3D
## D01 side-transfer lift. The parent owns stock, safety holds and the H8.
## All poses are functions of progress so a paused cycle can resume exactly.

const MODEL := "res://assets/harbor/handler.glb"
const SECONDS := 9.5
const DOCK_Z := -5.8
const STROKE := 2.10
const HANDOVER := 0.334
const LAND := 0.755
const PAD := Vector3(0.8, 1.197, -1.375)
const PRESENT_Z := -2.76
const CRUISE := 4.07
const SLOT_Y := 2.065
const BAYS := [-1.032, 0.367, 1.766]
const LINE_TOP := 5.725
const GRIP_HEIGHT := 1.274
const LINE_SPAN := LINE_TOP - CRUISE - GRIP_HEIGHT
const FINGER := 0.009
const SLAT_COUNT := 12
const BEND := 2.24
const ROLLER := 0.132
const FRONT := -1.956
const MOTORS := ["ReachA", "ReachB", "Beam", "Trolley", "Lines", "Spreader",
		"WestJaw", "EastJaw", "DrawerA", "DrawerB", "Receipt"]

var freight: Node3D
var _sample: PackedScene
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _slats: Array[Node3D] = []
var _working: Node3D
var _light: SpotLight3D


static func make(depot: Node3D, quality: int = 1) -> Node3D:
	var source := load(MODEL) as PackedScene
	if source == null:
		push_error("D01 handler model is missing at " + MODEL)
		return null
	var device = new()
	device.name = "HarborHandler"
	var model := source.instantiate() as Node3D
	device.add_child(model)
	device._setup(model, quality)
	depot.add_child(device)
	return device


static func occupied_bounds() -> Array[AABB]:
	# Transfer strip, overhead return, shutter slot and both outer jack tips.
	return [
		AABB(Vector3(-2.50, 0.0, -7.85), Vector3(5.0, 7.08, 6.02)),
		AABB(Vector3(-2.50, 3.33, -1.84), Vector3(5.0, 3.75, 3.84)),
		AABB(Vector3(0.185, 1.08, -1.99), Vector3(1.23, 1.382, 1.151)),
		AABB(Vector3(-1.951, 0.0, -8.863), Vector3(0.422, 1.8, 1.28)),
		AABB(Vector3(1.529, 0.0, -8.863), Vector3(0.422, 1.8, 1.28)),
	]


static func intersects(local_feet: Vector3, radius: float = 0.45, height: float = 2.0) -> bool:
	for box in occupied_bounds():
		if local_feet.y > box.end.y or local_feet.y + height < box.position.y:
			continue
		var dx := local_feet.x - clampf(local_feet.x, box.position.x, box.end.x)
		var dz := local_feet.z - clampf(local_feet.z, box.position.z, box.end.z)
		if dx * dx + dz * dz <= radius * radius:
			return true
	return false


static func _time(progress: float, loading: bool) -> float:
	var t := clampf(progress, 0.0, 1.0) if is_finite(progress) else 0.0
	return 1.0 - t if loading else t


static func table_at(progress: float, loading: bool = false) -> float:
	var t := _time(progress, loading)
	return smoothstep(0.016, 0.236, t) - smoothstep(0.438, 0.635, t)


static func carrier_has_load(progress: float, loading: bool = false) -> bool:
	return _time(progress, loading) < HANDOVER


func _setup(model: Node3D, quality: int) -> void:
	for key: String in MOTORS:
		var obj := model.find_child(key, true, false) as Node3D
		_parts[key] = obj
		_rest[key] = obj.position
	for i in SLAT_COUNT:
		_slats.append(model.find_child("Shutter%02d" % i, true, false) as Node3D)
	_working = model.find_child("TransferLive", true, false) as Node3D
	set_quality(quality)
	set_idle()


func set_quality(quality: int) -> void:
	if quality <= 0:
		if _light != null:
			_light.free()
			_light = null
	elif _light == null:
		_light = SpotLight3D.new()
		_light.name = "CargoPool"
		_parts["Trolley"].add_child(_light)
		_light.position = Vector3(0, -0.068, -0.366)
		_light.rotation.x = -PI * 0.5 - 0.055
		_light.light_color = Color("e3f7ff")
		_light.light_energy = 3.52
		_light.spot_range = 6.3
		_light.spot_angle = 43
		_light.shadow_enabled = false
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 21
		_light.distance_fade_length = 12
		_light.visible = _working.visible


func set_payload(scene: PackedScene) -> void:
	if scene == _sample and is_instance_valid(freight):
		return
	if is_instance_valid(freight):
		freight.free()
	freight = null
	_sample = scene
	if scene != null:
		freight = scene.instantiate() as Node3D
		freight.name = "TransferFreight"
		freight.visible = false
		add_child(freight)


func set_idle() -> void:
	set_cycle(0, 1, 0.0)


func set_cycle(slot: int, heading: int, progress: float, loading: bool = false,
		presented := Transform3D.IDENTITY) -> void:
	var t := _time(progress, loading)
	var sign_x := 1.0 if heading >= 0 else -1.0
	var index := clampi(slot, 0, 8)
	var truck_x: float = -sign_x * BAYS[floori(index / 3.0)]
	var truck_z := DOCK_Z + STROKE + sign_x * (index % 3 - 1) * 0.873
	var truck_y := SLOT_Y
	var nominal := Basis(Vector3.UP, -sign_x * PI * .5)
	var fit := Basis.IDENTITY
	if presented != Transform3D.IDENTITY:
		truck_x = presented.origin.x
		truck_z = presented.origin.z
		truck_y = presented.origin.y
		fit = (presented.basis * nominal.transposed()).orthonormalized()
	# The trolley stays high while traversing. Lower only over a fully
	# presented pallet or over the receiving drawer on the clear apron.
	var approach := smoothstep(0.004, 0.232, t)
	var cross := smoothstep(0.435, 0.639, t)
	var park := smoothstep(0.902, 1.0, t)
	var dx := (truck_x - PAD.x) * (approach - cross)
	var dz := (truck_z - PAD.z) * approach + (PRESENT_Z - truck_z) * cross
	dz += (PAD.z - PRESENT_Z) * park
	var at_truck := smoothstep(0.234, 0.316, t) - smoothstep(HANDOVER, 0.435, t)
	var at_depot := smoothstep(0.639, LAND, t) - smoothstep(0.777, 0.914, t)
	var dy := (truck_y - CRUISE) * at_truck + (PAD.y - CRUISE) * at_depot
	var grip := FINGER * (smoothstep(0.316, HANDOVER, t) - smoothstep(LAND, 0.777, t))
	# Match the tilted load for contact, then level it during the lift.
	# Keep the overhead trolley above the centre of the suspension points.
	var tilt := Basis.IDENTITY.slerp(fit, at_truck)
	var top := (tilt.y - Vector3.UP) * GRIP_HEIGHT
	var reach := Vector3(0, 0, dz + top.z)
	var horizontal := Vector3(dx + top.x, 0, dz + top.z)
	var head := Vector3(dx, dy, dz)
	_move("ReachA", reach * 0.5)
	_move("ReachB", reach)
	_move("Beam", reach)
	_move("Trolley", horizontal)
	_move("Lines", horizontal)
	_parts["Lines"].scale.y = (LINE_SPAN - dy - top.y) / LINE_SPAN
	_move("Spreader", head)
	_move("WestJaw", head + tilt.x * grip)
	_move("EastJaw", head - tilt.x * grip)
	for key in ["Spreader", "WestJaw", "EastJaw"]:
		_parts[key].basis = tilt
	# The empty drawer can approach underneath the H8. Its load does not
	# descend until the vehicle table and locks have fully retracted.
	var out := smoothstep(0.377, 0.606, t) - smoothstep(0.841, 0.934, t)
	var slide := Vector3(0, 0, out * (PRESENT_Z - PAD.z))
	_move("DrawerA", slide / 3.0)
	_move("DrawerB", slide * (2.0 / 3.0))
	_move("Receipt", slide)
	_shutter(smoothstep(0.124, 0.343, t) - smoothstep(0.941, 1.0, t))
	if freight != null:
		freight.basis = tilt * nominal
		freight.position = Vector3(PAD.x, CRUISE, PAD.z) + head if t < LAND else PAD + slide
		freight.visible = t >= HANDOVER and t < 1.0
	_working.visible = t > 0.0 and t < 1.0
	if _light != null:
		_light.visible = _working.visible


func _move(key: String, offset: Vector3) -> void:
	_parts[key].position = _rest[key] + offset


func _shutter(opening: float) -> void:
	var bend_length := PI * 0.5 * ROLLER
	for i in _slats.size():
		var s := 1.109 + (i + 0.5) * 0.094 + 1.173 * opening - BEND
		var angle := clampf(s / ROLLER, 0.0, PI * 0.5)
		var y := BEND + minf(s, 0.0) + ROLLER * sin(angle)
		var z := FRONT + maxf(s - bend_length, 0.0) + ROLLER * (1.0 - cos(angle))
		_slats[i].position = Vector3(PAD.x, y, z)
		_slats[i].rotation.x = angle
