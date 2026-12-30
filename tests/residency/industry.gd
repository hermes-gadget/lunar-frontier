extends SceneTree
## Run in a fresh project process before and after the import pass, respectively:
## tools/lf --headless --script res://tests/residency/industry.gd -- --baseline
## tools/lf --headless --script res://tests/residency/industry.gd
## Compare signatures and path counts. Headless IDs establish sharing, not VRAM.
const ROOT := "res://assets/"
# Measured on the original, unshared 29 models. A new map set or a
# material edit must be compared with that control before retargeting.
const EXPECTED_BINDINGS := 3645
const EXPECTED_SIGNATURE := "9000ce21755d4df9187ba228b44fea36fa934ee31b3178aa609006675ce4e048"
const COATINGS := ["CutMetal","Machine"]
const WITH_ROCK := ["Basalt","CutMetal","Machine"]
const MODELS := {
	"cargo/cable":COATINGS,
	"cargo/cast":COATINGS,
	"cargo/dewar":COATINGS,
	"cargo/electronics":COATINGS,
	"cargo/refractory":COATINGS,
	"cargo/reservoir":COATINGS,
	"freight/cold":WITH_ROCK,
	"freight/dispatch":COATINGS,
	"harbor/handler":COATINGS,
	"industry/cassette":COATINGS,
	"industry/digger":WITH_ROCK,
	"industry/ice":COATINGS,
	"industry/ore":WITH_ROCK,
	"industry/press":COATINGS,
	"industry/rail":COATINGS,
	"industry/sled":COATINGS,
	"launchpad/gallery":WITH_ROCK,
	"launchpad/launch":WITH_ROCK,
	"meridian/receiver":COATINGS,
	"metals/assembler":COATINGS,
	"metals/glass":COATINGS,
	"metals/ilmenite":WITH_ROCK,
	"metals/junction":COATINGS,
	"metals/lenses":COATINGS,
	"metals/silica":WITH_ROCK,
	"metals/smelter":COATINGS,
	"metals/titanium":COATINGS,
	"metals/valves":COATINGS,
	"overpass/overpass":COATINGS,
}
var baseline := false
var packed_client := false
var failures := 0
var textures := {}
var signatures := PackedStringArray()
var stock_hashes := {}


func _check(ok:bool,detail:String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL  ",detail)


func _inspect(mat:Material,expected:Dictionary,seen:Dictionary,location:String) -> void:
	if not mat is BaseMaterial3D:return
	var base := mat as BaseMaterial3D
	for slot in BaseMaterial3D.TEXTURE_MAX:
		var tex := base.get_texture(slot)
		if not tex:continue
		var path := tex.resource_path
		_check(expected.has(path),"unexpected texture "+path+" on "+mat.resource_name)
		if not expected.has(path):continue
		seen[path]=true
		var key:String=expected[path]
		_check(tex.get_size()==Vector2(1024,1024),"dimensions "+path)
		if textures.has(path):_check(textures[path]==tex,"different objects for "+path)
		textures[path]=tex
		signatures.append(str(location,"/",mat.resource_name,"/",slot,"/",key,"/",base.texture_filter,"/",
				base.texture_repeat,"/",base.normal_scale,"/",base.roughness_texture_channel,"/",
				base.metallic_texture_channel,"/",base.ao_texture_channel,"/",base.metallic,"/",base.roughness))


func _model(model:String) -> void:
	var expected := {}
	var local_maps := PackedStringArray()
	var seen := {}
	for kind:String in MODELS[model]:
		for suffix:String in ["_N.png","_ORM.png"]:
			var key := "LFI_"+kind+suffix
			var local := ROOT+model+"_"+key
			var stock := ROOT+"industry/stock/"+key
			local_maps.append(local)
			expected[local if baseline else stock]=key
			if not baseline and not packed_client:
				if not stock_hashes.has(stock):stock_hashes[stock]=FileAccess.get_sha256(stock)
				var digest:String=stock_hashes[stock]
				_check(not digest.is_empty() and digest==FileAccess.get_sha256(local),"source differs "+local)
	var packed := load(ROOT+model+".glb") as PackedScene
	_check(packed!=null,"scene "+model)
	if not packed:return
	var rig := packed.instantiate()
	for part:MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:continue
		var location := model+"/"+str(rig.get_path_to(part))
		for index in part.mesh.get_surface_count():
			_inspect(part.mesh.surface_get_material(index),expected,seen,location+"/mesh/"+str(index))
			_inspect(part.get_surface_override_material(index),expected,seen,location+"/surface/"+str(index))
		_inspect(part.material_override,expected,seen,location+"/override")
	for path:String in expected:_check(seen.has(path),model+" missing "+path)
	for path:String in local_maps:
		_check(ResourceLoader.has_cached(path)==baseline,"unexpected cache state "+path)
	rig.free()


func _fallback() -> void:
	# Load the editor hook only after the cache census. These intentionally
	# separate objects must not be mistaken for scene dependencies.
	var hook=load("res://tests/residency/industry_maps.gd")
	var machine:=load(ROOT+"industry/digger_LFI_Machine_N.png") as Texture2D
	var alternate:=load(ROOT+"industry/digger_LFI_Basalt_N.png") as Texture2D
	var original:=textures.get(ROOT+"industry/stock/LFI_Machine_N.png") as Texture2D
	_check(is_instance_valid(original) and hook._verified(machine,"Machine_N")==original,"shared stock identity")
	_check(hook._verified(alternate,"Machine_N")==null,"changed source content must stay local")
	_check(hook._verified(machine,"Machine_n")==null,"case-sensitive names")
	_check(hook._verified(machine,"Missing_N")==null,"no matching stock")
	_check(hook._verified(null,"Machine_N")==null,"missing original")
	_check(hook._verified(ImageTexture.new(),"Machine_N")==null,"unnamed original")


func _finish_maps(meshes:Dictionary,prefix:String) -> void:
	# The two drill heads attach these maps in code rather than at import.
	var found:={}
	for mesh:Mesh in meshes.values():
		for index in mesh.get_surface_count():
			var mat:=mesh.surface_get_material(index) as StandardMaterial3D
			if not mat or mat.resource_name not in [prefix+"Steel",prefix+"Ceramic"]:continue
			var key:="CutMetal" if mat.resource_name.ends_with("Steel") else "Machine"
			var stock:=ROOT+"industry/stock/LFI_"+key
			_check(mat.normal_enabled and mat.normal_texture!=null and mat.normal_texture==textures.get(stock+"_N.png"),prefix+" "+key+" normal")
			_check(mat.roughness_texture!=null and mat.roughness_texture==textures.get(stock+"_ORM.png"),prefix+" "+key+" roughness")
			_check(mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN,prefix+" roughness channel")
			found[key]=true
	_check(found.size()==2,prefix+" steel and ceramic finishes")


func _high_drills() -> void:
	var mole=load("res://scripts/frontier/dig/machine.gd")
	var borer=load("res://scripts/frontier/industry/borer.gd")
	if not mole or not borer:
		_check(false,"Missing drill script")
		return
	_finish_maps(mole._drawings(true),"Mole")
	_finish_maps(borer._drawing(borer.HIGH),"Gallery")


func _initialize() -> void:
	baseline=OS.get_cmdline_user_args().has("--baseline")
	packed_client=OS.get_cmdline_user_args().has("--from-pack")
	if packed_client:
		_check(not baseline and not ResourceLoader.exists("res://tests/residency/industry_maps.gd"),"Editor hook in the exported client")
	for model:String in MODELS:_model(model)
	var paths := textures.keys()
	paths.sort()
	for path:String in paths:print("LFI ",path," id ",textures[path].get_instance_id())
	_check(paths.size()==(130 if baseline else 6),"distinct texture count")
	if not baseline:
		_high_drills()
		if not packed_client:_fallback()
	signatures.sort()
	var signature:="\n".join(signatures).sha256_text()
	_check(signatures.size()==EXPECTED_BINDINGS,"Material binding count changed")
	_check(signature==EXPECTED_SIGNATURE,"Material bindings or parameters changed")
	print("LFI paths ",paths.size()," bindings ",signatures.size()," signature ",signature," failures ",failures)
	textures.clear()
	quit(1 if failures else 0)
