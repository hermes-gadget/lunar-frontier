extends "res://scripts/frontier/orbit/structure_pressure.gd"
## Four double-deck cultivation cassettes on the laboratory pressure hull.
## The upper panes and the nadir windows stay clear of the wet circuits.
const LEAF := [Color("93b351b2"),Color("498753c3"),Color("67a85fb7"),Color("c5cb60a8")]


static func make(quality: int, solid := true) -> Node3D:
	var farm := new()
	var module := Assembly.new()
	module.configure("lab",quality,solid)
	farm.unit = module
	farm.pressure_room()
	module.name = "Farm"
	module.kind = "farm"
	farm._cassettes()
	module.sample(0.,true)
	return module


static func animate(node: Node3D, t: float, powered: bool) -> void:
	var module := node as Assembly
	if module and module.kind == "farm":module.sample(t,powered)


func _identity() -> void:
	for normal: Basis in [RIGHT,LEFT]:
		frame = Transform3D(normal,Vector3.ZERO)
		print_face(Vector3(-WINDOW_X,-.659,3.297),"F 08",.517,1.884,
			Assembly.INK,Basis.IDENTITY,true)
		print_face(Vector3(WINDOW_X,-.656,3.297),"FARM",.376,2.359,
			Assembly.INK,Basis.IDENTITY,true)
	frame = Transform3D.IDENTITY


func _cassettes() -> void:
	var racks := []
	var beds := []
	var plants := []
	for sx: float in SIDES:
		for sz: float in SIDES:
			var at := Vector3(sx*WALL,-.689,sz*WINDOW_X)
			frame = Transform3D(LEFT if sx > 0. else RIGHT,at)
			racks.append(frame)
			guard(Vector3(0,0,.46),Vector3(2.34,1.55,.92))
			var number := racks.size()
			print_face(Vector3(-.482,-.636,.837),"LEAF   /   %02d"%number,.078,.718)
			pane(Vector3(0.,.119,.775),Vector3(1.998,1.148,.009))
			for row in 2:
				var tray := frame.translated_local(Y*(-.427+row*.603))
				beds.append(tray)
				for i in 12:
					var phase := number*7+row*19+i*5
					var spin := Basis(Y,float(phase)*.454)
					var scale := .77+.21*sin(phase)
					var root := Vector3((float(i%6)-2.5)*.316,.087,.317 if i < 6 else .599)
					plants.append(tray*Transform3D(spin.scaled(Vector3.ONE*scale),root))
			_reader(number)
	frame = Transform3D.IDENTITY
	_shell()
	release("GrowRacks",racks,46.)
	_bed()
	release("RootTrays",beds,31.)
	_foliage()
	release("LeafRosettes",plants,26.,false)
	for s: float in SIDES:
		block(Vector3(0.,.438,.432+s*.155),Vector3(1.873,.025,.084),LENS)
	release("GrowLighting",beds,34.,false,unit.signal_paint)


func _shell() -> void:
	lid(Vector3(0.,0.,.094),Vector3(2.326,1.528,.212),.084,INK)
	lid(Vector3(0.,-.636,.483),Vector3(2.256,.253,.638),.06,GRAPHITE)
	for s: float in SIDES:
		block(Vector3(1.091*s,0.,.445),Vector3(.143,1.424,.673),COAT)
		sleeve(Vector3(1.09*s,.061,.798),Y,1.209,.034,STEEL,8)
		for k in 4:
			var p := Vector3(1.09*s,-.398+k*.319,.789)
			sleeve(p,Y,.082,.051,COPPER if k%2 else LAGOON,8)
		lid(Vector3(0.,.696*s,.435),Vector3(2.265,.130,.765),.064,CERAMIC)
	handle(Vector3(.495,-.642,.813),.493,.09,HONEY)
	block(Vector3(-.482,-.636,.828),Vector3(.938,.134,.013),INK)
	for k in 6:
		var p := Vector3(.128+k*.122,-.635,.818)
		block(p,Vector3(.083,.036,.017),LENS if k < 4 else ROBIN)


func _bed() -> void:
	lid(Vector3(0.,0.,.441),Vector3(2.032,.159,.657),.032,FACE)
	block(Vector3(0.,.079,.455),Vector3(1.906,.031,.554),RUBBER)
	block(Vector3(0.,-.008,.779),Vector3(1.81,.067,.023),LAGOON)
	for i in 6:
		var x := (i-2.5)*.316
		block(Vector3(x,-.009,.797),Vector3(.126,.029,.014),MICA)
		for z: float in [.317,.599]:
			sleeve(Vector3(x,.103,z),Y,.026,.117,GRAPHITE if i%2 else SEAL,8)


func _reader(number: int) -> void:
	# The water sensor runs along the dry face of the sealed tray.
	var root := pivot("Scanner%d"%number,frame*Vector3(0.,.136,.852),frame.basis)
	frame = Transform3D.IDENTITY
	lid(Vector3.ZERO,Vector3(.106,1.105,.065),.025,STEEL)
	for side: float in SIDES:
		var at := Y*side*.301
		lid(at,Vector3(.137,.155,.088),.032,INK)
		sleeve(at+Z*.052,Z,.02,.035,LENS,8)
	release("Reader",[],22.,false,null,root)
	unit.motor(root,root.basis.x,.28+.013*number,.823,true)


func _blade(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	_quad(a,b,c,d,colour)
	_quad(d,c,b,a,colour.darkened(.16))


func _foliage() -> void:
	var n := 10 if unit.tier >= 2 else 6
	for i in n:
		var colour: Color = LEAF[i%LEAF.size()]
		var direction := Basis(Y,i*2.398)
		var reach := .141 - float(i%3)*.029
		var height := .123 + float(i%4)*.042
		var rib := direction*Vector3(0.,height,reach*.71)
		var edge := direction*X*.062
		var tip := direction*Vector3(.002,height+.03,reach)
		var root := Vector3(0.,.02,0.)
		for s: float in SIDES:
			var fold := rib*.78+edge*s
			_blade(root,rib,tip,fold,colour if s > 0. else colour.darkened(.10))
