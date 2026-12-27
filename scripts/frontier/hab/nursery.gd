extends RefCounted
## Keep the pot and soil fixed. All trays at one stage share the same
## compressed stems and leaves, including the two-tier compatibility kit.
const Labels := preload("res://assets/identity/transit.ttf")
const PALETTE := [[Color("659547"),Color("9cb857")],[Color("58945a"),Color("a0c847")],[Color("914653"),Color("d86955")]]
static var _variants:={}
var _sprouts:Array
var _plates:=[]
var _source:Mesh
var _variant:=-1

func _init(base:Node3D,plants:Array)->void:
	_sprouts=plants
	_source=plants.front().mesh
	for side in [-1,1]:
		var plate:=Label3D.new()
		plate.position=Vector3(0,1.087,side*.437)
		if side<0:plate.rotation.y=PI
		plate.font=Labels
		plate.font_size=52
		plate.modulate=Color("152e33")
		plate.pixel_size=.0012
		plate.outline_size=0
		plate.visibility_range_end=11.
		plate.double_sided=false
		plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(plate)
		_plates.append(plate)

func _plant(stage:int,crop:int)->ArrayMesh:
	var mesh:=ArrayMesh.new()
	for i in _source.get_surface_count():
		var arrays:=_source.surface_get_arrays(i)
		var mat:=_source.surface_get_material(i) as StandardMaterial3D
		if mat.resource_name in ["Hearth_twig","Hearth_leaf","Hearth_sage"]:
			var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for j in points.size():
				points[j].y=.32+maxf(0.,points[j].y-.32)*(.19+.15*stage)
			arrays[Mesh.ARRAY_VERTEX]=points
			if mat.resource_name!="Hearth_twig":
				mat=mat.duplicate()
				mat.albedo_color=PALETTE[crop][int(mat.resource_name=="Hearth_sage")]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(i,mat)
	return mesh

func sample(galley,id:int,powered:bool)->void:
	var bed:Dictionary=galley.beds[id]
	var fraction:float=bed.growth/galley.GROW
	var stage:=floori(fraction*4.)
	var next:=stage+5*int(bed.crop)
	if _variant!=next:
		_variant=next
		if not _variants.has(next):_variants[next]=_plant(stage,bed.crop)
		for pot in _sprouts:pot.mesh=_variants[next]
	var status:="PICK" if fraction>=1. else "%02d%%"%floori(fraction*100.) if powered else "HOLD"
	var text:String=galley.PLANTS[bed.crop].to_upper()+"   /   "+status
	for plate in _plates:
		if plate.text!=text:plate.text=text
