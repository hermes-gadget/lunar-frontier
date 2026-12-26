extends SceneTree
## Capture test camera views of the actual surface, materials and production assets.
const Kestrel = preload("res://scripts/vehicles/kestrel_art.gd")
const Lander = preload("res://scripts/structures/lander.gd")
const Hearth = preload("res://scripts/structures/hearth.gd")
const Region = preload("res://scripts/world/region.gd")
const Valley = preload("res://scripts/world/valley.gd")
const Lighting = preload("res://scripts/world/lighting.gd")
var field := Region.new()
var valley := Valley.new()
var light := valley.lighting
var camera := Camera3D.new()
var rover := Kestrel.new()
var lander := Lander.new()
var hearth: Hearth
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
	world.add_child(valley)
	valley.prepare(field,quality)
	world.add_child(lander)
	lander.make()
	world.add_child(rover)
	rover.make()
	camera.fov = 61.0
	camera.near = .05
	camera.far = 8500
	world.add_child(camera)
	camera.current = true
	root.use_taa = quality>1 and not light.compatibility
	if args.is_empty():
		args.assign(["bench","overlook","cut"])
	for shot: String in args:
		var hab_shot := shot in ["house","hab_in","hab_out","lock","hab_dark","hab_bench"]
		if hab_shot and not hearth:
			hearth = Hearth.new()
			world.add_child(hearth)
			hearth.make()
			hearth.set_crew(3)
		if hearth:
			hearth.visible = hab_shot
			hearth.set_doors(float(shot == "hab_out"),float(shot in ["hab_out","house"]))
			hearth.set_power(shot != "hab_dark")
		lander.visible = shot in ["arrival","hero","closed","entry","cabin","reverse","ramp","yard","title"]
		rover.visible = shot in ["driver","wheel","boarding","vehicle","yard","title"]
		rover.position = Vector3(-10.5,.01,-5.5) if shot == "yard" else Vector3.ZERO
		rover.rotation.y = 0.
		rover.set_lights(shot=="title")
		rover.set_hatch(1. if shot == "boarding" else 0.)
		rover.display_speed(0.)
		lander.set_hatch(0.0 if shot == "closed" else 1.0)
		match shot:
			"title":
				rover.position = Vector3(9.9,.02,-10.2)
				rover.rotation.y = .21
				await shoot(shot,Vector3(22.7,3.73,-30.),Vector3(9.65,3.95,-3.6),29.5)
			"house": await shoot(shot,Vector3(14.5,6.75,-20),Vector3(0,1.65,-1.6),40)
			"hab_in","hab_dark": await shoot(shot,Vector3(0,2.51,-3.83),Vector3(0,2.1,4.3),66)
			"hab_bench": await shoot(shot,Vector3(-.28,2.51,-.32),Vector3(2.31,2.13,1.25),63)
			"hab_out": await shoot(shot,Vector3(0,2.51,3.83),Vector3(0,2.1,-4.3),63)
			"lock": await shoot(shot,Vector3(.34,2.52,-7.95),Vector3(-.28,2.,-4.92),67)
			"vehicle": await shoot(shot,Vector3(5.1,2.05,-7.9),Vector3(0,1.58,-.09),32)
			"boarding": await shoot(shot,Vector3(-4.4,1.71,-2.9),Vector3(-.3,1.75,-.67),49)
			"driver": await shoot(shot,rover.eye.global_position,rover.eye.global_position+Vector3(0,-.18,-1),74)
			"wheel": await shoot(shot,Vector3(-2.67,1.19,-2.68),Vector3(-1.41,.7,-1.78),61)
			"yard": await shoot(shot,Vector3(15,5,22),Vector3(-3,2.25,-1.5),37)
			"closed","entry": await shoot(shot,Vector3(0,4.01,-1.25),Vector3(0,3.75,-6),58)
			"cabin": await shoot(shot,Vector3(.2,4.01,2.43),Vector3(0,3.42,-4),61)
			"ramp": await shoot(shot,Vector3(0,4.01,-5.45),Vector3(0,2.8,-19),63)
			"hero": await shoot(shot,Vector3(14.5,5.15,-21.5),Vector3(.28,2.88,-1.45),33)
			"reverse": await shoot(shot,Vector3(-13.75,4.77,-22.8),Vector3(0,2.6,-1.4),37)
			"arrival": await shoot(shot,Vector3(11,6.81,18.4),Vector3(-1.1,2.45,-3),41)
			"rocks": await shoot(shot,Vector3(-9.6,1.54,-22),Vector3(-13.,.6,-26.9),56)
			"bench": await shoot(shot, Vector3(0,3.99,-4.6),Vector3(0,5,-110))
			"overlook": await shoot(shot, Vector3(215,155,270), Vector3(-40,0,-110))
			"cut": await shoot(shot,field.site("Cold Cut")+Vector3(0,4,0),Vector3(-30,84,-87))
			"earth": await shoot(shot,Vector3(0,4,-3),Vector3(0,4,-3)+light.HOME,5.0)
			_: push_error("Unknown shot "+shot); fail = true
	quit(int(fail))


func shoot(label: String, eye: Vector3, target: Vector3, fov := 61.0) -> void:
	valley.update_view(eye,eye)
	camera.fov = fov
	camera.position = eye
	camera.look_at(target,Vector3.UP)
	for _frame in (5 if quality >= 2 else 2):
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := output.path_join(label+".png")
	if frame.save_png(path) != OK:
		fail = true
	print("CAPTURE ",path, " ",frame.get_size())
