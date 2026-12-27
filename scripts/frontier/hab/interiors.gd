extends RefCounted
## Furnishings have no simulation of their own. A pressure room supplies
## the circuit state and the current number of specialists. The controller
## shares all geometry and finishes, including unpowered variants.
const Set := preload("res://assets/interiors/interiors.glb")
const Catalog := preload("res://scripts/frontier/hab/catalog.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const KIT := {
	"workbench":"Workbench", "lab":"Analysis", "observatory":"Survey",
	"clinic":"Treatment", "mess":"Galley"
}
const LAMP := {
	"workbench":[Vector3(-.094,1.291,-.17), Color("ffe4ba"), .27],
	"lab":[Vector3(.592,1.229,-.216), Color("9eefff"), .101],
	"observatory":[Vector3(.131,1.198,-.036), Color("8bdedb"), .19],
	"clinic":[Vector3(.737,1.182,.036), Color("b8f4ef"), .14],
	"mess":[Vector3(0,.594,-.509), Color("ffc574"), .23]
}
const INDICATORS := ["Fixture_pilot","Hearth_aqua","Hearth_gold","Hearth_dim","Hearth_task","Hearth_soft"]
static var _meshes: Dictionary = {}
static var _films: Dictionary = {}
static var _paint: Dictionary = {}
static var _dark: Dictionary = {}
var _kind := ""
var _tint := 0
var _tier := -1
var _power := false
var _crew := 0
var _main: MeshInstance3D
var _place: MeshInstance3D
var _lamp: OmniLight3D
var _circuits := []


static func handles(kind: String) -> bool:
	return KIT.has(kind)


static func _load_kit() -> void:
	if not _meshes.is_empty(): return
	var source := Set.instantiate()
	for member: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(member.name)] = member.mesh
		for index in member.mesh.get_surface_count():
			var mat := member.mesh.surface_get_material(index) as StandardMaterial3D
			if mat.resource_name in ["Fixture_iron","Fixture_shell","Fixture_sheet"]:
				mat.vertex_color_is_srgb = true
			if mat.resource_name == "Fixture_iron": mat.metallic = .56
	source.free()


static func _unlit(source: StandardMaterial3D) -> StandardMaterial3D:
	if not _dark.has(source):
		var mat := source.duplicate() as StandardMaterial3D
		if source.resource_name == "Fixture_pilot":
			# An amber locator runs off the emergency telltale circuit.
			mat.albedo_color = Color("7c2912")
			mat.emission = Color("f65b20")
			mat.emission_energy_multiplier = .54
		else:
			mat.emission_enabled = false
			mat.albedo_color = Color("524d43") if source.resource_name in ["Hearth_task","Hearth_soft"] else Color("192e35")
		_dark[source] = mat
	return _dark[source]


static func _piece(base: Node3D, title: String) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = title
	model.layers |= Hearth.LIGHT_MASK
	base.add_child(model)
	return model


func install(base: Node3D, body: StaticBody3D, piece: Dictionary, size: Vector3, quality: int) -> void:
	_load_kit()
	_kind = piece.kind
	_tint = clampi(piece.get("color",0),0,Catalog.PAINT.size()-1)
	_main = _piece(base,KIT[_kind])
	if _kind == "mess": _place = _piece(base,"Welcome")
	if base.is_inside_tree():
		_lamp = OmniLight3D.new()
		_lamp.name = "InstrumentLight"
		_lamp.position = LAMP[_kind][0]
		_lamp.light_color = LAMP[_kind][1]
		_lamp.light_size = .16
		_lamp.omni_range = 1.25
		_lamp.omni_attenuation = 1.12
		_lamp.light_specular = .085
		_lamp.light_cull_mask = Hearth.LIGHT_MASK
		base.add_child(_lamp)
	else:
		# A catalogue miniature displays the working instruments without
		# constructing a real lamp or connecting to an installed circuit.
		_power = true
	_fit(body,size)
	set_quality(quality)


func _dress(model: MeshInstance3D, key: String) -> void:
	for index in model.get_surface_override_material_count():
		model.set_surface_override_material(index,null)
	model.mesh = _meshes[key + ("Lite" if _tier == 0 else "")]
	model.visibility_range_end = 34. if _tier == 0 else 72.
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _tier == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Hearth.finish_glass(model,_films)
	for index in model.mesh.get_surface_count():
		var mat := model.mesh.surface_get_material(index) as StandardMaterial3D
		if mat.resource_name in INDICATORS:
			_circuits.append([model,index,_unlit(mat)])
		elif _tint and mat.resource_name == "Hearth_orange":
			if not _paint.has(_tint):
				var tinted := mat.duplicate() as StandardMaterial3D
				tinted.albedo_color = Color(Catalog.PAINT[_tint])
				_paint[_tint] = tinted
			model.set_surface_override_material(index,_paint[_tint])


func set_quality(level: int) -> void:
	if level == _tier: return
	_tier = level
	_circuits.clear()
	_dress(_main,KIT[_kind])
	if _place: _dress(_place,"Welcome")
	sample(_power,_crew)


func sample(powered: bool, crew_count: int) -> void:
	_power = powered
	_crew = crew_count
	if _place: _place.visible = crew_count > 0
	for circuit: Array in _circuits:
		circuit[0].set_surface_override_material(circuit[1],null if powered else circuit[2])
	if _lamp: _lamp.light_energy = LAMP[_kind][2] if powered and _tier > 0 else 0.


func _fit(body: StaticBody3D, size: Vector3) -> void:
	# Keep the catalogue footprint at boot level. Use a second tier of
	# small hulls for the instruments, leaving clear space over worktops.
	var h: float = {"workbench":.91, "lab":.896, "observatory":.9, "clinic":.794, "mess":.716}[_kind]
	Solid.box(body, Vector3.UP*h*.5, Vector3(size.x,h,size.z))
	match _kind:
		"workbench":
			Solid.box(body,Vector3(0,1.172,.283),Vector3(1.84,.547,.178))
			Solid.box(body,Vector3(.067,1.061,-.146),Vector3(.825,.307,.297))
			Solid.box(body,Vector3(-.735,1.14,-.02),Vector3(.163,.46,.246))
			Solid.box(body,Vector3(-.413,1.392,-.11),Vector3(.741,.119,.172))
		"lab":
			Solid.box(body,Vector3(.654,1.238,.034),Vector3(.494,.683,.514))
			Solid.box(body,Vector3(.093,1.204,-.026),Vector3(.354,.614,.411))
			Solid.box(body,Vector3(-.552,1.23,.242),Vector3(.716,.652,.198))
			Solid.box(body,Vector3(-.551,1.019,-.115),Vector3(.648,.253,.213))
		"observatory":
			Solid.box(body,Vector3(0,1.222,.204),Vector3(1.503,.663,.322))
			Solid.box(body,Vector3(.517,1.024,-.097),Vector3(.284,.269,.294))
		"clinic":
			Solid.box(body,Vector3(.747,.892,0),Vector3(.691,.189,.902))
			Solid.box(body,Vector3(.739,1.23,.275),Vector3(.655,.508,.228))
			Solid.box(body,Vector3(-.806,.918,0),Vector3(.189,.193,.62))
		"mess":
			Solid.box(body,Vector3(0,.793,0),Vector3(1.788,.166,.772))
