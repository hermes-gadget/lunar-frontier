extends "res://scripts/frontier/orbit/structure_drawing.gd"
## Socket-local installation rig. A ferry supports the lower shock pads
## while a sleeve crane takes the upper two bayonets of the same collar.
const SHOULDER := Vector3(-.376,3.477,-.781)
const ARRIVAL := Vector3(-4.81,5.226,16.013)
const STRAIGHT := Vector3(0,0,7.61)
const SEATED := Vector3(0,0,6.)
const CLAMP := Vector3(0,3.181,-5.692)
const FERRY := Vector3(0,-3.811,-6.676)
var _tree: Node3D
var _tug: Node3D
var _plumes: Node3D
var _main: Node3D
var _reach: Node3D
var _hinge: Node3D
var _ram: Node3D
var _clutch: Node3D
var _jaws: Array[Node3D] = []
var _wheels: Array[Node3D] = []


func _part(label: String, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.name = label
	if parent:parent.add_child(node)
	else:_tree.add_child(node)
	return node


func install() -> void:
	_tree = pivot("SocketCrane",Vector3.ZERO)
	_foot()
	_main = _part("UpperBoom")
	_reach = _part("ForeBoom")
	_barrel(_main,true)
	_barrel(_reach,false)
	_hinge = _part("Elbow")
	_ball(_hinge,.51)
	_ram = _part("Equaliser")
	_equaliser()
	_clutch = _part("CaptureYoke")
	_ball(_clutch,.351)
	_capture()
	_tug = _part("FreightFerry")
	_ferry()
	stow()


func _foot() -> void:
	for s: float in SIDES:
		var mark := Vector3(s*1.271,1.953,-.517)
		lid(mark,Vector3(.831,1.267,.418),.114,GRAPHITE,UP)
		lid(mark+Y*.24,Vector3(.664,.948,.173),.079,COAT,UP)
		for t: float in SIDES:
			sleeve(mark+Y*.267+Z*t*.351,Y,.217,.093,COPPER,8)
		var head := SHOULDER+X*s*.465-Y*.07
		rod(mark,head,.191,STEEL,12)
		rod(mark.lerp(head,.18),mark.lerp(head,.64),.246,HONEY,12)
		rod(mark-Z*.489,head,.119,INK,10)
		rod(mark+Z*.223,head,.074,COPPER,8)
	block(Vector3(0,2.194,-.671),Vector3(2.873,.224,.551),SEAL)
	block(Vector3(0,2.318,-.671),Vector3(1.711,.039,.287),ORANGE)
	lid(Vector3(0,2.58,-.508),Vector3(1.612,.519,.647),.102,MICA)
	chevrons(Vector3(0,2.547,-.176),1.335,7,GRAPHITE)
	release("PortablePedestal",[],0.,true,null,_tree)
	var post := _part("Shoulder")
	post.position = SHOULDER
	_ball(post,.516)


func _ball(parent: Node3D, radius: float) -> void:
	sleeve(Vector3.ZERO,X,radius*2.439,radius,SEAL,16)
	sleeve(Vector3.ZERO,X,radius*1.681,radius*1.067,STEEL,16)
	for s: float in SIDES:
		var face := X*s*radius*1.192
		sleeve(face,X,.27*radius,radius*1.04,HONEY,16)
		sleeve(face+X*s*radius*.135,X,.25*radius,radius*.827,GRAPHITE,16)
		sleeve(face+X*s*radius*.18,X,.299*radius,radius*.568,SILVER,12)
		sleeve(face+X*s*radius*.307,X,.158*radius,radius*.371,SEAL,12)
		for i in 6:
			var pin := Basis(X,i*TAU/6.).y*radius*.684
			sleeve(face+pin+X*s*radius*.259,X,.073*radius,radius*.071,BRASS,6)
	release("HollowAxisMotor",[],0.,true,null,parent)
	var index := _part("ClutchIndex",parent)
	_wheels.append(index)
	for s: float in SIDES:
		var p := X*s*radius*1.599
		block(p,Vector3(.04,.161,.787)*radius,LENS,Basis(X,.179))
	release("Index",[],0.,false,unit.alert_paint,index)


func _barrel(parent: Node3D, first: bool) -> void:
	# Stroke in local Y. The big motors and grab carriage are rigid parts,
	# independently placed at the ends of these variable-length tubes.
	var width := .687 if first else .459
	block(Vector3.ZERO,Vector3(width*.72,.976,width*.677),GRAPHITE)
	block(-Y*.196,Vector3(width,.487,width*.772),COAT if first else HONEY)
	block(-Y*.336,Vector3(width*1.027,.119,width*.82),SEAL)
	block(-Y*.134,Vector3(width*1.018,.032,width*.793),ORANGE)
	block(Y*.027,Vector3(width*1.117,.053,width*.885),STEEL)
	for s: float in SIDES:
		var p := X*s*width*.516
		sleeve(p,Y,.911,width*.077,SILVER)
		sleeve(p-Y*.221,Y,.425,width*.115,INK)
		sleeve(p+Y*.006,Y,.062,width*.126,COPPER)
		var hose_root := X*s*width*.298-Z*width*.394
		sleeve(hose_root,Y,.921,width*.065,SEAL)
		sleeve(hose_root+Y*.118,Y,.438,width*.074,COPPER)
		for k in 4:
			var place := p+Y*(k*.193-.271)
			sleeve(place,Y,.028,width*.145,GRAPHITE)
			sleeve(place,Y,.014,width*.148,STEEL)
		for k in 6:
			var plate := Vector3(0.,k*.039-.282,width*s*.396)
			block(plate,Vector3(width*.407,.019,.036),GRAPHITE)
	release("BoxTelescopes",[],0.,true,null,parent)


func _equaliser() -> void:
	for s: float in SIDES:
		var p := X*s*.47
		sleeve(p,Y,.986,.071,SATIN)
		sleeve(p-Y*.233,Y,.481,.111,GRAPHITE)
		sleeve(p-Y*.166,Y,.312,.122,ORANGE)
		for k: float in [-.389,-.021,.026]:
			sleeve(p+Y*k,Y,.028,.128,STEEL)
	for y: float in SIDES:sleeve(Y*y*.487,X,1.212,.091,INK)
	release("RamPair",[],0.,true,null,_ram)


func _capture() -> void:
	sleeve(-Y*.474,Y,.474,.184,SILVER,12)
	sleeve(-Y*.628,Y,.169,.291,INK,16)
	sleeve(-Y*.652,Y,.061,.303,COPPER,16)
	block(-Y*.851,Vector3(4.831,.388,.431),GRAPHITE)
	sleeve(-Y*.739+Z*.21,X,4.748,.069,SILVER)
	sleeve(-Y*.937+Z*.209,X,4.748,.062,STEEL)
	lid(-Y*.893+Z*.199,Vector3(1.407,.656,.337),.114,COAT)
	lid(-Y*.878+Z*.363,Vector3(1.109,.41,.098),.069,SEAL)
	chevrons(-Y*.884+Z*.428,.811,5,HONEY)
	for s: float in SIDES:
		var block_end := X*s*2.34-Y*.853
		lid(block_end,Vector3(.25,.634,.508),.06,STEEL)
		sleeve(block_end+Y*.273,Y,.134,.082,LENS)
		lid(X*s*.967-Y*1.089,Vector3(.447,.217,.303),.039,ORANGE)
	release("ClampingRail",[],0.,true,unit.alert_paint,_clutch)
	for s: float in SIDES:
		var jaw := _part("Pad",_clutch)
		_jaws.append(jaw)
		lid(Vector3.ZERO,Vector3(.419,.647,.586),.117,HONEY)
		sleeve(Z*.287,Z,.132,.196,SEAL,12)
		sleeve(Z*.346,Z,.106,.111,STEEL,8)
		block(-Y*.531,Vector3(.229,.781,.298),GRAPHITE)
		lid(-Y*.891-X*s*.069,Vector3(.368,.519,.448),.09,SILVER)
		block(-Y*.902-X*s*.226,Vector3(.124,.429,.381),RUBBER)
		block(-Y*1.077-X*s*.134,Vector3(.331,.117,.449),ORANGE)
		for t: float in SIDES:
			sleeve(Vector3(0.,-.837,t*.222),Z,.106,.091,STEEL,8)
			block(Vector3(-s*.041,-.441,t*.155),Vector3(.082,.266,.063),LENS)
		release("SoftContact",[],0.,true,unit.signal_paint,jaw)


func _ferry() -> void:
	# A short unmanned delivery stage, independently supported under the
	# common end flange. It departs with its tanks, gas ports and cradle.
	lid(Vector3.ZERO,Vector3(3.966,1.234,1.274),.299,GRAPHITE)
	lid(Y*.21+Z*.363,Vector3(3.817,.796,.972),.143,COAT)
	block(Y*.55,Vector3(3.278,.224,1.171),STEEL)
	for s: float in SIDES:
		var shoe := Vector3(s*1.14,1.743,.872)
		rod(shoe,Vector3(s*1.471,.452,0),.147,STEEL)
		rod(shoe,Vector3(s*.21,.489,.391),.131,COPPER)
		block(shoe,Vector3(.722,.167,.541),SEAL)
		block(shoe+Y*.042,Vector3(.651,.084,.342),ORANGE)
		for t: float in SIDES:
			var tank := Vector3(s*1.106,-.471,t*.811)
			sleeve(tank,X,1.338,.336,STEEL,12)
			sleeve(tank,X,1.131,.351,COAT,12)
			sleeve(tank,X,.231,.357,HONEY,12)
			sleeve(tank+X*s*.656,X,.153,.274,CARBON,12)
		var motor := X*s*2.071
		sleeve(motor,X,.707,.42,SEAL,16)
		sleeve(motor,X,.435,.436,SILVER,16)
		sleeve(motor+X*s*.286,X,.191,.446,COPPER,16)
		for k in 4:
			var vane := Basis(X,k*PI*.5).y
			sleeve(motor+vane*.516,vane,.287,.147,INK,10)
			sleeve(motor+vane*.611,vane,.117,.17,STEEL,10)
		sleeve(motor+X*s*.381,X,.164,.32,MICA,12)
		sleeve(motor+X*s*.463,X,.064,.228,INDIGO,16)
		sleeve(motor+X*s*.509,X,.069,.131,LENS,12)
	chevrons(Z*.874+Y*.182,1.364,8,SEAL)
	release("DeliveryStage",[],0.,true,unit.signal_paint,_tug)
	_plumes = _part("DepartureNozzles",_tug)
	for s: float in SIDES:
		sleeve(Vector3(s*2.071,.67,0.),Y,.051,.129,LENS,10)
	release("Purge",[],0.,false,unit.signal_paint,_plumes)


func _stroke(arm: Node3D, a: Vector3, b: Vector3) -> void:
	var axis := a.direction_to(b)
	var rail := X.slide(axis).normalized()
	var base := Basis(rail,axis,rail.cross(axis))
	arm.transform = Transform3D(base.scaled_local(Vector3(1.,a.distance_to(b),1.)),(a+b)*.5)


# Keep progress entirely sampleable. A restored installation does not
# briefly jump to the pallet, and an interrupted lift has no free-running
# animation that could create a second payload.
func present(socket: Transform3D, progress: float) -> Transform3D:
	if _tree.is_inside_tree():_tree.global_transform = socket
	else:_tree.transform = socket
	_tree.show()
	var phase := clampf(progress,0.,1.)
	var transfer := smoothstep(.318,.762,phase)
	var berth := smoothstep(.762,.917,phase)
	var centre := ARRIVAL.lerp(STRAIGHT,transfer)+Y*(1.164*sin(transfer*PI))
	centre = centre.lerp(SEATED,berth)
	var turn := _angle(transfer)
	var capture := smoothstep(.008,.126,phase)-smoothstep(.949,1.,phase)
	var lock := smoothstep(.124,.185,phase)-smoothstep(.916,.96,phase)
	var tug := smoothstep(.194,.621,phase)
	var clear := smoothstep(.194,.325,phase)
	_tug.position = ARRIVAL+_angle(0.)*FERRY+Vector3(-34.*tug,-5.811*clear-7.*tug,7.*tug)
	_tug.basis = _angle(0.)*Basis(Y,-tug*.821)
	_plumes.visible = clear>0. and tug<.974
	var wrist := centre+turn*(CLAMP+Y*(1.-capture)*1.831)
	_clutch.transform = Transform3D(turn,wrist)
	for i in _jaws.size():
		var offset := (i*2-1)*lerpf(2.416,2.112,lock)
		_jaws[i].position = Vector3(offset,-.844,0.)
	# Kinematically closed chain with a telescopic elbow over the load.
	# The two hydraulic rams share the same anchor points as the booms.
	var elbow := Vector3(wrist.x*.45+.712,maxf(wrist.y+3.19,8.289),wrist.z*.492-2.166)
	_hinge.position = elbow
	_stroke(_main,SHOULDER,elbow)
	_stroke(_reach,elbow,wrist)
	_stroke(_ram,elbow.lerp(SHOULDER,.351),elbow.lerp(wrist,.533))
	for i in _wheels.size():
		_wheels[i].rotation.x = (.64+phase*(2+i)*1.818)*(-1. if i==1 else 1.)
	return socket*Transform3D(turn*AFT,centre)


func _angle(fraction: float) -> Basis:
	return Basis(Y,-.177*(1.-fraction))*Basis(Z,.079*(1.-fraction))


func stow() -> void:
	_tree.hide()
	_plumes.hide()
	_tree.transform = Transform3D.IDENTITY
