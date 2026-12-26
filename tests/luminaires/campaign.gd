extends "res://tests/visual/panels.gd"
## Resume only an isolated campaign copy. Each sample uses its installed rooms,
## working power grid, terrain and normal renderer. The optional solar phase
## changes just the sun angle for a like-for-like optics comparison.
const Lights := preload("res://scripts/structures/luminaires.gd")
var lights: Lights
var checks := 0
var home: Node3D
var end: Node3D
var home_id := 0
var kept := 0
var phase := -1.


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		fail(note)


func _live_count() -> int:
	var count := 0
	for spot in lights._spots:
		if spot.visible:
			count += 1
	_check(count <= Lights.LIMIT[lights.quality],"Active work light budget")
	return count


func _shot(rig: Node3D, offset: Vector3, aim: Vector3, fov: float, label: String, terrain := false) -> void:
	var eye := rig.to_global(offset)
	if terrain:
		eye.y = game.field.height(eye.x,eye.z) + offset.y
	var camera: Camera3D = game.camera
	camera.position = eye
	camera.look_at(rig.to_global(aim))
	camera.fov = fov
	camera.reset_physics_interpolation()
	camera.force_update_transform()
	RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
	game.valley.update_view(eye,eye)
	game.camp.update(0., eye, game.actor.position)
	var lighting = game.valley.lighting
	if phase >= 0.:
		lighting.set_phase(phase)
	lighting.rim.observe(game)
	if lighting.contacts.enabled:
		lighting.contacts.update_camera(camera,lighting.direction,.53)
	await tick(2)
	var count := 0
	for batch in lights._batches:
		count += batch.visible_instance_count
	_check(count > 0,"Fittings visible at " + label)
	print(label, " eye ", eye, "  total ", count, "  live ", _live_count(), " Sun ",lighting.direction)
	capture(label)


func _validate() -> void:
	_check(lights.detail == game.quality,"Geometry detail matches view")
	_check(lights._batches.size() == 4,"Four shared batches")
	var initial := lights.quality
	for preset: int in [0,3,0,1,2,initial]:
		game.camp.set_light_quality(preset)
		_check(lights.detail == game.quality,"Lighting independent of mesh quality")
		_check(lights.quality == preset,"Applied while stationary")
		_live_count()
	for h: Dictionary in lights._heads:
		var unit: Dictionary = h.unit
		var enabled: bool = unit.enabled and unit.powered and h.installed
		_check(h.live == enabled,"No light on a cold bus")
		if h.live:
			kept += 1
	_check(kept > 0,"A powered settlement is required")


func _inspect() -> void:
	game.set_physics_process(false)
	game.visor.hide()
	game.hands.hide()
	game.lamp.hide()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			phase = float(arg.trim_prefix("--phase="))
	var yard = game.yard
	home_id = yard.closest("hearth",game.actor.position)
	_check(home_id > 0,"Campaign includes H01")
	if not home_id:
		return
	home = game.camp.rigs[home_id]
	var last := home_id
	while game.camp.next_rooms.has(last):
		last = game.camp.next_rooms[last]
	end = game.camp.rigs[last]
	print("Main module ",home.transform,"  last ",end.transform)
	for u: Dictionary in yard.units.values():
		if home.position.distance_to(u.position) < 64.:
			print(u.kind," ",u.id," ",home.to_local(u.position)," active ",u.powered)
	for i in 20:
		var sun := StationPower.sun(i*108.)
		print("Light ",i*.05," ",sun," ",game.field.sun_visible(home.position+Vector3.UP*2.,sun))
	_validate()
	await _shot(home,Vector3(27.,17.,73.),Vector3(-7.,6.5,-13.),44.,"roof")
	await _shot(home,Vector3(4.9,1.65,-15.1),Vector3(.2,2.25,-8.1),52.,"lock",true)
	await _shot(end,Vector3(5.,1.66,12.6),Vector3(.51,2.15,4.3),50.,"collar",true)
	await _shot(home,Vector3(7.48,1.69,8.9),Vector3(2.95,2.21,3.55),65.,"passage",true)
	await _shot(home,Vector3(1.65,2.49,3.3),Vector3(-1.5,2.32,-1.5),71.,"inside")
	await _shot(home,Vector3(57.,25.,111.),Vector3(-5.,3.36,0.),32.,"distance")
	var mast: int = yard.closest("mast",home.position)
	if mast:
		await _shot(game.camp.rigs[mast],Vector3(3.5,1.67,-7.8),Vector3(0.,2.67,0.),53.,"mast",true)
	var depot: int = yard.closest("depot",home.position)
	if depot:
		await _shot(game.camp.rigs[depot],Vector3(3.41,1.67,-6.1),Vector3(0.,1.7,-1.12),54.,"apron",true)
	var press: int = yard.closest("press",home.position)
	if press:
		await _shot(game.camp.rigs[press],Vector3(-5.7,1.68,7.1),Vector3(2.5,1.7,1.71),61.,"row",true)
	_check(yard.units[home_id].enabled,"H01 initially enabled")
	_check(yard.toggle(home_id),"Disable the main room")
	for h: Dictionary in lights._heads:
		if h.unit.id == home_id:
			_check(not h.live,"H01 turned off immediately")
	await _shot(home,Vector3(4.9,1.65,-15.1),Vector3(.2,2.25,-8.1),52.,"outage",true)
	_check(yard.toggle(home_id),"Restore H01 supply")
	await _shot(home,Vector3(4.9,1.65,-15.1),Vector3(.2,2.25,-8.1),52.,"restored",true)
	for h: Dictionary in lights._heads:
		if h.unit.id == home_id:
			_check(h.live == (h.installed and h.unit.powered),"H01 checked after resupply")


func _run() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Use a copy of a crewed campaign in a disposable lf-replay- profile.")
		quit(1)
		return
	await boot()
	if root_app.menu.latest.is_empty():
		fail("A campaign checkpoint with an occupied station is required.")
	else:
		tap(KEY_ENTER)
		await wait_game()
		_check(game != null,"Restored the crewed settlement")
	if game:
		await tick(64)
		lights = game.camp.luminaires
		await _inspect()
	print("Yard luminaires. Checks ",checks,"  errors ",failed)
	await root_app.shutdown(int(failed > 0))
