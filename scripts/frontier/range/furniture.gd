extends Node3D
## Historic works share the construction palette but retain dark outer
## cases, exposed copper and the old three-bar brass perimeter. A distant
## site is evicted as a unit. No instrument owns a second simulation.
const Kit:=preload("res://scripts/frontier/industry/fittings.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
const DRAW:=470.
const CROSS:=PI*.5
var r
var views:={}
var last:=-1
var due:=0.
var _t:=Kit.new()
var _parent:Node3D
var _body:StaticBody3D

func _box(f:String,x:float,y:float,z:float,a:float,b:float,c:float,turn:=Basis.IDENTITY)->void:
	_t.put("box",f,Vector3(x,y,z),Vector3(a,b,c),turn)
func _round(f:String,p:Vector3,d:float,h:float,ax:=0.)->void:
	_t.put("tube",f,p,Vector3(d,h,d),Basis(Vector3.RIGHT,ax))

func _type(text:String,p:Vector3,px:float,col:Color)->void:
	var l:=Label3D.new()
	l.position=p
	l.pixel_size=px
	l.text=text
	l.font_size=48
	l.modulate=col
	l.outline_size=3
	l.visibility_range_end=43.
	l.double_sided=false
	l.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(l)

func _light(p:Vector3,c:Color,rad:float,energy:float)->void:
	var lamp:=OmniLight3D.new()
	lamp.light_color=c
	lamp.position=p
	lamp.omni_range=rad
	lamp.omni_attenuation=.69
	lamp.light_energy=energy
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=54.
	lamp.distance_fade_length=16.
	_parent.add_child(lamp)

func _instantiate(key:int,p:Vector3,heading:float)->void:
	_t=Kit.new()
	_parent=Node3D.new()
	_parent.name="Survey%d"%key
	_parent.transform=Transform3D(Basis(Vector3.UP,heading),p)
	add_child(_parent)
	views[key]=_parent
	_body=Solid.fixed(_parent,"SurveyEquipment")
	_body.collision_layer=4
	_body.set_meta("expedition",key)

func _feet(d:float,h:float)->void:
	for i in 3:
		var angle:=i*TAU/3.
		var foot:=Vector3(d*cos(angle),.08,d*sin(angle))
		_t.rod(foot,Vector3.UP*h,.046,"alloy")
		_t.rod(foot.lerp(Vector3.UP*h,.58),Vector3.UP*h,.078,"amber")
		_round("dark",foot,.16,.065)
	_round("cold",Vector3.UP*h,.23,.134)

func _refuge(air:float)->void:
	var tint:="glow" if air>0. else "locator"
	_round("alloy",Vector3.UP*.044,3.29,.164)
	_round("cold",Vector3.UP*.133,3.242,.028)
	_round("amber",Vector3.UP*2.416,2.789,.184)
	_round("shell",Vector3.UP*2.516,2.597,.129)
	_round(tint,Vector3.UP*2.309,.505,.055)
	var steps:=16
	for k in steps:
		var angle:=k*TAU/steps
		var a:=Basis(Vector3.UP,angle)
		var centre:=a*Vector3(0.,1.149,1.526)
		for spec:Array in [[.494,1.072,"amber"],[1.457,.899,"shell" if k not in [4,12] else "cold"],[2.123,.487,"shell"]]:
			var p:=Vector3(centre.x,spec[0],centre.z)
			_t.put("box",spec[2] if k else "dark",p,Vector3(.63,spec[1],.089),a)
		var rib:=(Basis(Vector3.UP,angle+PI/steps)*Vector3(0.,0.,1.577))
		_t.rod(rib,rib+Vector3.UP*2.237,.074,"alloy")
		_t.rod(rib+Vector3.UP*2.237,rib*.77+Vector3.UP*2.554,.071,"copper")
		# Convex wall strips leave the centre clear for an occupant.
		var part:=Solid.box(_body,centre,Vector3(.621,2.371,.099))
		part.basis=a
	Solid.box(_body,Vector3.UP*.04,Vector3(2.49,.2,2.49))
	Solid.box(_body,Vector3.UP*2.486,Vector3(2.98,.15,2.98))
	_box("dark",0.,1.326,-1.412,1.107,.543,.091)
	_box(tint,-.381,1.402,-1.332,.109,.086,.071)
	_type("O₂    /    REFUGE",Vector3(.048,1.264,-1.343),.00231,Color("f2ece3"))
	_light(Vector3(0.,2.,-.3),Color("ffdfaa"),3.41,2.01)
	_type("LOCK",Vector3(0.,1.56,1.606),.00332,Color("f3ebdb"))

func _gear(k:int,q:Dictionary)->void:
	_instantiate(k,q.p,q.yaw)
	match q.kind:
		"field_tent":_refuge(q.air)
		"rock_jack":
			var h:float=q.height
			for level:float in [.094,h-.114]:
				_box("cold",0.,level,0.,1.24,.197,.72)
				_round("copper",Vector3.UP*level,.514,.262)
			_round("alloy",Vector3.UP*h*.5,.239,h-.115)
			var length:=minf(h*.45,1.52)
			_round("amber",Vector3.UP*length*.55,.354,length)
			for j in 4:_round("dark",Vector3.UP*(length*.7+j*.109),.368,.047)
			_box("dark",0.,1.007,.237,.202,.395,.242)
			_box("glow",0.,1.106,.37,.136,.043,.022)
		"survey_lamp":
			_feet(.617,1.386)
			_box("dark",0.,1.583,0.,.645,.432,.26)
			_box("shell",0.,1.583,-.144,.723,.446,.121)
			for j in 4:_box("glow" if q.air>0. else "frost",-.245+.165*j,1.581,-.218,.14,.35,.057)
			if q.air>0.:
				var cone:=SpotLight3D.new()
				cone.light_color=Color("ffedda")
				cone.light_energy=7.91
				cone.spot_range=32.
				cone.spot_angle=45.
				cone.rotation.x=-.09
				cone.position=Vector3(0.,1.606,-.291)
				cone.distance_fade_enabled=true
				cone.distance_fade_begin=69.
				cone.distance_fade_length=21.
				_parent.add_child(cone)
				_light(Vector3(0.,1.711,-.441),Color("ffd8bb"),5.16,1.07)
		"strata_probe":
			_feet(.574,.71)
			_round("shell",Vector3.UP*.751,.121,1.823)
			for h:float in [.12,.24,1.399,1.512]:_round("copper",Vector3.UP*h,.153,.061)
			_box("amber",0.,1.212,0.,.42,.378,.131)
			_box("enamel",0.,1.235,.082,.354,.291,.048)
			for j in 13:_box("phosphor",-.144+j*.024,1.237,.113,.014,.031+absf(sin(j*.563))*j*.017,.016)
			_round("glow",Vector3.UP*1.666,.138,.074)
		"drop_anchor":
			# Offset both drum and guide shoe from the passenger envelope.
			var end:Vector3=_parent.basis.inverse()*(q.end-q.p)
			_box("dark",.69,.122,0.,.63,.32,.92)
			_box("amber",.69,.509,0.,.51,.552,.48)
			_t.rod(Vector3(.69,.595,0.),Vector3(.55,1.987,-.286),.167,"alloy")
			_round("copper",Vector3(.69,.762,0.),.438,.57,CROSS)
			var run:float=q.p.distance_to(q.end)
			var last_point:=Vector3(.55,1.55,0.)
			for j in range(1,ceili(run)+1):
				var fraction:=float(j)/ceili(run)
				var at:Vector3=Vector3(.55,1.55,0.)+_parent.basis.inverse()*(r.tools.locus(q,fraction)-q.p)
				_t.rod(last_point,at,.034,"amber" if j%5==0 else "alloy")
				last_point=at
			_t.rod(last_point,end+Vector3.RIGHT*.55,.094,"alloy")
			_t.put("box","glow",last_point,Vector3(.149,.191,.149))
			_t.put("box","amber",end+Vector3(.55,.081,0.),Vector3(.412,.188,.47))
	if q.kind not in ["field_tent","drop_anchor"]:
		Solid.box(_body,Vector3.UP*.764,Vector3(.27,1.519,.27))
	if q.kind=="drop_anchor":Solid.box(_body,Vector3(.712,.484,0.),Vector3(.437,1.,.636))
	_t.flush(_parent,true)

func _reel(i:int)->void:
	_instantiate(-11-i,r.story.records[i],.11*i)
	for s:float in [-1.,1.]:
		_box("alloy",s*.523,.363,0.,.117,.948,.323)
		_box("amber",s*.531,1.206,0.,.126,.269,.62)
	_box("rubber",0.,.884,0.,1.217,.969,.712)
	_box("copper",0.,.91,.069,1.119,1.062,.641)
	_box("cold",0.,1.02,.423,.927,.645,.131)
	for side:float in [-1.,1.]:
		_round("alloy",Vector3(side*.276,1.104,.516),.315,.075,CROSS)
		_round("rubber",Vector3(side*.276,1.104,.575),.19,.058,CROSS)
		_round("shell",Vector3(side*.276,1.104,.611),.116,.035,CROSS)
	_type("2038     /     "+Parts.BADGES[i],Vector3(0.,.844,.531),.00228,Color("faddaf"))
	_box("glow" if r.story.progress[i].log else "locator",0.,1.464,.094,.62,.078,.116)
	_light(Vector3(0.,1.79,.69),Color("9ae5eb") if r.story.progress[i].log else Color("cc8044"),4.46,.79)
	Solid.box(_body,Vector3.UP*.812,Vector3(1.29,1.47,.918))
	_t.flush(_parent)

func _works(i:int)->void:
	var q:Dictionary=r.story.progress[i]
	var active:bool=q.phase>=5
	var state:="glow" if active else ("water" if q.phase>=3 else "locator")
	_instantiate(-1-i,r.story.posts[i],-.371*i)
	# A service deck sitting on shanks does not change the height field.
	for s:float in [-1.,1.]:
		for k in 4:
			var z:float=.81-k*1.393
			_round("alloy",Vector3(1.894*s,-.42,z),.216,2.16)
			_round("copper",Vector3(1.894*s,.234,z),.261,.212)
			_box("dark",1.894*s,.481,z,.376,.185,.534)
		_box("alloy",1.885*s,.613,-1.327,.184,.136,5.053)
		_t.rod(Vector3(s*1.888,.71,-3.589),Vector3(s*1.888,1.658,-3.589),.046,"amber")
		_t.rod(Vector3(s*1.888,.71,-.53),Vector3(s*1.888,1.658,-.53),.046,"amber")
		_t.rod(Vector3(s*1.888,1.648,-.53),Vector3(s*1.888,1.658,-3.589),.059,"amber")
	_box("dark",0.,.599,-1.216,3.776,.211,4.869)
	for k in 20:_box("alloy",0.,.695,.957-.221*k,3.701,.036,.172)
	_box("rubber",0.,1.271,.55,2.241,1.116,.806)
	_box("shell",0.,1.358,.756,2.111,.812,.509)
	_box("dark",0.,1.361,1.026,1.94,.649,.046)
	_type(Parts.BADGES[i]+"   /   "+Parts.TITLES[i].to_upper(),Vector3(0.,1.522,1.069),.00256,Color("eadabb"))
	for j in 3:_box(state,-.711+j*.181,1.225,1.063,.158,.078,.056)
	for j in 2:_round("copper",Vector3(.338+j*.346,1.24,1.098),.18,.143,CROSS)
	for s:float in [-1.,1.]:
		var mast:=Vector3(s*1.652,1.617,.975)
		_round("dark",mast,.088,1.876)
		_round("copper",mast+Vector3.UP*.821,.13,.439)
		_round(state,mast+Vector3.UP*1.113,.135,.157)
		if q.phase>=3:
			_t.rod(mast+Vector3.UP*.33,Vector3(s*.82,1.88,-1.019),.101,"copper")
			_box("shell",1.451*s,1.094,.03,.395,.763,.695)
	Solid.box(_body,Vector3(0.,.534,-1.109),Vector3(3.812,1.187,4.551))
	Solid.box(_body,Vector3(0.,1.35,.535),Vector3(2.223,.856,.974))
	Solid.box(_body,Vector3(0.,1.676,-1.922),Vector3(2.911,2.005,2.33))
	match i:
		0:
			for s:float in [-1.,1.]:
				var pos:=Vector3(s*.834,2.147,-2.)
				_round("frost",pos,1.25,2.81)
				_t.put("dome","alloy",pos+Vector3.UP*1.398,Vector3(1.248,1.079,1.241))
				for k in 5:_round("cold",pos+Vector3.UP*(-1.+.493*k),1.278,.113)
				_t.rod(pos+Vector3.UP*1.92,Vector3(0.,4.438,-1.95),.158,"copper")
			if active:
				for j in 5:_round("water" if q.result==0 else "amber",Vector3(0.,1.14+j*.347,-.836),.649,.308)
		1:
			_round("dark",Vector3(0.,2.38,-2.),.627,3.628)
			for n in 2:
				var gimbal:=Basis(Vector3.UP,.13*q.setting.x)*Basis(Vector3.RIGHT,-.631+.066*q.setting.y+n*.28)
				var centre:=Vector3(0.,3.19+n*1.57,-2.)
				for k in 22:
					var a:=gimbal*Basis(Vector3.BACK,k*TAU/22.)
					var u:=centre+a*Vector3(0.,1.567-n*.426,0.)
					_t.put("box","alloy" if not active else ("copper" if q.result else "shell"),u,Vector3(.486-n*.122,.135,.251),a)
					if k%4==0:_t.rod(centre,u,.044,"copper")
				_t.rod(centre-gimbal.z,centre+gimbal.z*1.341,.255,"shell")
				_t.rod(centre+gimbal.z*1.31,centre+gimbal.z*1.49,.297,state)
		2:
			_box("cold",0.,1.364,-1.979,2.679,1.219,2.177)
			for s:float in [-1.,1.]:
				_box("amber",s*1.289,2.646,-1.866,.261,3.739,.363)
				_t.rod(Vector3(1.298*s,1.095,-3.165),Vector3(s*1.298,3.886,-1.839),.14,"alloy")
			_box("dark",0.,4.285,-1.844,3.691,.389,.454)
			for k in 8:_box("locator" if k==q.setting.x else "alloy",-1.146+.323*k,4.261,-1.596,.228,.14,.096)
			if active:
				if q.result:
					for n in 3:_box("shell",-.824+n*.817,2.567,-2.,.739,1.051,1.411)
				else:
					_box("amber",0.,3.654,-1.941,1.887,.619,.183)
					_type("SOUTH    /    484 m",Vector3(0.,3.66,-1.827),.00367,Color("152127"))
		3:
			for j in 2:
				var pos:=Vector3(j*1.352-.669,2.662,-2.366)
				_round("rubber",pos,.894,3.886)
				for k in 14:
					var axis:=Basis(Vector3.UP,PI*k/7.)
					_t.put("box","copper" if active and not q.result else "alloy",pos+axis.z*.559,Vector3(.092,3.448,.27),axis)
				if active and q.result:_round("amber",pos+Vector3.UP*2.064,1.153,.428)
			for j in 7:_round("dark" if not active else "water",Vector3(0.,1.867,-.883-j*.198),1.77,.173,CROSS)
		4:
			for s:float in [-1.,1.]:
				var spot:=Vector3(.844*s,2.118,-1.837)
				_round("shell",spot,1.358,2.661)
				_t.put("dome","cold",spot+Vector3.UP*1.316,Vector3(1.373,.944,1.379))
				_box("dark",spot.x,2.36,-1.231,.767,.664,.278)
				_box(state,spot.x,2.34,-1.08,.678,.032,.055)
				for n in 7:_box(state,spot.x-.206+n*.069,2.34,-1.048,.031,.052+.394*absf(sin(n*PI*.31)),.034)
				_round("copper",spot-Vector3.UP*.814,1.451,.279)
	if active:_light(Vector3(0.,2.737,1.866),Color("b8dedc"),6.,1.67)
	_t.flush(_parent,true)

func refresh()->void:
	last=-1
	due=0.

func tick(dt:float)->void:
	due-=dt
	var s=r.story
	if due>0. and last==s.revision:return
	due=1.
	var at:Vector3=r.w.actor.position
	var nearby:={}
	if r.w.era()>=2:
		for i in 5:
			if at.distance_to(s.posts[i])<DRAW:nearby[-1-i]=true
			if at.distance_to(s.records[i])<83.:nearby[-11-i]=true
	for id in r.kit:
		if at.distance_to(r.kit[id].p)<213.:nearby[id]=true
	for key in views.keys():
		if key not in nearby or last<0 or key<0 and last!=s.revision:
			var node:Node3D=views[key]
			remove_child(node)
			node.queue_free()
			views.erase(key)
	last=s.revision
	for key in nearby:
		if views.has(key):continue
		if key<=-11:_reel(-11-key)
		elif key<0:_works(-1-key)
		else:_gear(key,r.kit[key])

## Photograph the fitted parts with the same fittings and metres used
## in the field. The image never includes the simulation or a pilot.
func plate(key:String)->void:
	if key in Parts.EQUIPMENT:
		r={"tools":preload("res://scripts/frontier/range/equipment.gd").new()}
		_gear(1,{"kind":key,"yaw":PI if key=="survey_lamp" else 0.,"p":Vector3.ZERO,"air":0.,"end":Vector3.ZERO,"height":2.71})
		if key=="drop_anchor":
			_t=Kit.new()
			for j in 8:_round("copper",Vector3(.69,.806,.07-.078*j),.492,.053,CROSS)
			_t.flush(_parent)
		return
	if key=="jump_seats":
		var crew_seat:=preload("res://scripts/frontier/range/cabin.gd").new()
		crew_seat._seat(Vector3(-.449,0.,0.),"water")
		crew_seat._seat(Vector3(.449,0.,0.),"water")
		crew_seat.t.flush(crew_seat)
		add_child(crew_seat)
		return
	for j in 5:
		var y:=j*.245
		match key:
			"storm_lining":
				_box("shell",0.,y,0.,1.235,.228,.923)
				_box("copper",0.,y,.468,1.156,.087,.064)
				for s in [-1.,1.]:_box("dark",.51*s,y,0.,.099,.261,1.023)
			"outrigger":
				_box("alloy",0.,y*.36,0.,1.69,.077,1.074)
				for g in 5:_box("cold",-.64+g*.32,y*.36+.041,0.,.298,.026,1.037)
				_round("copper",Vector3(.762,y*.36,.532),.126,.148,CROSS)
			"field_rack":
				_box("alloy",0.,y,0.,.963,.23,.912)
				_box("dark",0.,y,.453,.866,.181,.072)
				_box("water",-.164,y,.491,.422,.074,.044)
				for g in 3:_round("copper",Vector3(.146+.102*g,y,.485),.068,.048,CROSS)
	_t.flush(self)
