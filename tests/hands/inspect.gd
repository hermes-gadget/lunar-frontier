extends SceneTree
## Render selected first-person clips in a neutral, isolated inspection space.

const Hands := preload("res://scripts/crew/field_hands.gd")
const Engineer := preload("res://scripts/actors/eva.gd")
const FRAMES := {
	"idle": [&"", 10],
	"walk": [&"", 19],
	"run": [&"", 45],
	"air": [&"", 21],
	"land": [&"land", 12],
	"open": [&"survey", 20],
	"pulse": [&"survey", 45],
	"fold": [&"survey", 73],
	"shadow": [&"survey", 49],
	"build": [&"", 51],
	"place": [&"place", 13],
	"reach": [&"reach", 24],
	"grab": [&"grab", 31],
}
var eye := Camera3D.new()
var actor := Engineer.new()
var hands := Hands.new()
var world := WorldEnvironment.new()
var sun := DirectionalLight3D.new()


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var folder := OS.get_environment("LF_HAND_REVIEW")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Set LF_HAND_REVIEW and start with a display")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.add_child(eye)
	root.add_child(actor)
	actor.make()
	eye.current = true
	eye.fov = 71.0
	eye.near = 0.043
	eye.far = 8500.0
	eye.position.y = 1.59
	hands.setup(eye, 3)
	root.add_child(world)
	world.environment = Environment.new()
	var env := world.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("172431")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c1dae9")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	root.add_child(sun)
	sun.position = Vector3(8.2, 5.4, 3.0)
	sun.look_at(Vector3.ZERO)
	sun.light_color = Color("fff0d9")
	var shots := OS.get_cmdline_user_args()
	if shots.is_empty():
		shots = PackedStringArray(FRAMES.keys())
	for id in shots:
		if not FRAMES.has(id):
			push_error("Unknown inspection shot %s" % id)
			quit(1)
			return
		env.ambient_light_energy = 0.05 if id == "shadow" else 0.39
		sun.light_energy = 0.0 if id == "shadow" else 1.95
		hands.sample(0.0, actor, false, false)
		actor.velocity = Vector3.ZERO
		actor.stride = 0.0
		actor.airborne = 0.0
		hands.sample(0.0, actor, false, true)
		if id == "walk" or id == "run":
			actor.velocity.z = -(actor.RUN if id == "run" else actor.WALK)
		if id == "air":
			actor.airborne = 0.58
		var construction := id == "build" or id == "place"
		if id == "place":
			for i in 42:
				hands.sample(1.0 / 60.0, actor, true, true)
		var action: StringName = FRAMES[id][0]
		if action != &"":
			hands.event(action)
		for i in int(FRAMES[id][1]):
			actor.stride += absf(actor.velocity.z) / (60.0 * (2.06 if id == "run" else 1.25))
			hands.sample(1.0 / 60.0, actor, construction, true)
		for j in 3:
			await RenderingServer.frame_post_draw
		var path := folder.path_join(id + ".png")
		var result := root.get_texture().get_image().save_png(path)
		if result != OK:
			push_error("Unable to write %s" % path)
			quit(1)
			return
		print("Echo   ", id, "   ", hands.activity, "   ", path)
	quit()
