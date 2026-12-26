extends "res://tests/visual/flight.gd"
## Paired lighting studies with the real vehicle, terrain and instrument sockets.
## The rover remains on its initial pad. The camera arcs past the glint on 06,
## inspects both sides at standing height, then adopts the actual driver's eye.
const Car := preload("res://scripts/vehicles/kestrel.gd")
const ScreenRig := preload("res://scripts/vehicles/instruments.gd")
const Pilot := preload("res://scripts/session/pilot.gd")
const Field := preload("res://scripts/world/region.gd")
const Valley := preload("res://scripts/world/valley.gd")
const Options := preload("res://scripts/core/options.gd")
var field := Field.new()
var valley := Valley.new()
var car := Car.new()
var monitor := ScreenRig.new()
var eye := Camera3D.new()
var options := Options.new()
var level := 2
var override_phase := -1.


func _prepare() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			level = maxi(0,["low","medium","high","ultra"].find(arg.trim_prefix("--quality=")))
		if arg.begins_with("--phase="):
			override_phase = float(arg.trim_prefix("--phase="))
		if arg.begins_with("--select="):
			selection = arg.trim_prefix("--select=").split(",",false)
		if arg.begins_with("--frames="):
			out = arg.trim_prefix("--frames=")
			captures = DisplayServer.get_name() != "headless"
			DirAccess.make_dir_recursive_absolute(out)
	if captures:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	options.renderer = RenderingServer.get_current_rendering_method()
	options.native = options.renderer == "forward_plus"
	options.defaults()
	options.set_preset(level)
	if captures:
		options.render(root)
	if not field.read():
		fail("Missing lunar relief")
		return
	root.add_child(valley)
	valley.prepare(field,level)
	var weather := valley.lighting
	var d := options.data
	weather.set_quality(maxi(0,d.shadow-1),d.shadow > 0)
	weather.contacts.enabled = d.contact and options.native
	weather.env.glow_enabled = d.bloom
	weather.env.ssao_enabled = d.ao>0 and options.native
	weather.env.ssil_enabled = d.indirect>0 and options.native
	weather.env.ssr_enabled = d.reflection>0 and options.native
	weather.env.tonemap_exposure = 1.19*d.exposure*.01
	car.make(level)
	car.freeze = true
	car.position = Pilot.PARK
	root.add_child(car)
	for i in car.art.wheels.size():
		var hub: Vector3 = car.art.wheels[i].global_position
		var contact := field.height(hub.x,hub.z)-car.position.y
		car.art.move_wheel(i,.625+contact,0.,i*.39)
	root.add_child(monitor)
	if not monitor.setup(car,level):
		fail("Missing real cockpit sockets")
	root.add_child(eye)
	eye.current = true
	eye.near = .04
	eye.far = 7800.
	await tick(8)


func _shot(key: String, offset: Vector3, target: Vector3, fov: float, phase: float, hatch := 0.) -> void:
	if not selection.is_empty() and key not in selection:
		index += 1
		return
	var seated := key in ["driver","controls","passenger","climb","level","descent"]
	eye.global_position = car.eye_transform().origin if seated else car.to_global(offset)
	eye.look_at(car.to_global(target))
	eye.fov = fov
	eye.reset_physics_interpolation()
	eye.force_update_transform()
	RenderingServer.camera_set_transform(eye.get_camera_rid(),eye.global_transform)
	car.set_hatch(hatch)
	monitor.sample(1./60.,seated,0.)
	valley.update_view(eye.position,car.position)
	valley.lighting.set_phase(phase if override_phase < 0. else override_phase)
	if valley.lighting.contacts.enabled:
		valley.lighting.contacts.update_camera(eye,valley.lighting.direction,0. if seated else .53)
	await tick(4)
	print("View ",key,"   Sun ",valley.lighting.direction,"   Eye ",eye.position,"   FOV ",eye.fov)
	capture(key)


func _run() -> void:
	await _prepare()
	if not failed:
		await _shot("arc_in",Vector3(5.7,1.35,-8.),Vector3(0,1.56,-.20),34.,.048)
		await _shot("glint",Vector3(6.55,1.21,-7.06),Vector3(0,1.56,-.20),34.,.048)
		await _shot("arc_out",Vector3(7.51,1.47,-5.79),Vector3(0,1.56,-.20),34.,.048)
		await _shot("service",Vector3(3.85,1.67,-1.04),Vector3(1.24,1.67,-.918),51.,.083)
		await _shot("port",Vector3(-3.89,1.64,-.79),Vector3(-1.24,1.64,-.875),55.,.083)
		await _shot("driver",Vector3.ZERO,Vector3(-.38,1.175,-6.4),67.,.228)
		await _shot("controls",Vector3.ZERO,Vector3(.034,1.64,-1.91),55.,.079)
		await _shot("passenger",Vector3.ZERO,Vector3(.99,1.934,-1.395),66.,.102)
		await _shot("sample",Vector3(.84,1.62,5.5),Vector3(.06,1.43,2.25),47.,.016)
		await _shot("front",Vector3(-1.27,1.65,-7.21),Vector3(-.02,1.705,-.54),40.,.2)
		await _shot("open",Vector3(-4.71,1.64,-2.81),Vector3(-1.,1.63,-.638),55.,.51,1.)
		await _shot("shade",Vector3(5.86,2.24,-4.8),Vector3(.6,1.61,-.99),40.,.84)
		# Match the A02 glint with two additional approach headings and
		# low/high sightlines around the same plate on the starboard cowl.
		var target := Vector3(0,1.56,-.20)
		var ray := Vector3(6.55,1.21,-7.06) - target
		for side in [-1,1]:
			var offset := ray.rotated(Vector3.UP,deg_to_rad(side*12.))
			await _shot("minus12" if side<0 else "plus12",target+offset,target,34.,.048)
		var plate := Vector3(1.112,1.30,-1.855)
		for pitch in [-12.,0.,12.]:
			var rad := deg_to_rad(pitch)
			var offset := Vector3(.72 * cos(rad),sin(rad),-.694 * cos(rad))
			await _shot("plate_low" if pitch<0. else ("plate_high" if pitch>0. else "plate"),plate+offset*4.4,plate,33.,.048)
			var aim := Vector3(-.38,2.29,-.72) + Vector3(0.,sin(rad),-cos(rad))*7.
			await _shot("descent" if pitch<0. else ("climb" if pitch>0. else "level"),Vector3.ZERO,aim,67.,.228)
	monitor.free()
	car.free()
	eye.free()
	valley.free()
	await tick(2)
	print("Kestrel material study. Errors ",failed)
	quit(int(failed>0))
