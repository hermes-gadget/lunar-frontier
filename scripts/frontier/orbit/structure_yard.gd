extends "res://scripts/frontier/orbit/structure_drawing.gd"
## Open-vacuum equipment. Each root has one stationary structural interface
## at local Z+6, and all moving parts stay in the envelope of their guards.


func build() -> void:
	_shoe()
	match unit.kind:
		"wing":_wing()
		"radiator":_radiator()
		"workshop":_works()
		"rack":_freight()
		"gantry":_gantry()


func _shoe() -> void:
	surround(Z*5.61,3.116,3.311,.169,.337,.373,SEAL)
	surround(Z*5.726,3.69,3.89,.34,.117,.163,COPPER)
	for s: float in SIDES:
		guard(Vector3(s*1.731,0,5.808),Vector3(.359,3.396,.375))
		guard(Vector3(0,s*1.83,5.808),Vector3(3.429,.379,.375))
		block(Vector3(0,s*1.815,5.673),Vector3(1.326,.321,.225),SILVER)
		block(Vector3(0,s*1.815,5.54),Vector3(.763,.113,.062),HONEY)
		for t: float in SIDES:
			var foot := Vector3(s*1.585,t*1.683,5.633)
			var joint := Vector3(s*.451,t*.452,4.137)
			lid(foot,Vector3(.397,.44,.389),.105,STEEL)
			sleeve(foot+Z*.195,Z,.271,.142,CARBON)
			sleeve(foot+Z*.323,Z,.058,.101,BRASS,8)
			rod(foot,joint,.147,STEEL)
			rod(foot.lerp(joint,.179),foot.lerp(joint,.463),.17,ORANGE)
			if unit.body:Solid.strut(unit.body,foot,joint,.14)
			rod(joint,foot-X*s*1.064,.056,COPPER)
	sleeve(Z*4.064,Z,.459,.911,SEAL,12)
	sleeve(Z*4.127,Z,.155,.956,STEEL,12)
	sleeve(Z*4.126,Z,.058,.964,ORANGE,12)
	pillar(Z*4.067,Z,.477,.932)
	release("VacuumMount")


func _backbone() -> void:
	var bays := []
	for j in 6:bays.append(Transform3D(Basis.IDENTITY,Z*(3.142-j*1.486)))
	for s: float in SIDES:
		for t: float in SIDES:
			var corner := Vector3(s*.447,t*.447,0.)
			sleeve(corner,Z,1.49,.091,STEEL)
			sleeve(corner-Z*.706,Z,.102,.113,GRAPHITE)
			rod(corner-Z*.683,corner-Y*t*.894+Z*.685,.036,FACE)
			rod(corner+Z*.685,corner-X*s*.894-Z*.684,.039,MICA)
			if s>0.:rod(corner-Z*.698,corner-X*s*.894-Z*.698,.053,GRAPHITE)
			if t>0.:rod(corner-Z*.698,corner-Y*t*.894-Z*.698,.053,INK)
	release("OpenWebGirders",bays)
	block(-Z*.579,Vector3(.728,.694,8.963),CARBON)
	guard(-Z*.579,Vector3(1.049,1.049,8.963))
	for s: float in SIDES:
		sleeve(Vector3(s*.168,.363,-.601),Z,8.972,.054,COPPER)
		sleeve(Vector3(s*.278,-.383,-.601),Z,8.927,.053,SILVER)
	sleeve(-Z*5.117,Z,.226,.73,STEEL,12)
	sleeve(-Z*5.234,Z,.059,.633,ORANGE,12)
	pillar(-Z*5.16,Z,.28,.713)
	release("Bus")


func _wing() -> void:
	_backbone()
	var panels := []
	for s: float in SIDES:
		# Four telescoping half-frames support each bank of dark blue cells.
		var tilt := Basis(Z,s*.178)*UP
		var hinge := Vector3(s*.71,.072,-.554)
		var hub := hinge+tilt.x*s*2.482
		guard(hub,Vector3(4.942,9.319,.243),tilt)
		for i in 4:
			for j in 8:
				var p := hub+tilt.x*(i-1.5)*1.213+tilt.y*(j-3.5)*1.157
				panels.append(Transform3D(tilt,p))
		for j in 5:
			var rod_end := hinge+tilt.y*(j-2)*2.298-tilt.z*.118
			sleeve(rod_end+tilt.x*s*2.43,tilt.x,4.946,.087,STEEL)
			sleeve(rod_end+tilt.x*s*1.028,tilt.x,2.046,.107,GRAPHITE)
			sleeve(rod_end+tilt.x*s*2.039,tilt.x,.217,.119,HONEY)
			sleeve(rod_end,Z,.371,.161,SEAL)
			var root := rod_end-X*s*.392
			rod(root,rod_end,.101,COPPER)
		for t: float in SIDES:
			var edge := hub+tilt.x*t*2.466
			sleeve(edge,Z,9.351,.073,STEEL)
			sleeve(edge+Z*4.314,Z,.502,.089,HONEY)
			block(hub+Z*t*4.637,Vector3(4.978,.136,.114),GRAPHITE,tilt)
			block(hub+Z*t*4.708,Vector3(.412,.029,.092),LENS,tilt)
	release("SolarMasts")
	cell_blanks(panels,1.185,1.127,"PhotovoltaicBlankets")
	_sun_eye()


func _sun_eye() -> void:
	var p := -Z*5.487
	for s: float in SIDES:
		var lug := p+X*s*.452
		block(lug+Z*.148,Vector3(.161,.281,.474),INK)
		sleeve(lug,X,.254,.176,STEEL)
		sleeve(lug+X*s*.109,X,.097,.127,COPPER)
	release("SolarTracker")
	var head := pivot("SunEye",p)
	sleeve(Vector3.ZERO,X,.777,.119,SILVER)
	sleeve(-Z*.102,Z,.346,.306,COAT,16)
	sleeve(-Z*.266,Z,.179,.244,SEAL,16)
	sleeve(-Z*.316,Z,.156,.196,INDIGO,16)
	block(-Z*.397,Vector3(.159,.047,.023),LENS)
	release("TrackerLens",[],35.,false,unit.signal_paint,head)
	unit.motor(head,X,.102,.648)
	guard(p-Z*.145,Vector3(1.001,.811,.615))


func _radiator() -> void:
	_backbone()
	var blades := []
	for s: float in SIDES:
		# Two folded thermal loops. A narrow gap between the leaves stays
		# visible from the docking axis even with the Sun directly astern.
		for t: float in SIDES:
			var b := Basis(Z,-s*t*.256)*RIGHT
			var inlet := Vector3(s*1.158,t*.104,-.58)
			var leaf := inlet+b.y*t*2.563
			guard(leaf,Vector3(8.511,4.908,.217),b)
			for i in 10:
				blades.append(Transform3D(b,leaf+Z*(i-4.5)*.843))
			for i in 3:
				var y := (i-1)*2.424
				sleeve(leaf+b.y*y,Z,8.647,.091,STEEL)
				sleeve(leaf+b.y*y+Z*3.802,Z,.729,.104,ORANGE)
			for e: float in SIDES:
				var root := inlet+Z*e*4.231
				var tip := root+b.y*t*4.984
				rod(root,tip,.087,INK)
				rod(root+X*s*.164,tip+X*s*.164,.063,COPPER)
				rod(root-X*s*.062,root-X*s*.899,.114,STEEL)
				sleeve(tip,Z,.263,.155,GRAPHITE)
		sleeve(Vector3(s*1.001,0,-.571),Z,8.737,.179,COPPER)
		for j in 5:
			var at := Vector3(s*.942,0,(j-2)*2.102-.579)
			sleeve(at-X*s*.341,X,.998,.156,STEEL)
			sleeve(at,Z,.331,.251,CARBON,12)
			sleeve(at,Z,.141,.257,HONEY,12)
	release("SplitHeatPipes")
	block(Vector3.ZERO,Vector3(.792,4.875,.125),COAT)
	for s: float in SIDES:
		block(Z*s*.062,Vector3(.638,4.794,.039),FACE)
		for j in 4:
			var p := Z*s*.087+Y*(j-1.5)*1.205
			block(p,Vector3(.621,1.176,.036),CERAMIC if j%2 else MICA)
			block(p+X*.267+Z*s*.023,Vector3(.054,.889,.023),SILVER)
	release("RejectionFins",blades)
	_valve(-Z*5.347,AFT)


func _valve(at: Vector3, b: Basis) -> void:
	var wheel := pivot("Circulator",at,b)
	hoop(Vector3.ZERO,.38,.469,.081,ORANGE,Basis.IDENTITY,20)
	sleeve(Vector3.ZERO,Z,.212,.147,STEEL,12)
	for k in 5:
		var r := Basis(Z,k*TAU/5.)
		block(r.x*.261,Vector3(.311,.071,.061),MICA,r)
	block(X*.431+Z*.071,Vector3(.136,.106,.082),LENS)
	release("PumpIndex",[],44.,false,null,wheel)
	unit.motor(wheel,Z,1.211)


func _works() -> void:
	# A sealed vacuum cell. The substrate is visible between the two
	# collets. The cutter travels on a separate, guarded carriage.
	casing(Vector3(0,-1.955,-.916),Vector3(6.61,1.187,7.887),SEAL)
	casing(Vector3(0,-.879,3.023),Vector3(2.888,2.008,1.649),GRAPHITE)
	casing(Vector3(0,-1.344,-.965),Vector3(6.717,.226,7.887),STEEL)
	for s: float in SIDES:
		var stock := Vector3(s*2.588,-.071,-1.223)
		casing(stock,Vector3(1.229,2.49,4.816),GRAPHITE)
		lid(stock+Z*2.329,Vector3(1.177,2.43,.292),.151,COAT)
		lid(stock-Z*2.397,Vector3(1.19,2.448,.35),.131,CERAMIC,AFT)
		grille(stock-Z*2.584-Y*.671,.894,.674,7,AFT)
		lid(stock+X*s*.675,Vector3(4.498,2.179,.351),.198,MICA,RIGHT if s>0. else LEFT)
		for k in 4:
			var bottle := stock+Vector3(.994*s,-.135,(k-1.5)*.951)
			sleeve(bottle,Y,2.126,.375,STEEL,12)
			sleeve(bottle,Y,1.376,.391,COAT,12)
			sleeve(bottle+Y*.425,Y,.211,.398,ORANGE,12)
			for edge: float in SIDES:sleeve(bottle+Y*edge*1.107,Y,.171,.244,COPPER,10)
		guard(stock+X*s*1.01,Vector3(.736,2.229,3.77))
		for end: float in SIDES:
			var rail := Vector3(s*2.881,.428,-1.166+end*3.284)
			casing(rail,Vector3(.404,3.637,.453),STEEL)
			sleeve(rail+Y*1.748,X,.689,.337,INK,12)
			sleeve(rail+Y*1.748,X,.591,.347,COPPER,12)
			tie(rail-Y*.476,rail-Z*end*.87-Y*1.686,.179,.156,ORANGE,X)
		casing(Vector3(s*2.881,2.226,-1.167),Vector3(.381,.361,6.873),GRAPHITE)
		sleeve(Vector3(s*1.866,.034,-1.205),X,.254,.902,STEEL,20)
		sleeve(Vector3(s*1.723,.034,-1.205),X,.187,.796,COPPER,20)
		for a: float in SIDES:
			var tank := Vector3(s*1.528,-2.728,-1.043+a*1.795)
			sleeve(tank,Z,3.224,.517,SILVER,14)
			sleeve(tank,Z,2.717,.54,COAT,14)
			sleeve(tank,Z,.246,.541,ROBIN,14)
		guard(Vector3(s*1.524,-2.77,-1.043),Vector3(1.052,.959,6.871))
	for s: float in SIDES:
		casing(Vector3(0,2.309,-1.167+s*.519),Vector3(5.96,.274,.237),STEEL)
		block(Vector3(0,2.164,-1.167+s*.52),Vector3(4.891,.047,.133),LENS)
	block(Vector3(0,-1.889,-4.875),Vector3(4.792,.777,.217),MICA)
	chevrons(Vector3(0,-1.847,-4.988),4.217,16,ORANGE,AFT)
	release("VacuumMachinery")
	var spindle := pivot("FinishingSpindle",Vector3(0.,.034,-1.205))
	sleeve(Vector3.ZERO,X,3.524,.426,CARBON,18)
	for k in 9:
		var p := X*(k-4)*.318
		sleeve(p,X,.301,.615,STEEL,18)
		sleeve(p,X,.216,.627,ROBIN if k%2 else INDIGO,18)
		block(p+Y*.623,Vector3(.221,.038,.153),HONEY)
		for i in 3:
			var angle := Basis(X,i*TAU/3.)
			block(p+angle.y*.612,Vector3(.067,.08,.175),SILVER,angle)
	release("OpticalBlank",[],0.,true,null,spindle)
	unit.motor(spindle,X,1.442)
	pillar(Vector3(0.,.034,-1.205),X,3.545,.644)
	var slide := pivot("ToolSlide",Vector3(0.,1.916,-1.205))
	block(Vector3.ZERO,Vector3(.823,.752,1.364),ORANGE)
	sleeve(-Y*.689,Y,.872,.259,STEEL,12)
	sleeve(-Y*1.136,Y,.178,.136,COPPER,12)
	sleeve(-Y*1.221,Y,.065,.117,LENS,12)
	for s: float in SIDES:
		block(Z*s*.687,Vector3(.672,.526,.084),CARBON)
		block(Z*s*.741,Vector3(.359,.108,.04),LENS)
	release("ToolHead",[],0.,true,unit.signal_paint,slide)
	unit.motor(slide,X,.524,1.326,true)
	# Transparent dust guards surround the full stroke.
	guard(Vector3(0.,1.501,-1.206),Vector3(3.548,1.682,1.462))
	for s: float in SIDES:
		pane(Vector3(0.,1.477,-1.206+s*.745),Vector3(3.576,1.56,.052))
		block(Vector3(0.,.718,-1.206+s*.745),Vector3(3.992,.092,.11),GRAPHITE)
	release("SafetyScreen")


func _freight() -> void:
	_backbone()
	# Open cells show that the rack is hardware, independently of stock.
	# The cassette guides and four-point restraints remain when unloaded.
	var cells := []
	var shelves := []
	for s: float in SIDES:
		var b := RIGHT if s>0. else LEFT
		for row in 2:
			for col in 3:
				cells.append(Transform3D(b,Vector3(2.541*s,(row-.5)*2.983,(col-1)*3.06-.605)))
		for y: float in [-2.98,0.,2.98]:
			guard(Vector3(s*2.544,y,-.607),Vector3(4.259,.184,9.334))
			for k in 3:
				var p := Vector3(s*2.544,y,(k-1)*3.062-.606)
				shelves.append(Transform3D(Basis.IDENTITY,p))
			casing(Vector3(s*4.664,y,-.605),Vector3(.176,.229,9.365),STEEL)
		for i in 4:
			var z := (i-1.5)*3.062-.606
			for x: float in [.671,4.612]:
				casing(Vector3(x*s,0.,z),Vector3(.187,6.063,.189),GRAPHITE)
			for y: float in [-2.98,0.,2.98]:
				casing(Vector3(s*2.542,y,z),Vector3(4.314,.191,.177),INK)
				block(Vector3(s*4.712,y,z),Vector3(.184,.478,.398),ORANGE)
		for y: float in [-2.111,2.111]:
			tie(Vector3(s*.641,y,-5.223),Vector3(s*.641,0.,-3.971),.098,.165,COPPER,X)
			tie(Vector3(s*.641,y,4.012),Vector3(s*.641,0.,2.478),.098,.165,COPPER,X)
	release("OrbitalRack")
	# The EVA shelf is grated between the two cassette guides. Individual
	# drainage slots are much narrower than a suit's collision sphere.
	for j in 10:
		block(Vector3(0,0,(j-4.5)*.289),Vector3(3.832,.119,.166),GRAPHITE if j%2 else INK)
	for s: float in SIDES:
		block(Vector3(s*1.217,.049,0),Vector3(.096,.053,2.91),STEEL)
	release("ShelfGrating",shelves)
	lid(-Z*1.82,Vector3(2.843,2.824,.185),.226,STEEL)
	lid(-Z*1.71,Vector3(2.573,2.589,.107),.183,SEAL)
	for s: float in SIDES:
		var p := Vector3(s*1.031,-1.381,.018)
		block(p,Vector3(.229,.163,4.051),FACE)
		block(p+Y*.078,Vector3(.063,.082,4.123),HONEY)
		sleeve(X*s*1.365,Z,3.974,.076,STEEL)
		for t: float in SIDES:
			var dog := Vector3(s*1.17,t*1.163,1.868)
			tie(dog+X*s*.231,dog+Y*t*.237,.271,.192,GRAPHITE)
			sleeve(dog,Z,.184,.194,ORANGE,8)
			sleeve(dog+Z*.067,Z,.112,.105,STEEL,8)
		block(X*s*1.166+Z*1.952,Vector3(.092,.42,.102),LENS)
		block(X*s*1.262+Z*1.87,Vector3(.231,.76,.154),SEAL)
	release("PalletStops",cells,0.,true,unit.signal_paint)
	for s: float in SIDES:
		guard(Vector3(s*.707,0.,-.606),Vector3(.224,5.992,9.134))



func _gantry() -> void:
	# An open shipyard. Hard booms straddle a clear central bay, with
	# the hoist confined to a travelling race across its overhead bridge.
	for s: float in SIDES:
		var heel := Vector3(4.468*s,-2.674,3.263)
		casing(heel-X*s*2.112,Vector3(4.628,.521,.623),GRAPHITE)
		var pin := Vector3(s*.535,-.464,4.183)
		rod(pin,heel,.239,STEEL)
		rod(pin,heel.lerp(pin,.538),.271,ORANGE)
		if unit.body:Solid.strut(unit.body,pin,heel,.204)
		for h: float in [-2.684,3.61]:
			var run := Vector3(4.469*s,h,-.705)
			casing(run,Vector3(.57,.478,9.431),GRAPHITE)
			sleeve(run+X*s*.314,Z,9.485,.096,STEEL)
			for k in 6:
				var plate := run+Z*(k-2.5)*1.534
				lid(plate+X*s*.308,Vector3(1.407,.478,.276),.1,COAT,RIGHT if s>0. else LEFT)
				block(plate+X*s*.461,Vector3(.041,.196,.653),ORANGE)
		for k in 4:
			var base := Vector3(s*4.47,-2.611,(k-1.5)*3.028-.701)
			var top := base+Y*6.24
			casing(base+Y*3.119,Vector3(.436,6.141,.483),SILVER)
			for r: float in [.274,.713]:
				sleeve(base.lerp(top,r),Y,.326,.381,COPPER,8)
			if k>0:
				tie(base,top-Z*3.003,.199,.242,STEEL,X)
				tie(base-Z*3.024,top,.199,.242,INK,X)
				if unit.body:
					Solid.strut(unit.body,base,top-Z*3.003,.109)
					Solid.strut(unit.body,base-Z*3.024,top,.109)
			for p: Vector3 in [base,top]:
				sleeve(p,X,1.033,.472,SEAL,12)
				sleeve(p+X*s*.489,X,.2,.37,ORANGE,12)
				sleeve(p+X*s*.612,X,.091,.254,STEEL,12)
				sleeve(p+X*s*.669,X,.048,.121,LENS,8)
		casing(Vector3(0.,3.678,-.684+3.987*s),Vector3(8.951,.382,.322),FACE)
		casing(Vector3(0.,4.121,-.684+.813*s),Vector3(9.312,.371,.319),HONEY)
		sleeve(Vector3(0.,3.847,-.684+.812*s),X,8.871,.124,SILVER)
	for k in 8:
		var a := Vector3((k-4)*1.081,4.198,-1.47)
		tie(a,a+Vector3(1.08,0.,1.599),.121,.178,GRAPHITE,Y)
	release("ShipyardPortal")
	var crab := pivot("BridgeCrane",Vector3(0,3.928,-.684))
	block(Vector3.ZERO,Vector3(1.641,.908,2.127),SEAL)
	lid(Vector3(0,.431,0),Vector3(1.603,2.083,.341),.246,ORANGE,UP)
	for s: float in SIDES:
		var eye := Vector3(s*.589,-.523,0)
		sleeve(eye,Y,.488,.169,STEEL)
		sleeve(eye-Y*.178,Y,.201,.201,HONEY)
		lid(eye-Y*.293,Vector3(.531,1.209,.316),.11,INK,DOWN)
		block(eye-Y*.461,Vector3(.259,.048,.737),LENS)
		lid(Z*s*1.061,Vector3(1.44,.793,.16),.094,MICA)
		chevrons(Z*s*1.145,1.178,6,ORANGE)
	release("Grapples",[],0.,true,null,crab)
	unit.motor(crab,X,.313,3.277,true)
	# The trolley carries its collider. The unobstructed part of the bay
	# remains usable for EVA as the carriage travels from side to side.
	if unit.body:
		var mobile := AnimatableBody3D.new()
		mobile.sync_to_physics = false
		mobile.collision_layer = 1
		mobile.collision_mask = 0
		crab.add_child(mobile)
		Solid.box(mobile,-Y*.209,Vector3(1.668,1.564,2.266))
