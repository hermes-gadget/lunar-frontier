extends "res://scripts/frontier/industry/enclosure_kit.gd"
## Field oxygen station. The low silver coupling is the EVA connection.
## The port high on the starboard flank is the separate H₂O outlet.
const COUPLING:=Vector3(-.245,1.015,-1.016)
const WATER:=Vector3(1.15,1.344,.552)
const CRANK:=Vector3(.318,1.002,-.826)
const DIAL:=Vector3(-.224,1.576,-.763)
const SUPPLY_ROW:=1.355
const SEGMENTS:=18
var _needle:=Node3D.new()
var _arm:=Node3D.new()
var _lamp:=Node3D.new()
var _hose:MultiMeshInstance3D
var _connected:=false
var _angle:=0.
var _start:=0.

func build(parts:Kit,preview:=false)->void:
	name="OxygenStation"
	_kit=parts
	if not preview:
		var body:=Solid.fixed(self,"Footing")
		Solid.box(body,Vector3(0,.252,0),Vector3(1.83,.52,1.72))
		Solid.box(body,Vector3(0,1.21,0),Vector3(1.35,1.46,1.55))
		for signum in [-1.,1.]:
			Solid.column(body,Vector3(.824*signum,1.18,.11),.247,1.2)
	_support()
	_vessels()
	_console()
	_trim()
	_kit.flush(self,not preview)
	_moving_parts()
	if not preview:_umbilical()

func _support()->void:
	# Serrated shaft plunges below grade. The four adjustable screw pads
	# bridge the small changes in height over the footprint of the lens.
	for part in [[-.065,.54,.21,"frost"],[.066,.68,.106,"alloy"],[.158,.434,.144,"dark"],
			[.18,.449,.045,"copper"],[.262,.55,.086,"alloy"],[.346,.61,.104,"dark"]]:
		_tube(Vector3.UP*part[0],part[1],part[2],part[3])
	for x in [-.842,.842]:
		for z in [-.794,.794]:
			var foot:=Vector3(x,0,z)
			_tube(foot,.371,.164,"dark")
			_tube(foot+Vector3.UP*.087,.318,.045,"alloy")
			_tube(foot+Vector3.UP*.208,.135,.245,"alloy")
			_tube(foot+Vector3.UP*.227,.202,.084,"amber")
			_kit.rod(foot+Vector3.UP*.31,foot*.367+Vector3.UP*.387,.187,"cold")
			_kit.put("box","shell",foot+Vector3.UP*.36,Vector3(.296,.127,.234))
			_tube(foot+Vector3.UP*.438,.105,.03,"rubber")
		_kit.put("box","dark",Vector3(x,.342,0),Vector3(.2,.152,1.643))
		_kit.put("box","alloy",Vector3(x,.409,0),Vector3(.192,.034,1.25))
	for z in [-.671,.671]:_kit.put("box","dark",Vector3(0,.379,z),Vector3(1.767,.141,.143))
	_kit.put("box","cold",Vector3(0,.428,0),Vector3(1.373,.137,1.29))
	# Frost line on the exposed heat exchanger.
	for layer in 6:
		_tube(Vector3.UP*(.61+layer*.073),.871,.039,"frost" if layer<2 else "alloy")
	_tube(Vector3.UP*.843,.738,.728,"dark")

func _vessels()->void:
	for side in [-1.,1.]:
		var root:=Vector3(.813*side,0,.111)
		var finish:="shell" if side>0. else "cold"
		_tube(root+Vector3.UP*1.144,.516,1.008,finish)
		for y in [.64,1.648]:_kit.put("dome",finish,root+Vector3.UP*y,Vector3(.516,.334,.516))
		for y in [.648,.812,1.516,1.641]:
			_tube(root+Vector3.UP*y,.554,.087,"dark" if y in [.812,1.516] else "alloy")
			_tube(root+Vector3.UP*y,.56,.018,"copper")
		_tube(root+Vector3.UP*1.85,.152,.176,"dark")
		_tube(root+Vector3.UP*1.91,.204,.041,"copper")
		_tube(root+Vector3.UP*1.32,.521,.115,"amber" if side<0 else "water")
		_line([root+Vector3.UP*1.94,root+Vector3.UP*2.,Vector3(.709*side,2.05,.111),
			Vector3(.473*side,2.05,.111),Vector3(.374*side,1.978,.111),Vector3(.374*side,1.745,.111)],.066,"copper")
		# Protective rail and removable bank on either side.
		_line([Vector3(side*.78,.441,-.56),Vector3(side*.78,1.753,-.56),
			Vector3(side*.78,1.856,-.481),Vector3(side*.78,1.856,-.32)],.083,"alloy")
		for i in 3:
			var p:=Vector3(side*.78,.68+.203*i,-.56)
			_tube(p,.088,.126,"amber")
		_kit.put("box","alloy",Vector3(side*.603,1.153,.633),Vector3(.126,1.57,.145))
		_kit.rod(Vector3(side*.603,1.318,.64),Vector3(side*.835,.437,.781),.072,"dark")
	# Behind the console, the removable electrolysis stack and dry coupler.
	_kit.put("box","dark",Vector3(0,1.31,.37),Vector3(1.194,1.069,.662))
	for n in 12:
		var p:=Vector3(0,.942+n*.07,.72)
		_kit.put("box","copper" if n%4==0 else "alloy",p,Vector3(.904,.036,.213))
	_kit.rod(Vector3(.468,1.344,.552),WATER,.131,"water")
	for shift in [.236,.127,.035]:
		var end:Vector3=WATER-Vector3.RIGHT*(shift-.027)
		_kit.rod(end,end-Vector3.RIGHT*.055,.279 if shift>.2 else .227,"alloy" if shift>.2 else "water")
	_kit.rod(WATER,WATER-Vector3.RIGHT*.01,.134,"rubber")
	_kit.put("box","shell",Vector3(1.069,1.11,.111),Vector3(.021,.245,.33))
	_mark(Vector3(1.082,1.12,.111),"H2O",.074,Color("21363d"),-PI/2.)

func _console()->void:
	_case(Vector3(0,1.291,-.28),Vector3(1.375,1.382,.704),.183,"dark")
	_case(Vector3(0,1.291,-.57),Vector3(1.371,1.37,.231),.182,"shell")
	_case(Vector3(0,1.319,-.696),Vector3(1.252,1.142,.061),.126,"rubber")
	_case(Vector3(0,1.328,-.722),Vector3(1.194,1.097,.04),.107,"enamel")
	# Four catches and the distinct manual drive shaft.
	for x in [-.646,.646]:
		for y in [.874,1.71]:
			_kit.put("box","copper",Vector3(x,y,-.67),Vector3(.094,.161,.075))
			_cap(Vector3(x,y,-.716),.051,.035,"alloy")
	_cap(CRANK-FORWARD*.041,.463,.094,"dark")
	_cap(CRANK,.348,.044,"alloy")
	_cap(CRANK+FORWARD*.034,.265,.046,"rubber")
	_cap(CRANK+FORWARD*.068,.145,.07,"copper")
	for i in 12:
		var d:=Vector3.UP.rotated(Vector3.BACK,i*TAU/12.)
		_cap(CRANK+d*.201,.031,.024,"alloy")
	# The orange socket accepts the suit line only. Keep the collar
	# concentric so changing the valve geometry moves the hose with it.
	_cap(COUPLING-FORWARD*.154,.401,.225,"alloy")
	# Passive safety paint stays visible on an unpowered rig in shade.
	# The separate row of green lamps indicates actual grid service.
	_cap(COUPLING-FORWARD*.11,.426,.065,"locator")
	_cap(COUPLING-FORWARD*.04,.344,.067,"dark")
	_cap(COUPLING-FORWARD*.004,.274,.029,"copper")
	_cap(COUPLING+FORWARD*.008,.217,.01,"rubber")
	for i in 6:
		var d:=Vector3.UP.rotated(Vector3.BACK,i*TAU/6.)
		_cap(COUPLING+d*.187-FORWARD*.069,.037,.021,"alloy")
	_mark(Vector3(.292,1.636,-.754),"O2",.193,Color("f7f0df"),0.,true)
	_mark(Vector3(.292,1.447,-.754),"HAND / DC",.067,Color("b9eef4"),0.,true)
	# Raised enamel nameplates keep the stencils clear of the instrument
	# bezels when viewed downwards from the hose connection.
	_kit.put("box","enamel",Vector3(COUPLING.x,1.264,-.7745),Vector3(.217,.068,.069))
	_mark(Vector3(COUPLING.x,1.264,-.810),"SUIT",.063,Color("f7f0df"),0.,true)
	_kit.put("box","enamel",Vector3(CRANK.x,1.267,-.771),Vector3(.309,.079,.062))
	_mark(Vector3(CRANK.x,1.267,-.803),"CRANK",.065,Color("f7f0df"),0.,true)
	for j in 9:
		var slot:=Vector3(.110+j*.045,SUPPLY_ROW,-.751)
		_kit.put("box","rubber",slot,Vector3(.028,.085,.021))
	# Calibrated analogue tank gauge with a low-reserve sector.
	_cap(DIAL,.556,.063,"dark")
	_cap(DIAL+FORWARD*.029,.509,.03,"alloy")
	_cap(DIAL+FORWARD*.049,.454,.021,"phosphor")
	for j in 25:
		var phi:=-2.21+4.42*float(j)/24.
		var axis:=Vector3.UP.rotated(Vector3.BACK,phi)
		var length:=.048 if j%4==0 else .026
		_kit.put("box","needle" if j<5 else "index",DIAL+axis*(.205-length*.5)+FORWARD*.062,
			Vector3(.012,length,.009),Basis(Vector3.BACK,phi))
	_mark(DIAL+Vector3(0,-.098,-.066),"EVA",.062,Color("1a2f40"),0.,true)
	_cap(DIAL+FORWARD*.092,.066,.023,"index")

func _trim()->void:
	# Exposed brackets, removable lids and the intake filter cassette.
	for side in [-1.,1.]:
		var centre:=Vector3(side*.821,.378,-.932)
		_kit.put("box","rubber",centre,Vector3(.225,.086,.021))
		for i in 3:
			_kit.put("box","amber",centre+Vector3(.064*(i-1),0,-.012),Vector3(.035,.078,.008),Basis(Vector3.BACK,-.39))
		for i in 4:
			var level:=.106+.032*i
			for z in [-.794,.794]:_tube(Vector3(.842*side,level,z),.163,.012,"copper")
		for y in [.773,1.893]:
			_cap(Vector3(side*.529,y,-.696),.034,.022,"dark")
		for z in [-.351,.08]:
			_tube(Vector3(side*.553,1.994,z),.059,.043,"alloy")
			_tube(Vector3(side*.553,2.012,z),.027,.027,"rubber")
		_kit.put("box","alloy",Vector3(side*.588,.565,-.586),Vector3(.19,.172,.107))
		_kit.rod(Vector3(side*.542,.476,-.774),Vector3(side*.542,.606,-.56),.076,"copper")
		# Guards are bent over the upper shoulder; leave the hand valve clear.
		var x:float=.818*side
		_line([Vector3(x,.578,-.41),Vector3(x,.482,-.337),Vector3(x,.482,-.071),
			Vector3(x,.538,.026),Vector3(x,.691,.026)],.061,"copper")
		var z:=.099
		for n in range(-4,5):
			var angle:=n*.19
			var p:=Vector3(x+side*cos(angle)*.262,1.321,z+sin(angle)*.262)
			_kit.put("box","dark",p,Vector3(.01,.067,.023),Basis(Vector3.UP,-side*angle))
		for offset in [-.47,.47]:
			var origin:=Vector3(side*.783,1.033+offset,-.55)
			_tube(origin,.123,.069,"dark")
			_kit.put("box","dark",origin-Vector3.RIGHT*side*.079,Vector3(.143,.062,.062))
	# Service panel and lifting lug. Actual grille slots, not a decal.
	_kit.put("box","rubber",Vector3(0,1.987,-.235),Vector3(.87,.027,.57))
	_kit.put("box","shell",Vector3(0,2.011,-.235),Vector3(.856,.025,.555))
	for i in 9:
		var p:=Vector3(-.15,2.029,-.425+i*.047)
		_kit.put("box","dark",p,Vector3(.403,.018,.034))
		_kit.put("box","alloy",p+Vector3(0,.011,-.009),Vector3(.4,.014,.012),Basis(Vector3.RIGHT,.41))
	for z in [-.411,-.103]:
		_kit.put("box","dark",Vector3(.232,2.033,z),Vector3(.134,.033,.084))
		_kit.put("box","copper",Vector3(.232,2.062,z),Vector3(.048,.082,.047))
	_kit.rod(Vector3(.232,2.091,-.435),Vector3(.232,2.091,-.087),.051,"amber")
	_kit.put("box","dark",Vector3(0,.481,-.719),Vector3(.919,.18,.044))
	for n in 28:
		_kit.put("box","alloy",Vector3(-.41+n*.03,.485,-.749),Vector3(.018,.126,.042))
	_kit.put("box","amber",Vector3(0,.332,-.747),Vector3(.545,.077,.026))
	_mark(Vector3(0,.331,-.762),"FROST   /   01",.042,Color("1a2a2e"))

func _moving_parts()->void:
	_needle.name="TankNeedle"
	_needle.position=DIAL+FORWARD*.078
	_kit.put("box","needle",Vector3.UP*.067,Vector3(.021,.197,.015))
	_kit.flush(_needle)
	_needle.rotation.z=-2.21
	add_child(_needle)
	_arm.name="HandDrive"
	_arm.position=CRANK+FORWARD*.101
	_kit.put("box","amber",Vector3.RIGHT*.106,Vector3(.303,.103,.053))
	_cap(Vector3.ZERO,.115,.089,"alloy")
	_cap(Vector3(.213,0,-.065),.073,.161,"rubber")
	_cap(Vector3(.213,0,-.151),.081,.017,"locator")
	_kit.flush(_arm)
	_arm.rotation.z=-.97
	add_child(_arm)
	_lamp.name="GridSupply"
	_lamp.position=Vector3(.112,SUPPLY_ROW,-.77)
	for j in 9:_kit.put("box","glow",Vector3.RIGHT*j*.045,Vector3(.026,.066,.01))
	_kit.flush(_lamp)
	_lamp.visible=false
	add_child(_lamp)

func _umbilical()->void:
	_hose=MultiMeshInstance3D.new()
	_hose.name="SuitLine"
	var line:=MultiMesh.new()
	line.transform_format=MultiMesh.TRANSFORM_3D
	line.mesh=_kit._primitive("tube","locator")
	line.instance_count=SEGMENTS
	_hose.multimesh=line
	_hose.visible=false
	add_child(_hose)

func sample(data:Dictionary,seconds:float)->void:
	_lamp.visible=data.get("online",false)
	if _connected and not _lamp.visible:
		_arm.rotation.z=fposmod(_angle+(seconds-_start)*TAU*.94,TAU)

func connect_suit(fraction:float,endpoint:Vector3,clock:float)->void:
	if not _connected:
		_start=clock
		_angle=_arm.rotation.z
	_connected=true
	_needle.rotation.z=lerpf(-2.21,2.21,clampf(fraction,0.,1.))
	if not _hose:return
	_hose.visible=true
	var point:=COUPLING
	var elbow:=COUPLING+FORWARD*.46
	var sink:=endpoint+Vector3.DOWN*.24
	for i in SEGMENTS:
		var next:=COUPLING.bezier_interpolate(elbow,sink,endpoint,float(i+1)/SEGMENTS)
		var dir:=point.direction_to(next)
		var edge:=Basis.IDENTITY if dir.is_zero_approx() else Basis(Quaternion(Vector3.UP,dir))
		var pose:=Transform3D(edge.scaled_local(Vector3(.054,point.distance_to(next)+.012,.054)),(next+point)*.5)
		_hose.multimesh.set_instance_transform(i,pose)
		point=next

func release()->void:
	if not _connected:return
	_connected=false
	_needle.rotation.z=-2.21
	if _hose:_hose.visible=false
