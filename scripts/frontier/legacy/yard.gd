extends Node3D
## The extended yard's two service ways, in gantry metres. The centre
## stays open, including the lateral sweep of the old radiator hinges.
const Forms:=preload("res://scripts/frontier/orbit/ride_forms.gd")
static var _dies:Dictionary[int,Forms]={}
var _press:Forms
var _lamps:MeshInstance3D
var _truck:MeshInstance3D
var _shoulder:MeshInstance3D
var _elbow:MeshInstance3D
var _head:MeshInstance3D
var _stowed:=false


class Press extends Forms:
	const X:=Vector3.RIGHT
	const Y:=Vector3.UP
	const Z:=Vector3.BACK
	const STEP:=5.62

	func _draw(key:String)->void:
		match key:
			"Ways":
				for s:float in SIDES:_truss(s)
				if detailed:
					finer(.128)
					for s:float in SIDES:_lines(s)
			"Signals":
				for s:float in SIDES:
					for j in 7:
						var p:=Vector3(s*14.43,-6.859,-10.8-STEP*j*2.)
						put("box","glow",p,Vector3(.674,.121,.332))
						put("box","locator",p+X*s*1.838,Vector3(.272,.14,.343))
			"ShuttleDrive":_drive()
			"FeedArm":_arm(4.31,.337,"shell")
			"Forearm":_arm(3.74,.256,"amber")
			"DryBreak":_socket()


	func _truss(s:float)->void:
		var axis:=X*s
		var base:=Vector3(15.38*s,-8.72,-10.8)
		var span:=-Z*STEP*12.
		# Open Warren webs between four capped box chords. Each short
		# diagonal has a matching transverse bulkhead at its root.
		for side:float in SIDES:
			for h:float in SIDES:
				var a:=base+axis*side*.927+Y*h*1.393
				put("box","alloy",a+span*.5,Vector3(.287,.294,-span.z))
				put("box","shell",a+span*.5+Y*h*.149,Vector3(.305,.075,-span.z))
			var foot:=base+axis*side*.927
			for j in 12:
				var up:=Y*1.38*(1. if j%2 else -1.)
				var p:=foot-Z*STEP*j
				_strut(p-up,p+up-Z*STEP,.215,.186,X,"shell" if j%3 else "copper")
		for j in 13:
			var p:=base-Z*j*STEP
			var shade:="amber" if j%3==0 else "dark"
			for side:float in SIDES:
				put("box",shade,p+axis*side*.927,Vector3(.415,3.185,.297))
				var rail:=p+Y*side*1.391
				put("box","dark",rail,Vector3(2.328,.344,.361))
				put("panel",shade,rail+Y*side*.198,Vector3(2.313,.371,.533))
			if j<12:
				var hand:=axis*(.963 if j%2 else -.963)
				rod(p+hand-Y*1.396,p-hand-Y*1.396-Z*STEP,.168,"alloy")
		# Twin running surfaces are just below the truss. The rail ends
		# carry orange drive housings and independent recoil buffers.
		for side:float in SIDES:
			var run:=base+axis*side*.79-Y*1.924
			rod(run,run+span,.274,"dark")
			rod(run-Y*.108,run+span-Y*.108,.153,"copper")
		for j in 2:
			var p:=base+j*span
			var end:=Z*(1. if j==0 else -1.)
			put("panel","dark",p,Vector3(2.615,3.624,1.253))
			put("panel","amber",p+end*.601,Vector3(2.261,3.215,.472))
			rod(p+end*.789,p+end*1.032,1.949,"dark")
			rod(p+end*1.031,p+end*1.208,1.366,"alloy")
			rod(p+end*1.206,p+end*1.336,.951,"copper")
			rod(p+end*1.333,p+end*1.421,.676,"rubber")
		for n in [2,6,10]:
			var centre:Vector3=base-Z*(STEP*n)
			_bottle(centre,axis)


	func _bottle(centre:Vector3,axis:Vector3)->void:
		var p:=centre+axis*.175
		_skin(p,[[0.,-4.251],[.58,-4.051,"copper"],[.902,-3.692,"alloy"],
			[.925,-3.122,"amber"],[.925,3.122,"shell"],[.902,3.692,"amber"],
			[.58,4.051,"alloy"],[0.,4.251,"copper"]],16,Basis(X,PI*.5))
		for side:float in SIDES:
			var q:=p+Z*side*2.471
			rod(q-Z*.163,q+Z*.163,1.939,"dark")
			rod(q,q-Y*1.439,.376,"alloy")
		put("box","cold",p+Y*.943,Vector3(.526,.129,3.71))
		for j in 4:
			put("box","water",p+Y*1.018+Z*(j-1.5)*.813,Vector3(.389,.061,.594))


	func _lines(s:float)->void:
		for h:float in SIDES:
			var a:=Vector3(s*16.641,-8.72+h*.817,-10.8)
			rod(a,a-Z*STEP*12.,.148,"copper" if h>0. else "alloy")
			for j in 13:
				var p:=a-Z*STEP*j
				rod(p-Z*.145,p+Z*.145,.283,"rubber")
				rod(p-X*s*.281,p,.211,"alloy")
				bolt(p+X*s*.117,X*s,.091)
		for j in [2,6,10]:
			for h:float in SIDES:
				var p:=Vector3(15.555*s,-8.72,-10.8-j*STEP+4.1*h)
				var q:=p+Z*h*.665
				pipe([p,q,q+X*s*1.086,q+Vector3(s*1.086,.817*h,0.)],.162,"copper")


	func _drive()->void:
		put("panel","dark",Vector3.ZERO,Vector3(2.819,1.384,4.517))
		put("panel","shell",-Y*.509,Vector3(2.708,.763,3.841))
		for s:float in SIDES:
			put("panel","amber",Z*s*1.886,Vector3(2.944,1.302,.543))
			for h:float in SIDES:
				var c:=Vector3(h*.789,.571,s*1.348)
				rod(c-X*.339,c+X*.339,.928,"rubber")
				rod(c-X*.432,c+X*.432,.689,"alloy")
				bolt(c+X*h*.412,X*h,.389,"copper")
		for i in 6:
			put("box","dark",Vector3(.491,-.903,(i-2.5)*.425),Vector3(.917,.086,.223))
		put("panel","alloy",Vector3(-.438,-.97,1.342),Vector3(1.112,.661,1.173))


	func _arm(run:float,r:float,tint:String)->void:
		rod(-X*r*1.83,X*r*1.83,3.61*r,"dark")
		rod(-X*r*1.93,X*r*1.93,2.716*r,"amber")
		for s:float in SIDES:
			bolt(X*s*1.93*r,X*s,1.552*r,"alloy")
			rod(X*s*r*1.151,X*s*r*1.151-Z*run,.151,"copper")
		put("panel",tint,-Z*run*.5,Vector3(2.*r,2.48*r,run))
		put("box","dark",-Z*run*.5-Y*1.247*r,Vector3(1.331*r,.051,run*.687))
		for j in 3:
			var p:=-Z*run*(.235+j*.269)
			put("box","alloy",p,Vector3(3.112*r,2.593*r,.115))


	func _socket()->void:
		rod(-X*.418,X*.418,.882,"dark")
		_skin(Vector3.ZERO,[[0.,-1.291],[.382,-1.291,"rubber"],[.462,-1.21,"copper"],
			[.462,-1.067,"alloy"],[.311,-1.047,"dark"],[.312,-.671,"shell"],
			[.475,-.576,"amber"],[.475,-.261,"alloy"],[.273,0.,"dark"]],16,Basis(X,PI*.5))


func _attach(key:String,parent:Node3D,p:=Vector3.ZERO)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=key
	part.mesh=_press.drawing(key)
	part.position=p
	parent.add_child(part)
	return part


func make(q:int)->void:
	var high:=int(q>=2)
	if not _dies.has(high):
		_dies[high]=Press.new()
		_dies[high].detailed=high==1
	_press=_dies[high]
	_attach("Ways",self)
	_lamps=_attach("Signals",self)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	_lamps.material_override=mat
	_lamps.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_truck=_attach("ShuttleDrive",self)
	_shoulder=_attach("FeedArm",_truck,Vector3(-.438,-1.259,1.342))
	_elbow=_attach("Forearm",_shoulder,Vector3.FORWARD*4.31)
	_head=_attach("DryBreak",_elbow,Vector3.FORWARD*3.74)
	sample(0.,false)


func configure(level:int)->void:
	_truck.visible=level>=2

func sample(t:float,online:bool)->void:
	if _stowed and not online:return
	_stowed=not online
	var phase:=fposmod(t,54.)*TAU/54. if online else 0.
	var travel:=.5-.5*cos(phase)
	var reach:=smoothstep(.42,.968,travel)
	_lamps.visible=online
	_truck.position=Vector3(15.38,-11.563,-16.-47.*travel)
	_shoulder.rotation.x=-.157-.205*reach
	_elbow.rotation.x=-2.903+2.847*reach
	_head.rotation.x=-PI*.5-_shoulder.rotation.x-_elbow.rotation.x
