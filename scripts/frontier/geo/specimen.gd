extends RefCounted
## A common field case carries either a spectral camera or a folding data tray.
## Each mineral formation is a single draw with embedded contact and facet data.
const Capsule=preload("res://assets/nadir/nadir.glb")
const STRATA=preload("res://shaders/frontier_geo_lithology.gdshader")
const KINDS=["Shelf","Scarp","Resonance","Inclusion","Vitreous","Strike"]
const HIGH="res://assets/lithology/lithology.glb"
const LOW="res://assets/lithology/lithology_low.glb"
static var _drawings:={}
var _case:Mesh


func _init()->void:
	var set_root:=Capsule.instantiate()
	_case=set_root.find_child("DropCase",true,false).mesh
	set_root.free()


static func piece(key:String,quality:int)->Mesh:
	var high:=quality>=2
	if not _drawings.has(high):
		var file:PackedScene=load(HIGH if high else LOW)
		var root:=file.instantiate()
		var kit:={}
		for node:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			kit[str(node.name)]=node.mesh
		root.free()
		_drawings[high]=kit
	return _drawings[high][key]


static func bedding(field,p:Vector3,radius:float)->Basis:
	# Seat the apron on the local support plane. At a sharp cut or shelf,
	# keep the buried centre upright instead of fitting across a cliff.
	var q:=p+Vector3.UP*.62
	var west:float=field.below(q-Vector3.RIGHT*radius)
	var east:float=field.below(q+Vector3.RIGHT*radius)
	var north:float=field.below(q-Vector3.BACK*radius)
	var south:float=field.below(q+Vector3.BACK*radius)
	var tilt:=Vector3(west-east,2.*radius,north-south)
	if tilt.length_squared()>5.46*radius*radius:return Basis.IDENTITY
	return Basis(Quaternion(Vector3.UP,tilt.normalized()))


static func finish(stock:ShaderMaterial=null)->ShaderMaterial:
	# Share the active region's light field between portal rock and deposits.
	if stock and stock.has_meta(&"strata"):return stock.get_meta(&"strata")
	var m:=ShaderMaterial.new()
	m.shader=STRATA
	m.set_shader_parameter("breccia",preload("res://assets/terrain/breccia.png"))
	m.set_shader_parameter("grain",preload("res://assets/terrain/fines.png"))
	m.set_shader_parameter("ejecta",preload("res://assets/terrain/ejecta.png"))
	if stock:
		for key:String in ["relief","drift","sun_vector","cascade_range"]:
			m.set_shader_parameter(key,stock.get_shader_parameter(key))
		stock.set_meta(&"strata",m)
	return m


func field_case(instrument:bool,quality:int=2)->Node3D:
	var rig:=Node3D.new()
	var case:=MeshInstance3D.new()
	case.mesh=_case
	case.scale=Vector3.ONE*.765
	case.position.y=-.032
	rig.add_child(case)
	var head:=MeshInstance3D.new()
	head.mesh=piece("Instrument" if instrument else "Record",quality)
	rig.add_child(head)
	return rig
