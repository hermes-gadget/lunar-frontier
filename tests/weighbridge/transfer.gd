extends "res://tests/visual/flight_deck.gd"
## Use the actual manifest, physics load and mounted scales at Glass Flats.
## One controlled stock fixture supplies a depot within transfer range.
const Gauge := preload("res://scripts/vehicles/load_gauge.gd")
var rover
var scales: Gauge
var depot_id := 0


func check_load(kg: int, material: String, mode: String, level: int) -> void:
	check(is_equal_approx(rover.load_kg, kg), "Kestrel physics load")
	check(is_equal_approx(scales.mass_kg, rover.load_kg), "Lamp mass agrees with physics")
	check(scales.bars == level and scales.state == mode, "Payload indication " + mode)
	check(scales.product == rover.art.current_cargo, "Displayed pallet and readout match")
	for label: Label3D in scales.stock_labels:
		check(label.text == material, "Cargo type " + material)
	for label: Label3D in scales.mass_labels:
		check(label.text == "%d KG" % kg, "Net kg " + str(kg))
	for i in 2:
		var box := rover.art.model.find_child("SampleCase_" + str(i), true, false) as Node3D
		check(box.visible == (kg == 0), "Visible empty container " + str(i))
	print("W06 ", kg, " kg ", material, " ", level, " of 12 ", mode)


func take(item: String, count: int) -> void:
	var moved: int = game.yard.take(depot_id, item, game.actor.position, rover.position, true, count)
	check(moved == count, "Load " + item + " " + game.yard.last_error)


func put(item: String, count: int) -> void:
	var moved: int = game.yard.put(depot_id, item, game.actor.position, rover.position, true, count)
	check(moved == count, "Unload " + item + " " + game.yard.last_error)


func reload_manifest() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Exercise restore only in a private lf-replay- profile")
		return
	tap(KEY_F5)
	await tick(8)
	if root_app.archive.read("quick").is_empty():
		fail("Save laden Kestrel " + root_app.archive.error)
		return
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	if not game:
		fail("Resume laden Kestrel")
		return
	rover = game.pilot.rover
	scales = rover.art.find_child("LoadGauge", true, false) as Gauge
	check(scales != null and game.yard.units.has(depot_id), "Restored gauge and loading depot")
	if not failed:
		check_load(1092, "SILICA", "near_full", 11)


func rear_held(controller: bool, down: bool) -> void:
	if controller:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_B
		button.device = 0
		button.pressed = down
		Input.parse_input_event(button)
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_RIGHT
		button.pressed = down
		Input.parse_input_event(button)
	Input.flush_buffered_events()


func chase_view() -> void:
	var entrance: Vector3 = rover.art.entry.global_position
	await eye(-2.93, -.875, entrance - base + Vector3.UP * .35)
	tap(KEY_E)
	await tick(47)
	check(game.pilot.driving, "Board the loaded Kestrel")
	if not game.pilot.driving:
		return
	if not game.pilot.chase:
		pad(JOY_BUTTON_DPAD_DOWN)
	await tick(20)
	check(game.pilot.chase and game.camera.is_position_in_frustum(scales.mass_labels[2].global_position),
		"Rear scale in chase view")
	capture("chase")
	var heading: Vector3 = game.camera.basis.z
	for controller: bool in [false, true]:
		rear_held(controller, true)
		await tick(22)
		check(game.inputs.held("back") and game.pilot.looking_back, "Hold rear view")
		check(heading.dot(game.camera.basis.z) < -.65 and not game.instruments.rear_active, "Clear full chase glance")
		check_load(1092, "SILICA", "near_full", 11)
		if controller:
			capture("chase_back")
		rear_held(controller, false)
		await tick(9)
		check(not game.pilot.looking_back and heading.dot(game.camera.basis.z) > .94, "Release restores orbit")
		check(game.camera.is_position_in_frustum(scales.mass_labels[2].global_position), "Scale visible after glance")
	capture("chase_return")
	tap(KEY_E)
	await tick(48)
	check(not game.pilot.driving, "Dismount without obstruction")


func trials() -> void:
	base = game.field.site("Glass Flats")
	rover = game.pilot.rover
	scales = rover.art.find_child("LoadGauge", true, false) as Gauge
	check(scales != null, "KestrelArt must attach W06 at identity")
	if not scales:
		return
	check(scales.transform.is_equal_approx(Transform3D.IDENTITY), "S6 datum")
	if DisplayServer.get_name() != "headless":
		for face in 3:
			var socket := scales.mass_labels[face].get_parent() as Node3D
			for i in 12:
				var lens := scales.lamps.multimesh.get_instance_transform(i * 3 + face)
				check(lens.is_equal_approx(Gauge.cell_transform(socket, i)), "Lamp transform on renderer")
	await eye(-5.7, .1, Vector3(0., 1.56, .2))
	rover.recover(Transform3D(Basis.IDENTITY, base + Vector3.UP * .09))
	await tick(83)
	depot_id = place("depot", 0., -9.5)
	if failed:
		return
	var depot: Dictionary = game.yard.units[depot_id]
	depot.stock = {"silica":14, "water":1, "seal":10}
	check_load(0, "EMPTY", "empty", 0)
	capture("empty")
	take("silica", 6)
	var sample: Node3D = rover.art.stowed
	take("water", 1)
	take("seal", 10)
	await tick(8)
	check_load(550, "SILICA+", "working", 6)
	capture("half")
	put("seal", 10)
	put("water", 1)
	take("silica", 7)
	await tick(8)
	check_load(1092, "SILICA", "near_full", 11)
	check(rover.art.stowed == sample, "Reused pallet while quantity changed")
	check(game.yard.take(depot_id, "silica", game.actor.position, rover.position, true, 1) <= 0,
		"Reject the fourteenth silica")
	check_load(1092, "SILICA", "near_full", 11)
	capture("loaded")
	if not captures:
		await reload_manifest()
		if failed:
			return
		depot = game.yard.units[depot_id]
	await eye(-3.39, 1.92, Vector3(-1.234, 2.08, 1.84))
	capture("rail")
	await eye(0., 6.87, Vector3(0., 1.61, 2.45))
	capture("rear")
	await chase_view()
	if failed:
		return
	take("seal", 8)
	await tick(8)
	check_load(1100, "SILICA+", "full", 12)
	await eye(4.84, 3.18, Vector3(.75, 1.82, 1.65))
	capture("full")
	put("silica", 13)
	await tick(8)
	check_load(8, "B06", "working", 1)
	put("seal", 8)
	await tick(8)
	check_load(0, "EMPTY", "empty", 0)
	check(depot.stock == {"silica":14, "water":1, "seal":10}, "Inventory conserved")
	capture("returned")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	await trials()
	print("W06 S6 manifest. Checks ", checks, "  Errors ", failed)
	await root_app.shutdown(int(failed > 0))
