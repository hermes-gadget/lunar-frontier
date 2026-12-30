@tool
extends EditorScenePostImport
## Use the shared stock maps only for verified copies of this edition.
## Keep all per-material factors, filters, UVs and channel selectors intact.
## Treat stock images as immutable. For a new stock edition reimport all client
## GLBs and run tests/residency/industry.gd. Cached scenes hold direct paths.

const ROOT := "res://assets/"
const CLIENTS := [
	"cargo/cable","cargo/cast","cargo/dewar",
	"cargo/electronics","cargo/refractory","cargo/reservoir",
	"freight/cold","freight/dispatch","harbor/handler",
	"industry/cassette","industry/digger","industry/ice",
	"industry/ore","industry/press","industry/rail",
	"industry/sled","launchpad/gallery","launchpad/launch",
	"meridian/receiver","metals/assembler","metals/glass",
	"metals/ilmenite","metals/junction","metals/lenses",
	"metals/silica","metals/smelter","metals/titanium",
	"metals/valves","overpass/overpass",
]
const MAPS := {
	"Machine_N":"1923e2ea8daaa2928085d87dd6aaeac941c0a2840628a9e04bda241b0a45b507",
	"Machine_ORM":"3f255d43c9b679cbf2991d7fc2b1115e1f01097f955c795c505264255186b440",
	"CutMetal_N":"259a3d1b74f8367bbc981b9272186fac1812d398c09cf04c564465c59ca5c159",
	"CutMetal_ORM":"5528c4f4a9fa370436936b5c35ebf85c65f2fa4395287d9ccdfeae69ff2e4df9",
	"Basalt_N":"60cf3d5074db7ef7c24a60c279ac5da69d08103b59c93eb7811499710597facf",
	"Basalt_ORM":"6b5bc63cd5a3d4e734942c30273d33ba1f9e6e5fe280f102552fd406522bb575",
}
const SLOTS := ["normal_texture","metallic_texture","roughness_texture","ao_texture","orm_texture"]


func _post_import(scene:Node) -> Object:
	var model := get_source_file().trim_prefix(ROOT).trim_suffix(".glb")
	if model not in CLIENTS or get_source_file()!=ROOT+model+".glb":return scene
	var cache := {}
	for part:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:continue
		for index in part.mesh.get_surface_count():
			_share(part.mesh.surface_get_material(index),model,cache)
			_share(part.get_surface_override_material(index),model,cache)
		_share(part.material_override,model,cache)
	return scene


func _share(material:Material,model:String,cache:Dictionary) -> void:
	if not material is BaseMaterial3D:return
	var prefix := ROOT+model+"_LFI_"
	for slot:String in SLOTS:
		var source := material.get(slot) as Texture2D
		if not source or not source.resource_path.begins_with(prefix):continue
		var key := source.resource_path.trim_prefix(prefix).trim_suffix(".png")
		if key not in MAPS or source.resource_path!=prefix+key+".png":continue
		if key.ends_with("_N")!=(slot=="normal_texture"):continue
		if not cache.has(key):cache[key]=_verified(source,key)
		if cache[key]:material.set(slot,cache[key])


static func _verified(source:Texture2D,key:String) -> Texture2D:
	if not source or source.resource_path.is_empty() or not FileAccess.file_exists(source.resource_path):return null
	var target := ROOT+"industry/stock/LFI_"+key+".png"
	if not FileAccess.file_exists(target) or not ResourceLoader.exists(target):return null
	if key not in MAPS:return null
	if source.get_size()!=Vector2(1024,1024):return null
	var first := ConfigFile.new()
	var second := ConfigFile.new()
	if first.load(source.resource_path+".import")!=OK or second.load(target+".import")!=OK:return null
	# Compare the entire processing recipe, including swizzles and mip flags.
	if not first.has_section("params") or not second.has_section("params"):return null
	if first.get_section_keys("params")!=second.get_section_keys("params"):return null
	for option:String in first.get_section_keys("params"):
		if first.get_value("params",option)!=second.get_value("params",option):return null
	if FileAccess.get_sha256(source.resource_path)!=MAPS[key] or FileAccess.get_sha256(target)!=MAPS[key]:return null
	# No forced import or preload. An unavailable canonical asset keeps the
	# local map, even on a clean build that has not yet processed the PNG.
	var imported:String=second.get_value("remap","path","")
	if imported.is_empty() or not FileAccess.file_exists(imported):return null
	var shared := ResourceLoader.load(target,"Texture2D") as Texture2D
	if not shared or shared.get_size()!=source.get_size() or shared.get_class()!=source.get_class():return null
	return shared
