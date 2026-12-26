extends "res://tests/cables/geometry.gd"
## Isolated comparison of a paired trunk, S13, a three-way T12 cabinet
## and a de-energised circuit on the actual Departure Terrace.
const Valley := preload("res://scripts/world/valley.gd")
const Options := preload("res://scripts/core/options.gd")
var valley := Valley.new()
var eye := Camera3D.new()
var level := 2
var override_phase := -1.


func _prepare() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			level = maxi(0, ["low","medium","high","ultra"].find(arg.trim_prefix("--quality=")))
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
	var options := Options.new()
	options.renderer = RenderingServer.get_current_rendering_method()
	options.native = options.renderer == "forward_plus"
	options.defaults()
	options.set_preset(level)
	if captures: options.render(root)
	_build(level)
	if errors: return
	root.add_child(valley)
	valley.prepare(field,level)
	var weather := valley.lighting
	var d := options.data
	weather.set_quality(maxi(0,d.shadow-1),d.shadow>0)
	weather.contacts.enabled = d.contact and options.native
	weather.env.glow_enabled = d.bloom
	weather.env.ssao_enabled = d.ao>0 and options.native
	weather.env.ssil_enabled = d.indirect>0 and options.native
	weather.env.ssr_enabled = d.reflection>0 and options.native
	weather.env.tonemap_exposure = 1.19*d.exposure*.01
	root.add_child(eye)
	eye.current = true
	eye.near = .043
	eye.far = 7200.
	await tick(5)


func _shot(key: String, anchor: Vector3, offset: Vector3, target: Vector3, fov: float, phase: float) -> void:
	if not selection.is_empty() and key not in selection:
		index += 1
		return
	eye.position = anchor + offset
	eye.look_at(anchor + target)
	eye.fov = fov
	eye.reset_physics_interpolation()
	eye.force_update_transform()
	RenderingServer.camera_set_transform(eye.get_camera_rid(),eye.global_transform)
	valley.update_view(eye.position,eye.position)
	valley.lighting.set_phase(phase if override_phase < 0. else override_phase)
	if valley.lighting.contacts.enabled:
		valley.lighting.contacts.update_camera(eye,valley.lighting.direction,.53)
	works.update(.2, eye.position, eye.position - Vector3.UP*1.7)
	await tick(3)
	print("View ",key,"   Sun ",valley.lighting.direction,"   Eye ",eye.position)
	capture(key)


func _run() -> void:
	await _prepare()
	if not errors:
		var p: Vector3 = works.wires[trunk].contact_a
		var q: Vector3 = works.wires[local].contact_a
		var r: Vector3 = works.wires[crossing].contact_b
		var cold: Vector3 = works.wires[isolated].contact_a
		await _shot("paired",p,Vector3(-1.77,.89,1.54),Vector3(-.56,-.093,0.),41.,.444)
		await _shot("strand",p,Vector3(-7.93,-4.59,-4.87),Vector3(1.,-3.,0.),55.,.432)
		await _shot("bus",q,Vector3(-1.81,.62,-1.83),Vector3(.1,-.16,-.55),46.,.365)
		await _shot("s13",r,Vector3(-2.77,.95,-3.7),Vector3(.49,.055,0.),49.,.26)
		await _shot("crossing",r,Vector3(-6.6,3.05,-12.6),Vector3(5.,.86,0.),52.,.222)
		await _shot("cold",cold,Vector3(-.7,.44,-1.22),Vector3(0.,-.12,-.22),44.,.41)
		await _shot("wide",p,Vector3(-45.,7.24,-26.),Vector3(0.,-3.5,0.),32.,.414)
		await _shot("depot",p,Vector3(-103.,26.,-57.),Vector3(4.,-4.,-3.),31.,.414)
		yard.toggle(trunk)
		yard.toggle(local)
		_switch(trunk,Lead.OPEN,"One trunk open")
		_switch(second,Lead.LIVE,"Live companion")
		await _shot("knife",p,Vector3(-1.77,.89,1.54),Vector3(-.56,-.093,0.),41.,.444)
		await _shot("local",q,Vector3(-1.81,.62,-1.83),Vector3(.1,-.16,-.55),46.,.365)
		await _shot("switch",q,Vector3(.28,.45,-1.3),Vector3(0.,-.03,-.25),41.,.12)
		await _shot("clevis",p,Vector3(-.85,.35,1.2),Vector3(-.32,-.095,0.),39.,.395)
		await _shot("night",p,Vector3(-1.77,.89,1.54),Vector3(-.56,-.093,0.),41.,.19)
		_mount_reel(-1.)
		var socket := reel.contact_a
		await _shot("sidecar",q,Vector3(-1.25,.68,-1.72),Vector3(-.14,-.25,-.52),41.,.374)
		await _shot("parked",q,Vector3(-7.,2.28,-3.2),Vector3(-1.,-.23,-2.4),56.,.395)
		await _shot("service",socket,Vector3(-1.46,.41,1.58),Vector3(.1,-.092,.35),49.,.012)
		_release()
		if selection.is_empty() or "jumper" in selection:
			var direct := _jumper()
			if direct:
				await _shot("jumper",direct.contact_a,Vector3(-1.21,.19,-.33),Vector3(.01,-.05,-.275),36.,.375)
	works.free()
	eye.free()
	valley.free()
	await tick(2)
	print("Cable optics. Errors ",errors + failed)
	quit(int(errors+failed > 0))
