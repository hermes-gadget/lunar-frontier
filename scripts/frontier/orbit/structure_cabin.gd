extends "res://scripts/frontier/orbit/structure_pressure.gd"
## A berth, CO2 scrubber and two deliberately different controls are
## tucked under the windows, leaving the crossed zero-g lanes unobstructed.
const Oriole := preload("res://scripts/frontier/orbit/oriole.gd")
const BUILD := Vector3(2.32,-.52,-3.1)
const RETURN := Vector3(-2.32,-.52,-3.1)


func core() -> void:
	pressure_room()
	_console(BUILD,LEFT,false)
	_console(RETURN,RIGHT,true)
	frame = Transform3D(RIGHT,Vector3(-WALL,-.702,3.019))
	_berth()
	frame = Transform3D(LEFT,Vector3(WALL,-.702,3.019))
	_reserve()
	release("Shelter",[],39.)
	_roof()
	_folds()


func _console(position: Vector3, orientation: Basis, recovery: bool) -> void:
	frame = Transform3D(orientation,position)
	var color := ORANGE if recovery else ROBIN
	guard(Vector3(0,-.095,-.142),Vector3(2.064,1.332,.728))
	# Fold-out key shelf. Four large tactile switches sit just below
	# eye height. An orange safety cover protects the independent return.
	lid(-Z*.32,Vector3(2.214,1.542,.417),.177,SEAL)
	lid(-Z*.148,Vector3(2.071,1.301,.352),.15,COAT)
	lid(-Z*.007,Vector3(1.786,1.091,.162),.104,GRAPHITE)
	lid(Z*.074+Y*.097,Vector3(1.634,.811,.052),.077,CARBON)
	lid(Z*.11-Y*.458,Vector3(1.689,.389,.173),.069,STEEL,UP)
	block(Z*.32-Y*.458,Vector3(1.621,.078,.046),color)
	for s: float in SIDES:
		block(Vector3(s*.941,.093,.03),Vector3(.066,.78,.048),color)
		handle(Vector3(s*1.001,-.018,.01),.73,.194,color,Basis(Z,PI*.5))
		dial(Vector3(s*.631,-.113,.117),.124,ORANGE if recovery else LENS,s*.86)
		for tile in 3:
			var p := Vector3(s*(.471+.121*tile),-.358,.201)
			lid(p,Vector3(.097,.117,.059),.023,color if tile==0 else SEAL,UP)
			block(p+Y*.03,Vector3(.042,.009,.061),SILVER)
		for i in 4:
			block(Vector3(s*(.469+i*.087),.106,.119),Vector3(.055,.044,.018),color if i==3 else FACE)
	print_face(Vector3(0,.329,.117),"RETURN" if recovery else "BUILD",.236,1.218,
		Assembly.PAPER,Basis.IDENTITY,true)
	if recovery:
		_rescue_release()
	else:
		_crane_release()
	lid(Vector3(0,-.651,.018),Vector3(1.414,.133,.077),.032,COAT)
	var stamp := "EMERGENCY  /  CREW" if recovery else "STATION  /  ASSEMBLY"
	print_face(Vector3(0,-.651,.068),stamp,.079,1.264,Assembly.INK)
	release("LifeboatControl" if recovery else "ConstructionControl",[],38.,true,
		unit.alert_paint if recovery else unit.signal_paint)


func _rescue_release() -> void:
	# Escape capsule silhouette and independently guarded pull.
	var p := Vector3(0,-.046,.119)
	_quad(p+Vector3(-.169,-.094,0),p+Vector3(.169,-.094,0),
		p+Vector3(.077,.151,0),p+Vector3(-.077,.151,0),LENS)
	block(p-Y*.131,Vector3(.355,.039,.021),ORANGE)
	block(p+Y*.039+Z*.005,Vector3(.136,.044,.018),CARBON)
	for s: float in SIDES:
		for i in 2:
			var q := p+X*s*(.24+.116*i)
			for t: float in SIDES:
				block(q+Y*t*.043,Vector3(.035,.112,.018),LENS,Basis(Z,-s*t*.61))
		block(Vector3(s*.266,-.311,.122),Vector3(.058,.14,.265),ORANGE)
	handle(Vector3(0,-.318,.129),.484,.16,ORANGE,Basis.IDENTITY,.041)
	chevrons(Vector3(0,-.449,.346),.531,5,CARBON)


func _crane_release() -> void:
	# A projected orthographic truss with its vacant attachment outlined.
	for i in 4:
		var p := Vector3((i-1.5)*.184,-.055,.113)
		if i<3:lid(p,Vector3(.149,.129,.034),.028,LAGOON)
		surround(p+Z*.016,.113,.094,.014,.022,.019,LENS)
		if i < 3:block(p+X*.09,Vector3(.048,.041,.023),STEEL)
	for s: float in SIDES:
		block(Vector3(-.092,s*.145-.054,.122),Vector3(.092,.101,.025),ROBIN)
		block(Vector3(s*.19,-.346,.175),Vector3(.25,.078,.172),SEAL)
		block(Vector3(s*.19,-.301,.175),Vector3(.167,.031,.139),LENS)


func _berth(number := 1) -> void:
	guard(Vector3(0,-.035,.385),Vector3(2.223,1.311,.807))
	lid(Z*.116,Vector3(2.271,1.324,.325),.14,COAT)
	lid(Z*.247,Vector3(2.131,1.157,.257),.131,SEAL)
	lid(Z*.385,Vector3(2.031,.829,.172),.137,SILK)
	lid(Z*.483-X*.733,Vector3(.458,.674,.165),.149,CERAMIC)
	# The sleeper is retained against a wall cushion, with two quick
	# releases and a rolled privacy screen under the sill.
	for j in 7:
		var p := Vector3((j-3)*.204+.23,0,.499)
		lid(p,Vector3(.216,.758,.117),.067,INDIGO if j%2 else SILK)
	for s: float in SIDES:
		var anchor := Vector3(.199+s*.456,0,.582)
		block(anchor,Vector3(.084,.859,.051),CARBON)
		lid(anchor+Z*.031,Vector3(.148,.112,.076),.019,STEEL)
		block(anchor+Z*.076,Vector3(.094,.043,.031),ORANGE)
		sleeve(Vector3(0,s*.568,.552),X,2.141,.062,STEEL)
		handle(Vector3(s*1.028,-.013,.351),.786,.316,TAPE,Basis(Z,PI*.5))
		for t: float in SIDES:
			block(Vector3(t*1.008,s*.567,.379),Vector3(.131,.169,.494),SEAL)
	sleeve(Vector3(0,.57,.551),X,1.848,.103,SILK,16)
	sleeve(Vector3(0,-.568,.551),X,1.712,.089,COAT,16)
	print_face(Vector3(0,-.566,.651),"REST  /  %02d"%number,.091,1.014,Assembly.INK)


func _reserve() -> void:
	guard(Vector3(0,-.02,.341),Vector3(2.19,1.38,.716))
	lid(Z*.074,Vector3(2.237,1.394,.252),.132,INK)
	lid(Z*.233,Vector3(2.13,1.286,.172),.117,COAT)
	for i in 3:
		var p := Vector3((i-1)*.379-.399,-.036,.484)
		var hue := ROBIN if i != 2 else ORANGE
		sleeve(p,Y,.776,.183,STEEL,12)
		sleeve(p,Y,.537,.189,CERAMIC,12)
		sleeve(p+Y*.127,Y,.12,.192,hue,12)
		for s: float in SIDES:
			var neck := p+Y*s*.422
			sleeve(neck,Y,.106,.146,SEAL,12)
			sleeve(neck+Y*s*.079,Y,.071,.073,COPPER,8)
		hose([p-Y*.53,p-Y*.577,p-Y*.591-Z*.102,p-Y*.591-Z*.241],.033,STEEL)
	sleeve(Vector3(-.345,.492,.482),X,1.217,.043,BRASS)
	for s: float in SIDES:
		var p := Vector3(.621,s*.167-.059,.375)
		lid(p,Vector3(.635,.312,.152),.037,GRAPHITE)
		dial(p+Z*.097-X*.134,.103,ORANGE,s*.731)
		for j in 3:
			block(p+X*.126+Z*.112+Y*(j-1)*.055,Vector3(.151,.026,.041),ROBIN if j==2 else LENS)
		handle(Vector3(s*1.013,0,.33),.869,.301,TAPE,Basis(Z,PI*.5))
	lid(Vector3(.608,.409,.368),Vector3(.684,.242,.121),.073,CARBON)
	print_face(Vector3(.608,.413,.438),"AIR",.141,.509)


func _roof() -> void:
	# The service throat aligns with the lifeboat's heat-shield hatch.
	sleeve(Y*2.46,Y,.163,1.02,GRAPHITE,24)
	sleeve(Y*2.356,Y,.201,.893,COAT,24)
	hoop(Y*2.258,.728,.827,.104,ORANGE,DOWN,24)
	lid(Y*2.211,Vector3(1.059,.831,.112),.145,SEAL,DOWN)
	print_face(Y*2.149,"RETURN",.193,.944,Assembly.PAPER,DOWN,true)
	for s: float in SIDES:
		handle(Y*2.205+Z*s*.542,.62,.104,ORANGE,DOWN)
	sleeve(Y*3.041,Y,.459,1.694,CARBON,24)
	sleeve(Y*3.185,Y,.164,1.823,SILVER,24)
	sleeve(Y*3.273,Y,.072,1.724,COPPER,24)
	for i in 8:
		var b := Basis(Y,i*PI*.25)
		var p := Y*3.124+b.x*1.782
		block(p,Vector3(.376,.314,.341),SEAL,b)
		block(p+Y*.145,Vector3(.389,.079,.247),ORANGE,b)
		sleeve(p+b.x*.198,b.x,.083,.091,STEEL,8)
	release("ReturnCradle")
	pillar(Y*3.115,Y,.437,1.847)
	var capsule: Node3D = Oriole.emergency(unit.tier)
	capsule.name = "ReturnCapsule"
	capsule.position = Y*3.3
	unit.add_child(capsule)
	if unit.body:
		var shell := Solid.fixed(capsule,"Shield")
		var points := PackedVector3Array()
		for section: Vector2 in [Vector2(1.96,0),Vector2(2.02,.56),Vector2(1.935,1.),
				Vector2(1.68,1.5),Vector2(1.3,2.3),Vector2(.745,2.59)]:
			for i in 16:points.append(Basis(Y,i*TAU/16.)*X*section.x+Y*section.y)
		var shield := ConvexPolygonShape3D.new()
		shield.points = points
		Solid.piece(shell,Vector3.ZERO,shield)


func _folds() -> void:
	# Two short starter arrays sit on outboard booms. The span ends
	# inside the 12 m cell and stays well above the lateral vestibules.
	var panels := []
	for s: float in SIDES:
		var b := Basis(Z,s*.147)*UP
		var hub := Vector3(s*4.392,2.872,0)
		guard(hub,Vector3(2.718,8.391,.189),b)
		for j in 8:
			for k: float in SIDES:
				panels.append(Transform3D(b,hub+b.x*k*.671+b.y*(j-3.5)*1.039))
		for t: float in SIDES:
			var rail := hub+b.x*t*1.343
			sleeve(rail,Z,8.383,.049,STEEL)
			sleeve(rail+Z*3.447,Z,.451,.063,ORANGE)
			var p := hub+Z*t*2.788-b.z*.171
			tie(Vector3(s*2.215,2.516,t*2.788),p,.169,.172,GRAPHITE)
			tie(Vector3(s*2.876,1.718,t*2.788),p,.135,.165,SILVER)
			sleeve(p,Z,.436,.196,SEAL,12)
			sleeve(p,Z,.246,.206,COPPER,12)
			block(p+b.z*.081,Vector3(.439,.172,.368),STEEL,b)
			block(hub+b.y*t*4.162,Vector3(2.727,.078,.141),HONEY,b)
		sleeve(hub-b.z*.083,Z,8.367,.079,CARBON)
	release("StarterBooms")
	cell_blanks(panels,1.319,1.017,"StarterPhotovoltaics")
