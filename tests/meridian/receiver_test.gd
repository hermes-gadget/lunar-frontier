extends SceneTree
## Black-box assembly, physical clearance, tracking and state checks for O11.

const Receiver := preload("res://scripts/structures/receiver.gd")
const FLAGS := ["WaitLamp", "SeekLamp", "LinkLamp"]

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


func ray(azimuth: float, elevation: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, elevation).rotated(Vector3.UP, azimuth)


func lamps(station: Receiver, index: int) -> void:
	for i in FLAGS.size():
		var lamp := station.find_child(FLAGS[i], true, false) as Node3D
		check(lamp != null and lamp.visible == (i == index), "Incorrect lamp " + FLAGS[i])


func check_solids(station: Receiver, manifest: Dictionary) -> void:
	var base := station.get_node("ReceiverBody") as StaticBody3D
	check(base.collision_layer == 1, "Body on wrong collision layer")
	check(base.get_child_count() == manifest.godot_collision.size(), "Shape count differs")
	for record: Dictionary in manifest.godot_collision:
		var collider := base.get_node(record.name) as CollisionShape3D
		check(collider.position.is_equal_approx(v3(record.centre)), "Wrong collider centre")
		if record.has("radius"):
			var cylinder := collider.shape as CylinderShape3D
			check(is_equal_approx(cylinder.radius, record.radius), "Wrong sweep radius")
			check(is_equal_approx(cylinder.height, record.height), "Wrong cylinder height")
		else:
			var box := collider.shape as BoxShape3D
			check(box.size.is_equal_approx(v3(record.size)), "Wrong box size")


func check_access(station: Receiver) -> void:
	var space := station.get_world_3d().direct_space_state
	var stand := station.socket("OperatorStand")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.43
	capsule.height = 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, stand + Vector3.UP)
	check(space.intersect_shape(query).is_empty(), "Operator stance blocked")
	for key in ["OperatorPanel", "PowerPort", "DataPort"]:
		var head := stand + 1.61 * Vector3.UP
		var aim := station.socket(key)
		check(aim.distance_to(head) < 1.6, "Out of reach " + key)
		var cast := PhysicsRayQueryParameters3D.create(head, aim, 1)
		var hit := space.intersect_ray(cast)
		check(hit.get("collider") == station.get_node("ReceiverBody"), "Missed controls " + key)


func check_tracking(station: Receiver) -> void:
	var fork := station.find_child("Azimuth", true, false) as Node3D
	var disk := station.find_child("Elevation", true, false) as Node3D
	var axis := station.find_child("Sightline", true, false) as Node3D
	check(disk.get_parent() == fork and axis.get_parent() == disk, "Broken aiming chain")
	for deg in range(-180, 181, 10):
		for h in [15.0, 24.0, 47.0, 75.0, 89.9, 90.0]:
			var vector := ray(deg_to_rad(deg), deg_to_rad(h))
			station.set_link(vector * 23.1, Receiver.ACTIVE, 1.0)
			var expected := station.global_basis * vector
			check((-axis.global_basis.z).dot(expected) > 0.999998, "Axis drift")
			var marker := station.socket("Sightline") - station.socket("HeadCentre")
			check(marker.normalized().dot(expected) > 0.999998, "Sightline socket drift")
			lamps(station, Receiver.ACTIVE)
	var target := ray(1.257, 0.637)
	station.set_link(target, Receiver.ACTIVE, 0.0)
	var last_yaw := fork.rotation.y
	station.set_link(Vector3.UP, Receiver.ACTIVE, 0.0)
	check(absf(angle_difference(fork.rotation.y, last_yaw)) < 0.0001, "Zenith yaw jumped")
	station.set_link(Vector3.DOWN, Receiver.ACTIVE, 1.0)
	lamps(station, Receiver.UNAVAILABLE)
	check(absf(disk.rotation.x - Receiver.LOW_STOP) < 0.0001, "Mechanical stop exceeded")
	station.set_link(ray(deg_to_rad(179.0), 0.634), Receiver.ACQUIRING, 1.0)
	station.set_link(ray(deg_to_rad(-179.0), 0.634), Receiver.ACTIVE, 1.0, 0.1)
	lamps(station, Receiver.ACTIVE)
	for bad: Vector3 in [Vector3.ZERO, Vector3(NAN, 0, 2), Vector3(INF, 0, 0)]:
		var before := axis.global_basis
		station.set_link(bad, Receiver.ACTIVE, NAN)
		lamps(station, Receiver.UNAVAILABLE)
		check(axis.global_basis.is_equal_approx(before), "No-fix changed attitude")
	station.set_link(ray(0, 0.4), Receiver.ACTIVE, 1.0)
	station.set_link(target, Receiver.ACTIVE, 1.0, 1.0 / 60.0)
	lamps(station, Receiver.ACQUIRING)
	for i in range(160):
		var a := fork.rotation.y
		var b := disk.rotation.x
		station.set_link(target, Receiver.ACTIVE, 1.0, 1.0 / 60.0)
		check(absf(angle_difference(a, fork.rotation.y)) <= Receiver.AZIMUTH_RATE / 60 + 0.0001,
				"Azimuth exceeded slew limit")
		check(absf(b - disk.rotation.x) <= Receiver.ELEVATION_RATE / 60 + 0.0001,
				"Elevation exceeded slew limit")
	lamps(station, Receiver.ACTIVE)


func _exercise() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			"res://assets/meridian/receiver.json"))
	var station := Receiver.make(true, 2) as Receiver
	if station == null:
		quit(1)
		return
	station.transform = Transform3D(Basis(Vector3.UP, 0.717), Vector3(-21, 4.36, 8.41))
	for key: String in manifest.fixed_sockets:
		var expected := station.transform * v3(manifest.fixed_sockets[key])
		check(station.socket(key).is_equal_approx(expected), "Detached socket " + key)
	root.add_child(station)
	var preview := Receiver.make(false, 2) as Receiver
	root.add_child(preview)
	check(preview.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"Preview obstructs traffic")
	check(preview.find_children("*", "Light3D", true, false).is_empty(), "Preview emits light")
	lamps(station, Receiver.UNAVAILABLE)
	check_solids(station, manifest)
	check_tracking(station)
	lamps(preview, Receiver.UNAVAILABLE)
	for quality in [2, 0, 1, 1, 2]:
		station.set_quality(quality)
		var lights := station.find_children("*", "SpotLight3D", true, false)
		check(lights.size() == quality, "Quality light count")
		for shade in [1.0, 0.0]:
			station.set_link(Vector3.UP, Receiver.ACQUIRING, shade)
			for lamp: SpotLight3D in lights:
				check(lamp.visible == (shade > 0.0) and not lamp.shadow_enabled, "Task light")
			for key in Receiver.DARK_NAMES:
				var mark := station.find_child(key, true, false) as Node3D
				check(mark.visible == (shade > 0.0), "Shadow marker " + key)
	await physics_frame
	await physics_frame
	check_access(station)
	station.free()
	preview.free()
	if not OS.get_cmdline_user_args().has("--ground-only"):
		var relay_resource := load("res://assets/meridian/relay.glb") as PackedScene
		var relay := relay_resource.instantiate() as Node3D
		for key in ["Steering", "PortWing", "StarboardWing", "TransmitOptic"]:
			check(relay.find_child(key, true, false) != null, "Missing relay joint " + key)
		relay.free()
	if failures == 0:
		print("Meridian checks passed ", checks)
	else:
		print("Meridian failures ", failures, " / ", checks)
	quit(0 if failures == 0 else 1)
