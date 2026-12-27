extends Node3D
## Launch cradle, twin crawler tracks, telescoping arm, transverse helical
## drum and two umbilicals. Each rigid assembly batches by finish and shape.
const Parts=preload("res://scripts/frontier/industry/fittings.gd")
const Solid=preload("res://scripts/structures/solid.gd")
const Course=preload("res://scripts/frontier/dig/course.gd")
const FONT=preload("res://assets/identity/transit.ttf")
const HINGE=Vector3(0,1.29,.13)
const PORT=Vector3(0,1.38,.85)
const SPANS:=12
var _kit:=Parts.new()
var _crawler:=Node3D.new()
var _spool:=Node3D.new()
var _drum:=Node3D.new()
var _arm:=Node3D.new()
var _hoses:=[]
var _live:=Node3D.new()
var _beam:SpotLight3D
var _time:=0.
var _deployed:=-1.
var _plan:={}


func _block(mat:String,p:Vector3,size:Vector3,rot:=Basis.IDENTITY)->void:
	_kit.put("box",mat,p,size,rot)


func _axle(mat:String,p:Vector3,diameter:float,width:float)->void:
	_kit.put("tube",mat,p,Vector3(diameter,width,diameter),Basis(Vector3.FORWARD,PI*.5))


func _badge(label:String,p:Vector3,yaw:float)->void:
	var signboard:=Label3D.new()
	signboard.text=label
	signboard.font=FONT
	signboard.font_size=66
	signboard.pixel_size=.00315
	signboard.outline_size=0
	signboard.modulate=Color("fff1d5")
	signboard.position=p
	signboard.rotation.y=yaw
	signboard.visibility_range_end=45.
	add_child(signboard)


func _cradle()->void:
	for signum:float in [-1.,1.]:
		var side:=signum*1.88
		# Wide screw feet and bundled running rails for the detachable head.
		for z:float in [-2.,1.94]:
			var foot:=Vector3(side,0,z)
			for ring in [[.07,.8,.14,"rubber"],[.18,.67,.1,"alloy"],[.39,.32,.35,"amber"],[.57,.47,.12,"dark"]]:
				_kit.put("tube",ring[3],foot+Vector3.UP*ring[0],Vector3(ring[1],ring[2],ring[1]))
		_block("dark",Vector3(side,.5,0),Vector3(.63,.34,4.66))
		_block("shell",Vector3(side,.71,0),Vector3(.65,.18,4.69))
		_block("amber",Vector3(side,.72,-1.82),Vector3(.67,.2,.42))
		_kit.rod(Vector3(side,.88,-2.12),Vector3(side,.88,1.81),.105,"copper")
		# Ceramic side saddles shelter the gearbox and cable winch.
		var x:=signum*1.65
		_block("rubber",Vector3(x,1.52,1.3),Vector3(1.11,1.56,2.22))
		_block("shell",Vector3(x,1.61,1.23),Vector3(1.2,1.46,2.15))
		_block("shell",Vector3(x,2.39,1.32),Vector3(1.2,.32,1.89))
		_block("shell",Vector3(x,2.335,.305),Vector3(1.2,.32,.4),Basis(Vector3.RIGHT,-.61))
		_block("amber",Vector3(x,2.36,1.88),Vector3(1.224,.42,.26))
		_block("dark",Vector3(x,2.56,1.13),Vector3(.91,.07,1.23))
		for i in 9:
			_block("alloy",Vector3(x,2.615,.6+i*.13),Vector3(.76,.055,.05),Basis(Vector3.RIGHT,-.27))
		_block("dark",Vector3(2.26*signum,1.65,1.06),Vector3(.04,1.08,1.49))
		for i in 7:
			_block("copper",Vector3(2.29*signum,1.25+i*.13,1.06),Vector3(.12,.048,1.28),Basis(Vector3.FORWARD,.27*signum))
		_block("dark",Vector3(x,1.59,2.328),Vector3(.89,1.02,.068))
		_block("rubber",Vector3(x,1.74,2.374),Vector3(.76,.48,.035))
		_block("cold",Vector3(x,1.74,2.397),Vector3(.69,.39,.017))
		for i in 3:
			var length:float=[.54,.29,.38][i]
			_block("water" if i==0 else "shell",Vector3(x-.28+length*.5,1.86-i*.105,2.407),Vector3(length,.037,.012))
		for i in 4:
			_block("water" if i==0 else "alloy",Vector3(x-.27+i*.18,1.32,2.4),Vector3(.11,.11,.06))
		_block("amber",Vector3(x,.81,2.31),Vector3(.84,.13,.11))
		for i in range(-2,3):
			_block("dark",Vector3(x+i*.16,.81,2.38),Vector3(.072,.145,.035),Basis(Vector3.FORWARD,.43))
		_kit.rod(Vector3(side,.92,-1.66),Vector3(side,2.28,.34),.21,"dark")
		_kit.rod(Vector3(side,.94,-1.72),Vector3(side,1.62,-.73),.275,"amber")
		for z:float in [.4,2.17]:
			_kit.rod(Vector3(x,2.48,z),Vector3(x,2.84,z),.065,"alloy")
		_kit.rod(Vector3(x,2.84,.4),Vector3(x,2.84,2.17),.065,"amber")
		_block("dark",Vector3(side,1.055,-1.95),Vector3(.55,.35,.58))
		_block("glow",Vector3(side,1.08,-2.25),Vector3(.37,.15,.023))
	_block("dark",Vector3(0,.5,1.74),Vector3(4.16,.35,1.46))
	_block("alloy",Vector3(0,2.33,1.45),Vector3(2.75,.18,1.97))
	_block("shell",Vector3(0,2.56,1.45),Vector3(2.72,.33,1.96))
	_block("dark",Vector3(0,2.45,2.44),Vector3(2.36,.53,.06))
	_block("dark",Vector3(0,2.45,.44),Vector3(2.02,.53,.06))
	_badge("M O L E   /   18 kW",Vector3(0,2.45,2.482),0.)
	_badge("M O L E   /   06",Vector3(0,2.45,.398),PI)
	for signum:float in [-1.,1.]:
		_block("amber",Vector3(signum*.86,2.744,1.45),Vector3(.21,.04,1.96))
	_kit.put("tube","rubber",Vector3(0,2.85,1.2),Vector3(.42,.23,.42))
	_kit.put("tube","amber",Vector3(0,3.075,1.2),Vector3(.32,.26,.32))
	_kit.flush(self)
	_kit.put("tube","glow",Vector3(0,3.21,1.2),Vector3(.31,.12,.31))
	_kit.flush(_live)
	_axle("dark",Vector3.ZERO,1.1,2.4)
	for i in 18:
		_axle("copper" if i%6 else "rubber",Vector3(-.865+i*.102,0,0),1.32,.086)
	for signum:float in [-1.,1.]:
		_axle("amber",Vector3(signum*.972,0,0),1.52,.13)
	for i in 5:
		_block("rubber",Vector3(0,.665,0).rotated(Vector3.RIGHT,i*TAU/5.),Vector3(1.88,.05,.065),Basis(Vector3.RIGHT,i*TAU/5.))
	_kit.flush(_spool)
	_spool.position=Vector3(0,1.45,1.56)


func _sled()->void:
	_block("dark",Vector3(0,.63,0),Vector3(2.42,.67,1.8))
	_block("amber",Vector3(0,.99,-.12),Vector3(2.3,.16,1.62))
	_block("shell",Vector3(0,1.18,-.04),Vector3(1.9,.33,1.5))
	_kit.put("tube","rubber",HINGE,Vector3(1.15,.19,1.15))
	for signum:float in [-1.,1.]:
		var x:=1.14*signum
		_block("rubber",Vector3(x,.4,0),Vector3(.54,.72,1.38))
		for z:float in [-.72,.72]:
			_axle("rubber",Vector3(x,.4,z),.73,.54)
			_axle("alloy",Vector3(x,.4,z),.51,.56)
			_axle("amber",Vector3(x,.4,z),.24,.58)
			for i in range(-4,5):
				var a:=i*PI*.125
				_block("dark",Vector3(x,.4,z)+Vector3(0,0,signf(z)*.37).rotated(Vector3.RIGHT,a),Vector3(.59,.116,.074),Basis(Vector3.RIGHT,a))
		for y:float in [.043,.766]:
			for i in range(-3,4):
				_block("dark",Vector3(x,y,i*.18),Vector3(.59,.072,.125))
		_block("dark",Vector3(signum*.86,1.31,-.54),Vector3(.32,.33,.46))
		_block("glow",Vector3(signum*.86,1.34,-.781),Vector3(.25,.17,.06))
	_kit.flush(_crawler)
	for signum:float in [-1.,1.]:
		var x:=signum*.46
		_block("amber",Vector3(x,0,-.24),Vector3(.34,.33,.48))
		_kit.rod(Vector3(x,0,-.3),Vector3(x,0,-.93),.242,"alloy")
		_kit.rod(Vector3(x,.19,-.04),Vector3(x,.19,-.85),.084,"copper")
		_block("dark",Vector3(x,0,-.93),Vector3(.31,.31,.15))
	_kit.flush(_arm)
	_arm.position=HINGE
	_axle("rubber",Vector3.ZERO,1.05,2.88)
	for signum:float in [-1.,1.]:
		_axle("alloy",Vector3(signum*1.44,0,0),1.09,.13)
		_axle("amber",Vector3(signum*1.52,0,0),.73,.08)
		_axle("dark",Vector3(signum*1.57,0,0),.31,.075)
	# Opposing helical flights sweep cuttings towards the suction throat.
	for i in 14:
		var x:=(i-6.5)*.2
		_axle("copper" if i%3 else "alloy",Vector3(x,0,0),1.13,.106)
		for k in 5:
			var a:=k*TAU/5.+absf(x)*1.8
			_block("amber" if i%4 else "dark",Vector3(x,.612,0).rotated(Vector3.RIGHT,a),Vector3(.154,.21,.19),Basis(Vector3.RIGHT,a-.37))
			_block("alloy",Vector3(x,.729,-.036).rotated(Vector3.RIGHT,a),Vector3(.125,.124,.134),Basis(Vector3.RIGHT,a-.56))
	_kit.flush(_drum)


func build(preview:bool,quality:int)->void:
	name="Mole drive"
	add_child(_spool)
	add_child(_crawler)
	add_child(_live)
	_crawler.add_child(_arm)
	_crawler.add_child(_drum)
	_cradle()
	_sled()
	for signum:float in [-1.,1.]:
		var line:=Node3D.new()
		add_child(line)
		for i in SPANS:_kit.put("tube","rubber" if signum<0. else "amber",Vector3.ZERO,Vector3.ONE)
		_kit.flush(line)
		_hoses.append(line.get_child(0).multimesh)
	_pose(0.,0.,0.)
	if preview:return
	var body:=Solid.fixed(self,"Cradle")
	Solid.box(body,Vector3(0,1.34,1.41),Vector3(4.52,2.68,2.14))
	for s in [-1.,1.]:Solid.box(body,Vector3(s*1.88,.62,-.98),Vector3(.67,1.24,2.58))
	if quality>0:
		_beam=SpotLight3D.new()
		_beam.position=Vector3(0,2.03,-.58)
		_beam.spot_range=10.
		_beam.spot_angle=56.
		_beam.light_color=Color("ffefd5")
		_beam.light_energy=4.
		_crawler.add_child(_beam)


func _pose(distance:float,pitch:float,height:float)->void:
	_crawler.position=Vector3(0,height,-.82-distance)
	_crawler.rotation.x=pitch
	_spool.rotation.x=distance*1.47
	var target:=Vector3(0,.89,-.91)
	if not _plan.is_empty() and distance>=2.6:
		var sweep:float=sin(_time*1.47)*(_plan.width*.5-1.67)
		var height_limit:float=2. if _plan.mode=="grade" else _plan.height
		target+=Vector3(sweep,(height_limit-1.8)*(.5-.5*cos(_time*.65)),-.42)
	_drum.position=target
	_drum.rotation.x=-_time*5.5
	var length:=HINGE.distance_to(target)
	_arm.basis=Basis(Quaternion(Vector3.FORWARD,HINGE.direction_to(target))).scaled_local(Vector3(1,1,length))
	for i in 2:
		var line:MultiMesh=_hoses[i]
		var offset:=Vector3((i-.5)*.24,0,0)
		var a:=PORT+offset
		var b:=_crawler.transform*(Vector3(0,1.16,.62)+offset)
		var sag:=minf(.76,a.distance_to(b)*.037)
		var last:=a
		for k in SPANS:
			var t:=float(k+1)/SPANS
			var q:=a.lerp(b,t)-Vector3.UP*(4.*sag*t*(1.-t))
			var link:=Basis(Quaternion(Vector3.UP,last.direction_to(q))).scaled_local(Vector3(.099,last.distance_to(q)+.005,.099))
			line.set_instance_transform(k,Transform3D(link,last.lerp(q,.5)))
			last=q


func sample(m:Dictionary,dt:float)->void:
	var target:=0.
	if Course.busy(m):
		_plan=m.drive.plan
		target=Course.START-2.+m.drive.index*Course.TRAVEL
	var running:bool=m.running and target>0.
	var previous:=_deployed
	if _deployed<0.:_deployed=target if target>0. and (m.drive.index or m.drive.spent>0.) else 0.
	elif target==0. or running:_deployed=move_toward(_deployed,target,minf(dt,.12)*9.)
	if running:_time+=dt
	if _beam:_beam.visible=running
	_live.visible=running and fmod(_time,1.)<.54
	if not running and previous==_deployed:return
	var pitch:=0.
	var lift:=0.
	if _deployed>0. and not _plan.is_empty():
		var ramp:=clampf(_deployed/1.5,0.,1.)
		pitch=atan(_plan.grade*.01)*ramp
		lift=_plan.lift*.25*ramp+maxf(0.,_deployed-Course.START+.82)*_plan.grade*.01
	_pose(_deployed,pitch,lift)
