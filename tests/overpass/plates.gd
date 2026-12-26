extends SceneTree
## Independent engine views of the operating rig and the reserved lane.
const Overpass := preload("res://scripts/structures/overpass.gd")
const Crossing := preload("res://scripts/sim/crossing.gd")
const Region := preload("res://scripts/world/region.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Kestrel := preload("res://scripts/vehicles/kestrel_art.gd")
const Tern := preload("res://scripts/vehicles/hauler_art.gd")
const Survey := preload("res://scripts/routes/survey.gd")
const Foundation := preload("res://scripts/sim/foundation.gd")
const Footing := preload("res://scripts/structures/footing.gd")
const VIEWS := {
	"wide":[Vector3(-14.0, 9.5, -45.0), Vector3(-2.8, 2.9, 0), 40.0],
	"lane":[Vector3(4.971, 1.67, -8.5), Vector3(0.15, 2.9, 0.0), 58.0],
	"lower":[Vector3(-0.58, 1.48, -14.2), Vector3(0.0, 3.52, 0.0), 43.0],
	"dark":[Vector3(-0.58, 1.48, -14.2), Vector3(0.0, 3.52, 0.0), 43.0],
	"cab":[Vector3.ZERO, Vector3.ZERO, 68.0],
	"rise":[Vector3(-25.40, 3.12, -5.81), Vector3(-18.86, 2.263, 0.0), 45.0],
	"rack":[Vector3(-17.62, 4.55, -4.15), Vector3(-18.11, 2.81, 0.0), 37.0]
}
var field := Region.new()
var surface := Terrain.new()
var rig: Overpass
var u := {}
var rover := Kestrel.new()
var tern := Tern.new()
var env := Environment.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var args := OS.get_cmdline_user_args()


func _initialize() -> void:
	call_deferred("_run")


func _install() -> void:
	var foundation := Foundation.new()
	foundation.setup(field, null)
	var info := foundation.plan("overpass", field.ground(Vector2(28, 35)), 0.24, Foundation.RESERVES)
	u = {"kind":"overpass", "id":18, "yaw":info.yaw, "position":info.position,
		"level":2, "enabled":true, "fault":false, "powered":true, "stock":{},
		"deploy":0.0, "running":true, "shaft":1.07}
	Crossing.initialise(u)
	for list in [["frame", 44.6], ["ore", 35.7], ["ice", 24.9], ["frame", 16.0], ["ore", 5.82]]:
		u.cars.append({"item":list[0], "s":list[1]})
		u.stock[list[0]] = u.stock.get(list[0], 0) + 1
	field.grade([Foundation.bed(u)])
	surface.setup(field, 2)
	root.add_child(surface)
	rig = Overpass.make(true, 2) as Overpass
	rig.transform = Transform3D(Basis(Vector3.UP, u.yaw), u.position)
	root.add_child(rig)
	rig.add_child(Footing.make(u, field, 2))
	rover.make()
	root.add_child(rover)
	tern.make(1)
	root.add_child(tern)
	tern.set_cargo(7)
	tern.set_scanner(-0.41)
	root.add_child(camera)
	camera.current = true
	root.add_child(sun)
	sun.light_energy = 1.38
	sun.light_color = Color("ffedda")
	sun.shadow_enabled = true
	sun.shadow_bias = 0.021
	sun.shadow_normal_bias = 0.30
	sun.directional_shadow_max_distance = 70.0
	var world := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("030407")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d5e8ff")
	world.environment = env
	root.add_child(world)


func _vehicles(cab: bool, dark: bool) -> void:
	rover.transform = rig.transform * Transform3D(Basis(Vector3.UP, PI),
		Vector3(-2.995, 0.0, -12.5 if cab else -1.54))
	rover.position = field.ground(Foundation.xz(rover.position))
	rover.set_lights(dark)
	var road := PackedVector2Array()
	for i in range(25, -26, -1):
		road.append(Foundation.xz(rig.to_global(Vector3(1.925, 0.0, i))))
	var profile := Survey.Profile.build(road, field)
	var pos := Survey.Profile.sample(profile, profile.clock[25], false, field)
	tern.transform = pos.pose
	tern.set_travel(pos.metres, 0.0, pos.travel)
	tern.set_lights(dark)


func _capture(key: String) -> void:
	var view: Array = VIEWS[key]
	var q := 0 if key in ["cab", "lane"] else (3 if key == "dark" else 2)
	var dark := key == "dark"
	var cab := key == "cab"
	surface.change_quality(q)
	rig.set_quality(q)
	rig.get_node("RegolithContact").set_quality(q)
	_vehicles(cab, dark)
	if cab:
		camera.transform = rover.eye.global_transform
		camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(-7.5))
	else:
		camera.look_at_from_position(rig.to_global(view[0]), rig.to_global(view[1]))
	camera.fov = view[2]
	surface.follow(camera.position, rig.position)
	var direction := rig.basis * Vector3(-0.73, 0.29, -0.84).normalized()
	sun.look_at_from_position(rig.position + direction, rig.position)
	sun.visible = not dark
	surface.material.set_shader_parameter("sun_vector", direction if not dark else Vector3.DOWN)
	env.ambient_light_energy = 0.061 if dark else 0.186
	rig.sample(u, 0.132, camera.position)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := args[0].path_join(args[1] + key + ".png")
	if frame.save_png(path) != OK:
		quit(1)
		return
	print(path)


func _run() -> void:
	if not field.read():
		quit(1)
		return
	_install()
	for key: String in args.slice(2):
		await _capture(key)
	quit(0)
