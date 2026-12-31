extends Node3D
## A long pressure tub between two outboard bogie trains. All coordinates
## are local to the contact patch centre. The physical deck remains level
## with the hatch sill and the suits stay on the dirty side of the seal.
const Kit:=preload("res://scripts/frontier/industry/fittings.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const AXLES:=[-4.23,-1.72,1.72,4.23]
const GAUGE:=2.335
const R:=.752
const CROSS:=1.570796327
const OCHRE:=Color("ff9343")
const FOAM:=Color("bcece3")
var shell:StaticBody3D
var driving:=false
var folded:=false
var rims:Array[Node3D]=[]
var sails:Array[Node3D]=[]
var drawers:Node3D
var gauges:Label3D
var lamp:OmniLight3D
var _modules:=[]
var _deploy:=0.
var _t:=0.
var _preview:=false
var t:=Kit.new()

func _b(f:String,p:Vector3,s:Vector3,ax:=0.,az:=0.)->void:
	t.put("box",f,p,s,Basis(Vector3.RIGHT,ax)*Basis(Vector3.BACK,az))

func _tag(node:Node3D,word:String,p:Vector3,turn:float,px:float,hue:=FOAM)->Label3D:
	var l:=Label3D.new()
	l.text=word
	l.position=p
	l.rotation.y=turn
	l.font_size=56
	l.modulate=hue
	l.pixel_size=px
	l.outline_size=2
	l.outline_modulate=Color("16272d")
	l.visibility_range_end=38.
	l.double_sided=false
	l.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(l)
	return l

func _tyre(s:float,z:float)->void:
	var rim:=Node3D.new()
	rim.position=Vector3(s*GAUGE,R,z)
	rim.name="Drive%02d"%rims.size()
	add_child(rim)
	rims.append(rim)
	var hoop:=Kit.new()
	var axle:=Basis(Vector3.BACK,CROSS)
	for spec:Array in [["rubber",.0,1.43,.72],["dark",.34,1.29,.12],["alloy",.39,1.15,.06],
			["rubber",.43,1.03,.04],["copper",.462,.73,.037],["dark",.48,.61,.12],["shell",.54,.49,.08]]:
		hoop.put("tube",spec[0],Vector3(spec[1]*s,0.,0.),Vector3(spec[2],spec[3],spec[2]),axle)
	for n in 24:
		var turn:=Basis(Vector3.RIGHT,n*TAU/24.)
		for hand:float in [-1.,1.]:
			hoop.put("box","dark",turn*Vector3(.18*hand,.725,.032*hand),Vector3(.39,.052,.102),turn*Basis(Vector3.UP,hand*.32))
		if n%3:continue
		hoop.put("box","alloy",turn*Vector3(.45*s,.416,0.),Vector3(.064,.18,.084),turn)
		hoop.put("tube","dark",turn*Vector3(.59*s,.188,0.),Vector3(.045,.036,.045),axle)
	hoop.put("box","amber",Vector3(.599*s,.067,0.),Vector3(.015,.22,.054))
	hoop.flush(rim)
	var top:=Vector3(1.33*s,1.22,z)
	t.rod(top,Vector3(2.25*s,.74,z),.34,"alloy")
	for hand:float in [-1.,1.]:
		t.rod(top+Vector3(0.,0.,.68*hand),Vector3(2.13*s,.74,z),.12,"copper")
	_b("dark",Vector3(GAUGE*s,1.73,z),Vector3(1.05,.095,1.42))
	for edge:float in [-1.,1.]:
		_b("shell",Vector3(GAUGE*s,1.52,z+.93*edge),Vector3(1.01,.09,.64),.75*edge)

func _glass()->void:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(.39,.73,.85,.106)
	mat.roughness=.17
	mat.metallic=.24
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var pane:=MeshInstance3D.new()
	var skin:=BoxMesh.new()
	skin.material=mat
	skin.size=Vector3(4.39,1.51,.029)
	pane.mesh=skin
	pane.position=Vector3(0.,3.09,-5.531)
	pane.rotation.x=.22
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)

func _tub()->void:
	_b("dark",Vector3(0.,.925,0.),Vector3(3.49,.84,10.54))
	_b("alloy",Vector3(0.,1.4,0.),Vector3(3.84,.24,11.45))
	_b("rubber",Vector3(0.,1.51,0.),Vector3(2.82,.05,11.2))
	for i in 19:
		for x:float in [-.48,.48]:
			var p:=Vector3(x,1.533,-5.13+.57*i)
			_b("dark",p,Vector3(.94,.014,.554))
			_b("copper",p+Vector3(signf(x)*.405,.011,0.),Vector3(.036,.007,.55))
	_b("shell",Vector3(0.,4.185,.05),Vector3(4.24,.285,10.69))
	_b("enamel",Vector3(0.,4.024,0.),Vector3(2.14,.08,10.09))
	_b("alloy",Vector3(0.,4.363,.15),Vector3(3.02,.156,9.8))
	for s:float in [-1.,1.]:
		for z:float in AXLES:_tyre(s,z)
		_b("shell",Vector3(s*1.96,1.8,0.),Vector3(.6,.5,11.5))
		_b("copper",Vector3(s*2.22,2.09,0.),Vector3(.185,.18,11.44))
		_b("dark",Vector3(s*2.1,2.945,.0),Vector3(.225,1.87,10.81))
		_b("shell",Vector3(s*2.0,3.925,.03),Vector3(.74,.46,10.77),0.,.59*s)
		_b("dark",Vector3(s*2.28,3.6,.14),Vector3(.22,.18,10.63))
		t.rod(Vector3(s*2.49,3.76,-4.85),Vector3(s*2.49,3.76,4.9),.069,"alloy")
		for j in 6:
			var z:float=-4.49+j*1.8
			_b("shell",Vector3(s*2.239,2.89,z),Vector3(.17,1.35,1.758))
			_b("amber" if j==1 else "cold",Vector3(s*2.339,2.441,z),Vector3(.065,.322,1.751))
			_b("alloy",Vector3(s*2.36,2.902,z+.791),Vector3(.18,1.98,.08))
			t.rod(Vector3(s*2.41,3.696,z+.791),Vector3(s*1.87,4.352,z+.791),.106,"alloy")
			_b("glow",Vector3(s*2.339,2.16,z),Vector3(.056,.09,.309))
			_b("shell",Vector3(s*1.618,3.775,z),Vector3(1.04,.37,1.737))
			_b("dark",Vector3(s*1.082,3.676,z),Vector3(.04,.069,.434))
			_b("glow",Vector3(s*.99,3.934,z),Vector3(.147,.054,1.56))
			if j in [1,3]:
				_b("enamel",Vector3(s*2.366,3.02,z),Vector3(.113,.744,1.34))
				for k in 7:_b("alloy",Vector3(s*2.438,2.747+.09*k,z),Vector3(.1,.039,1.204),0.,s*.26)
		for j in 22:
			_b("cold",Vector3(s*.732,4.469,-4.48+.433*j),Vector3(1.319,.036,.414))
		_b("dark",Vector3(1.748*s,4.448,0.),Vector3(.383,.21,9.97))
		for z:float in [-4.3,-2.,.3,2.6,4.56]:
			t.rod(Vector3(2.44*s,1.985,z),Vector3(2.44*s,2.45,z),.041,"alloy")
		if not _preview:_tag(self,"W 8    /    WAYFARER",Vector3(s*2.337,3.02,.92),s*CROSS,.00315,Color("203842"))
	# Forward pressure bulkhead, windscreen mullions and armoured chin.
	_b("shell",Vector3(0.,1.96,-5.497),Vector3(4.44,.956,.448))
	_b("dark",Vector3(0.,1.76,-5.75),Vector3(4.483,.24,.262))
	_b("amber",Vector3(0.,1.46,-5.68),Vector3(2.88,.32,.487))
	_b("dark",Vector3(0.,2.378,-5.497),Vector3(4.46,.138,.71))
	_b("dark",Vector3(0.,3.849,-5.37),Vector3(4.386,.24,.3))
	_b("shell",Vector3(0.,4.022,-5.45),Vector3(4.42,.166,.642))
	_glass()
	for s:float in [-1.,1.]:
		for x:float in [1.335,2.143]:
			_b("alloy",Vector3(x*s,3.105,-5.536),Vector3(.126 if x<2. else .26,1.678,.187),.22)
		_b("cold",Vector3(1.665*s,2.069,-5.74),Vector3(.885,.308,.206))
		_b("glow",Vector3(1.665*s,2.098,-5.85),Vector3(.7,.176,.036))
		_b("locator",Vector3(1.83*s,3.986,-5.8),Vector3(.345,.084,.08))
		_b("copper",Vector3(1.015*s,1.4,-5.92),Vector3(.202,.214,.186))
	# Downward working lamps and twin recovery eyes. Leave the centre
	# of the windscreen clear for the driver to follow a low ridge.
	for s:float in [-1.,1.]:
		_b("dark",Vector3(2.14*s,2.747,-5.555),Vector3(.285,.266,.35))
		_b("copper",Vector3(2.14*s,2.751,-5.76),Vector3(.217,.203,.086))
		_b("cold",Vector3(2.14*s,2.747,-5.826),Vector3(.148,.138,.065))
		_b("rubber",Vector3(1.827*s,1.359,-5.777),Vector3(.645,.217,.291))
		_b("amber",Vector3(1.814*s,1.338,-5.948),Vector3(.376,.167,.092))
		t.rod(Vector3(1.281*s,1.757,-5.967),Vector3(1.281*s,2.383,-5.967),.064,"alloy")
		_b("dark",Vector3(2.235*s,3.058,-4.414),Vector3(.251,.937,1.194))
		_b("cold",Vector3(2.382*s,3.113,-4.41),Vector3(.066,.71,1.04))
		for mark in 5:
			_b("amber",Vector3((1.392+.091*mark)*s,2.275,5.921),Vector3(.047,.203,.041),0.,.39)
			_b("dark",Vector3(1.486*s,4.456,3.58+.212*mark),Vector3(.524,.093,.093))
	# Low-profile navigation unit, patch antenna and insulated conduits.
	t.put("tube","dark",Vector3(-.97,4.547,-4.295),Vector3(1.422,.174,1.422))
	t.put("tube","copper",Vector3(-.97,4.661,-4.295),Vector3(1.237,.082,1.237))
	t.put("dome","shell",Vector3(-.97,4.654,-4.295),Vector3(1.187,.479,1.187))
	_b("alloy",Vector3(.979,4.59,-4.296),Vector3(1.322,.236,.847))
	_b("dark",Vector3(.969,4.782,-4.305),Vector3(1.174,.209,.681))
	for x:float in [.586,.972,1.341]:
		t.put("tube","water",Vector3(x,4.768,-4.667),Vector3(.181,.09,.181),Basis(Vector3.RIGHT,CROSS))
	_b("cold",Vector3(.717,1.84,-5.765),Vector3(1.213,.29,.226))
	for i in 10:
		_b("alloy",Vector3(.205+i*.116,1.871,-5.906),Vector3(.039,.228,.065))
	if not _preview:_tag(self,"W  8",Vector3(-.562,2.133,-5.743),PI,.0061,Color("26373b"))
	# Rear lock and a short gilded service ladder on each side.
	_b("shell",Vector3(0.,2.952,5.359),Vector3(4.24,2.346,.279))
	for i in 3:
		t.put("tube",["dark","copper","alloy"][i],Vector3(0.,2.85,5.52+.122*i),Vector3(2.485-i*.163,.2,2.485-i*.163),Basis(Vector3.RIGHT,CROSS))
	for s:float in [-1.,1.]:
		_b("dark",Vector3(.486*s,2.855,5.879),Vector3(.954,1.44,.08))
		_b("amber",Vector3(.54*s,2.228,5.933),Vector3(.788,.135,.056))
		for x:float in [1.29,1.89]:
			t.rod(Vector3(x*s,.476,5.839),Vector3(x*s,3.973,5.839),.088,"alloy")
		for j in 9:_b("alloy",Vector3(s*1.59,.61+.41*j,5.837),Vector3(.62,.075,.121))
		_b("locator",Vector3(2.044*s,2.87,5.543),Vector3(.127,.417,.057))
		_b("dark",Vector3(1.38*s,2.696,5.177),Vector3(1.21,2.26,.186))
		_b("alloy",Vector3(.714*s,2.674,5.003),Vector3(.077,2.25,.111))
		_b("copper",Vector3(.333*s,2.622,5.151),Vector3(.643,2.13,.109))
	if not _preview:
		_tag(self,"SUITPORT    01",Vector3(0.,3.174,5.94),0.,.00367)
		_tag(self,"EVA     /     01",Vector3(0.,3.277,5.072),PI,.0032)

func _seat(at:Vector3,accent:String)->void:
	_b("dark",at+Vector3(0.,.275,0.),Vector3(.585,.536,.644))
	_b("cold",at+Vector3(0.,.482,0.),Vector3(.812,.159,.743))
	_b("dark",at+Vector3(0.,.985,.37),Vector3(.799,1.09,.195),.12)
	_b(accent,at+Vector3(0.,1.358,.217),Vector3(.592,.19,.126),.12)
	for hand:float in [-1.,1.]:
		_b("alloy",at+Vector3(.389*hand,.576,-.182),Vector3(.072,.369,.107))
		_b("rubber",at+Vector3(.389*hand,.762,-.077),Vector3(.1,.081,.552))
		_b(accent,at+Vector3(.218*hand,1.003,.233),Vector3(.055,.75,.026),.12)

func _salon()->void:
	_seat(Vector3(0.,1.54,-3.41),"amber")
	_b("dark",Vector3(0.,2.003,-4.686),Vector3(3.476,.705,.94))
	_b("rubber",Vector3(0.,2.322,-4.452),Vector3(3.451,.334,.591))
	_b("cold",Vector3(0.,2.537,-4.893),Vector3(1.623,.267,.271))
	_b("alloy",Vector3(0.,2.694,-4.863),Vector3(1.697,.055,.396))
	_b("index",Vector3(0.,2.561,-4.715),Vector3(1.477,.207,.11))
	gauges=_tag(self,"P     /     PARK",Vector3(0.,2.567,-4.644),0.,.00139)
	for j in 18:
		var pos:=Vector3(-.611+.072*j,2.484,-4.653)
		_b("phosphor" if j<15 else "locator",pos,Vector3(.053,.013,.019))
	for s:float in [-1.,1.]:
		_b("enamel",Vector3(s*.794,2.559,-4.69),Vector3(.088,.255,.123))
		_b("locator",Vector3(s*.796,2.608,-4.62),Vector3(.053,.081,.023))
	for hand:float in [-1.,1.]:
		for j in 6:
			_b("locator" if j==0 else "glow",Vector3(hand*(.813+j*.113),2.39,-4.127),Vector3(.084,.044,.063))
		t.rod(Vector3(hand*.309,2.19,-4.315),Vector3(hand*.309,2.277,-3.97),.053,"alloy")
		t.rod(Vector3(hand*.309,2.222,-3.97),Vector3(hand*.309,2.386,-3.97),.077,"rubber")
	# Isolated cots along the port wall with quilted blankets and restraint tapes.
	_b("dark",Vector3(-1.602,2.52,-.98),Vector3(.889,1.964,2.293))
	for j in 2:
		var h:=1.61+.931*j
		_b("alloy",Vector3(-1.386,h,-.98),Vector3(1.166,.137,2.388))
		_b("shell",Vector3(-1.361,h+.184,-.98),Vector3(1.041,.239,2.219))
		_b("cold",Vector3(-1.37,h+.237,-.805),Vector3(1.086,.263,1.674))
		for k in 9:_b("cold",Vector3(-1.369,h+.348,-1.532+.18*k),Vector3(1.054,.078,.164))
		for z:float in [-1.358,-.291]:_b("amber",Vector3(-1.364,h+.274,z),Vector3(1.139,.277,.078))
		_b("frost",Vector3(-1.334,h+.387,-1.838),Vector3(.884,.175,.37))
		_tag(self,"B  /  0%d"%(2-j),Vector3(-.789,h,-.113),CROSS,.0017)
	# Sample drawer, inspection hood, vials and readout.
	_b("shell",Vector3(1.509,1.937,-1.065),Vector3(.952,.777,2.239))
	_b("alloy",Vector3(1.506,2.358,-1.068),Vector3(1.113,.117,2.28))
	_b("dark",Vector3(1.941,2.923,-1.065),Vector3(.116,1.048,2.292))
	_b("index",Vector3(1.85,2.976,-1.59),Vector3(.117,.586,.943))
	_tag(self,"ASSAY     /    08",Vector3(1.766,3.147,-1.602),-CROSS,.0017)
	for j in 19:
		var high:=.042+absf(sin(.29*j)*cos(.47*j))*.267
		_b("phosphor" if j%4 else "locator",Vector3(1.772,2.779+high*.5,-1.983+j*.043),Vector3(.014,high,.028))
	for j in 6:
		var spot:=Vector3(1.426,2.567,-.824+.119*j)
		t.put("tube","water",spot,Vector3(.089,.319,.089))
		t.put("tube","copper",spot+Vector3.UP*.135,Vector3(.107,.064,.107))
	_b("cold",Vector3(1.405,2.443,-.53),Vector3(.26,.114,.787))
	# sealed samples and spare pressure garments flanking the lock.
	for s:float in [-1.,1.]:
		for j in 2:
			var z:=2.981+.948*j
			_b("dark",Vector3(s*1.576,2.536,z),Vector3(.961,1.959,.936))
			if s>0.:
				_b("shell",Vector3(1.182,2.47,z),Vector3(.422,1.183,.681))
				t.put("dome","alloy",Vector3(1.136,3.158,z),Vector3(.546,.528,.552))
				t.put("dome","cold",Vector3(.967,3.185,z),Vector3(.313,.346,.499))
				_b("amber",Vector3(.94,2.593,z),Vector3(.092,.122,.542))
			else:
				for k in 4:
					var pos:=Vector3(-1.055,1.854+.444*k,z)
					_b("shell" if k%2 else "alloy",pos,Vector3(.221,.411,.845))
					_b("copper",pos+Vector3(.116,.021,0.),Vector3(.066,.06,.263))
		_tag(self,"SUIT RACK" if s>0. else "CARGO     /    1.65 T",Vector3(s*1.041,3.488,3.472),-s*CROSS,.0027,OCHRE)
	lamp=OmniLight3D.new()
	lamp.position=Vector3(0.,3.811,-.16)
	lamp.omni_range=7.
	lamp.light_color=Color("ffe3c1")
	lamp.light_energy=3.4
	lamp.omni_attenuation=.72
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=15.
	lamp.distance_fade_length=5.
	add_child(lamp)

func refit(list:Array)->void:
	if is_instance_valid(drawers):
		remove_child(drawers)
		drawers.queue_free()
	drawers=Node3D.new()
	add_child(drawers)
	_modules=list.duplicate()
	t=Kit.new()
	for s:float in [-1.,1.]:
		var j:=0 if s<0. else 1
		var what:String=list[j] if list.size()>j else ""
		if what=="jump_seats":
			# The pallet faces inwards so the knees clear the assay bench
			# and the second seat. Build the pair in their own local frame.
			var pallet:=Node3D.new()
			drawers.add_child(pallet)
			pallet.position=Vector3(1.394*s,1.54,1.321)
			pallet.rotation.y=CROSS*s
			var rack:=t
			t=Kit.new()
			for k in 2:_seat(Vector3((.5-k)*s*1.149,0.,0.),"water")
			t.flush(pallet)
			t=rack
			_tag(drawers,"MEDICAL    •    02",Vector3(s*1.257,3.492,1.32),-s*CROSS,.00255)
		else:
			for z:float in [.207,2.447]:
				_b("alloy",Vector3(s*1.17,2.521,z),Vector3(.121,1.966,.112))
			_b("cold",Vector3(1.773*s,2.454,1.334),Vector3(.451,1.67,2.226))
			for n in 3:
				var h:=1.725+n*.633
				_b("dark",Vector3(s*1.524,h,1.322),Vector3(.931,.143,2.221))
				if what.is_empty():continue
				for k in 3:
					var p:=Vector3(s*1.435,h+.321,.594+k*.705)
					_b("copper" if what=="storm_lining" else "shell",p,Vector3(.648,.481,.665))
					_b("enamel",p-Vector3(s*.338,0.,0.),Vector3(.059,.132,.547))
					_b("glow",p-Vector3(s*.375,0.,.16),Vector3(.046,.069,.07))
			if not _preview:_tag(drawers,what.replace("_","  ").to_upper() if what else "SOCKET     0%d"%(j+1),Vector3(s*1.037,3.387,1.325),-s*CROSS,.00251,OCHRE)
		if what=="storm_lining":
			for k in 7:_b("shell",Vector3(-s*2.527,2.983,-1.777+k*.531),Vector3(.193,.897,.477))
		if what=="field_rack":
			t.put("tube","alloy",Vector3(1.198,4.571,3.689),Vector3(.487,.244,.487))
			t.put("tube","copper",Vector3(1.198,4.769,3.689),Vector3(.247,.267,.247))
			_b("dark",Vector3(1.198,4.944,3.689),Vector3(1.041,.139,.317))
			_b("glow",Vector3(1.512,4.944,3.511),Vector3(.29,.105,.063))
	t.flush(drawers)
	for sail:Node3D in sails:sail.visible="outrigger" in list

func assemble(car:Dictionary,preview:bool)->void:
	_preview=preview
	name="FieldLaboratory"
	_tub()
	if not preview:
		_salon()
		shell=Solid.fixed(self,"PressureDeck")
		shell.set_meta("piece_id",car.id)
		shell.collision_layer=4
		Solid.box(shell,Vector3(0.,1.017,0.),Vector3(3.917,1.046,11.44))
		Solid.box(shell,Vector3(0.,4.22,0.),Vector3(4.491,.476,10.63))
		Solid.box(shell,Vector3(0.,2.797,-5.3),Vector3(4.476,2.667,.619))
		Solid.box(shell,Vector3(0.,2.811,5.453),Vector3(4.439,2.755,.771))
		Solid.box(shell,Vector3(0.,2.079,-3.481),Vector3(.767,1.063,1.199))
		for s:float in [-1.,1.]:
			Solid.box(shell,Vector3(s*2.022,2.86,0.),Vector3(.681,2.226,11.124))
			Solid.box(shell,Vector3(s*1.513,2.517,1.164),Vector3(1.271,2.011,6.911))
			Solid.box(shell,Vector3(s*2.293,1.094,0.),Vector3(1.008,1.816,9.957))
	t.flush(self)
	for s:float in [-1.,1.]:
		var wing:=Node3D.new()
		add_child(wing)
		wing.position=Vector3(s*1.947,4.633,.24)
		sails.append(wing)
		var panel:=Kit.new()
		panel.put("box","alloy",Vector3(s*1.478,0.,0.),Vector3(3.,.114,6.697))
		for k in 14:panel.put("box","cold",Vector3(s*1.47,.068,-3.08+k*.474),Vector3(2.933,.064,.441))
		for edge in [-1.,1.]:
			panel.put("box","dark",Vector3(s*1.496,-.077,edge*3.147),Vector3(2.978,.078,.169))
		for edge in 5:
			panel.put("box","shell",Vector3(s*1.481,-.084,-2.484+edge*1.248),Vector3(2.927,.063,.159))
		panel.flush(wing)
	refit(car.get("modules",[]))
	sample(0.,car,0.,0.,PackedFloat32Array())

func sample(dt:float,c:Dictionary,spin:float,turn:float,sag:PackedFloat32Array)->void:
	if _modules!=c.get("modules",[]):refit(c.modules)
	_deploy=move_toward(_deploy,0. if folded else 1.,dt*.88)
	for i in sails.size():
		var wing:=sails[i]
		wing.rotation.z=(1. if i else -1.)*(1.-smoothstep(.0,1.,_deploy))*PI
		wing.position.y=4.672+.211*i
	for i in rims.size():
		var wheel:=rims[i]
		var lock:float=[.355,.146,-.146,-.355][i/2]
		wheel.rotation=Vector3(spin,-turn*lock,0.)
		wheel.position.y=R+(sag[i] if i<sag.size() else 0.)
	if _preview:return
	_t-=dt
	if _t>0.:return
	_t=.145
	lamp.light_energy=3.4 if c.energy>.0 else .32
	gauges.text="%02d  km/h     %02d%%      %02d:%02d"%[absf(c.speed)*3.6,c.energy*100./48.,int(c.air)/60,int(c.air)%60] if driving else "PARK     /     %02d%%     •     %02d:%02d"%[c.energy*100./48.,int(c.air)/60,int(c.air)%60]
