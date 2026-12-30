extends RefCounted
## All six pots on a rack use a single drawing, changed only on stage
## transitions. The freestanding keepsake has its own taller silhouette.
const Planter := preload("res://scripts/frontier/hab/planter.gd")
const Labels := preload("res://assets/identity/transit.ttf")
const PALETTE := [[Color("659547"),Color("9cb857")],[Color("58945a"),Color("a0c847")],[Color("914653"),Color("d86955")]]
static var _variants:={}
var _sprouts:Array
var _plates:=[]
var _variant:=-1

func _init(base:Node3D,plants:Array)->void:
	_sprouts=plants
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

static func planter(stage:int=-1,crop:int=0)->ArrayMesh:
	var key:=stage+5*crop
	if not _variants.has(key):
		var height:=1. if stage<0 else .19+.15*stage
		_variants[key]=Planter.new().draw(height,PALETTE[crop][0],PALETTE[crop][1])
	return _variants[key]

func sample(galley,id:int,powered:bool)->void:
	var bed:Dictionary=galley.beds[id]
	var fraction:float=bed.growth/galley.GROW
	var stage:=floori(fraction*4.)
	var next:=stage+5*int(bed.crop)
	if _variant!=next:
		_variant=next
		var mesh:=planter(stage,bed.crop)
		for pot in _sprouts:pot.mesh=mesh
	var status:="HOLD"
	if fraction>=1.:status="PICK"
	elif powered:status="DRY" if galley.dry.has(id) else "%02d%%"%floori(fraction*100.)
	var text:String=galley.PLANTS[bed.crop].to_upper()+"   /   "+status
	for plate in _plates:
		if plate.text!=text:plate.text=text
