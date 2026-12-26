extends "res://tests/orbit/proof.gd"
## Real flight bodies, docking drives, sealed recess, production lunar limb.
const Link := preload("res://scripts/vehicles/coupler.gd")
var link := Link.new()
var selected := PackedStringArray()


func _stage(gap: float, latch: float, stroke: float, oxygen := 0., hydrogen := 0.) -> void:
	harrier.position = Vector3(0., -14.60-gap, 0.)
	harrier.command(0.,0.,1.,0.)
	halcyon.command(0.,0.,latch,0.)
	link.sample(stroke,oxygen,hydrogen,1.97)
	if link.engaged != (gap == 0. and latch == 1. and stroke == 1.):
		push_error("Unexpected state of the moving coupling")
		failed = true


func _selected(label: String) -> bool:
	return selected.is_empty() or label in selected


func _shot(label: String, key: String) -> void:
	if not _selected(label):
		return
	eye.near = link.camera_mounts[key].near_m
	await capture(label, link.view(key), link.field_of_view(key, root.get_visible_rect().size.aspect()))
	eye.near = .05


func _flight() -> void:
	harrier = Vehicle.make("tanker")
	halcyon = Vehicle.make("halcyon")
	root.add_child(harrier)
	root.add_child(halcyon)
	harrier.assemble(Vehicle.HOLD)
	root.add_child(link)
	if not link.setup(harrier,halcyon,quality):
		failed = true
		return
	_stage(7.65,0.,0.)
	if _selected("boom"):
		await capture("boom",halcyon.view("boom"),halcyon.camera_mounts.boom.vertical_fov_deg)
	_stage(1.25,0.,0.)
	await _shot("approach","approach")
	_stage(.248,0.,0.)
	await _shot("target","approach")
	_stage(.083,0.,0.)
	await _shot("entry","ports")
	_stage(0.,.42,0.)
	if _selected("clasp"):
		await portrait("clasp",Vector3(2.52,-.972,-4.96),Vector3(0.,-.113,0.),42.)
	_stage(0.,1.,0.)
	if _selected("loaded"):
		await portrait("loaded",Vector3(1.37,-8.05,-6.53),Vector3(.0,-8.48,-2.271),41.)
	await _shot("open","ports")
	_stage(0.,1.,.416)
	await _shot("reach","ports")
	await _shot("half","hydrogen")
	_stage(0.,1.,.78)
	await _shot("seat","oxygen")
	_stage(0.,1.,1.)
	await _shot("locked","oxygen")
	_stage(0.,1.,1.,16.,9.)
	if _selected("balance"):
		await portrait("balance",Vector3(1.37,-8.05,-6.53),Vector3(.0,-8.48,-2.271),41.)
	await _shot("receive","ports")
	_stage(0.,1.,1.,19.917,10.)
	await _shot("carry","ports")
	_stage(0.,1.,1.,24.,24.)
	await _shot("full","ports")
	_stage(0.,1.,0.,24.,24.)
	if _selected("spent"):
		await portrait("spent",Vector3(1.37,-8.05,-6.53),Vector3(.0,-8.48,-2.271),41.)
	await _shot("withdraw","ports")
	_stage(0.,0.,0.,24.,24.)
	if _selected("release"):
		await portrait("release",Vector3(19.,-3.,-20.),Vector3(0.,-3.21,0.),42.,-9.)
	_stage(0.,1.,1.,16.,9.)
	await _shot("repeat","ports")
	if _selected("receive") and _selected("repeat"):
		var a := Image.load_from_file(frames.path_join("receive.png"))
		var b := Image.load_from_file(frames.path_join("repeat.png"))
		if a.get_data() != b.get_data():
			failed = true
			push_error("Returning to the same sample changed the receive shot")


func trial() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	frames = "/tmp/lf-art/coupler/eye"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=")
		if arg.begins_with("--only="):
			selected = arg.trim_prefix("--only=").split(",")
		if arg.begins_with("--quality="):
			quality = clampi(int(arg.trim_prefix("--quality=")),0,3)
	if quality == 0:
		root.scaling_3d_scale = .75
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	DirAccess.make_dir_recursive_absolute(frames)
	studio()
	root.add_child(surface)
	if not surface.setup(quality):
		quit(1)
		return
	surface.stage(110000.,137000.,Vector2(-.7,-1.))
	await _flight()
	quit(int(failed))
