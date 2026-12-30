extends "res://scripts/frontier/industry/machining.gd"
## The fixed drawing is in the field model's space. Each rotating or
## translating drawing hangs directly on its GLB pivot, so no additional
## animation clock, process loop or polling is required.
const Plant:=preload("res://scripts/structures/plant.gd")
const Fluids:=preload("res://scripts/frontier/industry/process_hardware.gd")
const Links:=preload("res://scripts/frontier/industry/press_links.gd")
const DRIVES:={"press":"Platen","digger":"CutterWheel","smelter":"SmelterRotor","assembler":"AssemblerScanner"}
var _fluids:=Fluids.new()


func configure(rig:Node3D,kind:String,level:int)->void:
	if kind in DRIVES and rig is Plant:
		fit(rig,kind,level)
		var axis:String=DRIVES[kind]
		fit(rig.hinge[axis],axis,level,"DriveTools",23.)
		if kind=="press":_linkage(rig.hinge.Platen,level)
	elif kind in ["tank","fission"]:
		fit(rig,kind,level)
	elif kind in Fluids.TYPES:
		_fluids.fit(rig,kind,level)


func _draw(key:String)->void:
	match key:
		"press":
			_hydraulics()
			finer()
			_press()
		"Platen":_clamps()
		"CrownBar":_bar(false)
		"ShoeBar":_bar(true)
		"digger":
			_dust_trap()
			finer()
			_miner()
		"CutterWheel":_coupling()
		"smelter":
			_condenser()
			finer()
			_furnace()
		"SmelterRotor":_indexer()
		"assembler":
			_traverse()
			finer()
			_magazine()
		"AssemblerScanner":_inspection()
		"fission":_rejection()
		"tank":
			_regulator()
			finer()
			_reservoir()


func _linkage(platen:Node3D,level:int)->void:
	var links:=platen.get_node_or_null(^"PressLinks") as Links
	if level<2:
		if links:
			links.set_notify_transform(false)
			links.hide()
		return
	if not links:
		links=Links.new()
		links.name="PressLinks"
		platen.add_child(links)
	var bars:Array[Node3D]=[]
	for side:String in ["Left","Right"]:
		for key:String in ["CrownBar","ShoeBar"]:
			fit(links,key,level,side+key,23.)
			bars.append(links.get_node(NodePath(side+key)) as Node3D)
	links.mount(platen,bars)


func _bar(front:bool)->void:
	var mid:=Vector3.RIGHT*(Links.LENGTH*.5)
	var knee:=mid*2.
	put("panel","dark",mid,Vector3(.54,.108,.043))
	put("panel","amber" if front else "shell",mid,Vector3(.427,.084,.054))
	for pin:Vector3 in [Vector3.ZERO,knee]:
		rod(pin+Vector3.BACK*.027,pin+Vector3.FORWARD*.028,.133,"alloy")
		if front or pin==Vector3.ZERO:
			rod(pin+Vector3.FORWARD*.027,pin+Vector3.FORWARD*.036,.092,"dark")
	if front:
		# One axle spans both leaves. The rear leaf carries no second cap.
		rod(knee+Vector3.BACK*.096,knee+Vector3.FORWARD*.04,.072,"copper")
	finer(.024)
	put("panel","dark",mid+Vector3.FORWARD*.028,Vector3(.266,.036,.009))
	for pin:Vector3 in [Vector3.ZERO,knee]:
		if not front and pin==knee:continue
		bolt(pin+Vector3.FORWARD*.036,Vector3.FORWARD,.063)
		for signum:float in SIDES:
			var point:=pin.lerp(mid,.387)+Vector3(0,signum*.022,-.027)
			bolt(point,Vector3.FORWARD,.017,"dark")


func _hydraulics()->void:
	# Crown clevises seat under the headstock, below its live strip.
	for side:float in SIDES:
		var pin:=Vector3(side*Links.TRACK,Links.CROWN_Y,-1.264+Links.REAR_Z)
		put("panel","dark",pin+Vector3(0,.053,.111),Vector3(.174,.21,.161))
		rod(pin+Vector3.BACK*.062,pin,.097,"copper")
	# Return cylinders on the two louvred jackets. Paired downcomers and
	# bolted yokes follow each rear corner, outside the terminal and vents.
	for side:float in SIDES:
		var x:=2.043*side
		var head:=Vector3(x,4.104,.629)
		rod(head+Vector3.FORWARD*.747,head+Vector3.BACK*.747,.336,"cold")
		for k:float in SIDES:
			var axis:=Vector3.BACK*k
			var band:=head+axis*.472
			put("panel","dark",band+Vector3.DOWN*.163,Vector3(.431,.193,.183))
			rod(band-axis*.071,band+axis*.071,.38,"alloy")
			rod(head+axis*.718,head+axis*.803,.348,"shell")
			rod(head+axis*.797,head+axis*.862,.212,"dark")
		pipe([head+Vector3.FORWARD*.834,Vector3(x,4.104,-.351),Vector3(x,3.844,-.351)],.12,"copper")
		pipe([head+Vector3.BACK*.821,Vector3(x,4.104,1.853),Vector3(x,1.297,1.853),Vector3(x,1.297,1.46)],.126,"copper",.218)
		var inner:=x-side*.195
		pipe([Vector3(inner,3.438,1.536),Vector3(inner,3.438,1.853),Vector3(inner,1.104,1.853),Vector3(inner,1.104,1.47)],.104,"alloy")
		for y:float in [1.458,2.787,3.244]:
			var p:=Vector3(x-side*.091,y,1.852)
			put("panel","dark",p+Vector3.FORWARD*.125,Vector3(.51,.18,.329))
			put("panel","shell",p+Vector3.BACK*.078,Vector3(.482,.133,.068))
			put("box","amber",p+Vector3.BACK*.116,Vector3(.112,.133,.018))
		# A folded rain lip and narrow return protect the tall heat exchanger.
		var lip:=Vector3(side*1.046,2.654,1.953)
		put("panel","shell",lip,Vector3(1.143,.114,.235))
		put("box","dark",lip+Vector3(0,-.063,.042),Vector3(1.022,.047,.113))
		put("panel","alloy",Vector3(side*1.576,1.871,1.945),Vector3(.092,1.482,.154))
		# Captive test socket above the line supports.
		var p:=Vector3(x,3.692,1.855)
		put("tube","dark",p,Vector3(.188,.299,.188))
		put("tube","amber",p,Vector3(.194,.164,.194))
	finer(.038)
	for side:float in SIDES:
		var x:=side*2.043
		for y:float in [1.458,2.787,3.244]:
			for k:float in SIDES:bolt(Vector3(x-side*.091+k*.187,y,1.961),Vector3.BACK,.059,"dark")
		for i in 6:
			var p:=Vector3(x,4.104,.289+i*.136)
			rod(p-Vector3.BACK*.017,p+Vector3.BACK*.017,.363,"alloy")
		for y:float in [1.348,2.337]:
			var p:=Vector3(x,y,1.853)
			put("tube","alloy",p,Vector3(.168,.148,.168))
			put("tube","dark",p,Vector3(.171,.061,.171))


func _clamps()->void:
	for side:float in SIDES:
		var p:=Vector3(side*Links.TRACK,Links.SHOE_Y,-.452)
		rod(p+Vector3.FORWARD*.077,Vector3(p.x,p.y,Links.FRONT_Z),.091,"copper")
		put("panel","dark",p,Vector3(.282,.263,.102))
		put("panel","amber",p+Vector3.FORWARD*.064,Vector3(.212,.142,.047))
		for k:float in SIDES:bolt(p+Vector3(k*.081,0,-.081),Vector3.FORWARD,.047)


# The separator bowl stands clear of the cutter, the two discharge gates,
# the rearmost beacon and the product stencil on the port-side cabinet.
func _dust_trap()->void:
	var base:=Vector3(-2.015,0,1.807)
	put("panel","dark",base+Vector3(.195,2.572,-.19),Vector3(.821,.17,.733))
	put("tube","alloy",base+Vector3.UP*2.716,Vector3(.29,.292,.29))
	put("tube","dark",base+Vector3.UP*2.865,Vector3(.45,.161,.45))
	put("tube","shell",base+Vector3.UP*3.27,Vector3(.56,.751,.56))
	put("tube","cold",base+Vector3.UP*3.715,Vector3(.577,.177,.577))
	put("tube","dark",base+Vector3.UP*3.839,Vector3(.378,.121,.378))
	for h:float in [2.947,3.524,3.637]:
		put("tube","amber" if h>3.6 else "alloy",base+Vector3.UP*h,Vector3(.591,.077,.591))
	pipe([base+Vector3.UP*3.844,base+Vector3.UP*4.038,Vector3(-2.015,4.038,.857),Vector3(-1.841,3.859,.857)],.139,"alloy",.187)
	pipe([Vector3(-1.824,3.231,1.861),Vector3(-1.487,3.231,1.861),Vector3(-1.487,3.231,1.265)],.188,"copper")
	pipe([base+Vector3.UP*2.713,Vector3(-2.308,2.713,1.807),Vector3(-2.308,2.149,1.807),Vector3(-1.721,2.149,1.807)],.094,"dark")
	# Transverse bridge under the hopper lip, backing onto the discharge
	# bays. Leave the space between the cheeks clear for loaded carriers.
	for side:float in SIDES:
		var p:=Vector3(side*1.702,1.532,2.128)
		put("panel","alloy",p,Vector3(.186,1.515,.174))
		put("panel","dark",p+Vector3.BACK*.085,Vector3(.135,1.024,.098))
		rod(p+Vector3(0,-.342,.151),p+Vector3(0,.342,.151),.069,"copper")
		for k:float in SIDES:
			put("panel","shell",p+Vector3(0,k*.346,.163),Vector3(.209,.156,.105))
	finer(.038)
	for i in 6:
		var rot:=Basis(Vector3.UP,i*PI/3.)
		var seat:=base+rot.z*.281
		rod(seat+Vector3.UP*2.893,seat+Vector3.UP*3.593,.029,"alloy")
		for h:float in [2.947,3.524]:
			var tab:=seat+Vector3.UP*h
			put("box","dark",tab,Vector3(.088,.11,.077),rot)
			bolt(tab+rot.z*.037,rot.z,.045)
	for i in 7:
		put("tube","copper" if i==1 else "alloy",base+Vector3.UP*(3.058+i*.052),Vector3(.57,.016,.57))


func _coupling()->void:
	# The hub keys rotate with the bucket wheel. Keep its scoop tips,
	# ground clearance and the axis of the existing boss unmodified.
	for i in 8:
		var rot:=Basis(Vector3.BACK,i*TAU/8.)
		var p:=rot.x*.413+Vector3.FORWARD*.174
		put("panel","amber" if i==0 else "alloy",p,Vector3(.15,.072,.043),rot)
		bolt(p+Vector3.FORWARD*.021,Vector3.FORWARD,.044,"dark")
	ring(Vector3.FORWARD*.242,Vector3.FORWARD,.152,.04,"copper")


# The water jacket wraps the right-hand cooler. The sight path above
# the hearth and the illuminated heat strip remain fully exposed.
func _condenser()->void:
	var p:=Vector3(1.826,3.395,-1.293)
	put("panel","dark",p+Vector3.BACK*.289,Vector3(.595,1.097,.329))
	put("tube","alloy",p,Vector3(.468,.94,.468))
	for k:float in SIDES:
		var cap:=p+Vector3.UP*k*.483
		put("tube","dark",cap,Vector3(.525,.116,.525))
		put("tube","copper",cap+Vector3.UP*k*.083,Vector3(.324,.092,.324))
		var nozzle:=cap+Vector3.UP*k*.09
		var y:=4.163 if k>0. else 2.788
		pipe([nozzle,Vector3(p.x,y,p.z),Vector3(p.x,y,-.517),Vector3(p.x,3.752,-.517)],.129,"copper")
		var cheek:=Vector3(-.136+k*.48,1.61,-1.781)
		put("panel","dark",cheek,Vector3(.152,.891,.224))
		put("panel","alloy",cheek+Vector3.FORWARD*.122,Vector3(.111,.66,.079))
		for s:float in SIDES:
			var jaw:=cheek+Vector3(0,s*.274,-.131)
			put("panel","amber",jaw,Vector3(.183,.143,.136))
			bolt(jaw+Vector3.FORWARD*.067,Vector3.FORWARD,.088)
	finer(.038)
	for i in 9:
		put("tube","cold",p+Vector3.UP*((i-4)*.098),Vector3(.521,.041,.521))
	for k:float in SIDES:
		rod(p+Vector3(k*.194,-.46,-.177),p+Vector3(k*.194,.46,-.177),.042,"shell")


func _indexer()->void:
	# Alternate with the existing feed pockets. The raised bell runs
	# inside radius .558, the inner faces of the dogs sit at .713.
	for i in 6:
		var rot:=Basis(Vector3.UP,(i+.5)*PI/3.)
		var p:=rot.z*.835+Vector3.UP*.221
		put("panel","alloy",p,Vector3(.138,.138,.241),rot)
		put("box","amber" if i==0 else "cold",p+rot.z*.129,Vector3(.098,.112,.039),rot)
		bolt(p+Vector3.UP*.069,Vector3.UP,.074,"dark")


func _traverse()->void:
	# Wiring tray across the rear member. The scanner and its close-up
	# detail sweep 2.02 m along the front guide, clear of this cable run.
	for side:float in SIDES:
		var p:=Vector3(side*1.722,4.031,.501)
		put("panel","dark",p,Vector3(.423,.345,.396))
		put("panel","shell",p+Vector3.UP*.143,Vector3(.492,.179,.445))
		rod(p+Vector3.RIGHT*side*.169,p+Vector3.RIGHT*side*.336,.306,"cold")
		rod(p+Vector3.RIGHT*side*.327,p+Vector3.RIGHT*side*.368,.228,"amber")
	put("panel","dark",Vector3(0,3.946,.491),Vector3(3.223,.279,.31))
	for z:float in [.309,.664]:
		rod(Vector3(-1.63,4.038,z),Vector3(1.63,4.038,z),.084,"copper")
		rod(Vector3(-1.63,3.886,z),Vector3(1.63,3.886,z),.064,"alloy")
	for i in 7:
		var p:=Vector3((i-3)*.433,3.979,.491)
		put("panel","alloy",p,Vector3(.094,.286,.468))
		put("box","amber",p+Vector3.UP*.127,Vector3(.1,.031,.188))
	finer(.039)
	for i in 16:
		var p:=Vector3((i-7.5)*.185,4.105,.489)
		put("box","rubber",p,Vector3(.105,.071,.198))
		put("box","cold",p+Vector3.UP*.035,Vector3(.091,.024,.162))


func _inspection()->void:
	for side:float in SIDES:
		var p:=Vector3(side*.285,.041,-.181)
		put("panel","dark",p,Vector3(.094,.49,.176))
		for i in 5:
			put("box","alloy",p+Vector3(side*.033,(i-2)*.077,0),Vector3(.113,.032,.198))
		pipe([p+Vector3.UP*.165,Vector3(side*.286,.501,-.18),Vector3(side*.119,.55,-.082),Vector3(side*.119,.416,0)],.047,"copper",.073)
		bolt(p+Vector3.FORWARD*.092,Vector3.FORWARD,.058,"shell")
	ring(Vector3(0,.028,-.321),Vector3.FORWARD,.176,.026,"alloy")


# Two paired headers over each exchanger bank. Equipment tags on the
# brow, the central power strips and radiator root hinges retain clearance.
func _rejection()->void:
	for end:float in SIDES:
		for side:float in SIDES:
			var x:=side*1.249
			var p:=Vector3(x,3.848,end*2.343)
			put("panel","dark",p+Vector3.DOWN*.142,Vector3(.543,.274,.47))
			rod(p-Vector3.BACK*.249,p+Vector3.BACK*.249,.408,"cold")
			var face:=Vector3.BACK*end
			rod(p+face*.216,p+face*.347,.434,"alloy")
			rod(p+face*.327,p+face*.376,.331,"amber")
			rod(p+face*.37,p+face*.411,.241,"dark")
			# Guarded insulated downpipe outboard of the U-shaped returns.
			var trunk:=Vector3(side*1.879,3.848,end*2.604)
			pipe([p+face*.195,trunk,trunk-Vector3.UP*1.955,Vector3(side*1.501,1.899,end*2.279)],.145,"shell",.232)
			for y:float in [2.163,2.821,3.492]:
				var clamp:=Vector3(side*1.841,y,end*2.587)
				put("panel","dark",clamp-Vector3(side*.111,0,end*.141),Vector3(.417,.137,.386))
				put("tube","alloy",clamp+Vector3(.038*side,0,.017*end),Vector3(.207,.135,.207))
			# A crease of exposed metal follows the louvre angle.
			for i in 12:
				put("box","alloy",Vector3(side*.891,2.695+(i-5.5)*.118,end*2.646),
					Vector3(.856,.027,.064),Basis(Vector3.RIGHT,.26*end))
	finer(.034)
	for end:float in SIDES:
		for side:float in SIDES:
			_landing_leg(side,end)
			var p:=Vector3(side*1.249,3.848,end*2.722)
			for i in 6:
				var angle:=i*PI/3.
				bolt(p+Vector3(cos(angle),sin(angle),0)*.14,Vector3.BACK*end,.044)
			for i in 5:
				put("tube","copper",Vector3(side*1.879,3.112+i*.051,end*2.604),Vector3(.166,.022,.166))


func _landing_leg(side:float,end:float)->void:
	# Hydraulic return alongside the black feed on the F40 LandingFrame.
	# Keep the stamped upper shield and the existing hinge bolts visible.
	var pin:=Vector3(side*3.483,.409,end*3.428)
	var root:=Vector3(side*1.763,1.569,end*1.884)
	var axis:=pin.direction_to(root)
	var up:=Vector3.UP.slide(axis).normalized()
	var lateral:=axis.cross(up)
	var line:=up*.331+lateral*.143
	pipe([pin+lateral*.131,pin.lerp(root,.113)+line,
		pin.lerp(root,.839)+line,root+lateral*.143+up*.108],.052,"alloy",.106)
	for t:float in [.228,.414,.812]:
		var p:=pin.lerp(root,t)+line
		rod(p-up*.284,p,.071,"dark")
		rod(p-axis*.061,p+axis*.061,.105,"shell")
		rod(p-axis*.023,p+axis*.023,.112,"copper")
	# The four smaller shapes under the chassis are spent descent bells.
	# Fin the throat and roll the lip so it reads as an open nozzle. Both
	# the exhaust bore and the clearance to grade remain unobstructed.
	var lip:=Vector3(1.158*side,.423,1.211*end)
	ring(lip+Vector3.UP*.05,Vector3.UP,.411,.037,"copper",20)
	for i in 8:
		var rot:=Basis(Vector3.UP,i*PI/4.)
		var p:=lip+Vector3.UP*.266+rot.z*.332
		put("box","alloy",p,Vector3(.043,.328,.044),rot*Basis(Vector3.RIGHT,-.375))


func _regulator()->void:
	# One recessed regulator and two return legs over the upper tank dome.
	var top:=Vector3(0,4.009,0)
	put("tube","dark",top,Vector3(.826,.16,.826))
	put("tube","alloy",top+Vector3.UP*.092,Vector3(.693,.094,.693))
	put("tube","cold",top+Vector3.UP*.166,Vector3(.438,.112,.438))
	for side:float in SIDES:
		var p:=Vector3(-1.301,4.087,side*.343)
		pipe([Vector3(0,4.087,side*.237),p,p-Vector3.UP*1.21,Vector3(-1.058,2.877,side*.343)],.11,"copper",.184)
		for y:float in [3.012,3.47]:
			put("panel","dark",Vector3(-1.237,y,side*.343),Vector3(.355,.115,.166))
	finer(.039)
	for i in 8:
		var p:=top+Basis(Vector3.UP,i*PI/4.).z*.288
		bolt(p+Vector3.UP*.137,Vector3.UP,.077,"dark")


func _press()->void:
	# A pair of hard lines enters the free strip above the rear grille.
	# Couplings seat on the slate door at z = 1.9305 m.
	for side:float in [-1.,1.]:
		var x:=side*.176
		var metal:="copper" if side<0. else "alloy"
		for end:float in [-1.,1.]:
			var seat:=Vector3(x,2.123+end*.335,1.922)
			rod(seat,seat+Vector3.BACK*.044,.173,"dark")
			rod(seat+Vector3.BACK*.044,seat+Vector3.BACK*.117,.102,"alloy")
			var y:=seat.y-.069*end
			put("tube","dark",Vector3(x,y,2.005),Vector3(.087,.056,.087))
		rod(Vector3(x,1.788,2.005),Vector3(x,2.458,2.005),.065,metal)
		put("box","dark",Vector3(x,2.12,1.978),Vector3(.118,.084,.105))
		put("box","shell",Vector3(x,2.12,2.036),Vector3(.17,.076,.036))
		for screw:float in [-.059,.059]:
			rod(Vector3(x+screw,2.12,2.052),Vector3(x+screw,2.12,2.065),.028,"alloy")
		# High-contrast hazard plates on the two sides of the headstock.
		put("box","dark",Vector3(side*.657,3.20,-1.87),Vector3(.55,.204,.013))
		for i in 4:
			var centre:=Vector3(side*(.479+i*.119),3.20,-1.881)
			put("box","amber",centre,Vector3(.065,.162,.014),Basis(Vector3.BACK,side*.48))
	put("tube","amber",Vector3(-.176,1.984,2.005),Vector3(.096,.074,.096))


func _miner()->void:
	# Return accumulator on the high service cabinet. Keep the warning
	# beacon, hose bundle and both moving cutters clear.
	var p:=Vector3(-1.432,4.354,-.064)
	rod(p+Vector3.FORWARD*.437,p+Vector3.BACK*.437,.285,"dark")
	for side:float in [-1.,1.]:
		var axis:=Vector3.BACK*side
		var at:=p+axis*.284
		put("box","alloy",at+Vector3.DOWN*.119,Vector3(.41,.134,.112))
		rod(at-axis*.031,at+axis*.031,.304,"amber")
		rod(p+axis*.432,p+axis*.48,.249,"alloy")
		rod(p+axis*.477,p+axis*.54,.114,"copper")
		rod(p+axis*.523,p+axis*.523+Vector3.DOWN*.194,.077,"copper")
		for screw:float in [-.163,.163]:
			var foot:=at+Vector3(screw,-.051,0)
			rod(foot,foot+Vector3.UP*.024,.049,"dark")


func _furnace()->void:
	# Retention dogs register with the eight induction jacket ribs.
	# The charge rotor and moving bell run inside this fixed flange.
	for i in 8:
		var rot:=Basis(Vector3.UP,PI/8.+i*PI/4.)
		var point:=Vector3(-.136,4.285,0)+rot.z*1.196
		put("box","dark",point,Vector3(.185,.231,.074),rot)
		put("box","alloy",point-rot.z*.032+Vector3.UP*.097,Vector3(.17,.049,.206),rot)
		var stud:=point+rot.z*.048
		rod(stud+Vector3.DOWN*.142,stud+Vector3.UP*.14,.074,"copper")
		for side:float in [-1.,1.]:
			var end:=stud+Vector3.UP*side*.119
			rod(end-Vector3.UP*.022,end+Vector3.UP*.022,.11,"alloy")


func _magazine()->void:
	# Finned drive between the tool magazine coolant hoses.
	var p:=Vector3(0,2.83,1.374)
	put("box","dark",p+Vector3.DOWN*.186,Vector3(.755,.079,.569))
	put("box","cold",p,Vector3(.489,.354,.382))
	for i in 7:
		var x:=(i-3)*.071
		put("box","alloy",p+Vector3.RIGHT*x,Vector3(.025,.446,.477))
	for side:float in [-1.,1.]:
		var axis:=Vector3.RIGHT*side
		rod(p+axis*.234,p+axis*.304,.31,"dark")
		rod(p+axis*.299,p+axis*.392,.128,"copper")
		var elbow:=p+axis*.374
		rod(elbow,elbow+Vector3.DOWN*.174,.084,"copper")
		put("tube","amber",elbow+Vector3.DOWN*.139,Vector3(.12,.072,.12))


func _reservoir()->void:
	# Tie the two central hoops with tension rods, leaving the ladder
	# and the operator's console clear.
	for i in 6:
		var rot:=Basis(Vector3.UP,i*TAU/6.)
		var axis:=rot.z*1.312
		for height:float in [1.37,2.947]:
			var p:=axis+Vector3.UP*height
			put("box","dark",p,Vector3(.207,.139,.125),rot)
			put("tube","alloy",p,Vector3(.131,.188,.131))
			for side:float in [-1.,1.]:
				var pin:=p+rot.x*side*.078
				rod(pin+rot.z*.057,pin+rot.z*.084,.041,"alloy")
		rod(axis+Vector3.UP*1.245,axis+Vector3.UP*3.07,.061,"alloy")
		put("tube","copper",axis+Vector3.UP*2.135,Vector3(.105,.223,.105))
