extends SceneTree
## Compare the imported presentation at arbitrary times to the Blender master.

const Handler := preload("res://scripts/structures/handler.gd")
const SHUTTERS := [0, 5, 11]
const EPS := 0.00004

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_exercise")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures <= 12:
			push_error(message)


func v3(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


func interlock(manifest: Dictionary) -> void:
	var boxes := Handler.occupied_bounds()
	var expected: Array = manifest.handling.occupied_aabbs
	check(expected.size() == boxes.size(), "Sweep region count")
	for i in boxes.size():
		var from_manifest := AABB(v3(expected[i][0]), v3(expected[i][1]))
		check(boxes[i].is_equal_approx(from_manifest), "Sweep region changed")
		check(Handler.intersects(boxes[i].get_center(), 0.0, 0.0), "Box centre lost")
	# The existing vehicle and depot collision own their static envelopes.
	for spot: Vector3 in [Vector3(1.73, 0, -8.63), Vector3(-1.73, 0, -8.63),
			Vector3(-1.75, 0, -2.827), Vector3(0.8, 0, -2.76),
			Vector3(2.93, 0.1, -5.55), Vector3(0, 2.32, 1.18)]:
		check(Handler.intersects(spot), "Missed intrusion at " + str(spot))
	for spot: Vector3 in [Vector3(2.97, 0, -5.55), Vector3(1.73, 0, -9.51),
			Vector3(-1.73, 1.9, -8.63), Vector3(0.0, 0.0, -8.54),
			Vector3(2.84, 0, -8.19), Vector3(0, 7.21, -2.75)]:
		check(not Handler.intersects(spot), "False interlock at " + str(spot))
	check(Handler.intersects(Vector3(-3.89, 0, -3.8), 1.45, 2.5), "Wide rover")
	check(not Handler.intersects(Vector3(-3.89, 0, -3.8), 1.3, 2.5), "Rover off apron")


func presentation(device: Handler, depot: Node3D) -> void:
	var reference: Array = JSON.parse_string(FileAccess.get_file_as_string(
			"res://tests/harbor/poses.json"))
	var motors: Dictionary[String, Node3D] = {}
	var rest: Dictionary[String, Vector3] = {}
	for name: String in Handler.MOTORS:
		var element := device.find_child(name, true, false) as Node3D
		motors[name] = element
		rest[name] = element.position
	var blind: Array[Node3D] = []
	for i in SHUTTERS:
		blind.append(device.find_child("Shutter%02d" % i, true, false) as Node3D)
	var live := device.find_child("TransferLive", true, false) as Node3D
	var lamp := device.find_child("CargoPool", true, false) as SpotLight3D
	for sample: Dictionary in reference:
		var pose: Dictionary = sample.pose
		var p: float = sample.progress
		var loading: bool = sample.loading
		var sign_x := int(sample.heading)
		device.set_cycle(int(sample.slot), sign_x, p, loading)
		check(absf(Handler.table_at(p, loading) - pose.table) < EPS, "H8 table")
		check(Handler.carrier_has_load(p, loading) == pose.truck, "H8 ownership")
		check(device.freight.visible == pose.visible, "Freight visibility")
		check(not (device.freight.visible and pose.truck), "Duplicate pallet")
		var target: Vector3 = depot.global_transform * v3(pose.payload)
		check(device.freight.global_position.distance_to(target) < EPS, "Freight pose")
		var forward: Vector3 = depot.global_basis.x * sign_x
		check((-device.freight.global_basis.z).dot(forward) > 0.999999, "Pallet yaw")
		check(live.visible == pose.active and lamp.visible == live.visible, "Transfer signal")
		for key in motors:
			var expected := rest[key] + v3(sample.offsets[key])
			check(motors[key].position.distance_to(expected) < EPS, "Motion at " + key)
		var scale := Vector3(1, pose.rope, 1)
		check(motors["Lines"].scale.distance_to(scale) < EPS, "Hoist reeling")
		var head := v3(pose.head)
		check(motors["Spreader"].position.distance_to(head) < EPS, "Head origin")
		for i in SHUTTERS.size():
			var leaf: Array = sample.leaves[i]
			check(blind[i].position.distance_to(v3(leaf[0])) < EPS, "Shutter path")
			check(absf(blind[i].rotation.x - leaf[1]) < 0.0006, "Shutter bend")
	device.set_idle()
	for key in motors:
		check(motors[key].position.distance_to(rest[key]) < EPS, "Residual drift " + key)
	check(not device.freight.visible and not live.visible and not lamp.visible, "Idle leak")
	print(reference.size(), " transfer poses checked")


func _exercise() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			"res://assets/harbor/handler.json"))
	interlock(manifest)
	var source := load("res://assets/works/depot.glb") as PackedScene
	var depot := source.instantiate() as Node3D
	var stock := depot.find_child("StockFrontRight", true, false) as Node3D
	stock.visible = false
	depot.transform = Transform3D(Basis(Vector3.UP, -0.984), Vector3(-43.1, 7.07, 14.5))
	root.add_child(depot)
	var device := Handler.make(depot, 0) as Handler
	if device == null:
		quit(1)
		return
	check(device.get_parent() == depot, "Handler parent")
	check(device.transform.is_equal_approx(Transform3D.IDENTITY), "Displaced handler")
	check(device.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"Moving collision blocks traffic")
	var sample := load("res://assets/cargo/dewar.glb") as PackedScene
	var next := load("res://assets/cargo/cast.glb") as PackedScene
	device.set_payload(sample)
	var previous := device.freight
	device.freight.set_meta("cargo", "oxygen")
	device.set_payload(sample)
	check(device.freight == previous and previous.get_meta("cargo") == "oxygen", "Mark lost")
	for quality in [0, 1, 2, 0, 1, 1]:
		device.set_quality(quality)
		var lights := device.find_children("*", "SpotLight3D", true, false)
		check(lights.size() == mini(quality, 1), "Task-light quality")
		for light: SpotLight3D in lights:
			check(not light.visible and not light.shadow_enabled, "Standby task light")
	presentation(device, depot)
	device.set_payload(next)
	check(not is_instance_valid(previous), "Old payload retained")
	check(not device.freight.visible, "Replacement should start hidden")
	device.set_cycle(0, -1, 0.5)
	check(device.freight.visible, "Replacement does not lift")
	device.set_cycle(5, 1, NAN)
	check(not device.freight.visible and device.freight.position.is_finite(), "Invalid clock")
	device.set_payload(null)
	device.set_cycle(1, -1, 0.4, true)
	check(device.freight == null, "Unmarked payload retained")
	device.free()
	check(not stock.visible, "Lift must not take ownership of depot stock visibility")
	stock.visible = true
	depot.free()
	if failures == 0:
		print("Harbor checks passed ", checks)
	quit(1 if failures else 0)
