extends "res://scripts/frontier/orbit/structure_cabin.gd"
## Secondary pressure rooms share the same four interfaces but have
## different fittings, waterlines, sightlines and machinery.


func room() -> void:
	if unit.kind == "spine":
		_junction()
		return
	pressure_room()
	match unit.kind:
		"gallery":_lookout()
		"lab":_optics()
		"habitat":_quarters()
		"dock":_terminal()


func _junction() -> void:
	# A shallow octagonal intersection with four long spokes. The corner
	# piers lie outside both travel axes, even at the crossing.
	for orientation: Basis in PORTS:
		frame = Transform3D(orientation,Vector3.ZERO)
		_tunnel(2.36)
		for s: float in SIDES:
			casing(Vector3(s*1.588,0,2.5),Vector3(.376,3.,.279),SEAL)
			casing(Vector3(0,s*1.849,2.5),Vector3(3.552,.698,.279),INK)
			block(Vector3(0,s*2.009,2.667),Vector3(3.197,.308,.162),COAT)
			block(Vector3(0,s*2.013,2.753),Vector3(1.361,.143,.028),ORANGE)
		var pier := Vector3(2.129,0,2.129)
		var turn := Basis(Y,PI*.25)
		casing(pier,Vector3(1.243,4.388,.308),MICA,turn)
		lid(pier+turn.z*.184,Vector3(.978,4.113,.183),.117,GRAPHITE,turn)
		for t: float in SIDES:
			sleeve(pier+turn.z*.336+turn.x*t*.248,Y,3.911,.101,STEEL if t>0. else COPPER)
			for h: float in [-1.73,-.56,.56,1.73]:
				sleeve(pier+turn.z*.336+turn.x*t*.248+Y*h,Y,.124,.138,SEAL)
			handle(pier-turn.z*.196+Y*t*.812,.924,.196,ORANGE,turn*AFT*Basis(Z,PI*.5))
		lid(pier-turn.z*.212,Vector3(.6,.382,.126),.078,INK,turn*AFT)
		block(pier-turn.z*.293,Vector3(.32,.106,.031),LENS,turn)
		for s: float in SIDES:
			var boom := Vector3(s*1.546,2.028,4.138)
			sleeve(boom,Z,2.711,.118,INK)
			sleeve(boom,Z,2.543,.124,COPPER)
			for h: float in [-1.,0.,1.]:
				block(boom+Z*h-Y*.111,Vector3(.294,.311,.102),STEEL)
	for face: Basis in [UP,DOWN]:
		frame = Transform3D(face,Vector3.ZERO)
		lid(Z*2.307,Vector3(5.28,5.28,.293),.866,GRAPHITE)
		prism(loops(Z*2.16,5.28,5.28,.866),Z*.295)
		sleeve(Z*2.427,Z,.246,2.266,CERAMIC,24)
		sleeve(Z*2.534,Z,.149,1.531,SEAL,24)
		hoop(Z*2.636,1.171,1.408,.136,COPPER,Basis.IDENTITY,24)
		sleeve(Z*2.645,Z,.131,1.068,STEEL,16)
		hoop(Z*2.143,1.113,1.289,.115,COPPER,Basis.IDENTITY,24)
		hoop(Z*2.101,1.427,1.52,.121,LENS,Basis.IDENTITY,24)
		for k in 4:
			var b := Basis(Z,k*PI*.5)
			lid(b.y*1.823+Z*2.092,Vector3(1.427,.462,.167),.1,COAT,b*AFT)
			chevrons(b.y*1.822+Z*1.998,1.163,7,STEEL,b)
		print_face(Z*2.143,"SPINE",.38,1.524,Assembly.PAPER,AFT,true)
	release("FourWayNode")
	_flange()
	_inboard_rim(2.36,2.36)
	unit.lamp(Y*.819)


func _side(s: float, z: float, y := -.702) -> Transform3D:
	return Transform3D(LEFT if s>0. else RIGHT,Vector3(s*WALL,y,z))


func _lookout() -> void:
	for s: float in SIDES:
		for t: float in SIDES:
			frame = _side(s,t*WINDOW_X,0.)
			# A waist rail and two angled foot loops frame the viewing
			# position. The main pane and the vertical sightline stay free.
			handle(Vector3(0,-1.209,.073),2.418,.315,ORANGE,Basis.IDENTITY,.049)
			handle(Vector3(0,1.219,.091),2.221,.249,STEEL)
			for a: float in SIDES:
				var heel := Vector3(a*.402,-1.703,.32)
				lid(heel,Vector3(.403,.327,.128),.052,STEEL,Basis(X,-.818))
				handle(heel+Y*.071,.247,.218,TAPE,Basis(X,-.85),.019)
			guard(Vector3(0,-1.235,.19),Vector3(2.404,.132,.376))
			if s == t:
				# A passive twin-barrel star finder on a restraint post.
				var foot := Vector3(.932,-1.121,.267)
				sleeve(foot+Y*.321,Y,.716,.054,STEEL)
				sleeve(foot+Y*.707,X,.433,.09,SEAL)
				for eye: float in SIDES:
					var scope := foot+Y*.799+X*.098*eye
					sleeve(scope,Z,.351,.082,GRAPHITE,12)
					sleeve(scope+Z*.201,Z,.1,.059,STEEL)
					sleeve(scope+Z*.261,Z,.039,.051,INDIGO)
					sleeve(scope-Z*.121,Z,.076,.088,ORANGE)
			if s != t:
				lid(Vector3(0,-1.047,.387),Vector3(1.117,.174,.085),.051,SEAL)
				print_face(Vector3(0,-1.047,.44),"NADIR",.119,.828)
	release("StarDeck",[],48.,false)


func _quarters() -> void:
	var number := 1
	for s: float in SIDES:
		for t: float in SIDES:
			frame = _side(s,t*3.007)
			_berth(number)
			number += 1
			# Individual low-level reading light, curtains and kit bags.
			for k in 3:
				var off := Vector3((k-1)*.626,-1.017,.655)
				lid(off,Vector3(.611,.542,.472),.107,SILK if k != 1 else FACE)
				block(off+Z*.226,Vector3(.069,.526,.041),SEAL)
				handle(off+Z*.251,.308,.089,STEEL,Basis.IDENTITY,.018)
			guard(Vector3(0,-1.02,.626),Vector3(1.899,.513,.54))
			var lamp := Vector3(-.791,.712,.135)
			sleeve(lamp,Y,.263,.027,COPPER)
			lid(lamp+X*.093-Y*.113,Vector3(.431,.119,.198),.042,GRAPHITE)
			block(lamp+X*.093-Y*.179,Vector3(.336,.038,.137),LENS)
			_herbs(Vector3(.845,.784,.161))
	release("SleepCouches",[],36.)


func _herbs(p: Vector3) -> void:
	lid(p,Vector3(.541,.222,.242),.05,FACE)
	block(p+Y*.112,Vector3(.451,.034,.167),SEAL)
	for k in 8:
		var r := Basis(Y,k*2.4)*Basis(Z,(k%3-1)*.51)
		var stem := p+Y*.117+X*(k%4-1.5)*.099
		var tip := stem+r.y*(.136+(k%3)*.046)
		rod(stem,tip,.006,LIME,5)
		lid(tip,Vector3(.092,.177,.024),.039,LIME if k%2 else JADE,r*Basis(Z,.4))


func _optics() -> void:
	var stand := _side(1.,-3.019,-.565)
	frame = stand
	lid(Z*.179,Vector3(2.215,1.418,.445),.176,COAT)
	lid(Z*.366,Vector3(2.081,1.294,.207),.123,SEAL)
	sleeve(Z*.474,Z,.146,.59,STEEL,24)
	hoop(Z*.601,.487,.554,.274,GRAPHITE,Basis.IDENTITY,24)
	hoop(Z*.734,.509,.537,.04,COPPER,Basis.IDENTITY,24)
	pane(Z*.718,Vector3(1.015,1.015,.025))
	for s: float in SIDES:
		var box := Vector3(s*.789,0,.524)
		lid(box,Vector3(.437,1.013,.287),.079,FACE)
		dial(box+Y*.238+Z*.173,.141,LENS,s)
		grille(box-Y*.158+Z*.148,.32,.322,6)
	guard(Vector3(0.,0.,.378),Vector3(2.179,1.386,.779))
	lid(Vector3(0.,-.672,.651),Vector3(1.372,.146,.174),.043,SEAL)
	print_face(Vector3(0.,-.674,.746),"OPTICAL  /  COATER",.09,1.188)
	release("VacuumOptics")
	var carousel := pivot("SampleCarousel",stand*Vector3(0.,0.,.586),stand.basis)
	sleeve(Vector3.ZERO,Z,.076,.468,CARBON,24)
	sleeve(Z*.039,Z,.091,.106,COPPER,12)
	for k in 7:
		var p := Basis(Z,k*TAU/7.).x*.326
		sleeve(p+Z*.044,Z,.072,.128,STEEL,12)
		sleeve(p+Z*.083,Z,.017,.096,ROBIN if k%2 else INDIGO,12)
		block(p+Z*.096+X*.046,Vector3(.021,.107,.006),LENS,Basis(Z,.424))
	release("LensCells",[],25.,false,unit.signal_paint,carousel)
	unit.motor(carousel,Z,.482)
	for s: float in SIDES:
		frame = _side(s,2.974)
		_optical_bench()
	frame = _side(-1.,-3.)
	_reserve()
	release("Metrology",[],41.)


func _optical_bench() -> void:
	guard(Vector3(0.,-.252,.393),Vector3(2.163,.948,.861))
	lid(Vector3(0.,-.421,.331),Vector3(2.115,.534,.631),.101,GRAPHITE)
	lid(Vector3(0.,-.168,.392),Vector3(2.221,.124,.86),.055,COAT)
	for s: float in SIDES:
		grille(Vector3(s*.522,-.431,.665),.887,.306,4)
		var p := Vector3(s*.583,.099,.416)
		sleeve(p-Y*.061,Y,.294,.161,STEEL,12)
		sleeve(p+Y*.086,Y,.073,.173,HONEY,12)
		sleeve(p+Y*.191,Y,.153,.094,SEAL)
		sleeve(p+Y*.269,Y,.053,.106,ROBIN)
		sleeve(p+Y*.301,Y,.021,.099,LENS)
	lid(Vector3(0.,.036,.402),Vector3(.619,.291,.456),.072,INDIGO)
	hoop(Vector3(0.,.184,.432),.112,.143,.027,COPPER,UP,16)
	sleeve(Vector3(0.,.198,.432),Y,.036,.101,SILVER,16)
	handle(Vector3(0.,-.446,.652),.373,.125,ORANGE)


func _terminal() -> void:
	for s: float in SIDES:
		for t: float in SIDES:
			frame = _side(s,t*2.995)
			guard(Vector3(0.,-.073,.332),Vector3(2.217,1.383,.736))
			lid(Z*.162,Vector3(2.279,1.32,.454),.141,GRAPHITE)
			for i in 3:
				var p := Vector3((i-1)*.704,0,.422)
				lid(p,Vector3(.67,1.139,.328),.111,COAT)
				lid(p+Z*.154,Vector3(.559,.994,.145),.058,FACE)
				grille(p+Z*.232+Y*.288,.437,.245,4)
				handle(p+Z*.23-Y*.208,.352,.108,ORANGE)
				block(p+Z*.237,Vector3(.361,.087,.026),CARBON)
				block(p+Z*.254-X*.086,Vector3(.098,.043,.016),LENS)
			var label := Vector3(0,-.594,.596)
			lid(label,Vector3(2.153,.167,.184),.041,SEAL)
			chevrons(label+Z*.093-X*.667,.559,4,HONEY)
			print_face(label+Z*.1+X*.339,"TRANSFER",.109,1.137)
	release("TransferLockers",[],42.)
