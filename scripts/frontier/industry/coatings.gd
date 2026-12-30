extends RefCounted
## Apply a finish only to identified opaque surfaces. Preserve imported meshes,
## skinning, prints, optical glass, dynamic circuits and the baked distance set.
const HARD:=preload("res://scripts/frontier/industry/equipment.gdshader")
const FABRIC:=preload("res://scripts/frontier/industry/textile.gdshader")
const STOCK:=preload("res://scripts/frontier/industry/rolled_stock.gdshader")
enum { CERAMIC, PAINT, METAL, FOIL, ELASTOMER, WAFER, CLOTH, GRIP, TRICKLE, RADIATOR }
const FINISHES:={
	"LFI_linen":CERAMIC,"LFI_shell":CERAMIC,"LFI_ceramic":CERAMIC,"LFI_chamotte":CERAMIC,
	"LFI_slate":PAINT,"LFI_graphite":PAINT,"LFI_blue":PAINT,"LFI_bay":PAINT,
	"LFI_mint":PAINT,"LFI_orange":PAINT,"LFI_shadow":PAINT,"LFI_cobalt":PAINT,
	"LFI_carmine":PAINT,"LFI_brick":PAINT,
	"LFI_titanium":METAL,"LFI_iron":METAL,"LFI_bright":METAL,"LFI_brass":METAL,
	"LFI_copper":METAL,"LFI_gilt":METAL,"LFI_billet":METAL,"LFI_rubber":ELASTOMER,
	"LF_Field_ivory":CERAMIC,"LF_Field_bone":CERAMIC,"LF_Field_mist":PAINT,
	"LF_Field_orange":PAINT,"LF_Field_armor":PAINT,"LF_Field_ink":PAINT,
	"LF_Field_titanium":METAL,"LF_Field_alloy":METAL,"LF_Field_brass":METAL,
	"LF_Field_copper":FOIL,"LF_Field_seal":ELASTOMER,"LF_Field_wafer":WAFER,
	"LF_Orbit_bronze":METAL,"LF_Orbit_alloyDark":METAL,"LF_Orbit_silver":FOIL,
	"K6_Porcelain":CERAMIC,"K6_Bone":CERAMIC,"K6_Ceramic":CERAMIC,
	"K6_Graphite":PAINT,"K6_Amber":PAINT,"K6_Red":PAINT,"K6_Seal":ELASTOMER,
	"K6_Gunmetal":METAL,"K6_Titanium":METAL,"K6_Nickel":METAL,"K6_Copper":METAL,
	"K6_Ceramet":METAL,"K6_SpringMesh":METAL,"K6_MLI":FOIL,"K6_Solar":TRICKLE,
	"LF_Suit_Shell":CERAMIC,"LF_Suit_Ceramic":CERAMIC,"LF_Suit_Guard":PAINT,
	"LF_Suit_RolePaint":PAINT,"LF_Suit_Nickel":METAL,"LF_Suit_Copper":METAL,
	"LF_Suit_Metal":METAL,"LF_Suit_Oxide":METAL,"LF_Echo_Bronze":METAL,
	"LF_Suit_Rubber":ELASTOMER,"LF_Suit_Gasket":ELASTOMER,
	"LF_Suit_Cloud":CLOTH,"LF_Suit_Canvas":CLOTH,"LF_Suit_Tape":CLOTH,
	"LF_Suit_Slate":CLOTH,"LF_Suit_Charcoal":CLOTH,"LF_Suit_Dyneema":CLOTH,
	"LF_Suit_RoleCloth":CLOTH,"LF_Suit_Sage":CLOTH,"LF_Suit_Grip":GRIP,
}
# Shared by identical rigs. Keep no strong references to streamed textures.
static var _materials:Dictionary[String,WeakRef]={}


static func _finish(source:StandardMaterial3D,kind:int,wheel:bool)->ShaderMaterial:
	var key:="%s/%s/%d"%[source.resource_path,source.resource_name,int(wheel)]
	var cached:WeakRef=_materials.get(key)
	if cached:
		var found:=cached.get_ref() as ShaderMaterial
		if found:return found
	var mat:=ShaderMaterial.new()
	mat.resource_name=source.resource_name
	mat.shader=FABRIC if kind in [CLOTH,GRIP] else HARD
	mat.set_shader_parameter("pigment",source.albedo_color)
	if source.albedo_texture:mat.set_shader_parameter("dye",source.albedo_texture)
	if source.normal_enabled and source.normal_texture:
		mat.set_shader_parameter("grain",source.normal_texture)
		mat.set_shader_parameter("relief",source.normal_scale)
	if mat.shader==FABRIC:
		mat.set_shader_parameter("grip",kind==GRIP)
	else:
		# All selected textured finishes originate in the glTF library.
		# Its linear green and blue channels hold roughness and metalness.
		if source.roughness_texture:mat.set_shader_parameter("orm",source.roughness_texture)
		mat.set_shader_parameter("base_rm",Vector2(source.roughness,source.metallic))
		mat.set_shader_parameter("finish",kind)
		mat.set_shader_parameter("wheel",wheel)
		mat.set_shader_parameter("rover",source.resource_name.begins_with("K6_"))
	_materials[key]=weakref(mat)
	return mat


static func dress(part:MeshInstance3D,level:int)->void:
	if not part.mesh or part.material_override or part.name==&"DistanceShell":return
	var wheel:=part.name.begins_with("Wheel_")
	for index in part.mesh.get_surface_count():
		var current:=part.get_surface_override_material(index)
		if current:
			if level<2 and current is ShaderMaterial and current.shader in [HARD,FABRIC]:
				part.set_surface_override_material(index,null)
			continue
		if level<2:continue
		var source:=part.mesh.surface_get_material(index) as StandardMaterial3D
		if not source or source.vertex_color_use_as_albedo or source.cull_mode!=BaseMaterial3D.CULL_BACK:continue
		if source.emission_enabled or source.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
		var kind:int=FINISHES.get(source.resource_name,-1)
		# The same cold finish is also used on the optical head. Only
		# the near Footplate has the bank of sixteen heat-rejection tiles.
		if part.name==&"Footplate" and source.resource_name=="LF_Iris_cold":kind=RADIATOR
		if kind>=0:part.set_surface_override_material(index,_finish(source,kind,wheel))


static func _stock(part:MultiMeshInstance3D,level:int)->void:
	if part.material_override:
		if level<2 and part.material_override is ShaderMaterial and part.material_override.shader==STOCK:
			part.material_override=null
		return
	if level<2 or not part.multimesh:return
	var mesh:=part.multimesh.mesh as PrimitiveMesh
	if not mesh or not mesh.material is StandardMaterial3D:return
	var source:=mesh.material as StandardMaterial3D
	if not source.resource_name.begins_with("Fitting_"):return
	var key:=source.resource_name
	var cached:WeakRef=_materials.get(key)
	var mat:ShaderMaterial=cached.get_ref() if cached else null
	if not mat:
		mat=ShaderMaterial.new()
		mat.shader=STOCK
		mat.set_shader_parameter("pigment",source.albedo_color)
		mat.set_shader_parameter("base_rm",Vector2(source.roughness,source.metallic))
		mat.set_shader_parameter("slab",mesh is BoxMesh)
		_materials[key]=weakref(mat)
	part.material_override=mat


static func apply(rig:Node3D,level:int)->void:
	var close_up:=level>=2
	if rig.get_meta(&"machined_surfaces",false)==close_up:return
	rig.set_meta(&"machined_surfaces",close_up)
	var installed:=rig.has_meta(&"piece_id")
	var receivers:Array[GeometryInstance3D]=[]
	for part in rig.find_children("*","GeometryInstance3D",true,false):
		if part is MeshInstance3D:dress(part,level)
		elif part is MultiMeshInstance3D:_stock(part,level)
		if not installed or not close_up:continue
		if part.material_override is ShaderMaterial and part.material_override.shader==STOCK:
			receivers.append(part)
		elif part is MeshInstance3D and part.mesh:
			for i in part.mesh.get_surface_count():
				var finish:=part.get_surface_override_material(i) as ShaderMaterial
				if finish and finish.shader==HARD:
					receivers.append(part)
					break
	if installed:
		rig.set_meta(&"wear_receivers",receivers)
		rig.set_meta(&"wear_step",-1)


# The network accumulates shaft seconds only while actually operating,
# including served solar generation. No wall clock or new saved counters.
static func weather(rig:Node3D,m:Dictionary)->void:
	if not rig.has_meta(&"wear_receivers"):return
	var time:float=m.shaft
	var abrasive:bool=m.kind in ["bore","digger","roadheader"]
	var step:=roundi(64.*time/(time+(360. if abrasive else 900.)))
	if rig.get_meta(&"wear_step",-1)==step:return
	rig.set_meta(&"wear_step",step)
	var use:=step/64.
	var data:=Vector4(use*(1. if abrasive else .72),use,(m.id%97)*.329,m.pos.y)
	for part:GeometryInstance3D in rig.get_meta(&"wear_receivers"):
		if is_instance_valid(part):part.set_instance_shader_parameter(&"service_data",data)
