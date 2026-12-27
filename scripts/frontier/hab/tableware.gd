extends RefCounted
## The enamel beakers tuck into the two free corners of the authored tray.
## The low serving dish shares its mesh with the C02 galley. One surface
## per object regardless of crew count, with no additional physics shapes.
const Hearth := preload("res://scripts/structures/hearth.gd")
const IVORY := Color("ffedc7")
const CHARCOAL := Color("293944")
const BRASS := Color("dd8845")
const CROPS := [Color("7fbb50"),Color("f34138"),Color("ac404c")]
static var _models:={}
var _geometry:SurfaceTool
var _base:Node3D
var _cups:=[]
var _bowl:MeshInstance3D
var _crop:=-1

func _init(base:Node3D,wing:bool)->void:
	_base=base
	if wing:
		_bowl=_object("FreshPick",Vector3(-2.35,.715,-3.465))
	else:
		_cups=[_object("Jade",Vector3(-.712,.716,-.237)),_object("Copper",Vector3(.714,.716,.219))]
		_cups[0].rotation.y=PI
		_bowl=_object("FreshPick",Vector3(-.398,.716,-.26))
		for i in 2:_cups[i].mesh=_mesh(i-2)

func _object(title:String,pos:Vector3)->MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.name=title
	item.position=pos
	item.layers|=Hearth.LIGHT_MASK
	item.visibility_range_end=12.
	item.visible=false
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_base.add_child(item)
	return item

func sample(crew:int,food:int)->void:
	for i in _cups.size():_cups[i].visible=crew>=i+2
	if _crop==food:return
	_crop=food
	_bowl.visible=food>=0
	if food>=0:_bowl.mesh=_mesh(food)

func cup_at(index:int)->MeshInstance3D:
	return _cups[index] if index>=0 and index<_cups.size() else null

func _mesh(key:int)->ArrayMesh:
	if _models.has(key):return _models[key]
	_geometry=SurfaceTool.new()
	_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	if key<0:_mug(Color("58bca9") if key==-2 else Color("df7542"))
	else:_serve(key)
	var ceramic:=StandardMaterial3D.new()
	ceramic.vertex_color_use_as_albedo=true
	ceramic.vertex_color_is_srgb=true
	ceramic.roughness=.46
	ceramic.cull_mode=BaseMaterial3D.CULL_DISABLED
	_geometry.set_material(ceramic)
	_models[key]=_geometry.commit()
	_geometry=null
	return _models[key]

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color)->void:
	_geometry.set_color(tint)
	_geometry.set_normal((b-a).cross(d-a).normalized())
	for point in [a,b,c,c,d,a]:_geometry.add_vertex(point)

func _turn(at:Vector3,r1:float,h1:float,r2:float,h2:float,tint:Color,n:=18)->void:
	for i in n:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/n)
		var b:=Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/n)
		_quad(at+a*r1+Vector3.UP*h1,at+b*r1+Vector3.UP*h1,at+b*r2+Vector3.UP*h2,at+a*r2+Vector3.UP*h2,tint)

func _mug(body:Color)->void:
	var p:=Vector3.ZERO
	_turn(p,.048,0.,.052,.009,CHARCOAL)
	_turn(p,.052,.009,.054,.019,IVORY)
	_turn(p,.054,.019,.057,.106,body)
	_turn(p,.057,.106,.06,.115,BRASS)
	_turn(p,.06,.115,.052,.115,IVORY)
	_turn(p,.052,.115,.05,.104,CHARCOAL)
	_turn(p,.05,.104,0.,.104,Color("6b3624"))
	for i in 7:
		var angle:=PI*i/7.
		var next:=PI*(i+1)/7.
		var grip:=Vector3(.051,.062,0.)
		var a:=Vector3(sin(angle),cos(angle),0.)
		var b:=Vector3(sin(next),cos(next),0.)
		var side:=Vector3.BACK*.009
		_quad(grip+a*.041+side,grip+b*.041+side,grip+b*.041-side,grip+a*.041-side,CHARCOAL)
		for s in [-side,side]:_quad(grip+a*.041+s,grip+b*.041+s,grip+b*.028+s,grip+a*.028+s,body)

func _serve(crop:int)->void:
	var p:=Vector3.ZERO
	_turn(p,.069,0.,.116,.042,CHARCOAL)
	_turn(p,.116,.042,.12,.055,BRASS)
	_turn(p,.12,.055,.108,.055,IVORY)
	_turn(p,.108,.055,0.,.049,IVORY)
	for i in 18:
		var angle:=i*2.4
		var dir:=Vector3.RIGHT.rotated(Vector3.UP,angle)
		var pos:=dir*(.013+.052*absf(sin(i*.73)))+Vector3.UP*(.053+.008*(i%4))
		var tint:Color=CROPS[crop].lightened(.08*(i%3))
		if crop==1:
			pos.y-=.006
			_turn(pos,.019,0.,.023,.016,tint,7)
			_turn(pos,.023,.016,.017,.02,IVORY,7)
			_turn(pos,.017,.02,0.,.021,IVORY,7)
		else:
			var width:=dir.cross(Vector3.UP)*.021
			var tip:=pos+dir*.052+Vector3.UP*(.005+.012*(i%3))
			var ridge:=pos.lerp(tip,.5)
			_quad(pos-width*.25,ridge+width,tip,ridge-Vector3.UP*.01,tint)
			_quad(pos+width*.25,ridge-Vector3.UP*.01,tip,ridge-width,tint.darkened(.19))
