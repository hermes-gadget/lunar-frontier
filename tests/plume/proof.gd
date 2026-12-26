extends "res://tests/orbit/proof.gd"
## Individual high/low close studies on the actual L01, Harrier and Halcyon meshes.
const Plume := preload("res://scripts/vehicles/plume.gd")
const LAUNCH := preload("res://assets/launchpad/launch.glb")
var pad: Node3D
var launch: Plume
var center: Vector3
var chosen := PackedStringArray()


func selected(label: String) -> bool:
	return chosen.is_empty() or chosen.has(label)


func ground() -> MeshInstance3D:
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 85
	var side := 2*half+1
	for j in range(-half,half+1):
		for i in range(-half,half+1):
			var p := Vector2(center.x+i,center.z+j)
			b.set_normal(field.up(p.x,p.y,.75))
			b.set_color(Color(.197,.192,.189))
			b.add_vertex(field.ground(p))
	for j in 2*half:
		for i in 2*half:
			var a := i+j*side
			for k in [a,a+1,a+side,a+1,a+side+1,a+side]:
				b.add_index(k)
	var out := MeshInstance3D.new()
	out.mesh = b.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fragment.gdshader")
	mat.set_shader_parameter("grain",preload("res://assets/terrain/fines.png"))
	mat.set_shader_parameter("dust",preload("res://assets/terrain/ejecta.png"))
	out.material_override = mat
	return out


func trial() -> void:
	var args := OS.get_cmdline_user_args()
	frames = "/tmp/lf-art/plume/proof/"
	for arg: String in args:
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=")
		if arg.begins_with("--quality="):
			quality = int(arg.trim_prefix("--quality="))
		if arg.begins_with("--select="):
			chosen = arg.trim_prefix("--select=").split(",")
	if DisplayServer.get_name() == "headless" or not field.read():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(frames)
	quality = clampi(quality,0,3)
	studio()
	RenderingServer.directional_shadow_atlas_set_size([1024,2048,4096,8192][quality],quality==0)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		RenderingServer.directional_soft_shadow_filter_set_quality([1,2,3,5][quality])
		RenderingServer.positional_soft_shadow_filter_set_quality([1,2,3,4][quality])
	if quality == 0:
		root.msaa_3d = Viewport.MSAA_DISABLED
	illuminant.shadow_contact_shadows_allow = false
	illuminant.directional_shadow_split_1 = .048
	illuminant.directional_shadow_split_2 = .149
	illuminant.directional_shadow_split_3 = .405
	illuminant.directional_shadow_blend_splits = true
	illuminant.directional_shadow_pancake_size = 128.
	illuminant.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	illuminant.directional_shadow_max_distance = [80.,133.,220.,300.][quality]
	for child in root.get_children():
		if child is WorldEnvironment:
			child.environment.glow_enabled = quality >= 1
	center = field.site("Departure Terrace")
	field.grade([{"center":center,"size":Vector2(26.,26.),"yaw":0.}])
	root.add_child(surface)
	if not surface.setup(quality,field):
		quit(1)
		return
	surface.position = center
	surface.stage(center.y)
	var floor_mesh := ground()
	root.add_child(floor_mesh)
	pad = LAUNCH.instantiate()
	root.add_child(pad)
	pad.position = center
	harrier = Vehicle.make("tanker")
	root.add_child(harrier)
	harrier.assemble(Vehicle.HOLD)
	launch = Plume.new()
	root.add_child(launch)
	if not launch.setup(harrier,quality,pad,field.height):
		quit(1)
		return
	if chosen.has("seek"):
		await verify_seek()
	if chosen.has("trench"):
		lift(.62,.35,.69)
		await portrait("trench",center+Vector3(1.06,.86,-16.7),center+Vector3(0.,1.11,-.75),24.)
	if selected("ignite"):
		lift(.25,.024,.56)
		await portrait("ignite",center+Vector3(5.62,1.41,-13.13),center+Vector3(0.,1.66,-1.24),32.)
	if selected("lift"):
		lift(1.31,3.5,.94)
		await portrait("lift",center+Vector3(13.13,3.41,-24.97),center+Vector3(0.,8.13,0.),46.)
	if selected("dust"):
		lift(1.12,2.4,.91)
		await portrait("dust",center+Vector3(6.87,1.24,-22.),center+Vector3(0.,1.06,-11.6),24.)
	if selected("rise"):
		lift(4.43,28.43,1.)
		await portrait("rise",center+Vector3(31.,27.,-47.),center+Vector3(0.,31.,0.),51.)
	pad.hide()
	floor_mesh.hide()
	surface.position = Vector3.ZERO
	surface.stage(110000.)
	if selected("pulse") or selected("depart") or selected("bells"):
		await space()
	quit(int(failed))


func lift(age: float, height: float, demand: float) -> void:
	var deck := pad.find_child("TankerRoot",true,false) as Node3D
	harrier.global_position = deck.global_position + Vector3.UP*height
	harrier.command(0.,1.,0.,demand)
	launch.sample(age+31.,demand,Vector4.ZERO,age)


func verify_seek() -> void:
	# Compare the complete rendered image after a pause and a forward/back seek.
	lift(1.31,3.5,.94)
	await portrait("seek",center+Vector3(6.87,1.24,-22.),center+Vector3(0.,1.06,-11.6),24.)
	var start := root.get_texture().get_image().get_data()
	await RenderingServer.frame_post_draw
	var paused := root.get_texture().get_image().get_data()
	lift(6.71,67.,0.)
	await RenderingServer.frame_post_draw
	var advanced := root.get_texture().get_image().get_data()
	lift(1.31,3.5,.94)
	for i in 3:
		await RenderingServer.frame_post_draw
	var replay := root.get_texture().get_image().get_data()
	print("Paused image stable ",start==paused,"   Advanced ",start!=advanced,"   Replay matches ",start==replay)
	if start!=paused or start==advanced or start!=replay:
		failed = true
		push_error("Frame replay mismatch")


func space() -> void:
	halcyon = Vehicle.make("halcyon")
	root.add_child(halcyon)
	halcyon.command(0.,0.,0.,0.)
	harrier.global_position = Vector3(0.,-19.1,0.)
	harrier.command(0.,.24,1.,0.)
	launch.sample(113.48,0.,Vector4(0.,.49,.91,0.))
	if selected("pulse"):
		await portrait("pulse",Vector3(4.96,-9.2,-10.3),Vector3(3.61,-10.43,-1.98),43.)
	harrier.hide()
	launch.hide()
	var cruise := Plume.new()
	root.add_child(cruise)
	if not cruise.setup(halcyon,quality):
		failed = true
		return
	halcyon.command(0.,0.,0.,.96)
	cruise.sample(193.67,.96)
	if selected("bells"):
		await portrait("bells",Vector3(17.,10.,59.),Vector3(0.,8.3,43.),49.,-7.)
	if selected("depart"):
		await portrait("depart",Vector3(64.,30.,85.),Vector3(0.,1.,11.),52.,9.)
