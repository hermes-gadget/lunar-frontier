extends SceneTree
## A graded highlands clearing. Same sky, polar direction, near contacts,
## grade, lead and exposure as the campaign, with isolated scratch output.
const Iris := preload("res://scripts/structures/iris.gd")
const Light := preload("res://scripts/world/lighting.gd")
const Region := preload("res://scripts/world/region.gd")
const Lead := preload("res://scripts/structures/lead.gd")
var field := Clearing.new()
var light := Light.new()
var camera := Camera3D.new()
var lead := Lead.new()
var unit: Iris
var grade := ShaderMaterial.new()
var quality := 2
var frames := "/tmp/lf-art/iris/eye"
var selected := PackedStringArray()
var errors := 0


class Clearing:
	extends Region

	func height(x: float, z: float) -> float:
		var p := Vector2(x,z)
		var rise := smoothstep(18., 73., p.length())
		return rise * (5.8 + 2.8 * sin(.107 * x - .069 * z) + 1.14 * cos(.181 * x + .24 * z))


func _initialize() -> void:
	call_deferred("_run")


func _ground() -> void:
	var soil := SurfaceTool.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	const HALF := 57
	const SIDE := 2 * HALF + 1
	for z in range(-HALF, HALF+1):
		for x in range(-HALF, HALF+1):
			var p := Vector2(x,z) * 2.
			soil.set_color(Color(.231, .218, .214))
			soil.add_vertex(Vector3(p.x, field.height(p.x,p.y), p.y))
	for j in 2 * HALF:
		for i in 2 * HALF:
			var t := i + j * SIDE
			for k: int in [t, t+1, t+SIDE, t+1, t+1+SIDE, t+SIDE]:
				soil.add_index(k)
	soil.generate_normals()
	var shape := MeshInstance3D.new()
	shape.mesh = soil.commit()
	grade.shader = preload("res://shaders/fragment.gdshader")
	grade.set_shader_parameter("grain", preload("res://assets/terrain/fines.png"))
	grade.set_shader_parameter("dust", preload("res://assets/terrain/ejecta.png"))
	shape.material_override = grade
	root.add_child(shape)


func _setup() -> void:
	root.add_child(camera)
	camera.near = .043
	camera.far = 630.
	camera.current = true
	if quality == 0:
		root.scaling_3d_scale = .75
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_ground()
	root.add_child(light)
	light.setup(grade, quality)
	unit = Iris.make(true, quality) as Iris
	root.add_child(unit)
	unit.rotation.y = deg_to_rad(148.5)
	var other := unit.to_global(Vector3(36., 0., -6.2))
	other.y = field.height(other.x, other.z) + .15
	var far := Transform3D(Basis(Vector3.UP, -PI / 2.), other)
	var first := Lead.terminal(unit, "iris", far.origin)
	lead.make(first, far, field, quality)
	root.add_child(lead)
	if not lead.contact_a.is_equal_approx(unit.socket("PowerPort")):
		push_error("Service cable missed the output connector")
		errors += 1


func _save(label: String, source: Vector3, point: Vector3, fov: float) -> int:
	if not selected.is_empty() and label not in selected:
		return -1
	camera.position = unit.to_global(source)
	camera.look_at(unit.to_global(point))
	camera.fov = fov
	light.contacts.update_camera(camera, light.direction, .59 if light.sun.visible else 0.)
	for i in 3:
		await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	if shot.save_png(frames.path_join(label + ".png")) != OK:
		errors += 1
		push_error("Write failed for " + label)
	if label == "profile" or label == "inspection":
		var p := Vector2i(camera.unproject_position(unit._lens.global_position))
		var warm := 0.
		for x in range(p.x-3,p.x+4):
			for y in range(p.y-3,p.y+4):
				var sample := shot.get_pixel(x,y)
				warm = maxf(warm, sample.r - sample.b)
		print("Lens return ", label, "  ", warm)
		if warm < .074:
			push_error("The live amber collar vanished during the range switch")
			errors += 1
	var cost := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("Saved ", label, "    Visible draws ", cost)
	return cost


func _observe(phase: float, stroke := 1., lit := true, flow := 16., reserve := 1.4) -> void:
	light.sun.visible = lit
	light.set_phase(phase)
	var local_sun := unit.global_basis.inverse() * light.direction
	unit.sample(stroke, local_sun, lit, flow, reserve, 1.372)
	if stroke == 1. and (unit.alignment() - local_sun).length() > .00001:
		push_error("Sun and receiver misaligned")
		errors += 1


func _range_test() -> void:
	lead.hide()
	var target := Vector3(0., 6.06, 0.)
	var switch_at: float = Iris.RANGES[quality]
	var counts := []
	for d: float in [switch_at - 9., switch_at + 9.]:
		var angle := rad_to_deg(2. * atan(7.017 / d))
		var id := "profile" if d > switch_at else "inspection"
		var p := target + Vector3(.061,.037,-1.).normalized() * d
		counts.append(await _save(id, p, target, angle))
	if counts[0] > 0 and counts[1] > 0 and counts[0] <= counts[1]:
		push_error("Expected lower draws beyond the switch")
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
		if option.begins_with("--only="):
			selected = option.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(frames)
	_setup()
	_observe(.669)
	await _save("hero", Vector3(-8.32,1.75,-16.234), Vector3(0.,5.972,-.73), 43.)
	await _save("glint", Vector3(3.241,3.1,-14.965), Vector3(.271,6.465,-.282), 45.)
	await _save("back", Vector3(7.245,2.124,16.78), Vector3(.5,5.922,.514), 44.)
	await _range_test()
	_observe(.669,1.,true,10.5,.83)
	await _save("panel", Vector3(-.195,1.45,-6.735), Vector3(-.039,1.081,-4.675), 44.)
	_observe(.669,1.,false,11.2,.6)
	await _save("shadow", Vector3(-.237,1.536,-7.422), Vector3(.065,1.055,-4.465), 37.)
	_observe(.669,0.,true,0.,0.)
	await _save("parked", Vector3(-9.213,10.428,-13.822), Vector3(0.,4.712,-.802), 44.)
	_observe(.669,.781)
	await _save("lifting", Vector3(11.911,7.218,-14.869), Vector3(0.,5.784,-.493), 42.)
	_observe(.174)
	await _save("return", Vector3(9.124,1.61,-14.501), Vector3(0.,5.815,-.591), 46.)
	_observe(.669)
	await _save("repeat", Vector3(-8.32,1.75,-16.234), Vector3(0.,5.972,-.73), 43.)
	quit(int(errors != 0))
