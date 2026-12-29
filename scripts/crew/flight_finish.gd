extends RefCounted
## Shared cloth, coated faceplate and skin at both viewing distances.
## Preserve the graphics pass' per-tier shaders, labels and grip relief.
const Coatings:=preload("res://scripts/frontier/industry/coatings.gd")
const WEAVE:="res://assets/crew/flight_weave_n.png"
const PALM:="res://assets/crew/palm_n.png"
const TONES:={
	"Cloud":Color("d4d1c5"),"Canvas":Color("a5acaa"),"Dyneema":Color("cbb797"),
	"Tape":Color("4e5964"),"Shell":Color("dfddcf"),"Ceramic":Color("a3b2b5"),
	"Slate":Color("354958"),"Glare":Color("cb9154"),"Metal":Color("929fa5"),
	"Guard":Color("3b4954"),"Grip":Color("41454a")
}
static var _shared:Dictionary[String,WeakRef]={}

static func skin(material:StandardMaterial3D,scale:=1.)->void:
	material.normal_texture=load(PALM)
	material.normal_enabled=true
	material.normal_scale=.56
	material.uv1_scale=Vector3(scale,scale,1.)
	material.roughness=.61
	material.metallic_specular=.31
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func dress(item:MeshInstance3D,tier:int)->void:
	# Restore only our own overrides before the tier switch. The wearer's
	# lacquer and decals still belong to the imported instance.
	for i in item.mesh.get_surface_count():
		var current:=item.get_surface_override_material(i)
		if current and current.has_meta(&"flight_finish"):
			item.set_surface_override_material(i,null)
	if tier>=0:Coatings.dress(item,tier)
	for i in item.mesh.get_surface_count():
		var original:=item.mesh.surface_get_material(i) as StandardMaterial3D
		if not original:continue
		var role:=original.resource_name.trim_prefix("LF_Suit_")
		var hand:=role in ["SW07_Skin","SW07_Blush","SW07_Fold"]
		if not hand and not TONES.has(role):continue
		var mat:=item.get_active_material(i)
		if not mat:continue
		var textile:=role in ["Canvas","Cloud","Dyneema","Tape","Slate"]
		var key:="%d/%d"%[original.get_instance_id(),int(mat is ShaderMaterial)]
		var old:WeakRef=_shared.get(key)
		var kept:=old.get_ref() as Material if old else null
		if not kept:
			kept=mat.duplicate() as Material
			kept.set_meta(&"flight_finish",true)
			kept.resource_name=original.resource_name
			if kept is ShaderMaterial:
				kept.set_shader_parameter("pigment",TONES[role])
				if textile:
					kept.set_shader_parameter("grain",load(WEAVE))
					kept.set_shader_parameter("relief",.73)
			elif kept is StandardMaterial3D:
				if hand:skin(kept,13.5)
				else:kept.albedo_color=TONES[role]
				if textile:
					kept.normal_enabled=true
					kept.normal_texture=load(WEAVE)
					kept.normal_scale=.89
					kept.metallic_specular=.23
				if role=="Glare":
					kept.metallic=.87
					kept.roughness=.17
					kept.clearcoat_enabled=true
					kept.clearcoat=.46
					kept.clearcoat_roughness=.14
				kept.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			_shared[key]=weakref(kept)
		item.set_surface_override_material(i,kept)
