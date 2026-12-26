extends SceneTree
## Isolated Forward+ proofs on actual one-metre terrain samples, with a
## compact inspection material. This is not the campaign sky or post-process.
const Relic := preload("res://scripts/structures/relic.gd")
const Region := preload("res://scripts/world/region.gd")
const OUTPUT := "/tmp/lf-art/relics/engine/"
const LIGHT := Vector3(.953717, .11148, .300706)
var field := Region.new()
var eye := Camera3D.new()


func _initialize() -> void:
	call_deferred("trial")


func patch(center: Vector2) -> MeshInstance3D:
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 104
	var step := 2*half+1
	for j in range(-half,half+1):
		for i in range(-half,half+1):
			var p := center + Vector2(i,j)
			var v := field.ground(p)
			b.set_normal(field.up(p.x,p.y,.62))
			b.set_color(Color(.192,.189,.197))
			b.add_vertex(v)
	for j in range(2*half):
		for i in range(2*half):
			var a := i+j*step
			for idx in [a,a+1,a+step,a+step,a+1,a+step+1]:
				b.add_index(idx)
	var result := MeshInstance3D.new()
	result.mesh = b.commit()
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/fragment.gdshader")
	ground.set_shader_parameter("grain",preload("res://assets/terrain/fines.png"))
	ground.set_shader_parameter("dust",preload("res://assets/terrain/ejecta.png"))
	result.material_override = ground
	return result


func shot(label: String, at: Vector3, target: Vector3, fov: float) -> void:
	eye.position = at
	eye.look_at(target)
	eye.fov = fov
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(OUTPUT+label+".png") != OK:
		push_error("Unable to save "+label)
		quit(1)
		return
	print("Saved ",label)


func trial() -> void:
	if DisplayServer.get_name() == "headless" or not field.read():
		push_error("Run with a rendering device and imported survey data.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.002,.003,.004)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.801,.835,.983)
	env.ambient_light_energy = .396
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .794
	world.environment = env
	root.add_child(world)
	var light := DirectionalLight3D.new()
	light.light_energy = 1.44
	light.light_color = Color(1.,.967,.916)
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 107.
	root.add_child(light)
	light.position = LIGHT
	light.look_at(Vector3.ZERO)
	root.add_child(eye)
	eye.current = true
	for id: String in Relic.KINDS:
		var unit := Relic.new().make(id, false, 0)
		root.add_child(unit)
		var site: Dictionary = unit.manifest.site
		var center := Vector2(site.xz[0],site.xz[1])
		var road := Vector2(site.walk_from[0],site.walk_from[1])
		var ground := patch(center.lerp(road,.26).round())
		root.add_child(ground)
		unit.position = field.ground(center)
		unit.rotation.y = site.yaw
		unit.fit_ground(field.height)
		var focal := unit.to_global(Vector3(0.,2.521 if id=="array" else 1.264,0.))
		await shot(id+"_approach", field.ground(road)+Vector3.UP*1.68, focal, 43.)
		var at := unit.to_global(Vector3(-2.412 if id!="array" else -3.7,
				0.,-6.123 if id!="array" else -11.531))
		at.y = field.height(at.x,at.z)+1.681
		unit.set_detail(3)
		await shot(id+"_hull", at, focal, 40.)
		unit.sample(true,1.,.661,13.5)
		var stand := unit.socket("Stand")+Vector3.UP*1.665
		await shot(id+"_sample",stand,unit.socket("Sample"),59.)
		if id == "array":
			await shot(id+"_active",at,focal,37.)
		unit.free()
		ground.free()
	quit()
