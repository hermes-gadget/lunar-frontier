extends SceneTree
## Deterministic rig lighting and inspection from imported Godot assets.
## Pass the requested views after -- or omit for all views.

const Art := preload("res://scripts/crew/crew_art.gd")
const STUDIES := {
	"eva": [&"idle", false, Vector3(1.29, 1.21, -3.24), Vector3(0, 0.93, 0), 34.0, 0.37],
	"chest": [&"inspect", false, Vector3(0.57, 1.68, -1.28), Vector3(0, 1.42, -0.16), 41.0, 0.37],
	"press": [&"inspect", false, Vector3(-.73, 1.778, -1.21), Vector3(0, 1.356, -.29), 32., .15],
	"plant": [&"walk", false, Vector3(-1.92, .77, 2.63), Vector3(0, .935, 0), 36., .125],
	"toe": [&"walk", false, Vector3(-1.92, .77, 2.63), Vector3(0, .935, 0), 36., .25],
	"away": [&"walk", false, Vector3(-2.15, 1.22, 2.5), Vector3(0, 0.923, 0), 36.0, 0.42],
	"crew": [&"idle", true, Vector3(0, 1.43, -3.55), Vector3(0, 0.964, 0), 34.0, 0.43],
	"shop": [&"operate", true, Vector3(0.63, 1.53, -1.71), Vector3(0, 1.23, -0.12), 42.0, 0.21],
	"face": [&"idle", true, Vector3(0.171, 1.699, -0.72), Vector3(0, 1.61, 0), 35.0, 0.07],
	"inez": [&"idle", true, Vector3(0.198, 1.693, -0.66), Vector3(0, 1.65, 0), 32.0, 0.37],
	"sam": [&"idle", true, Vector3(-0.19, 1.68, -0.68), Vector3(0, 1.74, 0), 32.0, 0.37],
	"noor": [&"idle", true, Vector3(0.3, 1.756, -0.588), Vector3(0, 1.68, 0), 32.0, 0.37],
	"open": [&"idle", true, Vector3(-0.07, 1.69, -0.556), Vector3(0, 1.655, 0), 25.0, 88.0 / 177.0],
	"lower": [&"idle", true, Vector3(-0.07, 1.69, -0.556), Vector3(0, 1.655, 0), 25.0, 90.0 / 177.0],
	"blink": [&"idle", true, Vector3(-0.07, 1.69, -0.556), Vector3(0, 1.655, 0), 25.0, 91.0 / 177.0],
	"lift": [&"idle", true, Vector3(-0.07, 1.69, -0.556), Vector3(0, 1.655, 0), 25.0, 93.0 / 177.0],
	"seat": [&"seated", true, Vector3(1.79, 1.21, -1.53), Vector3(0, 0.748, -0.22), 41.0, 0.56],
	"desk": [&"seated", true, Vector3(1.57, 1.11, -0.58), Vector3(0, 0.787, -0.227), 54.0, 0.56],
	"ground": [&"crouch", false, Vector3(-1.85, 1.22, -1.65), Vector3(0, 0.728, -0.061), 42.0, 0.56],
	"lamp": [&"inspect", false, Vector3(3.2, 1.91, 0.97), Vector3(0, 0.93, -1.17), 42.0, 0.17],
}
var study := Node3D.new()
var camera := Camera3D.new()
var members: Array[Node3D] = []
var lighting: Array[Light3D] = []
var environment := Environment.new()
var lamp_stage := Node3D.new()
var furniture := Node3D.new()


func _initialize() -> void:
	call_deferred("_inspect")


func _sun(eye: Vector3, color: Color, strength: float) -> void:
	var sun := DirectionalLight3D.new()
	study.add_child(sun)
	sun.light_color = color
	sun.light_energy = strength
	sun.position = eye
	sun.look_at(Vector3.ZERO)
	sun.shadow_enabled = lighting.is_empty()
	lighting.append(sun)


func _surface(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var item := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.74
	box.material = finish
	item.mesh = box
	parent.add_child(item)
	item.position = at


func _scene() -> void:
	root.add_child(study)
	study.add_child(camera)
	camera.near = 0.035
	camera.far = 32.0
	camera.current = true
	var env := WorldEnvironment.new()
	study.add_child(env)
	env.environment = environment
	var sky := Sky.new()
	var sky_light := ProceduralSkyMaterial.new()
	sky_light.sky_top_color = Color("3b5573")
	sky_light.sky_horizon_color = Color("9ba5ad")
	sky_light.ground_horizon_color = Color("a0aabc")
	sky_light.ground_bottom_color = Color("303949")
	sky.sky_material = sky_light
	environment.sky = sky
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("263341")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b8cadb")
	environment.ambient_light_energy = 0.33
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	_sun(Vector3(3.3, 5.1, -4.1), Color("ffe5c9"), 2.22)
	_sun(Vector3(-1.0, 1.4, 3.4), Color("b6d9ff"), 1.83)
	var floor_node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14, 14)
	var ceramic := StandardMaterial3D.new()
	ceramic.albedo_color = Color("333e4b")
	plane.material = ceramic
	floor_node.mesh = plane
	study.add_child(floor_node)
	study.add_child(lamp_stage)
	_surface(lamp_stage, Vector3(0, 1.05, -2.14), Vector3(3.66, 2.1, 0.11), Color("989da0"))
	study.add_child(furniture)
	_surface(furniture, Vector3(0, 0.422, 0), Vector3(0.481, 0.09, 0.43), Color("789698"))
	_surface(furniture, Vector3(0, 0.222, 0), Vector3(0.196, 0.39, 0.18), Color("374654"))
	_surface(furniture, Vector3(0, 0.84, -0.594), Vector3(0.87, 0.079, 0.508), Color("bbbcb5"))
	_surface(furniture, Vector3(0, 0.9, -0.501), Vector3(0.433, 0.042, 0.206), Color("46596a"))
	for profile in [&"inez", &"sam", &"noor"]:
		var person := Art.new()
		study.add_child(person)
		person.configure(profile)
		members.append(person)


func _frame(view: String, directory: String) -> void:
	var shot: Array = STUDIES[view]
	var dark := view == "lamp"
	lamp_stage.visible = dark
	furniture.visible = view == "desk"
	for sun in lighting:
		sun.visible = not dark
	environment.ambient_light_energy = 0.082 if dark else 0.33
	camera.fov = shot[4]
	camera.position = shot[2]
	camera.look_at(shot[3])
	for i in members.size():
		var person: Art = members[i]
		var subject := 1 if view == "sam" else (2 if view == "noor" else 0)
		person.visible = view == "crew" or i == subject
		person.position.x = (i - 1) * 0.899 if view == "crew" else 0.0
		person.set_inside(shot[1])
		# A study may follow a paused, different clip. Remove that
		# crossfade before sampling an absolute frame of the chosen take.
		person.player.stop()
		person.set_activity(shot[0])
		if shot[0] == &"idle" and shot[1] and view != "face":
			person.set_look_target(camera.global_position)
		else:
			person.clear_look_target()
		person.set_lamp(dark or view == "eva")
		person.player.advance(0.5)
		person.player.seek(person.player.current_animation_length * shot[5], true)
		person.player.pause()
		person.reset_physics_interpolation()
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := directory.path_join(view + ".png")
	var error := img.save_png(path)
	assert(error == OK)
	print("CAPTURE ", path)


func _inspect() -> void:
	var output := OS.get_environment("LF_CREW_REVIEW")
	if output.is_empty():
		output = ProjectSettings.globalize_path("user://crew_review")
	DirAccess.make_dir_recursive_absolute(output)
	_scene()
	var requested := OS.get_cmdline_user_args()
	for key in STUDIES:
		if requested.is_empty() or key in requested:
			await _frame(key, output)
	quit()
