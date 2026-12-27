extends RefCounted
## A through drawer between the four real feet of the berth. Its two
## mechanical number plates can be read from either side, without power.
const Cabin:=preload("res://scripts/frontier/hab/cabin.gd")
const Drawers:=preload("res://scripts/frontier/hab/drawers.gd")
const Hearth:=preload("res://scripts/structures/hearth.gd")
const INK:=Color("1d3540")
const IVORY:=Color("e2e0d4")
const PULL:=Color("e76c2c")
const METAL:=Color("849b9f")
static var _case:ArrayMesh
var _plates:=[]
var _used:=-1
var _builder:SurfaceTool

func _init(base:Node3D)->void:
	if not _case:_make()
	var item:=MeshInstance3D.new()
	item.mesh=_case
	item.name="PersonalDrawer"
	item.layers|=Hearth.LIGHT_MASK
	item.visibility_range_end=23.
	base.add_child(item)
	for side in [-1.,1.]:
		var face:=Cabin._label(item,Cabin.Index,Vector3(.61*side,.251,.411*side),"00 / 12",IVORY,.073,.283)
		face.rotation.y=PI if side<0. else 0.
		_plates.append(face)

func sample(space:int)->void:
	var count:=Drawers.CAPACITY-space
	if _used==count:return
	_used=count
	for label in _plates:
		label.text="%02d / %02d"%[count,Drawers.CAPACITY]
		label.modulate=IVORY if space else Color("ff944d")

func _block(center:Vector3,size:Vector3,tint:Color)->void:
	var half:=size*.5
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		for s in [-1.,1.]:
			var face:Vector3=axis*s
			var across:=Vector3.RIGHT if axis==Vector3.UP else Vector3.UP
			var up:=face.cross(across)
			var mid:Vector3=center+face*half
			var x:=across*half
			var y:=up*half
			_builder.set_normal(face)
			_builder.set_color(tint)
			for v in [-x-y,-x+y,x-y,x-y,-x+y,x+y]:_builder.add_vertex(mid+v)

func _make()->void:
	_builder=SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(Vector3(0,.25,0),Vector3(1.89,.303,.746),INK)
	for s in [-1.,1.]:
		_block(Vector3(0,.25,.376*s),Vector3(1.845,.261,.04),IVORY)
		_block(Vector3(0,.25,.396*s),Vector3(.528,.112,.009),INK)
		_block(Vector3(.61*s,.25,.401*s),Vector3(.397,.141,.016),INK)
		_block(Vector3(-.763*s,.25,.398*s),Vector3(.098,.261,.008),PULL)
		for end in [-1.,1.]:
			_block(Vector3(.215*end,.25,.412*s),Vector3(.045,.077,.052),METAL)
		_block(Vector3(0,.25,.429*s),Vector3(.466,.046,.025),PULL)
	var enamel:=StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo=true
	enamel.vertex_color_is_srgb=true
	enamel.roughness=.52
	_builder.set_material(enamel)
	_case=_builder.commit()
	_builder=null
