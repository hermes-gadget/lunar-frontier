extends "res://tests/visual/flight_deck.gd"
## Gallery bench on surveyed terrain. Use the live helmet camera and a real
## walk up the ramp. The three commission records are synthetic fixtures.
const Board := preload("res://scripts/sim/commissions.gd")
const MODEL := "res://assets/commissions/plate"
var plate: Node3D
var plate_info: Dictionary
var focus := Vector3.ZERO


func _mount() -> void:
	gallery = installation("gallery", base)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/launchpad/gallery.json"))
	var body := StaticBody3D.new()
	gallery.add_child(body)
	for box: Dictionary in manifest.godot_collision_boxes:
		var volume := BoxShape3D.new()
		volume.size = Vehicle.vector(box.size)
		var shape := CollisionShape3D.new()
		shape.shape = volume
		shape.name = box.name
		shape.position = Vehicle.vector(box.centre)
		if box.has("rotation_degrees"):
			shape.rotation_degrees = Vehicle.vector(box.rotation_degrees)
		body.add_child(shape)
	plate_info = JSON.parse_string(FileAccess.get_file_as_string(MODEL + ".json"))
	plate = (load(MODEL + ".glb") as PackedScene).instantiate()
	gallery.add_child(plate)
	focus = plate.to_global(Vehicle.vector(plate_info.godot_face))
	check(plate.transform.is_equal_approx(Transform3D.IDENTITY), "Dedicated gallery coordinates")
	check(plate.find_child("Dedication", true, false) != null, "Postflight dedication")
	var engraving := plate.find_child("Dedication", true, false) as MeshInstance3D
	var bounds := engraving.transform * engraving.get_aabb()
	check(bounds.position.x > 1.14 and bounds.end.x < 2.15, "Frame clears the latch and entrance")
	check(bounds.position.y > 2.18 and bounds.end.y < 3.05, "Frame clears the handhold and header")
	check(bounds.position.z > -3.96, "Within the existing lock footprint")


func _awards(amount: int) -> void:
	var state := Board.new().snapshot()
	if amount > 0:
		state.stations[3] = true
		state.returned = Board.PALLETS
	if amount > 1:
		state.garden = Board.NIGHT
	if amount > 2:
		state.optics = Board.CONCURRENT
	check(Board.valid(state), "Valid field records")
	var records := Board.new()
	records.restore(state)
	for key: String in Board.LEADS:
		var seal := plate.find_child(plate_info.award_nodes[key], true, false) as MeshInstance3D
		check(seal != null, "Enamel seal " + key)
		if not seal:
			continue
		seal.visible = records.done(key)
		check(seal.visible == (Board.LEADS.find(key) < amount), "Service history " + key)
		if records.done(key):
			records.toggle(key)
			records.toggle(key)
			check(records.done(key) and not records.enabled(key), "Permanent honours " + key)


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	base = game.field.site("Departure Terrace")
	await eye(0., -9., Vector3(0., 2., -3.9))
	await tick(85)
	_mount()
	_awards(0)
	await tick(8)
	await face(base + Vector3(0., 2.05, -3.92))
	capture("entry")
	await walk_to(base + Vector3(.32, .37, -5.26))
	await face(focus)
	var at: Vector3 = game.actor.position - base
	check(at.y > .23 and at.z > -5.6 and at.z < -4.9, "Stand on the G01 boarding ramp")
	check(game.camera.is_position_in_frustum(focus), "See plaque from ramp")
	capture("first_watch")
	_awards(1)
	await tick(4)
	capture("first_seal")
	_awards(2)
	_awards(3)
	await tick(4)
	capture("full_watch")
	await walk_to(base + Vector3(.02, 0., -7.81))
	await walk_to(base + Vector3(1.63, 0., -7.81))
	await walk_to(base + Vector3(1.63, 0., -5.19))
	await face(focus)
	check(game.camera.is_position_in_frustum(focus), "See plaque from ground")
	capture("surface")
	portrait(base + Vector3(1.85, 2.27, -5.24), focus, 29., "detail")
	print("Gallery dedication. Checks ", checks, "  Errors ", failed)
	await root_app.shutdown(int(failed > 0))
