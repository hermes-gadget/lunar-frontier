extends "res://scripts/frontier/industry/enclosure_kit.gd"
## Opposite the rate meter, bolted across the press's left service bay.
## No viewport, lights, collisions, or clocks. The nearby meter owns it.
const TYPE:=preload("res://assets/identity/apogee.ttf")
const MOUNT:=Vector3(-1.046,1.75,1.984)
const PAPER:=Color("ebe8dc")
const INK:=Color("142126")
const READY:=Color("87e2c3")
const WARN:=Color("ffb461")
const LIMIT:=11.
var serial:Label3D
var product:Label3D
var state:Label3D
var _lamps:MultiMesh

func _legend(at:float,ink:Color)->Label3D:
	var word:=Label3D.new()
	word.position=Vector3(0.,at,.092)
	word.font=TYPE
	word.font_size=72
	word.modulate=ink
	word.outline_size=0
	word.double_sided=false
	add_child(word)
	return word

func _fit(word:Label3D,value:String,height:float,width:float)->void:
	if word.text==value:return
	word.text=value
	word.pixel_size=minf(height/51.,width/TYPE.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,72).x)

func _panel(n:int,point:Vector3,size:Vector3,tone:Color)->void:
	_lamps.set_instance_transform(n,Transform3D(Basis.from_scale(size),point))
	_lamps.set_instance_color(n,tone)

func install(meter:Node3D,id:int)->void:
	meter.add_child(self)
	name="OutputPlate"
	transform=meter.transform.affine_inverse()*Transform3D(Basis.IDENTITY,MOUNT)
	_kit=Kit.new()
	_case(Vector3.ZERO,Vector3(1.132,.946,.116),.051,"alloy")
	# One instanced face for the inset display, ceramic header and telltales.
	var face:=MultiMeshInstance3D.new()
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var box:=BoxMesh.new()
	box.material=material
	_lamps=MultiMesh.new()
	_lamps.transform_format=MultiMesh.TRANSFORM_3D
	_lamps.use_colors=true
	_lamps.mesh=box
	_lamps.instance_count=8
	face.multimesh=_lamps
	add_child(face)
	_panel(0,Vector3(0.,0.,.062),Vector3(1.066,.876,.021),Color("142329"))
	_panel(1,Vector3(0.,.318,.078),Vector3(1.068,.242,.012),PAPER)
	_panel(2,Vector3(0.,-.177,.078),Vector3(.95,.012,.009),Color("536669"))
	for side in 2:
		var x:float=.476*(2*side-1)
		_panel(3+side,Vector3(x,.318,.086),Vector3(.033,.043,.006),Color("455353"))
		_panel(5+side,Vector3(x,-.309,.078),Vector3(.028,.13,.009),READY)
	_panel(7,Vector3(0.,.191,.078),Vector3(1.066,.024,.01),Color("c47741"))
	serial=_legend(.318,INK)
	_fit(serial,"PRESS  %03d"%id,.129,.85)
	product=_legend(.012,PAPER)
	state=_legend(-.302,READY)
	for part:GeometryInstance3D in get_children():
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end=LIMIT
		# Keep the entire instrument on a single distance threshold.
		part.custom_aabb=AABB(Vector3(-.57,-.48,-.06)-part.position,Vector3(1.14,.96,.16))

func sample(eye:Vector3,m:Dictionary,key:String,title:String)->void:
	# Behind the cabinet, the opposite instrument is already in view.
	visible=(eye-global_position).dot(global_basis.z)>-.1
	var n:int=m.stock.get(key,0)
	var words:=title.split(" ",false,1)
	var text:=words[0]+"\n"+words[1]+"  ×%d"%n if words.size()==2 else title+"\n×%d"%n
	_fit(product,text,.101,.981)
	# Read the current interlock. A finished order can still have a
	# productive last half-second in the history on the opposite face.
	var status:String=m.status
	var tone:=WARN
	match status:
		"Order complete":status="COMPLETE";tone=READY
		"Output blocked":status="BLOCKED"
		"Running":tone=READY
		"Ready","Isolated":tone=Color("9ad9ec")
		_:
			if status.begins_with("Needs "):status="NO FEED"
			elif status.begins_with("Power deficit"):status="NO POWER"
			elif status.begins_with("Thermal trip"):status="OVERHEAT";tone=Color("ff8b7f")
			elif status.begins_with("Hot "):status="HOT"
			else:status="ON HOLD"
	_fit(state,status.to_upper(),.1,.828)
	if state.modulate!=tone:
		state.modulate=tone
		for i in [5,6]:_lamps.set_instance_color(i,tone)
