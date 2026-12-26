extends SceneTree
## Optional isolated lighting review. The neutral test plane is not a level.

const Receiver := preload("res://scripts/structures/receiver.gd")
var _camera := Camera3D.new()
var _env := Environment.new()
var _sun := DirectionalLight3D.new()


func _initialize() -> void:
	call_deferred("_run")


func _plate(id: String, eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.look_at_from_position(eye, target)
	_camera.fov = fov
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := OS.get_cmdline_user_args()[0].path_join("engine_" + id + ".png")
	if frame.save_png(path) != OK:
		quit(1)
		return
	print(path)


func _run() -> void:
	var world := WorldEnvironment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("030405")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("c3dafa")
	_env.ambient_light_energy = 0.29
	world.environment = _env
	root.add_child(world)
	root.add_child(_sun)
	_sun.look_at_from_position(Vector3(-5.66, 3.73, -3.811), Vector3.ZERO)
	_sun.shadow_enabled = true
	_sun.light_energy = 1.05
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(65, 65)
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color("838181")
	floor_mesh.material = finish
	var bench := MeshInstance3D.new()
	bench.mesh = floor_mesh
	root.add_child(bench)
	root.add_child(_camera)
	_camera.current = true
	var station := Receiver.make(true, 2) as Receiver
	root.add_child(station)
	station.set_link(Vector3(-0.177, 0.483, -1.0), Receiver.ACTIVE, 0.0)
	await _plate("eye", Vector3(-6.74, 1.68, -9.863), Vector3(0, 3.453, 0), 39)
	station.set_link(Vector3(0.418, 0.452, -1.0), Receiver.ACQUIRING, 1.0)
	_sun.visible = false
	_env.ambient_light_energy = 0.086
	await _plate("seek", Vector3(-0.62, 1.68, -4.32), Vector3(0, 1.12, -2.68), 55)
	station.set_link(Vector3(0.523, 0.692, -1.0), Receiver.ACTIVE, 1.0)
	await _plate("link", Vector3(5.44, 1.69, -8.49), Vector3(0, 3.332, 0), 48)
	station.set_quality(0)
	station.set_link(Vector3.ZERO, Receiver.UNAVAILABLE, 1.0)
	await _plate("passive", Vector3(0.44, 1.68, -4.47), Vector3(0, 1.13, -2.7), 51)
	station.free()
	bench.free()
	if not OS.get_cmdline_user_args().has("--ground-only"):
		var resource := load("res://assets/meridian/relay.glb") as PackedScene
		var relay := resource.instantiate() as Node3D
		root.add_child(relay)
		_sun.visible = true
		var port := relay.find_child("PortWing", true, false) as Node3D
		var starboard := relay.find_child("StarboardWing", true, false) as Node3D
		port.rotation.x = 0.61
		starboard.rotation.x = 0.61
		relay.rotation.z = 0.22
		await _plate("relay", Vector3(-9.023, 0, -86), Vector3.ZERO, 20)
		relay.free()
	quit(0)
