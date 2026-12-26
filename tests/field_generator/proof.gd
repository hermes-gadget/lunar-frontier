extends SceneTree
## R04 in an isolated inspection bay with the production lead and materials.
const Rig := preload("res://scripts/structures/field_generator.gd")
const Lead := preload("res://scripts/structures/lead.gd")
const Region := preload("res://scripts/world/region.gd")
var eye := Camera3D.new()
var sun := DirectionalLight3D.new()
var terrain := Pad.new()
var plant: Rig
var lead := Lead.new()
var frames := "/tmp/lf-art/field_generator/eye"
var quality := 2
var errors := 0


class Pad:
	extends Region

	func height(x: float, z: float) -> float:
		var rise := smoothstep(11., 54., Vector2(x, z).length())
		return rise * (4.25 + sin(.307 * x - .184 * z) + .88 * cos(.246 * x + .47 * z))


func _initialize() -> void:
	call_deferred("_run")


func _land() -> void:
	var field := SurfaceTool.new()
	field.begin(Mesh.PRIMITIVE_TRIANGLES)
	const HALF := 40
	const SIDE := 2 * HALF + 1
	for z in range(-HALF, HALF + 1):
		for x in range(-HALF, HALF + 1):
			var p := Vector2(x, z) * 1.7
			field.set_color(Color(.211, .196, .19))
			field.add_vertex(Vector3(p.x, terrain.height(p.x, p.y), p.y))
	for j in 2 * HALF:
		for i in 2 * HALF:
			var t := i + j * SIDE
			for k in [t, t+1, t+SIDE, t+1, t+SIDE+1, t+SIDE]:
				field.add_index(k)
	field.generate_normals()
	var shape := MeshInstance3D.new()
	shape.mesh = field.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fragment.gdshader")
	mat.set_shader_parameter("grain", preload("res://assets/terrain/fines.png"))
	mat.set_shader_parameter("dust", preload("res://assets/terrain/ejecta.png"))
	shape.material_override = mat
	root.add_child(shape)


func _studio() -> void:
	var key := Vector3(.822, .146, -.552).normalized()
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var stars := ShaderMaterial.new()
	stars.shader = preload("res://shaders/firmament.gdshader")
	stars.set_shader_parameter("earth_map", preload("res://assets/terrain/home.png"))
	stars.set_shader_parameter("sun_vector", key)
	var sky := Sky.new()
	sky.sky_material = stars
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.42, .46, .55)
	env.ambient_light_energy = .62
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.19
	env.glow_enabled = quality >= 1
	env.glow_intensity = .145
	env.glow_hdr_threshold = 2.17
	world.environment = env
	root.add_child(world)
	sun.light_energy = 3.25
	sun.light_color = Color(1., .981, .949)
	sun.light_specular = .58
	sun.shadow_enabled = true
	sun.shadow_bias = .055
	sun.shadow_normal_bias = .78
	sun.directional_shadow_max_distance = 72.
	root.add_child(sun)
	sun.position = key
	sun.look_at(Vector3.ZERO)
	root.add_child(eye)
	eye.current = true
	eye.near = .045
	eye.far = 325.
	if quality == 0:
		root.scaling_3d_scale = .75
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_land()


func _save(label: String, source: Vector3, point: Vector3, fov: float) -> int:
	eye.position = source
	eye.look_at(point)
	eye.fov = fov
	for i in 3:
		await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	if shot.save_png(frames.path_join(label + ".png")) != OK:
		errors += 1
		push_error("Write failed for " + label)
	var cost := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("Saved ", label, "    Visible draws ", cost)
	return cost


func _compare_profile() -> void:
	lead.hide()
	var target := Vector3(0., .873, 0.)
	var range_start: float = Rig.RANGES[quality]
	var counts := []
	for value: float in [range_start - 4., range_start + 4.]:
		var angle := rad_to_deg(2. * atan(1.24 / value))
		var id := "approach" if value > range_start else "inspection"
		counts.append(await _save(id, target + Vector3(.19, .025, -1.).normalized()*value, target, angle))
	if counts[0] > 0 and counts[0] <= counts[1]:
		push_error("Expected the merged profile beyond the visibility threshold")
		errors += 1
	lead.show()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--quality="):
			quality = clampi(int(option.trim_prefix("--quality=")), 0, 3)
		if option.begins_with("--frames="):
			frames = option.trim_prefix("--frames=")
	DirAccess.make_dir_recursive_absolute(frames)
	_studio()
	plant = Rig.make(true, quality) as Rig
	root.add_child(plant)
	plant.sample(true, .35, 1.7)
	var other := Transform3D(Basis(Vector3.UP, -PI/2.), Vector3(-8., 1.04, -3.6))
	var first := Lead.terminal(plant, "field_generator", other.origin)
	lead.make(first, other, terrain, quality)
	root.add_child(lead)
	if not lead.contact_a.is_equal_approx(plant.socket("PowerPort")) or first.basis.z != Vector3.BACK:
		push_error("Lead missed its datum")
		errors += 1
	await _save("load", Vector3(2.67, 1.62, -3.52), Vector3(0., .85, 0.), 33.)
	plant.sample(true, .196, .4)
	await _save("panel", Vector3(-.23, 1.49, -2.71), Vector3(0., .879, -.758), 39.)
	plant.sample(true, .35, 1.7)
	sun.hide()
	await _save("shade", Vector3(-1.53, 1.54, -3.86), Vector3(0., .843, 0.), 34.)
	sun.show()
	await _compare_profile()
	for index in 2:
		var unit := Rig.make(true, quality) as Rig
		root.add_child(unit)
		unit.position.x = 2.54 if index == 0 else -2.54
		unit.sample(index == 1, 0., .5)
	await _save("modes", Vector3(.332, 1.71, -6.15), Vector3(0., .88, -.14), 40.)
	quit(int(errors > 0))
