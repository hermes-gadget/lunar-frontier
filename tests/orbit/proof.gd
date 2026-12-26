extends SceneTree
## Standalone eye test with actual flight hardware, no HUD and no campaign mutators.
const Orbit := preload("res://scripts/world/orbit.gd")
const Region := preload("res://scripts/world/region.gd")
const Vehicle := preload("res://scripts/vehicles/flight_art.gd")
const OUTPUT := "/tmp/lf-art/orbit/proof/"

var frames := OUTPUT
var field := Region.new()
var surface := Orbit.new()
var eye := Camera3D.new()
var illuminant := DirectionalLight3D.new()
var sky_material := ShaderMaterial.new()
var harrier
var halcyon
var quality := 2
var failed := false
var terrain_only := false


func _initialize() -> void:
	call_deferred("trial")


func morning(vector: Vector3 = Orbit.MORNING) -> void:
	illuminant.position = vector.normalized()
	illuminant.look_at(Vector3.ZERO)
	sky_material.set_shader_parameter("sun_vector",illuminant.position)


func studio() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_material.shader = preload("res://shaders/firmament.gdshader")
	sky_material.set_shader_parameter("earth_map",preload("res://assets/terrain/home.png"))
	sky_material.set_shader_parameter("earth_vector",Vector3(0.,.128,-.991774))
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.42,.46,.55)
	env.ambient_light_energy = .62
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.19
	env.glow_enabled = true
	env.glow_intensity = .145
	env.glow_hdr_threshold = 2.17
	world.environment = env
	root.add_child(world)
	illuminant.light_energy = 3.25
	illuminant.light_color = Color(1.,.981,.949)
	illuminant.light_specular = .58
	illuminant.shadow_enabled = true
	illuminant.shadow_bias = .055
	illuminant.shadow_normal_bias = .78
	illuminant.directional_shadow_max_distance = 220.
	root.add_child(illuminant)
	morning()
	root.add_child(eye)
	eye.current = true
	eye.near = .05
	eye.far = 350.


func measure_limb(image: Image) -> void:
	# Solve for the mean-radius tangent in a known pitch-only composition,
	# then sample the actual first lit peaks in a band about the image centre.
	var w := image.get_width()
	var h := image.get_height()
	var depression := asin(eye.global_basis.z.y)
	var uv := .5-.5*tan(depression-surface.limb_dip())/tan(deg_to_rad(eye.fov)*.5)
	var samples := PackedInt32Array()
	for x in range(int(w*.475),int(w*.526),3):
		for y in range(0,int(h*.7)):
			if image.get_pixel(x,y).r > .135:
				samples.append(y)
				break
	samples.sort()
	if samples.is_empty() or absf(float(samples[samples.size()/2])/h-uv)>.025:
		failed = true
		push_error("Measured lunar limb outside the expected tangent band")
	else:
		print("Mean-radius tangent row ",snappedf(h*uv,.01),"   First lit terrain ",samples[samples.size()/2])


func capture(label: String, pose: Transform3D, angle: float) -> void:
	eye.global_transform = pose
	eye.fov = angle
	eye.force_update_transform()
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if label.begins_with("limb"):
		measure_limb(image)
	if image.save_png(frames.path_join(label+".png")) != OK:
		push_error("Cannot write "+label)
		quit(1)
		return
	print("Saved ",label)


func portrait(label: String, at: Vector3, target: Vector3, angle: float, roll: float = 0.) -> void:
	var pose := Transform3D(Basis.looking_at(target-at).rotated((at-target).normalized(),deg_to_rad(roll)),at)
	await capture(label,pose,angle)


func trial() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=")
	for q in 4:
		if args.has("--quality="+str(q)):
			quality = q
	terrain_only = args.has("--terrain")
	if DisplayServer.get_name() == "headless" or (not args.has("--atlas") and not field.read()):
		push_error("Requires a rendering device and imported terrain.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(frames)
	studio()
	root.add_child(surface)
	if not surface.setup(quality,null if args.has("--atlas") else field):
		quit(1)
		return
	surface.stage(110000.)
	if args.has("--matrix"):
		for q in 4:
			surface.set_detail(q)
			await portrait("limb_q"+str(q),Vector3.ZERO,Vector3(-.44,-.64,.9),56.)
		surface.set_detail(quality)
	await portrait("limb",Vector3.ZERO,Vector3(-.44,-.64,.9),56.)
	await portrait("nadir",Vector3.ZERO,Vector3(.07,-1.,-.14),72.)
	if args.has("--quick"):
		quit(int(failed))
		return
	if not terrain_only:
		await fleet()
	await terrain()
	quit(int(failed))


func fleet() -> void:
	harrier = Vehicle.make("tanker")
	halcyon = Vehicle.make("halcyon")
	root.add_child(harrier)
	root.add_child(halcyon)
	harrier.assemble(Vehicle.HOLD)
	harrier.command(0.,.76,1.,0.)
	halcyon.command(0.,0.,1.,0.)
	harrier.position = Vector3(0.,-14.6,0.)
	await portrait("contact",Vector3(28.,8.,-40.),Vector3(0.,-2.,0.),48.,-8.)
	await capture("window",halcyon.view("window"),halcyon.camera_mounts.window.vertical_fov_deg)
	await capture("boom",halcyon.view("boom"),halcyon.camera_mounts.boom.vertical_fov_deg)
	await portrait("flight",Vector3(57.,35.,-41.),Vector3(0.,.3,0.),48.,-13.)
	await portrait("hero",Vector3(81.,48.,-60.),Vector3(0.,-1.3,3.),46.,-10.)
	await portrait("earthward",Vector3(42.,33.,91.),Vector3(0.,0.,0.),57.,13.)
	await portrait("departure",Vector3(57.,20.,84.),Vector3(0.,-2.5,-3.),57.,9.)
	harrier.hide()
	halcyon.hide()


func terrain() -> void:
	surface.stage(110000.,137000.,Vector2(-.7,-1.))
	await portrait("shore",Vector3.ZERO,Vector3(-.88,-1.2,.33),55.,14.)
	surface.stage(110000.,72000.,Vector2(.24,1.))
	await portrait("plain",Vector3.ZERO,Vector3(.67,-.78,.31),55.,-13.)
	surface.stage(18500.,2500.)
	await portrait("cruise",Vector3.ZERO,Vector3(.57,-.58,-1.),53.)
	surface.stage(3600.,450.)
	await portrait("climb",Vector3.ZERO,Vector3(-.35,-.56,-1.),52.)
	surface.stage(675.)
	await portrait("terrace",Vector3.ZERO,Vector3(-.52,-.67,-.46),65.)
	morning(Vector3(.91,.034,.41))
	surface.stage(110000.,92100.,Vector2(.73,-.36),illuminant.position)
	await portrait("terminator",Vector3.ZERO,Vector3(-.4,-1.,.66),62.,-14.)
