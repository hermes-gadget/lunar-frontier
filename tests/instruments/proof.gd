extends SceneTree
## Self-contained parking bay. Production Kestrel, B01 and panel hardware.
const Rig := preload("res://scripts/vehicles/instruments.gd")
const Rover := preload("res://scripts/vehicles/kestrel.gd")
const BANK := preload("res://assets/works/battery.glb")
const LEFT := Vector3(-1.4, .78, 5.87)
const RIGHT := Vector3(1.4, .78, 5.87)
const GAP := 2.23

var rover := Rover.new()
var rig := Rig.new()
var driver := Camera3D.new()
var sun := DirectionalLight3D.new()
var bay := Node3D.new()
var inset := TextureRect.new()
var blind: MeshInstance3D
var barrier: StaticBody3D
var quality := 2
var frames := "/tmp/lf-art/instruments/proof"
var select := PackedStringArray()
var errors := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		push_error(note)
		errors += 1


func _studio() -> void:
	var low := quality == 0
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.scaling_3d_scale = [.75, .90, 1., 1.][quality]
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		root.use_taa = quality >= 2
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if low else Viewport.SCREEN_SPACE_AA_DISABLED
	var light := Vector3(.854, .227, .514).normalized()
	var sky := Sky.new()
	var space := ShaderMaterial.new()
	space.shader = preload("res://shaders/firmament.gdshader")
	space.set_shader_parameter("earth_map", preload("res://assets/terrain/home.png"))
	space.set_shader_parameter("sun_vector", light)
	sky.sky_material = space
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.42, .46, .55)
	env.ambient_light_energy = .62
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.19
	env.glow_enabled = not low
	env.glow_intensity = .145
	env.glow_hdr_threshold = 2.17
	var globe := WorldEnvironment.new()
	globe.environment = env
	root.add_child(globe)
	sun.position = light
	sun.light_energy = 3.25
	sun.light_color = Color(1., .981, .949)
	sun.light_specular = .58
	sun.shadow_enabled = true
	sun.shadow_bias = .055
	sun.shadow_normal_bias = .78
	sun.directional_shadow_max_distance = 50.
	root.add_child(sun)
	sun.look_at(Vector3.ZERO)
	root.add_child(bay)
	bay.position = Vector3(5.2, 0., -10.6)
	bay.rotation.y = .127
	_floor()
	rover.make(quality)
	rover.freeze = true
	bay.add_child(rover)
	root.add_child(driver)
	driver.current = true
	driver.near = .043
	driver.far = 350.
	_seated()
	root.add_child(rig)
	check(rig.setup(rover, quality), "Bind the real Kestrel")
	# A deliberate layer-19 obstruction should disappear completely in the feed.
	blind = _card(bay, Vector3(0., .7, 3.5), Vector3(12., 5., .05), Color.GREEN)
	blind.layers = Rig.DISPLAY_MASK
	_card(bay, LEFT, Vector3(.22, 1.56, .22), Color("ff3018"))
	_card(bay, RIGHT, Vector3(.22, 1.56, .22), Color("36c9ff"))
	for station in [Vector3(.0, 0., 8.3), Vector3(-4.9, 0., -12.)]:
		var b := BANK.instantiate() as Node3D
		b.position = station
		if b.position.z < 0.:
			b.rotation.y = 2.3
		bay.add_child(b)
	barrier = StaticBody3D.new()
	barrier.position = Vector3(.345, .598, Rig.BUMPER + GAP + .035)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	(hit.shape as BoxShape3D).size = Vector3(.07, 1.2, .07)
	barrier.add_child(hit)
	_card(barrier, Vector3.ZERO, Vector3(.07, 1.2, .07), Color("ffb233"))
	bay.add_child(barrier)


func _seated() -> void:
	driver.global_transform = rover.eye_transform().rotated_local(Vector3.RIGHT, -.145)
	driver.fov = 71.


func _floor() -> void:
	var f := SurfaceTool.new()
	f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 38
	var side := half * 2 + 1
	for j in range(-half, half+1):
		for i in range(-half, half+1):
			var p := Vector2(i, j) * 1.65
			var rough := smoothstep(14., 55., p.length())
			var h := 4.4 + 2.6 * sin(p.x * .118 + p.y * .201) + 1.73 * cos(p.x * .42 + p.y * .29)
			f.set_color(Color(.231, .221, .213))
			f.add_vertex(Vector3(p.x, h * rough, p.y))
	for j in 2*half:
		for i in 2*half:
			var a := i + j * side
			for k in [a, a+1, a+side, a+1, a+side+1, a+side]:
				f.add_index(k)
	f.generate_normals()
	var land := MeshInstance3D.new()
	land.mesh = f.commit()
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/fragment.gdshader")
	surface.set_shader_parameter("grain", preload("res://assets/terrain/fines.png"))
	surface.set_shader_parameter("dust", preload("res://assets/terrain/ejecta.png"))
	land.material_override = surface
	bay.add_child(land)


func _card(holder: Node, at: Vector3, size: Vector3, tone: Color) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tone
	var post := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = size
	post.mesh = board
	post.position = at
	post.material_override = paint
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(post)
	return post


func _shoot(id: String) -> void:
	if not select.is_empty() and not select.has(id):
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(frames.path_join(id + ".png")) == OK, "Save " + id)
	print("Saved ", id)


func _advance_feed() -> void:
	await physics_frame
	rig._physics_process(.15)
	rig.sample(.155, true, -.5)
	for i in 2:
		await RenderingServer.frame_post_draw


func _check_lens() -> void:
	var feed := rig._feed
	var image := feed.get_texture().get_image()
	var w := image.get_width()
	check(w == Rig.FEED_WIDTH[quality] and image.get_height() * 2 == w, "Feed resolution")
	var span := Vector2(image.get_size())
	for target in [LEFT, RIGHT]:
		var uv := Rig.projected(rig._lens_pose, target, span)
		var texel := image.get_pixel(w - 1 - roundi(uv.x), roundi(uv.y))
		print("Mirrored rear pixel ", uv, "  ", texel)
		check(texel.r > texel.g * 1.3 if target == LEFT else texel.b > texel.r * 1.3, "Monitor coordinates")
	check(absf(rig.clearance_m - GAP) < .04, "Continuous swept gap to the narrow post")
	print("Measured aft gap ", rig.clearance_m)
	check(feed.gui_disable_input, "No rear input path")
	check(root.get_camera_3d() == driver, "Driver camera unaffected")
	check(feed.get_camera_3d() == rig._eye, "Single rear camera")
	check(rig._eye.cull_mask & (Rig.DISPLAY_MASK | Rig.HANDS_MASK) == 0, "Camera excludes displays and gloves")
	check(rig._screen.visible and rig._lamp.visible, "Active hardware")
	check(rig._gear.text == "R" and rig._speed.text == "-0.4", "Signed reverse speed")
	check(rig._lens_pose.is_equal_approx(Rig.near_camera()), "Near lens pose")
	var material := rig._screen.material_override as StandardMaterial3D
	check(material.uv1_scale.x < 0. and material.uv1_offset.x == 1., "Physical mirror")
	check(material.albedo_texture.get_rid() == feed.get_texture().get_rid(), "One physical texture")


func _motion() -> void:
	var feed := rig._feed
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	canvas.add_child(inset)
	inset.size = Vector2(408., 204.)
	inset.position = Vector2((root.get_visible_rect().size.x - inset.size.x) * .5, 12.)
	inset.visible = false
	inset.mouse_filter = Control.MOUSE_FILTER_STOP
	rig.bind_inset(inset)
	check(inset.visible and inset.flip_h and inset.texture.get_rid() == feed.get_texture().get_rid(), "Single mirror texture")
	check(inset.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Transparent to cockpit input")
	rover.forward_mps = -3.9
	var c := Rover.MAX_CURVATURE * .78
	for i in 2:
		var x := Rover.HALF_TRACK if i else -Rover.HALF_TRACK
		rover.wheel_yaw[i] = atan(-c * Rover.HALF_BASE / (1. - c * x))
	await _advance_feed()
	check(rig._lens_pose.is_equal_approx(Rig.far_camera()), "Rapid reverse opens the view")
	check(absf(c - rig._curvature) < .00001, "Steered rear guide")
	await _shoot("turn")
	rig.bind_inset(null)
	check(not inset.visible and not inset.flip_h and not inset.texture, "Original texture state")
	check(inset.mouse_filter == Control.MOUSE_FILTER_STOP, "Original owner input")
	rover.forward_mps = 13.2
	rig.sample(.125, true, 1.)
	check(not rig.rear_active and not rig._screen.visible and not rig._lamp.visible, "Forward returns schematic")
	check(not rig.is_physics_processing(), "No forward rear scans")
	check(feed.render_target_update_mode == SubViewport.UPDATE_DISABLED, "No forward secondary rendering")
	check(rig._gear.text == "D" and rig._speed.text == "+13.2", "Signed forward speed")
	await _shoot("forward")
	rig.sample(.1, true, 1., true)
	check(rig.rear_active and rig.gear_code == "D", "Manual look back does not change gear")
	rig.sample(.1, false, 1., true)
	check(not rig.rear_active and rig.clearance_m < 0., "No view outside the cockpit")
	rover.forward_mps = -.2
	for i in 2:
		rover.wheel_yaw[i] = 0.
	var other := 3 if quality == 0 else 0
	rig.set_detail(other)
	check(rig._feed == feed and feed.size.x == Rig.FEED_WIDTH[other], "One shared view on quality change")
	rig.set_detail(quality)
	# Set the slim marker inside the initial swept section, then entirely clear.
	barrier.position.z = Rig.BUMPER - .07
	sun.visible = false
	rig.sample(.18, true, -1.)
	await _advance_feed()
	check(is_zero_approx(rig.clearance_m), "Initial overlap reads zero")
	await _shoot("dark")
	barrier.position.x = 2.8
	await _advance_feed()
	check(rig.clearance_m < 0., "No obstruction within the sweep")
	sun.visible = true
	rig.sample(.18, false, 0.)
	blind.hide()
	if select.is_empty() or select.has("lens"):
		driver.global_position = bay.to_global(Vector3(-.495, 1.416, 3.987))
		driver.look_at(bay.to_global(Vector3(0., 1.04, 2.65)))
		driver.fov = 29.
		await _shoot("lens")


func _teardown() -> void:
	var stock := rover.art.speed
	var feed := rig._feed
	var panel := rig._pilot
	rig.sample(.25, true, -1.)
	rig.bind_inset(inset)
	rig.free()
	check(not is_instance_valid(feed) and not is_instance_valid(panel), "Release the viewport and the remote anchors")
	check(stock.visible and not inset.visible and not inset.texture, "Restore the original screens")
	rig = Rig.new()
	root.add_child(rig)
	check(rig.setup(rover, quality), "Reattachment")
	rig.sample(.25, true, -1.)
	rover.free()
	check(not rig.rear_active and not rig.is_physics_processing() and not rig._feed, "Vehicle removed before instruments")
	rig.free()


func _run() -> void:
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--frames="):
			frames = option.trim_prefix("--frames=")
		if option.begins_with("--quality="):
			quality = clampi(int(option.trim_prefix("--quality=")), 0, 3)
		if option.begins_with("--select="):
			select = option.trim_prefix("--select=").split(",")
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(frames)
	_studio()
	check(rig.gear_code == "P" and not rig._feed and not rover.art.speed.visible, "No initial feed")
	rover.parked = false
	rover.forward_mps = -.4
	rig.sample(.125, true, -.6)
	await _advance_feed()
	_check_lens()
	await _shoot("reverse")
	var earlier := rig._feed.get_texture().get_image().get_data()
	blind.layers = 1
	rig.sample(0., true, -.6)
	await RenderingServer.frame_post_draw
	check(earlier == rig._feed.get_texture().get_image().get_data(), "Frozen feed after a paused sample")
	blind.layers = Rig.DISPLAY_MASK
	await _motion()
	_teardown()
	await process_frame
	print("Cockpit eye check. Quality ", quality, "  Checks ", checks, "  Errors ", errors)
	quit(int(errors > 0))
