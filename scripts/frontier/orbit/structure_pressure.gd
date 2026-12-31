extends "res://scripts/frontier/orbit/structure_drawing.gd"
## The 12 m pressure family. End doors stop at z = ±6 and side doors
## stop at x = ±6. The doors themselves belong to the connection manager.
const PORTS := [Basis.IDENTITY, RIGHT, AFT, LEFT]
const WATERLINE := -2.60
const WINDOW_X := 2.95
const WALL := 2.80
const END := 4.50
const TUNNEL := 6.
const CLEAR := Vector2(1.40,1.50)
const TYPE_MARK := {"core":"C 01","dock":"D 04","spine":"S 02",
	"lab":"L 07","gallery":"G 03","habitat":"H 06"}
const ACCENT := {"core":ORANGE,"dock":HONEY,"spine":STEEL,
	"lab":ROBIN,"gallery":LAGOON,"habitat":COPPER}


func pressure_room() -> void:
	var gallery := unit.kind == "gallery"
	var nadir := unit.kind == "core" or unit.kind == "lab" or gallery
	_shoulders()
	_axial_faces()
	_viewports(gallery)
	_deck(DOWN,nadir,gallery)
	_deck(UP,gallery,gallery)
	for i in PORTS.size():
		frame = Transform3D(PORTS[i],Vector3.ZERO)
		_tunnel(WALL if i%2 else END)
	release("WeldedShell")
	_flange()
	_inboard_rim()
	if unit.kind in ["core","dock"]:_passenger()
	_combs(gallery,nadir)
	_keels()
	_strakes()
	_identity()
	if unit.tier >= 2:
		for side: float in SIDES:unit.lamp(Vector3(0.,1.14,side*2.22))
	else:
		unit.lamp(Vector3(0.,.86,-.36))


func _shoulders() -> void:
	# The four mitres are true trapezoidal pressure sections. Form the
	# collision from the same vertices so a suit cannot leak through a bevel.
	var outside := loops(-Z*END,6.2,5.8,1.28)
	var inside := loops(-Z*END,5.6,5.2,.98)
	var length := Z*END*2.
	for i: int in [1,3,5,7]:
		var j := (i+1)%8
		_quad(outside[i],outside[j],outside[j]+length,outside[i]+length,MICA)
		_quad(inside[j],inside[i],inside[i]+length,inside[j]+length,FACE)
		prism(PackedVector3Array([outside[i],outside[j],inside[j],inside[i]]),length)


func _mouth(at: float) -> PackedVector3Array:
	# A square-cornered throat, with two knots per jamb to meet an octagon.
	var face := PackedVector3Array()
	for p: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,-.5),Vector2(1,.5),
			Vector2(1,1),Vector2(-1,1),Vector2(-1,.5),Vector2(-1,-.5)]:
		face.append(Vector3(p.x*CLEAR.x,p.y*CLEAR.y,at))
	return face


func _axial_faces() -> void:
	for basis: Basis in [Basis.IDENTITY,AFT]:
		frame = Transform3D(basis,Vector3.ZERO)
		band(loops(Z*END,5.6,5.2,.98),_mouth(END),COAT)
		band(_mouth(4.8),loops(Z*4.8,6.2,5.8,1.28),GRAPHITE)
		band(loops(Z*4.8,6.2,5.8,1.28),loops(Z*END,6.2,5.8,1.28),STEEL)
		for s: float in SIDES:
			guard(Vector3(s*2.25,0,4.65),Vector3(1.7,3.,.3))
			var cap := PackedVector3Array()
			for xy: Vector2 in [Vector2(-3.1,1.5),Vector2(3.1,1.5),Vector2(3.1,1.62),
					Vector2(1.82,2.9),Vector2(-1.82,2.9),Vector2(-3.1,1.62)]:
				cap.append(Vector3(xy.x,xy.y*s,END))
			prism(cap,Z*.3)
			block(Vector3(0,s*2.354,4.834),Vector3(3.52,.86,.095),SEAL)
			lid(Vector3(0,s*2.37,4.897),Vector3(3.41,.73,.104),.16,COAT)
			for a: float in SIDES:
				lid(Vector3(s*2.444,a*.95,4.887),Vector3(.856,1.724,.22),.162,MICA)
				lid(Vector3(s*2.451,a*.95,5.009),Vector3(.65,1.49,.064),.13,FACE)
				sleeve(Vector3(s*2.45,a*.57,5.046),Z,.084,.216,SEAL,16)
				sleeve(Vector3(s*2.45,a*.57,5.092),Z,.036,.164,STEEL,12)
				sleeve(Vector3(s*2.45,a*.57,5.118),Z,.064,.102,COPPER,8)
				grille(Vector3(s*2.45,a*1.298,5.044),.53,.55,5)
				guard(Vector3(s*2.45,a*.95,4.92),Vector3(.86,1.73,.25))
			for k in 4:
				var p := Vector3((k-1.5)*.78,s*2.36,4.972)
				lid(p,Vector3(.732,.467,.077),.081,INK)
				block(p+Y*s*.098+Z*.041,Vector3(.492,.078,.025),ACCENT[unit.kind])
				block(p-Y*s*.098+Z*.041,Vector3(.186,.039,.025),LENS)


func _viewports(panoramic: bool) -> void:
	# Leave true holes on both sides of each stack. The rectangular pressure
	# blank also backs the pane, so a transparent window still stops an EVA.
	var width := 2.56 if panoramic else 2.23
	var height := 2.41 if panoramic else 1.06
	var y := .0 if panoramic else .724
	for basis: Basis in [RIGHT,LEFT]:
		frame = Transform3D(basis,Vector3.ZERO)
		for s: float in SIDES:
			var x := WINDOW_X*s
			guard(Vector3(x,0,2.95),Vector3(3.1,3.24,.3))
			_window(Vector3(x,y,2.95),Vector2(3.1,3.24),Vector2(width,height))
			lid(Vector3(x,1.472,3.137),Vector3(2.98,.174,.143),.079,ACCENT[unit.kind])
			if not panoramic:
				lid(Vector3(x,-.727,3.173),Vector3(2.862,1.48,.22),.211,CERAMIC)
				lid(Vector3(x,-1.232,3.305),Vector3(2.524,.217,.076),.052,INK)
				block(Vector3(x,-1.232,3.349),Vector3(1.31,.078,.016),ACCENT[unit.kind])
				guard(Vector3(x,-.727,3.19),Vector3(2.84,1.48,.235))


func _window(p: Vector3, sector: Vector2, opening: Vector2) -> void:
	var w := opening.x
	var h := opening.y
	var base := Vector3(p.x,0,p.z)
	var side := (sector.x-w)*.5
	for s: float in SIDES:
		block(base+X*s*(w+side)*.5,Vector3(side,sector.y,.30),INK)
		var clear := (sector.y-h)*.5-s*p.y
		block(p+Y*s*(h+clear)*.5,Vector3(w,clear,.30),INK)
	# Separate internal and external lips catch glancing sunlight.
	var cut := minf(.238,h*.174)
	pane(p,Vector3(w+.034,h+.034,.034))
	for face: Basis in [Basis.IDENTITY,AFT]:
		var z := face.z
		surround(p+z*.149,w-.044,h-.044,cut,.106,.071,STEEL,face)
		surround(p+z*.219,w+.042,h+.042,cut+.024,.043,.026,SEAL,face)
		surround(p+z*.021,w-.038,h-.038,cut,.045,.087,RUBBER,face)
		for s: float in SIDES:
			for t: float in SIDES:
				sleeve(p+z*.226+X*s*(w*.5-.064)+Y*t*(h*.5-.06),z,.023,.033,SATIN,6)
				if unit.tier < 1:continue
				block(p+z*.026+X*s*(w*.5-.194)+Y*t*(h*.5-.126),Vector3(.114,.011,.007),STEEL)
				block(p+z*.026+X*s*(w*.5-.137)+Y*t*(h*.5-.181),Vector3(.011,.113,.007),STEEL)


func _deck(orientation: Basis, glazed: bool, panoramic: bool) -> void:
	frame = Transform3D(orientation,Vector3.ZERO)
	guard(Vector3(0,0,2.75),Vector3(3.64,9.,.3))
	if not glazed:
		block(Vector3(0,0,2.75),Vector3(3.64,9.,.3),GRAPHITE)
		for i in 7:
			var y := (i-3)*1.27
			lid(Vector3(0,y,2.566),Vector3(3.557,1.245,.073),.072,COAT if orientation == UP else INK,AFT)
			lid(Vector3(0,y,2.937),Vector3(3.535,1.21,.125),.115,CERAMIC)
			for s: float in SIDES:
				lid(Vector3(s*.682,y,2.519),Vector3(1.293,1.123,.049),.084,
					FACE if orientation == UP else GRAPHITE,AFT)
				block(Vector3(s*1.507,y,2.506),Vector3(.047,1.141,.042),LENS)
				block(Vector3(s*1.612,y,2.506),Vector3(.032,1.141,.031),COPPER)
	else:
		# A mullion splits each nadir window. In the gallery, the same
		# construction faces the zenith for uninterrupted overhead views.
		var span := 3.712 if panoramic else 2.04
		var width := 2.87 if panoramic else 2.51
		var centre := 2.25
		for s: float in SIDES:
			var p := Vector3(0,centre*s,2.75)
			# _window uses the local Y offset to share the top and bottom web.
			frame.origin = orientation.y*(centre*s)
			_window(Vector3(0,0,2.75),Vector2(3.64,4.5),Vector2(width,span))
			frame.origin = Vector3.ZERO
			block(p,Vector3(.128,span+.24,.464),STEEL)
			block(p-Z*.242,Vector3(.079,span+.2,.032),CARBON)
			for t: float in SIDES:
				var side := p+X*t*1.617
				block(side-Z*.205,Vector3(.061,span,.094),LENS)
				if not panoramic:
					lid(p+Y*t*1.641-Z*.196,Vector3(2.911,.916,.104),.15,GRAPHITE,AFT)
					lid(p+Y*t*1.641+Z*.195,Vector3(3.2,1.01,.103),.12,COAT)
	for s: float in SIDES:
		for t: float in SIDES:
			var p := Vector3(s*1.68,t*2.23,2.438)
			sleeve(p,Y,4.464,.049,SATIN,8)
			for b: float in [-1.475,0.,1.475]:
				block(p+Y*b+Z*.089,Vector3(.124,.083,.211),SEAL)
				sleeve(p+Y*b,Y,.108,.071,ORANGE,8)


func _tunnel(start: float) -> void:
	var span := TUNNEL-start
	var centre := (TUNNEL+start)*.5
	# Structure, lights and trim stop at or outside the certified opening.
	for s: float in SIDES:
		guard(Vector3(s*1.56,0,centre),Vector3(.32,3.,span))
		guard(Vector3(0,s*1.66,centre),Vector3(3.36,.32,span))
		block(Vector3(s*1.562,0,centre),Vector3(.244,3.12,span),GRAPHITE)
		block(Vector3(0,s*1.681,centre),Vector3(3.368,.242,span),SEAL)
		for i in (3 if span>2. else 1):
			var n := 3 if span>2. else 1
			var z := start+.095+(i+.5)*(span-.395)/n
			var length := (span-.395)/n-.056
			block(Vector3(s*1.432,0,z),Vector3(.036,2.981,length),COAT)
			block(Vector3(0,s*1.548,z),Vector3(2.747,.062,length),FACE if s>0 else GRAPHITE)
			block(Vector3(s*1.709,0,z),Vector3(.128,2.863,length),COAT)
			block(Vector3(0,s*1.832,z),Vector3(2.99,.116,length),MICA)
			for t: float in SIDES:
				block(Vector3(s*1.411,t*1.16,z),Vector3(.018,.207,length*.91),STEEL)
				block(Vector3(s*1.406,t*1.16,z),Vector3(.009,.057,length*.74),LENS)
				block(Vector3(t*1.1,s*1.511,z),Vector3(.102,.016,length*.94),ORANGE if s<0 else INK)
	if span < 2.:return
	for s: float in SIDES:
		for t: float in SIDES:
			var line := Vector3(s*1.651,t*1.723,4.437)
			sleeve(line,Z,2.619,.115,STEEL)
			sleeve(line,Z,2.283,.129,COPPER)
			for z: float in [-.992,.0,.992]:sleeve(line+Z*z,Z,.098,.15,SEAL)


func _flange() -> void:
	# Four identical double registers. The radial port and the axial lock
	# can share a drawing because only the sleeve behind the collar changes.
	var copies := []
	for orientation: Basis in PORTS:
		frame = Transform3D(orientation,Vector3.ZERO)
		copies.append(frame)
		for s: float in SIDES:
			guard(Vector3(s*1.79,0,5.836),Vector3(.22,3.13,.328))
			guard(Vector3(0,s*1.9,5.836),Vector3(2.89,.2,.328))
	frame = Transform3D.IDENTITY
	var back := loops(Z*5.676,3.8,4.,.469)
	var front := loops(Z*5.976,3.8,4.,.469)
	band(front,back,STEEL)
	band(_mouth(5.976),front,GRAPHITE)
	band(back,_mouth(5.676),SEAL)
	band(_mouth(5.676),_mouth(5.976),INK)
	surround(Z*5.975,3.24,3.44,.27,.149,.022,COPPER)
	surround(Z*5.973,3.1,3.3,.159,.059,.024,SEAL)
	for s: float in SIDES:
		for t: float in SIDES:
			var lug := Vector3(s*1.569,t*1.671,5.819)
			lid(lug,Vector3(.376,.376,.339),.109,SILVER)
			sleeve(lug+Z*.146,Z,.055,.133,SEAL,12)
			sleeve(lug+Z*.171,Z,.018,.081,BRASS,8)
		for k in 2:
			var orient := Basis(Z,k*PI*.5)
			var y := 1.929-.098*k
			var top := orient.y*s*y+Z*5.808
			block(top,Vector3(1.677,.16,.317),INK,orient)
			block(top+orient.y*s*.085,Vector3(1.348,.052,.216),ORANGE,orient)
			for t: float in SIDES:
				sleeve(top+orient.x*t*.624+Z*.153,Z,.046,.058,STEEL,8)
				block(top+orient.x*t*.249+Z*.159,Vector3(.26,.074,.029),LENS,orient)
	release("CommonRegister",copies)


func _inboard_rim(axial := END, lateral := WALL) -> void:
	var copies := []
	for i in PORTS.size():
		var start := lateral if i%2 else axial
		copies.append(Transform3D(PORTS[i]*AFT,PORTS[i].z*start))
	# The interior frame looks into the cabin. All four corners preserve
	# the rectangular aperture, including at grab bars and bayonet lugs.
	var front := loops(Z*.112,3.652,3.908,.424)
	var back := loops(-Z*.058,3.652,3.908,.424)
	band(front,back,INK)
	band(_mouth(.112),front,COAT)
	band(back,_mouth(-.058),STEEL)
	band(_mouth(-.058),_mouth(.112),SEAL)
	surround(Z*.109,3.024,3.224,.177,.093,.041,STEEL)
	surround(Z*.148,3.098,3.298,.232,.039,.012,COPPER)
	for s: float in SIDES:
		for t: float in SIDES:
			lid(Vector3(s*1.59,t*1.68,.148),Vector3(.238,.247,.107),.066,SEAL)
			sleeve(Vector3(s*1.59,t*1.68,.202),Z,.029,.076,BRASS,8)
			block(Vector3(s*1.59,t*1.68,.222),Vector3(.079,.013,.012),GRAPHITE,Basis(Z,s*t*.59))
			var grip := Vector3(s*1.676,t*.844,.178)
			handle(grip,.811,.134,ORANGE,Basis(Z,PI*.5))
		lid(Vector3(s*1.673,0,.139),Vector3(.274,.586,.094),.08,CARBON)
		block(Vector3(s*1.673,0,.196),Vector3(.091,.337,.031),LENS)
		var pad := Vector3(0.,s*1.771,.142)
		lid(pad,Vector3(2.637,.285,.121),.088,GRAPHITE)
		if s < 0.:
			handle(pad+Z*.076,1.73,.103,ORANGE)
			for t: float in SIDES:chevrons(pad+X*t*1.076+Z*.072,.36,3,HONEY)
		else:
			for t: float in SIDES:
				block(pad+X*t*.946+Z*.063,Vector3(.417,.077,.025),LENS)
	release("TransferGrips",copies,48.,false)
	for i in copies.size():
		frame = copies[i]
		var label: String = ["ARRIVAL","STBD","FORWARD","PORT"][i]
		if unit.kind == "core":label = ["DOCK 01","FIELD 04","SPINE 01","PORT 02"][i]
		elif i == 0 and unit.kind != "dock":label = "AFT"
		print_face(Vector3(0,1.768,.211),label,.187,1.271)
	frame = Transform3D.IDENTITY


func _passenger() -> void:
	# The shuttle meets the larger Z+ flange on the z=6 plane. Each of
	# the four diagonal register sockets has a mate in the return drawing.
	hoop(Z*5.793,2.081,2.36,.329,SEAL,Basis.IDENTITY,48)
	hoop(Z*5.885,2.095,2.317,.213,SILVER,Basis.IDENTITY,48)
	hoop(Z*5.977,2.147,2.209,.041,COPPER,Basis.IDENTITY,48)
	for i in 8:
		var b := Basis(Z,TAU*i/8.)
		var c := b.y*2.2
		var foot := b.y*(2.2 if i%2 else 1.912)
		block(foot+Z*5.749,Vector3(.409,.24 if i%2 else .558,.236),GRAPHITE,b)
		guard(b.y*2.218+Z*5.8,Vector3(1.684,.266,.375),b)
		if i%2:
			lid(c+Z*5.963,Vector3(.311,.233,.07),.049,SEAL,b)
			block(c+Z*5.993,Vector3(.163,.105,.012),BRASS,b)
		elif i%4 == 0:
			for s: float in SIDES:
				block(c+b.x*s*.086+Z*5.993,Vector3(.21,.062,.012),ORANGE,b*Basis(Z,.51*s))
		else:
			for s: float in SIDES:
				block(c+b.x*s*.124+Z*5.993,Vector3(.158,.079,.012),LENS,b)
		for s: float in SIDES:
			var dog := Basis(Z,TAU*i/8.+s*.246)
			lid(dog.y*2.326+Z*5.815,Vector3(.327,.133,.311),.048,STEEL,dog)
			block(dog.y*2.392+Z*5.823,Vector3(.226,.049,.197),ORANGE,dog)
	release("ShuttleReceiver",[],0.,true,unit.signal_paint)


func _combs(gallery: bool, nadir: bool) -> void:
	# Access to four external cooling lines, with restraints inside the
	# pressure liner. Alternating dark insets leave the grab loops readable.
	var copies := []
	for s: float in SIDES:
		for t: float in SIDES:
			var out := Vector3(s,t,0).normalized()
			var orientation := Basis(out.cross(Z),Z,-out)
			for i in 6:
				copies.append(Transform3D(orientation,out*3.147+Vector3(.1*s,-.1*t,(i-2.5)*1.492)))
	lid(Vector3.ZERO,Vector3(1.309,1.441,.13),.143,COAT)
	lid(Vector3(0,0,.069),Vector3(1.172,1.306,.066),.11,GRAPHITE)
	lid(Vector3(0,0,.106),Vector3(.979,.946,.057),.083,FACE)
	block(Vector3(.361,.127,.146),Vector3(.091,.522,.022),STEEL)
	block(Vector3(.361,-.291,.146),Vector3(.091,.178,.025),ACCENT[unit.kind])
	handle(Vector3(-.253,0,.127),.817,.139,ORANGE,Basis(Z,PI*.5))
	block(Vector3(.101,0,.146),Vector3(.068,1.054,.052),LENS)
	if unit.tier >= 1:
		for s: float in SIDES:
			for t: float in SIDES:sleeve(Vector3(s*.533,t*.535,.106),Z,.034,.034,STEEL,6)
	release("LinerRestraints",copies,36.,false)
	# Clear the gallery's overhead windows of hardware, and keep the
	# corresponding belly unobstructed in every observation cabin.
	if not gallery:
		_ventilator()
	if not nadir:
		for i in 7:
			for s: float in SIDES:
				var p := Vector3(s*.72,-2.482,(i-3)*1.27)
				block(p,Vector3(1.258,.044,.995),SEAL)
				for j in 6:
					block(p+Z*(j-2.5)*.148+Y*.031,Vector3(1.142,.035,.089),INK)
		release("DeckStraps",[],32.,false)


func _ventilator() -> void:
	var hub := 2.215 if unit.kind == "core" else 0.
	var p := Vector3(0,2.446,hub)
	sleeve(p,Y,.181,.741,CARBON,24)
	hoop(p-Y*.105,.589,.764,.142,STEEL,DOWN,24)
	hoop(p-Y*.171,.636,.675,.039,COPPER,DOWN,24)
	for s: float in SIDES:
		for i in 4:
			var rail := Vector3(s*(i+.5)*.139,2.254,hub)
			var reach := sqrt(.618*.618-rail.x*rail.x)
			sleeve(rail,Z,reach*2.,.013,SATIN,6)
	sleeve(Vector3(0,2.259,hub),X,1.308,.024,GRAPHITE,8)
	sleeve(Vector3(0,2.251,hub),Y,.034,.153,STEEL,12)
	for s: float in SIDES:
		grille(Vector3(0,2.482,s*1.258),1.271,.691,8,DOWN)
		block(Vector3(0,2.461,s*3.18),Vector3(1.834,.077,.374),CARBON)
		block(Vector3(0,2.414,s*3.18),Vector3(1.571,.041,.201),LENS)
	release("ECLSS",[],33.,false)
	var fan := pivot("Recirculator",Vector3(0,2.323,hub))
	sleeve(Vector3.ZERO,Y,.116,.147,STEEL,12)
	for j in 9:
		var b := Basis(Y,j*TAU/9.)
		block(b.x*.33,Vector3(.431,.032,.149),SILVER,b*Basis(Y,.361)*Basis(X,.175))
		if j == 0:block(b.x*.497-b.z*.061-Y*.029,Vector3(.064,.031,.128),ORANGE,b)
	release("Rotors",[],20.,false,null,fan)
	unit.motor(fan,Y,-3.31)


func _keels() -> void:
	var copies := []
	for s: float in SIDES:
		for t: float in SIDES:
			var n := Vector3(s,t,0).normalized()
			var p := n*3.338+Vector3(.1*s,-.1*t,0)
			var basis := Basis(Z.cross(n),Z,n)
			copies.append(Transform3D(basis,p))
			guard(p+n*.119,Vector3(1.48,9.,.27),basis)
	for s: float in SIDES:
		var pipe := Vector3(s*.525,0,.177)
		sleeve(pipe,Y,8.91,.102,COPPER if s>0 else STEEL,10)
		for i in 7:
			var anchor := pipe+Y*(i-3)*1.45
			block(anchor-Z*.106,Vector3(.328,.162,.205),INK)
			sleeve(anchor,Y,.145,.142,CARBON)
			sleeve(anchor,Y,.074,.151,SILVER)
	for i in 6:
		var p := Y*(i-2.5)*1.451+Z*.038
		lid(p,Vector3(.841,1.421,.155),.119,COAT)
		lid(p+Z*.089,Vector3(.712,1.191,.098),.097,FACE)
		block(p+Y*.371+Z*.137,Vector3(.544,.101,.031),ACCENT[unit.kind])
		if i in [1,4]:
			handle(p+Z*.148,.491,.15,ORANGE)
		elif unit.tier >= 1:
			grille(p+Z*.147-Y*.094,.572,.552,6)
	release("ThermalJackets",copies)


func _strakes() -> void:
	# Narrow expansion hoops sit between windows and the four-way joint.
	var copies := []
	for s: float in SIDES:
		for z: float in [1.831,4.413]:copies.append(Transform3D(Basis.IDENTITY,Z*s*z))
	surround(-Z*.074,6.193,5.793,1.277,.113,.148,STEEL)
	surround(-Z*.043,6.409,6.009,1.339,.041,.086,INK)
	release("TensionHoops",copies)


func _identity() -> void:
	if unit.kind == "gallery":return
	for basis: Basis in [RIGHT,LEFT]:
		frame = Transform3D(basis,Vector3.ZERO)
		print_face(Vector3(-WINDOW_X,-.659,3.297),TYPE_MARK[unit.kind],.517,1.884,
			Assembly.INK,Basis.IDENTITY,true)
		var title := "CAIRN" if unit.kind == "core" else unit.kind.to_upper()
		print_face(Vector3(WINDOW_X,-.656,3.297),title,.376,2.359,Assembly.INK,Basis.IDENTITY,true)
	frame = Transform3D.IDENTITY
