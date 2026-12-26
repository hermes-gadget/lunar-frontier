extends SceneTree
## Pressure glazing, coat/ink contrast, and original S6 operator datums.
const Vehicle := preload("res://scripts/vehicles/kestrel_art.gd")
const WINDOWS := ["Windshield","Port_Pane","Starboard_Pane"]
const PRINTS := ["VacuumInterfaces","PortHatchDetails","StarboardHatchDetails","SampleCase_0","SampleCase_1","CommandDeck"]
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_inspect")


func check(result: bool, task: String) -> void:
	checks += 1
	if not result:
		failed += 1
		push_error(task)


func _inspect() -> void:
	var art := Vehicle.new()
	art.make()
	root.add_child(art)
	var observed := 0
	var print_count := 0
	var pane: ShaderMaterial
	for piece: MeshInstance3D in art.model.find_children("*","MeshInstance3D",true,false):
		if piece.name in WINDOWS:
			observed += 1
			if not pane:
				pane = piece.material_override as ShaderMaterial
			check(pane and pane.shader == Vehicle.GLAZING and pane == piece.material_override, "One glazing material shared across five panes")
			check(piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "No solid window shadow")
			check(piece.mesh.get_surface_count()==1, "No opaque trim sharing the glass shader")
			var data := piece.mesh.surface_get_arrays(0)
			var xyz: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
			check(xyz.size() == uv.size() and uv.size() == (12 if piece.name == "Windshield" else 4), "Laminated UV2 on every pane corner")
			for i in mini(uv.size(),xyz.size()):
				var top := piece.to_global(xyz[i]).y > 2.1
				check(absf(uv[i].y - (0. if top else 1.)) < .002, "Top shade faces upward on " + piece.name)
				check(absf(uv[i].x-roundf(uv[i].x)) < .002, "Seal meets the edge")
		elif piece.name in PRINTS:
			print_count += 1
			var keys: Array[String] = []
			for surface in piece.mesh.get_surface_count():
				var m := piece.mesh.surface_get_material(surface) as StandardMaterial3D
				if not m or m.resource_name not in ["K6_WarmPrint","K6_CharcoalInk","K6_SafetyPrint"]:
					continue
				keys.append(m.resource_name)
				check(m.roughness >= .70 and m.metallic < .09, "Dry anti-glare print")
				check(not m.emission_enabled and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "Opaque non-emissive lettering")
			check("K6_WarmPrint" in keys and ("K6_CharcoalInk" in keys or piece.name == "CommandDeck"), "High-contrast trim on "+piece.name)
	check(observed == WINDOWS.size() and print_count == PRINTS.size(), "All revised finishes live in the imported rig")
	var anchors := {
		"DriverEye":Vector3(-.38,2.29,-.72),
		"PilotDisplay":Vector3(-.402,1.674113,-1.626328),
		"PassengerDisplay":Vector3(.402,1.674113,-1.626328),
		"Boarding":Vector3(-1.64,.48,-.875),
		"Exit":Vector3(-2.32,.03,-.875),
		"CargoAnchor":Vector3(0,1.229,1.78),
		"Hitch":Vector3(0,.702,2.721),
		"GullWing_L":Vector3(-1.25,2.675,-.88)
	}
	var fixed := art._part("StarboardHatchDetails")
	var fixed_pose := fixed.global_transform
	var port := art._part("PortHatchDetails")
	var moving_glass := art._part("Port_Pane")
	var to_latch := port.global_transform.affine_inverse() * moving_glass.global_transform
	for i in 9:
		var amount := i/8.
		art.set_hatch(amount)
		check(fixed.global_transform.is_equal_approx(fixed_pose), "Starboard service label stays put")
		check((port.global_transform*to_latch).is_equal_approx(moving_glass.global_transform), "Moving glass remains registered to the printed boarding hatch")
		check(is_equal_approx(port.global_basis.x.dot(Vector3.RIGHT),cos(deg_to_rad(-102.)*amount)), "Port boarding arrow follows hinge")
		for key: String in anchors:
			check(art._part(key).global_position.distance_to(anchors[key]) < .001, "Preserve "+key)
	art.free()
	print("Kestrel surface checks ",checks,", failures ",failed)
	quit(int(failed>0))
