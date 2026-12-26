extends SceneTree
## Shared terrain material, real height data and the same tile triangulation
## as a nearby player. Isolate one machine for repeatable before/after views.

const Footing := preload("res://scripts/structures/footing.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Region := preload("res://scripts/world/region.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")

var field := Region.new()
var terrain := Terrain.new()
var env := Environment.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var lamp := SpotLight3D.new()


func _initialize() -> void:
	call_deferred("_run")


func place(kind: String, center: Vector2, yaw: float, quality: int) -> Node3D:
	field.restore_terrain(false)
	var card: Dictionary = Catalog.CARDS[kind]
	var size: Vector2 = card.size
	var origin := field.ground(center)
	var bed := Catalog.footprint_center(kind, origin, yaw)
	var half := size * 0.5
	var base := INF
	var high := -INF
	for i in 7:
		for j in 7:
			var q := (Vector2(i, j) * size / 6.0 - half).rotated(-yaw)
			var h := field.height(bed.x + q.x, bed.z + q.y)
			base = minf(base, h)
			high = maxf(high, h)
	origin.y = snappedf((base + high) * 0.5, 0.01)
	bed.y = origin.y
	field.grade([{"center":bed, "size":size, "yaw":yaw}])
	terrain.change_quality(quality)
	var tiles := {}
	for z in [-18.0, 18.0]:
		for x in [-18.0, 18.0]:
			var at := (center + Vector2(x, z)) / 64.0
			terrain._pick(floori(at.x) * 64, floori(at.y) * 64, 64, tiles)
	var rig := Node3D.new()
	rig.transform = Transform3D(Basis(Vector3.UP, yaw), origin)
	root.add_child(rig)
	var resource := "res://assets/habitat/habitat.glb" if kind == "hearth" else Catalog.model(kind)
	var model := load(resource) as PackedScene
	rig.add_child(model.instantiate())
	var unit := {"kind":kind, "yaw":yaw, "position":origin}
	rig.add_child(Footing.make(unit, field, quality))
	print(kind, " relief ", snappedf(high - base, 0.001), " m, bed ", origin)
	return rig


func study(key: String) -> void:
	var kind := "depot"
	var center := Vector2(-24.27, -11.39)
	var eye := Vector3(-2.766, 0.638, -3.17)
	var target := Vector3(-1.754, 0.127, -1.644)
	var q := 0 if key in ["low", "dispatch_low", "under_low", "press_low", "seam"] else 2
	var yaw := 0.42
	var fov := 34.0
	if key == "eye":
		eye = Vector3(-3.696, 1.665, -4.984)
		target = Vector3(-0.514, 0.335, -1.678)
		fov = 39.0
	if key in ["under", "under_low"]:
		eye = Vector3(0.82, 0.171, -2.81)
		target = Vector3(-0.018, 0.125, -1.082)
		fov = 39.0
	if key == "seam":
		# Camera in a coarse tile looking across X = -128 into a graded tile.
		center = Vector2(-120.1, -15.58)
		yaw = 0.0
		eye = Vector3(-10.2, 0.91, -3.21)
		target = Vector3(-5.4, 0.11, -1.65)
		fov = 44.0
	if key == "cold":
		kind = "digger"
		center = Vector2(Region.SITES["Cold Cut"])
		eye = Vector3(-3.25, 0.821, -4.378)
		target = Vector3(-1.956, 0.259, -2.142)
	if key in ["press", "press_low"]:
		kind = "press"
		center = Vector2(-18.44, -32.24)
		eye = Vector3(-4.45, 0.762, -3.028)
		target = Vector3(-1.85, 0.237, -1.48)
	if key in ["dispatch", "dispatch_low"]:
		kind = "dispatch"
		eye = Vector3(-6.031, 0.509, 7.186)
		target = Vector3(-4.154, 0.141, 5.758)
		yaw = -0.2
	if key == "cabin":
		kind = "hearth"
		eye = Vector3(-5.635, 0.795, -5.538)
		target = Vector3(-3.167, 0.288, -3.93)
		center = Vector2(-15.4, -11.32)
		yaw = -0.34
	var rig := place(kind, center, yaw, q)
	var surface := rig.get_node("RegolithContact") as Footing
	surface.visible = key != "control"
	var direction := rig.basis * Vector3(-0.85, 0.26, 0.56 if kind == "dispatch" else -0.56).normalized()
	sun.look_at_from_position(rig.position + direction, rig.position)
	terrain.material.set_shader_parameter("sun_vector", direction)
	var shadow := key in ["shade", "cold"]
	sun.visible = not shadow
	lamp.visible = shadow
	env.ambient_light_energy = 0.076 if shadow else 0.176
	camera.look_at_from_position(rig.to_global(eye), rig.to_global(target))
	camera.fov = fov
	lamp.look_at_from_position(rig.to_global(eye + Vector3(0.161, 0.254, -0.016)),
			rig.to_global(target + Vector3(-0.226, 0, 0.132)))
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	var path := args[0].path_join(args[1] + key + ".png")
	if frame.save_png(path) != OK:
		quit(1)
		return
	print(path)
	rig.free()


func _run() -> void:
	if not field.read():
		quit(1)
		return
	var world := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("030405")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3dafa")
	world.environment = env
	root.add_child(world)
	terrain.setup(field, 2)
	root.add_child(terrain)
	root.add_child(camera)
	camera.current = true
	root.add_child(sun)
	sun.light_color = Color("ffecd7")
	sun.shadow_enabled = true
	sun.shadow_bias = 0.021
	sun.shadow_normal_bias = 0.32
	sun.directional_shadow_max_distance = 14.0
	sun.light_energy = 1.27
	root.add_child(lamp)
	lamp.light_color = Color("d3eaff")
	lamp.light_energy = 4.85
	lamp.spot_attenuation = 1.4
	lamp.spot_angle = 36.0
	lamp.spot_range = 8.36
	for key in OS.get_cmdline_user_args().slice(2):
		await study(key)
	terrain.free()
	quit(0)
