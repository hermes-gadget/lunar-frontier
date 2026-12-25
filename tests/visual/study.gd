extends SceneTree
## Capture test camera views of the actual surface, materials and production assets.
const Region = preload("res://scripts/world/region.gd")
const Terrain = preload("res://scripts/world/terrain.gd")
const Lighting = preload("res://scripts/world/lighting.gd")
var field := Region.new()
var ground := Terrain.new()
var light := Lighting.new()
var camera := Camera3D.new()
var world := Node3D.new()
var quality := 1
var output := "user://"
var fail := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args.size() > 0:
		output = args.pop_front()
		DirAccess.make_dir_recursive_absolute(output)
	if not args.is_empty():
		quality = int(args.pop_front())
	if not field.read():
		quit(1)
		return
	root.add_child(world)
	world.add_child(ground)
	ground.setup(field,quality)
	world.add_child(light)
	light.setup(ground.material,quality)
	camera.fov = 61.0
	camera.near = .05
	camera.far = 8500
	world.add_child(camera)
	camera.current = true
	root.use_taa = quality>1 and not light.compatibility
	if args.is_empty():
		args.assign(["bench","overlook","cut"])
	for shot: String in args:
		match shot:
			"bench": await shoot(shot, Vector3(0,3.99,-4.6),Vector3(0,5,-110))
			"overlook": await shoot(shot, Vector3(215,155,270), Vector3(-40,0,-110))
			"cut": await shoot(shot,field.site("Cold Cut")+Vector3(0,4,0),Vector3(-30,84,-87))
			"earth": await shoot(shot,Vector3(0,4,-3),Vector3(0,4,-3)+light.HOME,5.0)
			_: push_error("Unknown shot "+shot); fail = true
	quit(int(fail))


func shoot(label: String, eye: Vector3, target: Vector3, fov := 61.0) -> void:
	ground.follow(eye,eye)
	camera.fov = fov
	camera.position = eye
	camera.look_at(target,Vector3.UP)
	for _frame in (6 if quality >= 2 else 3):
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := output.path_join(label+".png")
	if frame.save_png(path) != OK:
		fail = true
	print("CAPTURE ",path, " ",frame.get_size())
