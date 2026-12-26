extends SceneTree
## Live equipment at Departure Terrace under the game sky. No campaign or UI.
const Site := preload("res://scripts/structures/launch_site.gd")
const Flight := preload("res://scripts/vehicles/flight_art.gd")
const Loader := preload("res://scripts/structures/flight_loading.gd")
const Region := preload("res://scripts/world/region.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Polar := preload("res://scripts/world/lighting.gd")
const CUTS := {
	"roll":0., "brake":1.42, "turn":2.07, "rise":3.66, "pick":5.14,
	"take":5.91, "track":6., "pass":6.82, "pause":7.44, "inset":8.22,
	"arrival":8.94, "land":9.40, "split":9.86, "clear":10.34, "return":10.94,
	"open":11.56, "shutter":12.51, "charged":12.6, "oxygen":13.73,
	"hydrogen":14.81, "isolated":15.88
}
var root_path := "/tmp/lf-art/flight_loading/view"
var quality := 2
var phase := 0.
var yaw := 0.
var selected := PackedStringArray()
var loader := Loader.new()
var site := Site.make("launch",true) as Site
var field := Region.new()
var terrain := Terrain.new()
var polar := Polar.new()
var eye := Camera3D.new()
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _stage() -> bool:
	if not field.read():
		return false
	site.position = field.site("Departure Terrace")
	site.rotation.y = yaw
	field.grade([{"center":site.position, "size":Vector2(26.,26.), "yaw":yaw}])
	root.add_child(terrain)
	terrain.setup(field,quality)
	terrain.follow(site.position,site.position)
	root.add_child(polar)
	polar.setup(terrain.material,quality)
	polar.set_phase(phase)
	root.add_child(site)
	site.set_quality(quality)
	site.set_power(true)
	site.show_load(Flight.HOLD,true,false,true)
	site.sequence = true
	root.add_child(eye)
	eye.current = true
	eye.far = 5200.
	if quality == 0:
		root.scaling_3d_scale = .75
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	return loader.setup(site,quality)


func _shot(key: String, t: float) -> void:
	loader.sample(t)
	var cut := loader.current_view()
	eye.global_transform = loader.view(cut)
	eye.near = loader.camera_mounts[cut].near_m
	eye.fov = loader.field_of_view(cut,root.get_visible_rect().size.aspect())
	eye.force_update_transform()
	polar.contacts.update_camera(eye,polar.direction,.5)
	for frame in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(root_path.path_join(key+".png")) != OK:
		failed = true
		push_error("Could not save "+key)
	print("%-10s %.2f  %s" % [key,t,cut])


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			root_path = arg.trim_prefix("--frames=")
		if arg.begins_with("--quality="):
			quality = clampi(int(arg.trim_prefix("--quality=")),0,3)
		if arg.begins_with("--phase="):
			phase = float(arg.trim_prefix("--phase="))
		if arg.begins_with("--yaw="):
			yaw = deg_to_rad(float(arg.trim_prefix("--yaw=")))
		if arg.begins_with("--only="):
			selected = arg.trim_prefix("--only=").split(",")
	if DisplayServer.get_name()=="headless" or not _stage():
		push_error("L01 camera study needs the game assets and a rendering device.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(root_path)
	for key: String in CUTS:
		if selected.is_empty() or key in selected:
			await _shot(key,CUTS[key])
	loader.finish()
	quit(int(failed))
