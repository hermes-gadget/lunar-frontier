extends RefCounted
## Keep finishes per view. One original material shared by a hundred kit
## parts still has one coating, and unloading the colony releases the cache.
const LINER := preload("res://shaders/habitat.gdshader")
enum { PORCELAIN, ENAMEL, ALLOY, MLI, FABRIC, TREAD }
var _library := {}


static func _stock(label: String) -> int:
	match label:
		"Hearth_shell","Hearth_linen","Hearth_frost","Fixture_shell":return PORCELAIN
		"Hearth_blue","Hearth_slate","Hearth_graphite","Hearth_bay":return ENAMEL
		"Hearth_iron","Hearth_bright","Hearth_titanium","Hearth_brass","Hearth_shadow","Fixture_iron":return ALLOY
		"Hearth_thermal":return MLI
		"Hearth_sheet","Hearth_quilt","Hearth_grip","Hearth_indigo","Hearth_canvas","Hearth_pale","Fixture_sheet":return FABRIC
	return -1


func _coat(source: StandardMaterial3D, stock: int, deck: bool) -> ShaderMaterial:
	var variants: Dictionary = _library.get_or_add(source,{})
	if variants.has(deck):return variants[deck]
	var mat := ShaderMaterial.new()
	mat.shader = LINER
	mat.resource_name = source.resource_name
	mat.set_shader_parameter("finish",stock)
	mat.set_shader_parameter("deck",deck)
	mat.set_shader_parameter("paint",source.albedo_color)
	mat.set_shader_parameter("pigment_codes",source.resource_name.begins_with("Fixture_"))
	mat.set_shader_parameter("material_rm",Vector2(source.roughness,source.metallic))
	if source.roughness_texture:
		mat.set_shader_parameter("packed_map",source.roughness_texture)
	if source.normal_enabled and source.normal_texture:
		mat.set_shader_parameter("normal_map",source.normal_texture)
		mat.set_shader_parameter("relief",source.normal_scale)
	variants[deck] = mat
	return mat


func apply(base: Node3D, tier: int, tread: StandardMaterial3D) -> void:
	for part: MeshInstance3D in base.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or part.material_override:continue
		var deck := part.name in [&"HabInterior", &"LockInterior"]
		for i in part.mesh.get_surface_count():
			var override := part.get_surface_override_material(i)
			if override is ShaderMaterial and override.shader == LINER:
				if tier < 2:
					var shoe: bool = override.get_shader_parameter("finish") == TREAD
					part.set_surface_override_material(i,tread if shoe else null)
				continue
			# Custom colours, glass, instrumentation and emergency lights
			# already have specialised live overrides. Only dress raw stock.
			if tier < 2 or (override and override != tread):continue
			var source := part.get_active_material(i) as StandardMaterial3D
			if not source or source.emission_enabled or source.albedo_texture:continue
			if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:continue
			var stock := TREAD if source == tread else _stock(source.resource_name)
			if stock >= 0:part.set_surface_override_material(i,_coat(source,stock,deck))
