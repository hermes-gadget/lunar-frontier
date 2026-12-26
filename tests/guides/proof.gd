extends SceneTree
## Real H8, actual twin headlamps and a sloping test lane.
const Tern := preload("res://scripts/vehicles/hauler_art.gd")
const Light := preload("res://scripts/world/lighting.gd")
const Guides := preload("res://scripts/structures/road_guides.gd")
var grade := ShaderMaterial.new()
var vehicle := Tern.new()
var light := Light.new()
var lane: Guides
var camera := Camera3D.new()
var quality := 2
var frames := "/tmp/lf-art/guides/eye"
var errors := 0
var marks := PackedVector3Array()


func _initialize() -> void:
	call_deferred("_run")


func _center(z: float) -> float:
	return smoothstep(35.,137.,-z)*14. - smoothstep(107.,202.,-z)*35.


func _height(x: float, z: float) -> float:
	var p := Vector2(x-_center(z),z)
	var bank := smoothstep(8.,42.,absf(p.x))
	var ridge := 6.2 + 1.57*sin(.146 * x - .116 * z) + 1.14*cos(.181 * x + .194 * z)
	return -.041*z + .032*x + bank*ridge + 2.231*smoothstep(39.,79.,-z)


func _ground() -> void:
	var soil := SurfaceTool.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	const W := 87
	const H := 181
	for j in H:
		for i in W:
			var z := 45. - j*1.78
			var u := (i-43)*1.2
			var x := _center(z)+u
			var tint := smoothstep(3.7,5.3,absf(u))
			soil.set_color(Color(.164,.157,.156).lerp(Color(.226,.21,.208),tint))
			soil.add_vertex(Vector3(x,_height(x,z),z))
	for j in H-1:
		for i in W-1:
			var a := j*W+i
			for k in [a,a+W,a+1,a+1,a+W,a+W+1]:
				soil.add_index(k)
	soil.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = soil.commit()
	grade.shader = preload("res://shaders/fragment.gdshader")
	grade.set_shader_parameter("grain", preload("res://assets/terrain/fines.png"))
	grade.set_shader_parameter("dust", preload("res://assets/terrain/ejecta.png"))
	ground.material_override = grade
	root.add_child(ground)


func _setup() -> void:
	root.add_child(camera)
	camera.near = .042
	camera.far = 500.
	camera.current = true
	if quality == 0:
		root.scaling_3d_scale = .75
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_ground()
	root.add_child(light)
	light.setup(grade,quality)
	light.set_phase(.614)
	root.add_child(vehicle)
	vehicle.make(quality)
	vehicle.basis = Basis.looking_at(Vector3(0.,.041,-1.),Vector3(-.032,1.,.041))
	lane = Guides.make(quality) as Guides
	root.add_child(lane)
	for d: float in [0.,31.,69.,106.,167.,241.]:
		var z := -d
		var centre := Vector2(_center(z),z)
		var tangent := Vector2(_center(z-.5)-_center(z+.5),-1.).normalized()
		var right := Vector2(-tangent.y,tangent.x)
		for offset: float in [-3.5,3.5]:
			var p := centre + right*offset
			marks.append(Vector3(p.x,_height(p.x,p.y),p.y))
	lane.set_pairs(marks)


func _save(label: String, pos: Vector3, target: Vector3, fov: float) -> Image:
	camera.position = pos
	camera.look_at(target)
	camera.fov = fov
	light.contacts.update_camera(camera, light.direction, .59 if light.sun.visible else 0.)
	lane.update_focus(lane.to_local(pos),true)
	for i in 3:
		await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	if shot.save_png(frames.path_join(label + ".png")) != OK:
		errors += 1
		push_error("Write failed for " + label)
	print("Saved ",label)
	return shot


func _peak(image: Image,p: Vector3) -> float:
	var screen := camera.unproject_position(p)
	var v := Vector2i(screen)
	var peak := 0.
	for y in range(v.y-5,v.y+6):
		for x in range(v.x-5,v.x+6):
			if x>=0 and y>=0 and x<image.get_width() and y<image.get_height():
				peak = maxf(peak,image.get_pixel(x,y).get_luminance())
	return peak


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--quality="):
			quality = clampi(int(option.trim_prefix("--quality=")),0,3)
		if option.begins_with("--frames="):
			frames = option.trim_prefix("--frames=")
	DirAccess.make_dir_recursive_absolute(frames)
	_setup()
	await _save("pair",Vector3(-.081,2.142,-18.32),Vector3(.0,1.523,-.029),17.37)
	await _save("close",Vector3(-4.13,1.171,1.897),marks[0]+Vector3(.0,.776,.0),46.)
	await _save("route",Vector3(.045,5.374,8.713),Vector3(.0,1.924,-11.456),51.)
	light.sun.hide()
	var eye := Vector3(0.,2.291,-4.41)
	var point := Vector3(.0,2.246,-31.)
	var dark := await _save("shadow",eye,point,39.)
	vehicle.set_lights(true)
	var lit := await _save("return",eye,point,39.)
	# Hold both Tern headlights steady, then leave their viewing cone.
	# The optics should now lose most of the forward return.
	var forward := [_peak(lit, marks[2]+Vector3.UP*1.103), _peak(lit, marks[3]+Vector3.UP*1.103)]
	var passive := [_peak(dark, marks[2]+Vector3.UP*1.103), _peak(dark, marks[3]+Vector3.UP*1.103)]
	var visitor := Vector3(9.117,_height(9.117,-4.41)+1.752,-4.41)
	var side := await _save("visitor",visitor,point,39.)
	for i in [2,3]:
		var p := marks[i]+Vector3(0.,1.103,0.)
		var idle: float = passive[i-2]
		var hot: float = forward[i-2]
		var off_axis := _peak(side,p)
		print("Shoulder ",i," passive ",idle," with lamp ",hot," beside the vehicle ",off_axis)
		if hot-off_axis < .045:
			push_error("Directional glass-bead response lost on shoulder " + str(i))
			errors += 1
		if hot-idle < .075:
			push_error("Headlamp return lost on shoulder " + str(i))
			errors += 1
	await _save("beam",Vector3(1.649,4.926,8.391),Vector3(0.,1.943,-19.872),46.)
	quit(int(errors>0))
