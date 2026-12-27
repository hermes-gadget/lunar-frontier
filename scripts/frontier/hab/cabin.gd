extends RefCounted
## The H01 family leaves one service panel clear beside the rear collar.
## Both the engraved insert and the clipped print sit inside that recess.
const Editions := preload("res://scripts/frontier/hab/editions.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
const Title := preload("res://assets/identity/apogee.ttf")
const Index := preload("res://assets/identity/transit.ttf")
const LIGHTS := ["Warm white","Daylight","Amber","Night watch"]
const HUES := [Color("ffe1b5"),Color("e4f6ff"),Color("ffac74"),Color("8eb4ec")]
const ENERGY := [1.,1.21,.83,.42]
static var _plates:={}
var _base:Node3D
var _inscription:Label3D
var _shield:MeshInstance3D
var _frame:Node3D
var _name:=""
var _edition:=0

func _init(base:Node3D)->void:
	_base=base

static func _mount(parent:Node3D,object:MeshInstance3D,at:Vector3)->void:
	object.position=at
	object.layers|=Hearth.LIGHT_MASK
	object.visibility_range_end=20.
	object.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(object)

static func _plate(parent:Node3D,at:Vector3,size:Vector3,rgb:String)->MeshInstance3D:
	if not _plates.has(size):
		var tile:=BoxMesh.new()
		tile.size=size
		var enamel:=StandardMaterial3D.new()
		enamel.albedo_color=Color(rgb)
		enamel.roughness=.74
		tile.material=enamel
		_plates[size]=tile
	var plate:=MeshInstance3D.new()
	plate.mesh=_plates[size]
	_mount(parent,plate,at)
	return plate

static func _label(parent:Node3D,face:Font,at:Vector3,text:String,color:Color,height:float,width:float)->Label3D:
	var caption:=Label3D.new()
	caption.position=at
	caption.font=face
	caption.text=text
	caption.modulate=color
	caption.font_size=76
	caption.outline_size=0
	caption.pixel_size=minf(height/76.,width/maxf(1.,face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,76).x))
	caption.visibility_range_end=18.
	caption.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caption.double_sided=false
	parent.add_child(caption)
	return caption

func _nameplate(label:String)->void:
	if is_instance_valid(_inscription):_inscription.free()
	if is_instance_valid(_shield):_shield.free()
	if label.is_empty():return
	# Reuse the authored hatch trim, iris crest, studs and pressure label.
	_shield=_plate(_base,Vector3(-.181,2.959,3.615),Vector3(1.536,.214,.005),"1f3944")
	_inscription=_label(_base,Title,Vector3(-.181,2.957,3.605),label,Color("fff6db"),.177,1.451)
	_inscription.rotation.y=PI

func _hang(index:int)->void:
	if is_instance_valid(_frame):_frame.free()
	if not index:return
	_frame=Node3D.new()
	_frame.name="WallPrint"
	_frame.position=Vector3(-1.55,2.448,3.686)
	_frame.rotation.y=PI
	_base.add_child(_frame)
	_plate(_frame,Vector3(0,0,-.009),Vector3(.638,.83,.016),"23323b")
	var print:=MeshInstance3D.new()
	print.mesh=Editions.mesh(index)
	print.name="Edition"
	_mount(_frame,print,Vector3.ZERO)
	_label(_frame,Title,Vector3(0,.277,.009),Editions.TITLES[index].to_upper(),Editions.NAVY,.098,.529)
	_label(_frame,Index,Vector3(.061,-.351,.012),"%02d   /   "%index+Editions.NOTES[index],Editions.NAVY,.034,.405)
	for side in [-1.,1.]:
		_plate(_frame,Vector3(.222*side,.393,.007),Vector3(.078,.062,.024),"b56539")

func sync(label:String,state:Dictionary)->void:
	if _name!=label:
		_name=label
		_nameplate(label)
	var edition:=clampi(state.get("edition",0),0,Editions.TITLES.size()-1)
	if _edition!=edition:
		_edition=edition
		_hang(edition)
