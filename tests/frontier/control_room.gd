extends SceneTree
## Accelerated, isolated room fixture with a real atmosphere, plant and grid.
const Hab := preload("res://scripts/frontier/hab/habitat.gd")
const View := preload("res://scripts/frontier/hab/view.gd")
const Watch := preload("res://scripts/frontier/hab/watch.gd")
const Network := preload("res://scripts/frontier/industry/network.gd")
const Machines := preload("res://scripts/frontier/industry/view.gd")
const Aisles := preload("res://scripts/frontier/crew/aisles.gd")
const Specialist := preload("res://scripts/crew/crew_art.gd")
const BASE := Vector3(860, 12, 435)
var h := Hab.new()
var view := View.new()
var net := Network.new()
var camera := Camera3D.new()
var frames := OS.get_environment("LF_FRAMES")
var high := "--quality=high" in OS.get_cmdline_user_args()
var checks := 0
var failures := 0
var shift := {}


func check(value: bool, text: String) -> void:
	checks += 1
	if not value:
		push_error(text)
		failures += 1


func _initialize():
	RenderingServer.render_loop_enabled = false
	if DisplayServer.get_name() == "headless": frames = ""
	if not frames.is_empty(): DirAccess.make_dir_recursive_absolute(frames)
	exercise.call_deferred()


func put(id: int, kind: String, offset: Vector3, yaw := 0) -> void:
	h.place({"id": id, "kind": kind, "pos": BASE + offset, "yaw": yaw})


func colony():
	h.height_at = func(_pos): return BASE.y - .9
	put(1, "hearth", Vector3.BACK * 17., 2)
	put(2, "room", Vector3.BACK * 8.)
	put(3, "control", Vector3.ZERO)
	put(4, "recreation", Vector3(-2.62, 0., 6.), 1)
	put(5, "lamp", Vector3(-3., 0., 7.55))
	put(6, "plant", Vector3(2.7, 0., 6.))
	h.tick(7.)
	h.supply(1, "air", 7)
	h.tick(42.)
	check(h.inspect(3).safe, "Hearth fills the observation room")
	check(h.accessible(3, 2), "Rear pressure collar clear")
	var aisles := Aisles.new()
	aisles.setup(h)
	shift = aisles.destination(aisles.connected(2, BASE + Vector3.BACK * 8.), 2, "work", [])
	check(shift.get("room") == 3 and shift.seat.is_equal_approx(BASE + Vector3(1.15, 0., -1.6)), "Noor reaches the seat at the power desk")
	var draw: float = h.demand()[1]
	net.consumer(1, h.pieces[1].pos, draw, 0, h.catalog.hearth.size)
	net.add(20, "tracking", BASE + Vector3(-8., 0., -8.), 0.)
	net.add(21, "battery", BASE + Vector3(-8., 0., 0.), 0.)
	net.add(22, "press", BASE + Vector3(4., 0., -12.), 0.)
	net.add(23, "depot", BASE + Vector3(-2., 0., -15.), 0.)
	net.add(24, "solar", BASE + Vector3(10., 0., -10.), 0.)
	for i in [1, 21, 22, 24]:
		check(net.wire(100 + i, "power", 20, i) == "", "Grid lead " + str(i))
	net.step(6.)
	check(net.machines[1].powered, "Powered by factory")
	h.tick(3., {1: true})
	for z in 3:
		for x in 5:
			put(50 + x + z * 5, "deck", Vector3((x - 2) * 8, 0., -8. - 8. * z))
	h.tick(1., {1: true})


func set_lights():
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("030508")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4d5e7")
	env.ambient_light_energy = .18
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	root.add_child(environment)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-17., 54., 0.)
	sun.light_energy = 2.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 68.
	var plant := Machines.new()
	root.add_child(plant)
	plant.setup(net, 2 if high else 0)
	plant.refresh(BASE)


func look(eye: Vector3, point: Vector3) -> void:
	camera.position = BASE + eye
	camera.look_at(BASE + point)
	view._physics_process(.28)


func capture(label: String):
	if frames == "" or high and label not in ["01-watch", "02-air", "03-shift"]: return
	RenderingServer.render_loop_enabled = true
	for step in 3:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(frames.path_join(label + ".png")) == OK, "Save " + label)
	RenderingServer.render_loop_enabled = false


func exercise():
	colony()
	if frames != "": set_lights()
	root.add_child(view)
	root.add_child(camera)
	camera.current = true
	camera.fov = 66.
	camera.near = .045
	camera.position = BASE + Vector3(0., 1.65, 1.27)
	camera.look_at(BASE + Vector3(0., 1.37, -2.75))
	view.setup(h, net)
	await physics_frame
	var space := camera.get_world_3d().direct_space_state
	for x in [-.45, .45]:
		var aisle := PhysicsRayQueryParameters3D.create(BASE + Vector3(x, 1., 4.62), BASE + Vector3(x, 1., -.84))
		check(space.intersect_ray(aisle).is_empty(), "Clear rear hatch and approach")
	for x in [-1.15, 1.15]:
		var sight := PhysicsRayQueryParameters3D.create(BASE + Vector3(x, 1.63, -.8), BASE + Vector3(x, 1.63, -3.53))
		check(space.intersect_ray(sight).is_empty(), "Factory sightline over console")
		var seat := PhysicsRayQueryParameters3D.create(BASE + Vector3(x, .72, -1.6), BASE + Vector3(x, .1, -1.6))
		check(not space.intersect_ray(seat).is_empty(), "Solid seat below standing camera")
		var legs := PhysicsRayQueryParameters3D.create(BASE + Vector3(x, .45, -1.94), BASE + Vector3(x, .08, -2.24))
		check(space.intersect_ray(legs).is_empty(), "Keep the operator's boots clear")
	check(view._watch_id == 3 and view._watch != null, "Visible control room draws live data")
	if not view._watch:
		quit(1)
		return
	var read: Dictionary = view._watch.readings
	check(read.powered and read.safe and read.pressure == 100 and is_equal_approx(read.oxygen, 20.9), "Breathable")
	check(read.grid == 1 and read.generation > 0. and read.demand > 0. and read.supplied, "Grid readout")
	check(not view.animate[2].strips.is_empty() and not view.animate[3].strips.is_empty(), "Emergency strips")
	check(Watch.read(h, 3).grid == 0, "Standalone habitat fallback")
	var count := view._watch.revisions
	for i in 5: view._physics_process(.3)
	check(view._watch.revisions == count, "Stable readout doesn't redraw")
	await capture("01-watch")
	look(Vector3(-1.15, 1.62, -.78), Vector3(-1.15, 1.167, -2.7))
	await capture("02-air")
	look(Vector3(1.15, 1.62, -.78), Vector3(1.15, 1.167, -2.7))
	await capture("03-grid")
	if frames != "" and shift.has("seat"):
		var noor := Specialist.new()
		noor.configure("noor", true)
		root.add_child(noor)
		noor.position = shift.seat
		noor.rotation.y = shift.face
		noor.set_activity("seated")
		noor.player.advance(.97)
		look(Vector3(-.89, 1.56, -1.11), Vector3(1.22, 1.09, -2.08))
		await capture("03-shift")
		noor.free()
	look(Vector3(1.47, 1.67, -1.12), Vector3(-.8, 1.8, 3.55))
	await capture("04-hatch")
	look(Vector3(-.51, 1.65, 10.8), Vector3(.38, 1.56, 4.))
	await capture("05-living")
	look(Vector3(0., 1.66, .93), Vector3(0., 1.3, -2.72))
	net.links[101].enabled = false
	net.step(1.)
	h.tick(12.)
	view._physics_process(.3)
	check(view._watch.readings.powered and not view._watch.readings.supplied, "Loss of mains, battery backup")
	h.tick(6000.)
	view._physics_process(.3)
	check(not view._watch.readings.powered and not view._watch.readings.safe, "EVA and blackout")
	await capture("06-outage")
	h.tick(260., {1: true})
	view._physics_process(.3)
	check(view._watch.readings.powered and view._watch.readings.safe, "Emergency display recovers")
	view.isolate(BASE.y)
	view._physics_process(1.2)
	check(view._watch == null, "Hidden floor releases the atlas")
	view.isolate()
	look(Vector3(0., 1.63, 2.), Vector3.FORWARD)
	check(view._watch != null, "Approach reactivates the atlas")
	h.remove(3)
	h.tick(.1)
	view.sync()
	check(view._watch == null and not view.models.has(3), "Dismantling releases the screen")
	print("Control room   ", checks, " checks   ", failures, " failures")
	quit(int(failures > 0))
