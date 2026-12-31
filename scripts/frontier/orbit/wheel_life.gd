extends "res://scripts/frontier/orbit/wheel_frame.gd"
## Furniture is measured from the facing flat, not the centre of the hub.
## All footings stay out of the through aisle and the four spoke exits.


func fit() -> void:
	_sleeper()
	_workpoint()
	_seating()
	_gardens()
	_specialties()
	_service_skirts()
	_guidance()


func _sleeper() -> void:
	var bays := []
	for i in 12:
		var index := floori(i/3.)*24+2+i%3
		frame = pose(index)
		bays.append(frame)
		guard(Vector3(0,1.118,-2.519),Vector3(2.353,2.235,1.089))
		print_face(Vector3(-.667,2.032,-1.971),
			LETTERS[floori(i/3.)]+"  /  %02d"%(i+1),.141,.714)
	frame = Transform3D.IDENTITY
	# Twelve independent berths. Personal drawers are under a folded
	# down quilt, with an overhead reading strip behind a slide curtain.
	lid(Vector3(0,.303,-2.55),Vector3(2.349,.574,1.108),.101,COAT)
	lid(Vector3(0,.63,-2.546),Vector3(2.216,.208,1.016),.087,SILK)
	lid(Vector3(-.796,.792,-2.56),Vector3(.487,.187,.805),.087,MICA)
	for k in 6:
		var p := Vector3((k-2.5)*.241+.292,.757,-2.517)
		lid(p,Vector3(.246,.152,.927),.059,INDIGO if k%2 else SILK)
	for s: float in SIDES:
		var drawer := Vector3(s*.542,.336,-1.986)
		lid(drawer,Vector3(1.029,.412,.067),.057,FACE)
		handle(drawer+Z*.043,.371,.061,ORANGE,Basis.IDENTITY,.016)
		block(Vector3(s*1.126,1.26,-2.567),Vector3(.138,1.729,.973),GRAPHITE)
		block(Vector3(s*1.069,1.397,-2.08),Vector3(.074,.439,.061),COPPER)
	lid(Vector3(0,2.048,-2.524),Vector3(2.333,.341,1.058),.097,STEEL)
	lid(Vector3(-.664,2.037,-1.998),Vector3(.868,.211,.038),.045,SEAL)
	block(Vector3(-.113,1.863,-2.322),Vector3(1.483,.058,.132),LENS)
	for k in 5:
		block(Vector3(1.011-k*.107,1.371,-2.119),Vector3(.122,1.012,.111),
			SILK if k%2 else INDIGO,Basis(Y,.342))
	release("TwelveBerths",bays,78.)


func _workpoint() -> void:
	var benches := []
	for j in 4:
		frame = pose(j*24+6)
		benches.append(frame)
		guard(Vector3(0,.483,-2.717),Vector3(1.968,.926,.684))
		guard(Vector3(0,1.428,-2.911),Vector3(1.719,.982,.314))
	frame = Transform3D.IDENTITY
	# The specialist hand solver uses a 919 mm key height and a 516 mm
	# reach in front of the toe marker. Keep the face of the insert there.
	lid(Vector3(0,.848,-2.711),Vector3(2.02,.119,.714),.054,MICA)
	for s: float in SIDES:
		lid(Vector3(s*.782,.421,-2.784),Vector3(.381,.823,.569),.069,STEEL)
		grille(Vector3(s*.782,.444,-2.487),.307,.44,5)
		lid(Vector3(s*.783,1.438,-2.839),Vector3(.294,.946,.204),.066,FACE)
		dial(Vector3(s*.783,1.682,-2.715),.104,ORANGE,s*.47)
		for i in 4:
			block(Vector3(s*.783,1.105+.098*i,-2.717),Vector3(.174,.057,.056),
				LENS if i == 1 else GRAPHITE)
	lid(Vector3(0,1.447,-2.913),Vector3(1.279,.879,.17),.1,SEAL)
	lid(Vector3(0,1.474,-2.813),Vector3(1.149,.684,.059),.071,INDIGO)
	for i in 7:
		var p := Vector3(-.446+i*.147,1.452,-2.78)
		block(p,Vector3(.059,.371,.018),GRAPHITE)
		block(p+Y*.114*sin(i*1.34),Vector3(.087,.053,.032),LENS)
	for i in 2:
		for j in 9:
			block(Vector3((j-4)*.084,.916,-2.418-i*.077),Vector3(.076,.022,.067),
				SEAL if j!=8 else ORANGE)
	release("DutyStations",benches,67.,false,unit.signal_paint)


func _seating() -> void:
	var seats := []
	for i in 4:
		for k in [9,10,12]:
			frame = pose(i*24+k)
			seats.append(frame)
			guard(Vector3(0,.251,2.338),Vector3(1.946,.487,.759))
			guard(Vector3(0,.926,2.714),Vector3(1.943,.966,.25))
	frame = Transform3D.IDENTITY
	lid(Vector3(0,.276,2.338),Vector3(1.97,.347,.791),.119,STEEL)
	lid(Vector3(0,.462,2.331),Vector3(1.938,.118,.741),.056,SILK)
	for i in 3:
		var p := Vector3((i-1)*.639,.955,2.704)
		lid(p,Vector3(.642,.976,.206),.109,INDIGO,AFT*Basis(X,.132))
	for t: float in SIDES:
		block(Vector3(.788*t,.107,2.34),Vector3(.093,.179,.729),GRAPHITE)
		block(Vector3(.932*t,.604,2.381),Vector3(.085,.244,.649),MICA)
		handle(Vector3(.93*t,.738,2.317),.447,.068,COPPER,UP*Basis(Z,QUARTER),.019)
	release("WindowSeats",seats,69.)


func _gardens() -> void:
	var beds := []
	for q in 4:
		var places := [2,3,4,5,7,8,13,14] if q == 0 else [2,5,13]
		for k: int in places:
			frame = pose(q*24+k)
			beds.append(frame)
			guard(Vector3(0,.397,2.628),Vector3(1.981,.794,.813))
	frame = Transform3D.IDENTITY
	lid(Vector3(0,.401,2.633),Vector3(1.896,.741,.743),.143,COAT)
	lid(Vector3(0,.672,2.633),Vector3(2.048,.309,.856),.11,STEEL)
	block(Vector3(0,.822,2.628),Vector3(1.849,.087,.659),RUBBER)
	for s: float in SIDES:
		var leg := Vector3(s*.942,1.591,2.661)
		sleeve(leg,Y,1.782,.029,STEEL)
		sleeve(leg+Y*.816,Y,.118,.041,COPPER)
	lid(Vector3(0,2.501,2.651),Vector3(2.113,.142,.224),.052,INK)
	block(Vector3(0,2.427,2.651),Vector3(1.882,.053,.146),LENS)
	release("IrrigationTrays",beds,59.)
	# Lightly folded leaf cells. Only a few triangles per lamina. The
	# folded underside has its own normal, so backlit foliage remains solid.
	for j in 7:
		var root := Vector3((j-3)*.245,.843,2.636+.103*sin(j*1.88))
		var amount := .651+.262*sin(j*2.131)
		var tip := root+Y*amount+X*.103*cos(3.571*j)
		rod(root,tip,.013,JADE,5)
		for k in 9:
			var base := root.lerp(tip,(k+1)*.098)
			var out := Basis(Y,k*2.417+j*1.113)
			var hue := LIME if (j+k)%3 else JADE
			var ridge := base+out.x*.164+Y*.166
			var end := base+out.x*.324+Y*(.146+.107*cos(k))
			for s: float in SIDES:
				var edge := ridge+out.z*s*.081-Y*.049
				_quad(base,edge,end,ridge,hue)
				_quad(base,ridge,end,edge,hue)
		if j%2:
			sleeve(tip,Y,.076,.047,ORANGE,7)
	# Share the drawing and cull small plants by individual tray.
	var cluster := release("CropLeaves",[],24.,false) as MeshInstance3D
	cluster.transform = beds[0]
	for i in range(1,beds.size()):
		var copy := MeshInstance3D.new()
		copy.mesh = cluster.mesh
		copy.material_override = unit.paint
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.visibility_range_end = cluster.visibility_range_end
		copy.visibility_range_end_margin = 2.
		copy.transform = beds[i]
		unit.add_child(copy)


func _specialties() -> void:
	# The same side of each avenue has a distinct landmark, clear of
	# the service watch's path along the opposite wall.
	for i in 4:
		frame = pose(i*24+17)
		guard(Vector3(0,.422,2.587),Vector3(2.103,.844,.912))
		lid(Vector3(0,.403,2.625),Vector3(1.948,.731,.781),.136,GRAPHITE)
		lid(Vector3(0,.822,2.587),Vector3(2.187,.139,.928),.071,MICA)
		lid(Vector3(0,.474,2.194),Vector3(1.731,.293,.117),.079,DYE[i],AFT)
		print_face(Vector3(0,.481,2.123),NAMES[i],.171,1.544,Assembly.PAPER,AFT,true)
		match i:
			0:_nursery()
			1:_tea()
			2:_telescope()
			3:_tools()
		for k in [15,20]:
			frame = pose(i*24+k)
			guard(Vector3(0,1.412,2.708),Vector3(2.117,2.824,.681))
			lid(Vector3(0,1.414,2.752),Vector3(2.199,2.831,.606),.201,INK,AFT)
			for j in 3:
				var p := Vector3((j-1)*.698,1.422,2.427)
				lid(p,Vector3(.672,2.568,.216),.11,MICA,AFT)
				lid(p-Z*.119+Y*.684,Vector3(.531,.445,.094),.076,DYE[i],AFT)
				grille(p-Z*.106-Y*.777,.453,.424,5,AFT)
				handle(p-Z*.137,.308,.085,ORANGE,AFT*Basis(Z,QUARTER),.02)
	release("PublicRooms",[],0.,true)


func _nursery() -> void:
	for i in 4:
		var start := Vector3((i-1.5)*.467,.946,2.539)
		sleeve(start,Y,.218,.141,COPPER,12)
		sleeve(start+Y*.554,Y,1.016,.119,ROBIN,12)
		sleeve(start+Y*1.116,Y,.142,.154,INK,12)
		for j in 4:
			sleeve(start+Y*(.204+j*.231),Y,.021,.132,LENS,12)
	hose([Vector3(-.701,2.081,2.531),Vector3(-.701,2.283,2.531),
		Vector3(.701,2.283,2.531),Vector3(.701,2.081,2.531)],.061,STEEL)
	guard(Vector3(0,1.529,2.519),Vector3(1.762,1.38,.39))


func _tea() -> void:
	for s: float in SIDES:
		var kettle := Vector3(s*.58,1.299,2.699)
		sleeve(kettle,Y,.827,.254,SEAL,16)
		sleeve(kettle,Y,.614,.267,SILVER,16)
		sleeve(kettle+Y*.287,Y,.127,.276,ORANGE,16)
		var tip := kettle-Z*.333+Y*.159
		rod(kettle+Y*.159,tip,.039,STEEL)
		sleeve(tip-Y*.058,Y,.131,.041,COPPER)
		block(tip+Y*.045,Vector3(.029,.077,.081),LENS)
		guard(kettle,Vector3(.568,.826,.546))
		for i in 3:
			var mug := Vector3(s*.182,.988+i*.102,2.268)
			sleeve(mug,Y,.166,.089,CERAMIC,12)
			hoop(mug+Y*.086,.063,.094,.019,COPPER,UP,12)


func _telescope() -> void:
	var p := Vector3(0.,1.486,2.49)
	sleeve(p-Y*.293,Y,.648,.106,STEEL)
	sleeve(p,Y,.154,.231,INK,16)
	sleeve(p+Y*.256,X,.798,.064,STEEL)
	for s: float in SIDES:
		var lens := p+Y*.26+X*s*.174
		sleeve(lens,Z,.719,.149,MICA,12)
		sleeve(lens+Z*.203,Z,.137,.157,ORANGE,12)
		sleeve(lens-Z*.388,Z,.191,.109,CARBON,12)
		sleeve(lens-Z*.484,Z,.043,.071,INDIGO,12)
	guard(p,Vector3(.788,1.073,.943))


func _tools() -> void:
	for i in 4:
		var p := Vector3((i-1.5)*.496,1.214,2.54)
		lid(p,Vector3(.447,.642,.628),.079,FACE,AFT)
		dial(p-Z*.348+Y*.101,.13,HONEY,i*.537-.874)
		block(p-Z*.348-Y*.129,Vector3(.322,.068,.074),GRAPHITE)
		block(p-Z*.398-Y*.129,Vector3(.176,.028,.031),LENS)
		handle(p+Y*.337,.269,.096,ORANGE,UP,.016)
	guard(Vector3(0,1.237,2.551),Vector3(1.941,.814,.686))


func _service_skirts() -> void:
	# Twelve visible service packs break up the long exterior silhouette.
	var placements := []
	for i in 12:
		var p := pose(i*8+3)
		placements.append(p)
		frame = p
		guard(Vector3(0,-.761,0),Vector3(2.292,.933,6.608))
		for s: float in SIDES:
			guard(Vector3(0,2.746,s*3.717),Vector3(2.313,4.237,.796))
	frame = Transform3D.IDENTITY
	lid(Vector3(0,-.697,0),Vector3(2.346,6.554,.735),.371,GRAPHITE,DOWN)
	for k in 3:
		lid(Vector3(0,-1.124,(k-1)*2.09),Vector3(2.145,1.984,.252),.189,FACE,DOWN)
		grille(Vector3(0,-1.251,(k-1)*2.09),1.683,1.49,8,DOWN)
	for s: float in SIDES:
		var b := Basis.IDENTITY if s>0. else AFT
		lid(Vector3(0,2.724,s*3.601),Vector3(2.347,4.282,.486),.254,MICA,b)
		lid(Vector3(0,2.702,s*3.871),Vector3(2.063,4.015,.224),.196,GRAPHITE,b)
		for t: float in SIDES:
			var p := Vector3(t*.54,2.814,s*4.014)
			sleeve(p,Y,3.426,.277,STEEL,12)
			sleeve(p,Y,2.847,.298,COAT,12)
			for a: float in SIDES:
				sleeve(p+Y*a*.942,Y,.189,.31,COPPER,12)
			sleeve(p+Y*1.734,Y,.127,.161,LENS)
	release("RimCoolers",placements)


func _guidance() -> void:
	for q in 4:
		for k in [0,8,16]:
			frame = pose(q*24+k)
			for s: float in SIDES:
				var b := AFT if s>0. else Basis.IDENTITY
				var p := Vector3(0.,1.956,s*2.986)
				if k != 8:
					lid(p,Vector3(1.976,.638,.174),.113,INK,b)
					var title: String = LETTERS[q]+"  /  HUB"
					if k == 16:title = "HUB "+LETTERS[(q+1)%4]+"  /  20 m"
					print_face(p-Z*s*.102,title,.208,1.661,Assembly.PAPER,b,true)
				for j in 4:
					var point := Vector3(s*1.255,.033,(j-1.5)*.657)
					block(point,Vector3(.063,.026,.298),DYE[q])
		for k in [3,11,19]:
			frame = pose(q*24+k)
			for s: float in SIDES:
				var b := Basis.IDENTITY if s>0. else AFT
				var p := Vector3(0,1.202,s*4.372)
				lid(p,Vector3(1.987,.711,.219),.107,DYE[q],b)
				print_face(p+Z*s*.127,LETTERS[q]+" "+str(k),.416,1.521,Assembly.PAPER,b,true)
	release("RingWayfinding")
