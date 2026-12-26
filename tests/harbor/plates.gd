extends SceneTree
## Optional engine studies of the assembled lift and its moving parts.

const Handler := preload("res://scripts/structures/handler.gd")
var _camera := Camera3D.new()
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _lift: Handler


func _initialize() -> void:
	call_deferred("_run")


func _plate(id: String, t: float, eye: Vector3, target: Vector3, fov: float) -> void:
	_lift.set_cycle(6, 1, t)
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
	_env.ambient_light_energy = 0.21
	world.environment = _env
	root.add_child(world)
	root.add_child(_sun)
	_sun.look_at_from_position(Vector3(4.65, 3.73, -5.812), Vector3.ZERO)
	_sun.shadow_enabled = true
	_sun.light_energy = 0.61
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
	var source := load("res://assets/works/depot.glb") as PackedScene
	var depot := source.instantiate() as Node3D
	(depot.find_child("StockFrontRight", true, false) as Node3D).visible = false
	root.add_child(depot)
	_lift = Handler.make(depot, 1) as Handler
	_lift.set_payload(load("res://assets/cargo/dewar.glb") as PackedScene)
	await _plate("park", 0, Vector3(6.49, 1.687, -9.94), Vector3(0, 3.429, 0), 46)
	await _plate("grip", 0.418, Vector3(-5.651, 6.532, -9.862), Vector3(0, 3.819, -2.67), 49)
	await _plate("drawer", 0.755, Vector3(-1.642, 1.675, -4.718), Vector3(0.78, 1.724, -2.42), 42)
	await _plate("shutter", 0.989, Vector3(1.26, 1.677, -3.99), Vector3(0.75, 1.758, -2), 47)
	_sun.visible = false
	_env.ambient_light_energy = 0.099
	await _plate("pool", 0.753, Vector3(3.214, 1.682, -5.784), Vector3(0.529, 1.789, -2.7), 48)
	depot.free()
	bench.free()
	quit(0)
