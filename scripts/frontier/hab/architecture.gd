extends RefCounted
## One shared, indexed mesh per drawing, owned by this view. Pressure
## shells supply the far silhouette. Only large exposed pipework casts
## its own shadow, and no detail here participates in hits or physics.
const Vessel := preload("res://scripts/frontier/hab/pressure_vessel.gd")
const Liner := preload("res://scripts/frontier/hab/liners.gd")
const Fixture := preload("res://scripts/frontier/hab/fixtures.gd")
const Finish := preload("res://shaders/cabin_fittings.gdshader")
const Hearth := preload("res://scripts/structures/hearth.gd")
const Cabin := preload("res://scripts/frontier/hab/cabin.gd")
const Rim := preload("res://scripts/world/rim_light.gd")
const GROUP := &"_pressure_fittings"
const POWERED := &"_service_strip"
var _drawings := {}
var _finishes := {}


func _mesh(key:String) -> ArrayMesh:
	if _drawings.has(key):return _drawings[key]
	var mesh:ArrayMesh
	match key:
		"Jacket","AnnexJacket","Drives","Dogs":
			var vessel := Vessel.new()
			match key:
				"Drives":vessel.apron()
				"Dogs":vessel.leaf()
				_:vessel.jacket(key=="AnnexJacket")
			mesh = vessel.model()
		"Liner","AnnexLiner","room","control":
			var lining := Liner.new()
			if key in ["room","control"]:lining.module(key=="control")
			else:lining.liner(key=="AnnexLiner")
			mesh = lining.model()
		_:
			var equipment := Fixture.new()
			match key:
				"lab":equipment.lab()
				"mess":equipment.mess()
				"bunk":equipment.bunk()
				"greenhouse":equipment.greenhouse()
			mesh = equipment.model()
	mesh.resource_name = key
	_drawings[key] = mesh
	return mesh


func _finish(setting:int) -> ShaderMaterial:
	if _finishes.has(setting):return _finishes[setting]
	var mat := ShaderMaterial.new()
	mat.shader = Finish
	mat.set_shader_parameter("lamp",Cabin.HUES[setting] if setting>=0 else Color("ff7026"))
	mat.set_shader_parameter("power",1.51*Cabin.ENERGY[setting] if setting>=0 else .18)
	_finishes[setting] = mat
	return mat


func circuit(base:Node3D,powered:bool,setting:int) -> void:
	if not base.has_meta(POWERED):return
	var strip:MeshInstance3D = base.get_meta(POWERED)
	strip.material_override = _finish(setting if powered else -1)


func _add(base:Node3D,parent:Node3D,key:String,mask:int,reach:float,shadow:=false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = "Detail_"+key
	part.mesh = _mesh(key)
	part.layers = mask
	part.material_override = _finish(-1)
	if not shadow:part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = reach
	part.visibility_range_end_margin = reach*.125
	parent.add_child(part)
	var fittings:Array = base.get_meta(GROUP)
	fittings.append(part)
	return part


func _leaves(base:Node3D,prefix:String,reach:float) -> void:
	for end:String in ["L","R"]:
		var panel := base.find_child(prefix+end,true,false) as MeshInstance3D
		if panel:_add(base,panel,"Dogs",panel.layers,reach)


func apply(base:Node3D,tier:int,action:Dictionary) -> void:
	if base.has_meta(GROUP):
		for part:MeshInstance3D in base.get_meta(GROUP):part.free()
		base.remove_meta(GROUP)
		if base.has_meta(POWERED):base.remove_meta(POWERED)
	if tier<2:
		_drawings.clear()
		_finishes.clear()
		return
	var kind:String = base.get_meta("record").kind
	if kind not in ["hearth","workshop","crew_wing","room","control","mess","lab","greenhouse","bunk"]:return
	base.set_meta(GROUP,[])
	var outside := Rim.INDIRECT if base.get_meta("in_terrain_shadow",false) else Rim.DIRECT
	var inside := Hearth.LIGHT_MASK
	var reach := 1.4 if tier==3 else 1.
	var strip:MeshInstance3D
	match kind:
		"hearth":
			_add(base,base,"Jacket",outside,78.*reach,true)
			_add(base,base,"Drives",outside,52.*reach,true)
			strip = _add(base,base,"Liner",inside,26.*reach)
			for hatch:String in ["LockOuter","HabFront","HabRear"]:_leaves(base,hatch,14.*reach)
		"workshop","crew_wing":
			_add(base,base,"AnnexJacket",outside,78.*reach,true)
			strip = _add(base,base,"AnnexLiner",inside,26.*reach)
			_leaves(base,"CrewRear" if kind=="crew_wing" else "WorkshopRear",14.*reach)
		"room","control":
			strip = _add(base,base,kind,inside,26.*reach)
		_:
			# Like their primary fixture, these are also usable outside.
			_add(base,base,kind,inside|outside,13.*reach)
	if strip:
		base.set_meta(POWERED,strip)
		circuit(base,action.get("powered")==true,action.get("lighting",0))
