extends Node3D
## Switchback observation seat. Built once per active passenger, in metres
## relative to the eye. The cab follows the car, never the player's look.
const FONT:=preload("res://assets/identity/transit.ttf")
const BONE:=Color("c9ccc0")
const ARMOR:=Color("536170")
const SEAL:=Color("121a24")
const INK:=Color("263341")
const COPPER:=Color("b57240")
const ORANGE:=Color("ea6427")
const SKY:=Color("75e4e2")
const LAMP:=Color("ffe0a4")
var _parts:={}
var _line:Label3D
var _energy:Label3D
var _drive:Label3D
var _feed:Label3D
var _bars:MultiMeshInstance3D

func _piece(group:String,t:Transform3D,tint:Color)->void:
	_parts.get_or_add(group,[]).append([t,tint])

func _box(at:Vector3,size:Vector3,tint:Color,roll:=0.,group:="body")->void:
	_piece(group,Transform3D(Basis(Vector3.BACK,roll).scaled_local(size),at),tint)

func _rod(a:Vector3,b:Vector3,r:float,tint:Color)->void:
	var basis:=Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_piece("pipes",Transform3D(basis.scaled_local(Vector3(2.*r,a.distance_to(b),2.*r)),(a+b)*.5),tint)

func _finish(key:String)->MultiMeshInstance3D:
	var shape:PrimitiveMesh
	if key=="pipes":
		var tube:=CylinderMesh.new()
		tube.radial_segments=12
		tube.rings=0
		tube.height=1.
		shape=tube
	else:shape=BoxMesh.new()
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.58
	material.metallic=.21
	if key in ["light","meter"]:
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		# Diffuse bounce from the two warm interior strip lights.
		material.emission_enabled=true
		material.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		material.emission=Color("dee3ee")
		material.emission_energy_multiplier=.18
	shape.material=material
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=shape
	batch.instance_count=_parts[key].size()
	for i in batch.instance_count:
		batch.set_instance_color(i,_parts[key][i][1])
		batch.set_instance_transform(i,_parts[key][i][0])
	var node:=MultiMeshInstance3D.new()
	node.name=key
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _text(at:Vector3,text:String,tint:Color,scale_m:float)->Label3D:
	var stamp:=Label3D.new()
	stamp.position=at
	stamp.text=text
	stamp.font=FONT
	stamp.font_size=56
	stamp.modulate=tint
	stamp.pixel_size=scale_m/56.
	stamp.outline_size=0
	stamp.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	stamp.double_sided=false
	stamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stamp)
	return stamp

func _init()->void:
	# End wall and chamfered pressure window, nested gasket and retaining ring.
	_box(Vector3(0,.67,3.13),Vector3(2.36,.13,8.12),BONE)
	_box(Vector3(0,-1.24,3.13),Vector3(2.36,.16,8.12),ARMOR)
	_box(Vector3(0,-.92,-.86),Vector3(2.36,.85,.17),INK)
	_box(Vector3(0,.593,-.86),Vector3(2.36,.15,.18),BONE)
	_box(Vector3(0,.508,-.87),Vector3(2.27,.054,.15),SEAL)
	_box(Vector3(0,-.496,-.87),Vector3(2.27,.064,.15),SEAL)
	_box(Vector3(0,.546,-.771),Vector3(1.37,.022,.018),LAMP,0.,"light")
	_box(Vector3(0,-.503,-.746),Vector3(2.25,.057,.23),BONE)
	_box(Vector3(0,-.484,-.723),Vector3(2.19,.02,.21),ARMOR)
	for side:float in [-1.,1.]:
		_box(Vector3(side*1.09,.0,-.86),Vector3(.21,1.3,.180),BONE)
		_box(Vector3(side*.965,.0,-.87),Vector3(.057,1.1,.145),SEAL)
		_box(Vector3(side*.98,.0,-.788),Vector3(.03,1.05,.025),COPPER)
		for sign_y:float in [-1.,1.]:
			var angle:=-side*sign_y*PI*.25
			_box(Vector3(side*.928,sign_y*.441,-.87),Vector3(.39,.163,.146),SEAL,angle)
			_box(Vector3(side*.969,sign_y*.482,-.842),Vector3(.42,.168,.17),BONE,angle)
			_box(Vector3(side*.944,sign_y*.457,-.743),Vector3(.24,.03,.025),ORANGE,angle)
			for pin:float in [-1.,1.]:
				var a:=Vector3(side*(.947+.098*pin),sign_y*(.46-.098*pin),-.75)
				_rod(a,a+Vector3.BACK*.017,.012,SEAL)
		for y:float in [-.25,.25]:
			_rod(Vector3(side*.974,y,-.791),Vector3(side*.919,y,-.637),.023,ARMOR)
		_rod(Vector3(side*.919,-.27,-.637),Vector3(side*.919,.27,-.637),.019,ORANGE)
		_rod(Vector3(side*.919,-.165,-.637),Vector3(side*.919,.165,-.637),.021,SEAL)
		# Ceiling grab rails and recessed side windows.
		_box(Vector3(side*1.146,.535,3.1),Vector3(.11,.43,8.04),BONE)
		_box(Vector3(side*1.146,-.795,3.1),Vector3(.11,.96,8.04),BONE)
		_box(Vector3(side*1.11,.315,3.1),Vector3(.14,.064,8.04),SEAL)
		_box(Vector3(side*1.11,-.289,3.1),Vector3(.14,.064,8.04),SEAL)
		_rod(Vector3(side*.86,.433,-.65),Vector3(side*.86,.433,7.),.021,ORANGE)
		for j in 7:
			var z:=-.733+j*1.28
			_box(Vector3(side*1.1,0,z),Vector3(.18,.65,.125),SEAL)
			_box(Vector3(side*1.045,0,z),Vector3(.113,.9,.087),ARMOR)
			_box(Vector3(side*.705,.594,z+.61),Vector3(.042,.022,1.02),LAMP,0.,"light")
			_rod(Vector3(side*.866,.43,z),Vector3(side*.866,.625,z),.014,ARMOR)
			if j<1 or j>4:continue
			# Suspended grab loops with a palm-wide, amber grip.
			for pin in [-1.,1.]:
				var crown:=Vector3(side*.86,.433,z-.34)
				_rod(crown,crown+Vector3(0,-.152,pin*.076),.009,ARMOR)
			_rod(Vector3(side*.86,.281,z-.416),Vector3(side*.86,.281,z-.264),.013,ORANGE)
			_box(Vector3(side*.794,-.82,z),Vector3(.566,.62,.635),INK)
			_box(Vector3(side*.794,-.51,z),Vector3(.594,.119,.647),ARMOR)
			_box(Vector3(side*.794,-.242,z+.267),Vector3(.574,.704,.135),SEAL)
			_box(Vector3(side*.794,.085,z+.26),Vector3(.52,.081,.155),ORANGE)
			var seat:=Vector3(side*.794,-.257,z+.182)
			_box(seat,Vector3(.491,.602,.074),Color("384453"),0.,"light")
			_box(seat+Vector3(0,.255,-.045),Vector3(.443,.112,.048),Color("75808a"),0.,"light")
			for rib in 4:
				_box(seat+Vector3(0,.116-.097*rib,-.046),Vector3(.395,.084,.032),Color("485967"),0.,"light")
			_box(seat+Vector3(-.125*side,-.016,-.073),Vector3(.043,.439,.022),Color("1f2c39"),-.189*side,"light")
			_box(seat+Vector3(-.092*side,.105,-.088),Vector3(.05,.041,.019),Color("ce713d"),-.189*side,"light")
			_box(seat+Vector3(-side*.287,-.17,0),Vector3(.035,.194,.064),ARMOR)
			_rod(Vector3(side*.483,-.395,z-.23),Vector3(side*.483,-.395,z+.22),.025,ARMOR)
			_box(Vector3(side*.467,-.37,z),Vector3(.071,.041,.38),Color("706a5d"),0.,"light")
			_box(Vector3(side*.471,-1.126,z),Vector3(.021,.014,.91),Color("c0885c"),0.,"light")
	_box(Vector3(0,-.34,7.081),Vector3(2.35,2.06,.12),BONE)
	_box(Vector3(0,-.39,6.975),Vector3(.93,1.69,.14),INK)
	_box(Vector3(0,-.39,6.891),Vector3(.796,1.57,.076),ARMOR)
	_box(Vector3(0,.37,6.84),Vector3(.65,.055,.026),LAMP,0.,"light")
	for side:float in [-1.,1.]:
		_box(Vector3(.2*side,-.421,6.84),Vector3(.374,1.436,.035),Color("535e67"),0.,"light")
		_box(Vector3(.2*side,-.011,6.806),Vector3(.291,.426,.04),SEAL)
		_box(Vector3(.2*side,-.011,6.785),Vector3(.242,.386,.023),Color("253640"),0.,"light")
		_box(Vector3(.081*side,-.406,6.815),Vector3(.07,.29,.072),ORANGE)
		_box(Vector3(.2*side,-.68,6.795),Vector3(.374,.058,.022),Color("b8693f"),0.,"light")
	# The glass sits inside a titanium collar with a compression seal.
	for side:float in [-1.,1.]:
		_box(Vector3(side*.793,0,-.797),Vector3(.048,.714,.028),ARMOR)
		_box(Vector3(side*.783,0,-.772),Vector3(.023,.714,.017),BONE)
		_box(Vector3(side*.762,0,-.779),Vector3(.007,.707,.009),Color("9b8e6f"),0.,"light")
		for direction:float in [-1.,1.]:
			var diagonal:=-side*direction*PI*.25
			_box(Vector3(side*.744,direction*.397,-.797),Vector3(.164,.063,.028),ARMOR,diagonal)
			_box(Vector3(side*.739,direction*.39,-.772),Vector3(.147,.023,.017),BONE,diagonal)
			_box(Vector3(side*.722,direction*.385,-.779),Vector3(.157,.007,.009),Color("9b8e6f"),diagonal,"light")
			_box(Vector3(side*.674,direction*.443,-.779),Vector3(.096,.026,.017),ORANGE)
		for n in range(-3,4):
			var y:=n*.093
			_rod(Vector3(side*.783,y,-.755),Vector3(side*.783,y,-.777),.0085,SEAL)
			_rod(Vector3(side*.783,y,-.754),Vector3(side*.783,y,-.761),.005,ARMOR)
		for n in 4:
			_box(Vector3(side*.823,.152-n*.018,-.772),Vector3(.028,.011,.014),ORANGE,-side*.55,"light")
		_box(Vector3(side*.61,.454,-.786),Vector3(.286,.038,.016),ARMOR)
		_box(Vector3(side*.577,.439,-.771),Vector3(.183,.005,.008),LAMP,0.,"light")
	for z in range(1,7):
		_box(Vector3(0,.573,z),Vector3(2.1,.092,.046),ARMOR)
		_box(Vector3(0,-1.15,z),Vector3(1.59,.028,.029),INK)
	# A low central sill leaves the track visible between the two displays.
	for side:float in [-1.,1.]:
		var centre:=Vector3(side*.433,-.339,-.74)
		_box(centre+Vector3(0,-.127,-.019),Vector3(.313,.193,.12),INK)
		_box(centre+Vector3(0,-.109,.042),Vector3(.275,.049,.062),ORANGE)
		_box(centre,Vector3(.344,.152,.079),SEAL)
		_box(centre+Vector3.BACK*.042,Vector3(.337,.146,.013),BONE)
		_box(centre+Vector3.BACK*.05,Vector3(.319,.133,.009),ARMOR)
		_box(centre+Vector3.BACK*.055,Vector3(.296,.112,.008),Color("091522"),0.,"light")
		_box(centre+Vector3(0,.009,.061),Vector3(.263,.002,.002),Color("3f575d"),0.,"light")
		for pin in [-1.,1.]:
			for row in [-1.,1.]:
				var low:=centre+Vector3(pin*.153,row*.054,.054)
				_rod(low,low+Vector3.BACK*.005,.005,SEAL)
		for i in 5:
			_box(centre+Vector3(side*(.197+.012*i),-.12,-.012),Vector3(.007,.079,.028),SEAL)
	_line=_text(Vector3(-.433,-.308,-.675),"",SKY,.026)
	_energy=_text(Vector3(-.433,-.355,-.675),"",BONE,.036)
	_drive=_text(Vector3(.433,-.308,-.675),"DRIVE",LAMP,.026)
	_feed=_text(Vector3(.433,-.36,-.675),"",BONE,.038)
	for i in 24:
		var at:=Vector3((i-11.5)*.011-.433,-.382,-.679)
		_box(at,Vector3(.009,.006,.003),INK,0.,"light")
		_box(at+Vector3.BACK*.003,Vector3(.009,.006,.003),SKY,0.,"meter")
	for key in _parts:
		var mesh:=_finish(key)
		if key=="meter":_bars=mesh
	_parts.clear()

func refresh(d,car:Dictionary)->void:
	transform=d.seat_eye
	var line:Dictionary=d.lines[car.line]
	var buffer:float=car.get("cap_kj",0.)
	var power:float=car.get("wheel_kw",0.) if car.mode in ["out","return"] else 0.
	var state:="COAST" if absf(power)<.05 else "REGEN" if power<0. else "DRIVE"
	if car.mode in ["home","away"]:state="AT PLATFORM"
	elif car.blocked:state="SIGNAL HOLD"
	elif not d._traction_live(line,car):state="NO POWER"
	_line.text="L%03d    BUFFER"%car.line
	_energy.text="%.1f kJ"%buffer
	_drive.text=state
	_drive.modulate=ORANGE if car.blocked else SKY if power<-.1 else LAMP
	_feed.text="0.0 kW" if absf(power)<.05 else "%+.1f kW"%power
	_bars.multimesh.visible_instance_count=clampi(roundi(24.*buffer/d.motor.CAP_KJ),0,24)
