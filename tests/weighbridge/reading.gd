extends SceneTree
## Bench verification for the actual imported lenses and display sockets.
const Gauge := preload("res://scripts/vehicles/load_gauge.gd")
var scale_unit := Gauge.new()
var checks := 0
var failures := 0


func verify(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failures += 1
		if failures <= 10:
			push_error(why)


func _initialize() -> void:
	_run.call_deferred()


func expect_reading(stock: Dictionary, kg: int, nameplate: String, state: String, bars: int) -> void:
	var original := stock.duplicate()
	scale_unit.display(stock)
	verify(stock == original, "Visuals changed cargo")
	verify(is_equal_approx(scale_unit.mass_kg, kg), "Wrong net mass")
	verify(scale_unit.state == state, "Wrong payload state")
	verify(scale_unit.bars == bars, "Wrong scale count")
	verify(scale_unit.lamps.multimesh.visible_instance_count == bars * 3, "Lamp faces out of sync")
	for i in 3:
		verify(scale_unit.mass_labels[i].text == "%d KG" % kg, "Wrong mass string")
		verify(scale_unit.stock_labels[i].text == nameplate, "Wrong material mark")
		verify(scale_unit.mass_labels[i].modulate.is_equal_approx(scale_unit._lit.albedo_color), "Lamp colour mismatch")


func layout() -> void:
	var lamps := scale_unit.lamps.multimesh
	verify(lamps.instance_count == 36, "Three arrays of twelve lamps")
	var faces := [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK]
	for face in 3:
		var socket := scale_unit.mass_labels[face].get_parent() as Node3D
		verify(socket.basis.z.is_equal_approx(faces[face]), "Inverted label")
		verify(scale_unit.stock_labels[face].get_parent() == socket, "Product label adrift")
		for i in 12:
			# The headless rendering server returns identity for every
			# MultiMesh slot. The graphical transfer checks the uploaded data.
			var lens := Gauge.cell_transform(socket, i)
			verify(lens.basis.z.is_equal_approx(faces[face]), "Lens orientation")
			var at := socket.to_local(lens.origin)
			verify(at.distance_to(Vector3((i - 5.5) * .078, -.071, .004)) < .00001, "Misaligned graduation")
	verify(not scale_unit.model.find_child("CellLens", true, false).visible, "Visible duplicate template")
	verify(not scale_unit.find_children("*", "CollisionObject3D", true, false).size(), "Added a physical barrier")


func products() -> void:
	for item: String in Gauge.Yard.Catalog.CARGO:
		scale_unit.display({item:1, "seal":1} if item != "seal" else {"seal":1, "hydrogen":0})
		verify(scale_unit.product == item, "Wrong heaviest product " + item)
		var label := scale_unit.stock_labels[0]
		var width := label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
		verify(width * label.pixel_size < .432, "Legend crosses the divider " + item)
		verify(not label.text.is_empty(), "Blank legend " + item)
	var previous := 0
	for kg in 1101:
		scale_unit.display({"seal":kg})
		var bars := scale_unit.bars
		verify(bars >= previous and bars <= previous + 1, "Non-monotonic graduations")
		verify((bars == 12) == (kg == 1100), "Early limit indication")
		verify((bars == 0) == (kg == 0), "False empty indication")
		previous = bars


func _run() -> void:
	root.add_child(scale_unit)
	scale_unit.make()
	scale_unit.make()
	await process_frame
	if scale_unit.mass_labels.size() != 3 or scale_unit.stock_labels.size() != 3:
		push_error("Need three independent dials")
		quit(1)
		return
	layout()
	expect_reading({}, 0, "EMPTY", "empty", 0)
	expect_reading({"silica":1}, 84, "SILICA", "working", 1)
	expect_reading({"silica":6, "water":1, "seal":10}, 550, "SILICA+", "working", 6)
	expect_reading({"silica":11}, 924, "SILICA", "working", 10)
	expect_reading({"silica":11, "seal":11}, 935, "SILICA+", "near_full", 10)
	expect_reading({"silica":13}, 1092, "SILICA", "near_full", 11)
	expect_reading({"silica":13, "seal":8}, 1100, "SILICA+", "full", 12)
	expect_reading({"water":7, "silica":3}, 504, "WATER+", "working", 5)
	expect_reading({"silica":3, "water":7}, 504, "SILICA+", "working", 5)
	products()
	expect_reading({"silica":0}, 0, "EMPTY", "empty", 0)
	print("Payload scales. Checks ", checks, "  Errors ", failures)
	quit(int(failures > 0))
