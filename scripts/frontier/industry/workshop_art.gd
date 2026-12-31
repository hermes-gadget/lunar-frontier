extends Node3D
## Fixed assemblies share multi-mesh batches. Only the drive train moves.
## The sealed chamber, guideway and workpiece are visible from either aisle.
const Shops:=preload("res://scripts/frontier/industry/specialists.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
var motion:Array[Dictionary]=[]
var lit:=Node3D.new()
var kind:String
var x:float
var z:float
var h:float

func build(t,m:Dictionary,preview:bool)->void:
	kind=m.kind
	var size:Vector3=m.size
	x=size.x*.5
	z=size.z*.5
	h=size.y
	if not preview:
		var frame:=Solid.fixed(self,"Workshop")
		Solid.box(frame,Vector3.UP*h*.49,size-Vector3(.1,h*.02,.1))
	var accent:="water" if kind in ["pressure_shop","cleanroom","reclaimer"] else "amber"
	t.put("box","dark",Vector3.UP*.28,Vector3(size.x-.34,.42,size.z-.28))
	t.put("box","alloy",Vector3.UP*.52,Vector3(size.x-.15,.12,size.z-.14))
	for side:float in [-1.,1.]:
		for end:float in [-1.,1.]:
			var foot:=Vector3(side*(x-.36),.2,end*(z-.35))
			t.put("tube","rubber",foot,Vector3(.53,.4,.53))
			t.put("tube","copper",foot+Vector3.UP*.22,Vector3(.48,.07,.48))
		# Recessed belt locks and a skirt with lifting sockets.
		var seat:=Vector3(side*(x-.21),.95,0.)
		t.put("box","shell",seat,Vector3(.34,.91,1.42))
		t.put("box","rubber",seat+Vector3.RIGHT*side*.18,Vector3(.05,.69,1.23))
		t.put("box",accent,seat+Vector3(side*.16,.436,0.),Vector3(.09,.087,1.28))
		for i in 7:
			var c:=Vector3((i-3)*(x-.38)/3.,.29,side*(z-.14))
			t.put("box","cold",c,Vector3((x-.6)*.32,.29,.075))
			t.put("box",accent if i in [1,5] else "alloy",c+Vector3.BACK*.05*side,Vector3(.23,.066,.027))
		var pod:=Vector3(-x+.77,1.28,(z-.43)*side)
		t.put("box","shell",pod,Vector3(1.,1.39,.67))
		t.put("box","index",pod+Vector3(0.,.2,side*.34),Vector3(.8,.68,.04))
		for j in 5:
			t.put("box","rubber",pod+Vector3(0.,-.19-.083*j,side*.34),Vector3(.62,.038,.04))
		t.rod(pod+Vector3(-.32,.42,.39*side),pod+Vector3(.08,.42,.39*side),.058,accent)
	t.flush(self,not preview)
	match kind:
		"mill","reclaimer":_rolls(t)
		"foundry":_pour(t)
		"cleanroom":_lab(t)
		"autoclave","pressure_shop":_mandrel(t)
		"machine_shop","coachworks","shipworks":_bridge(t)
	add_child(lit)
	for side:float in [-1.,1.]:
		t.put("box","glow",Vector3(-x+.7,1.433,(z-.059)*side),Vector3(.52,.139,.019))
		for i in 3:t.put("box","phosphor",Vector3(-x+.56+.17*i,1.29,(z-.058)*side),Vector3(.12,.05,.025))
	t.flush(lit)
	sample(m,0.)

func _moving(t,point:Vector3,turn:Vector3,offset:=Vector3.ZERO,phase:=0.)->void:
	var node:=Node3D.new()
	add_child(node)
	node.position=point
	t.flush(node)
	motion.append({"rig":node,"turn":turn,"rest":point,"offset":offset,"phase":phase})

func _rolls(t)->void:
	var shred:=kind=="reclaimer"
	var stations:=3 if shred else 4
	var span:=(x-.63)*2./stations
	for s:float in [-1.,1.]:
		var dz:=s*(z-.69)
		t.put("box","dark",Vector3(0,.81,dz),Vector3(2*x-1.,.45,.33))
		t.put("box","shell",Vector3(0,h-.66,dz),Vector3(2*x-1.,.66,.38))
		t.rod(Vector3(-x+.62,h-.26,dz),Vector3(x-.62,h-.26,dz),.116,"copper")
		for i in stations+1:
			var dx:=-x+.63+i*span
			t.put("box","alloy",Vector3(dx,h*.52,dz),Vector3(.19,h-.51,.27))
			t.put("box","amber" if not shred else "water",Vector3(dx,h-.64,dz+s*.187),Vector3(.23,.52,.067))
	if shred:
		for s:float in [-1.,1.]:
			t.put("box","frost",Vector3(0,h-.7,s*z*.39),Vector3(x*1.36,1.39,.14),Basis(Vector3.RIGHT,.64*s))
			t.put("box","cold",Vector3(s*x*.68,h-.68,0),Vector3(.15,1.17,z*1.14))
	else:
		t.put("box","alloy",Vector3(0,1.71,0),Vector3(x*1.92,.086,z*.86))
	t.flush(self,true)
	for i in stations:
		var dx:=-x+.63+(i+.5)*span
		for s:float in [-1.,1.]:
			if shred and s>0.:continue
			var level:=1.71+s*.49 if not shred else 1.9
			t.rod(Vector3(0,0,-z+.66),Vector3(0,0,z-.66),.83,"alloy")
			for end:float in [-1.,1.]:
				t.rod(Vector3(0,0,end*(z-.86)),Vector3(0,0,end*(z-.43)),.84,"cold")
				t.rod(Vector3(0,0,end*(z-.48)),Vector3(0,0,end*(z-.28)),.52,"copper")
				t.put("box","frost",Vector3(0,0,end*(z-.27)),Vector3(.081,.35,.04))
			for j in 7 if shred else 2:
				var basis:=Basis(Vector3.BACK,TAU*j/(7. if shred else 2.))
				t.put("box","dark" if shred else "copper",basis*Vector3.UP*.41,Vector3(.11,.125 if shred else .035,2*z-1.8),basis)
			var direction:=s if not shred or i%2 else -s
			_moving(t,Vector3(dx,level,0),Vector3.BACK*direction*2.)

func _pour(t)->void:
	for s:float in [-1.,1.]:
		var p:=Vector3(0,h*.46,s*(z-.76))
		t.put("box","dark",p,Vector3(.86,h*.72,.46))
		t.put("box","frost",p+Vector3.BACK*s*.24,Vector3(.73,h*.59,.16))
		t.put("box","amber",p+Vector3(0.,1.25,.34*s),Vector3(.68,.16,.06))
		t.rod(p-Vector3.BACK*.43*s,p+Vector3.BACK*.48*s,.8,"alloy")
		for side:float in [-1.,1.]:
			t.rod(p+Vector3(side*1.22,-2.,0.),p+Vector3(0.,.77,0.),.198,"cold")
		var leg:=Vector3(-x+.38,h*.5,s*.66)
		t.put("tube","alloy",leg,Vector3(.435,h-.34,.435))
		for dy in [-1.6,1.6]:t.put("tube","copper",leg+Vector3.UP*dy,Vector3(.558,.19,.558))
		t.rod(leg+Vector3.UP*2.47,Vector3(.31,h-.43,leg.z),.21,"alloy")
	t.put("box","dark",Vector3(x*.57,.83,0.),Vector3(1.6,.5,1.91))
	t.flush(self,true)
	t.put("tube","dark",Vector3.ZERO,Vector3(2.82,3.51,2.82))
	for i in 12:
		t.put("tube","copper" if i%3 else "amber",Vector3.UP*(i-5.5)*.222,Vector3(2.95,.139,2.95))
	for s in [-1.,1.]:
		t.put("tube","shell",Vector3.UP*s*1.61,Vector3(3.08,.36,3.08))
	t.put("tube","rubber",Vector3.UP*1.8,Vector3(2.67,.1,2.67))
	t.put("box","alloy",Vector3(1.39,1.56,0.),Vector3(1.12,.28,1.1))
	_moving(t,Vector3.UP*h*.49,Vector3.ZERO)
	motion.back().tilt=true

func _mandrel(t)->void:
	var wrapped:=kind=="autoclave"
	var r:=1.32 if wrapped else 1.06
	var y:=2.13
	for s:float in [-1.,1.]:
		var xx:=s*(x-.8)
		t.put("box","dark",Vector3(xx,1.35,0),Vector3(.67,1.6,2.2*r))
		t.rod(Vector3(xx-.36,y,0),Vector3(xx+.36,y,0),2.22*r,"shell")
		t.rod(Vector3(xx-.48,y,0),Vector3(xx+.48,y,0),1.94*r,"cold")
		t.rod(Vector3(xx-.53,y,0),Vector3(xx+.53,y,0),1.61*r,"frost")
		if wrapped:
			for a in 12:
				var p:=Vector3(xx,y+cos(TAU*a/12.)*r*.91,sin(TAU*a/12.)*r*.91)
				t.rod(p-Vector3.RIGHT*.49,p+Vector3.RIGHT*.49,.09,"alloy")
		else:
			for j in 3:
				var q:=Vector3(xx*.61,h-.69,s*(.49*j-.59))
				t.rod(q-Vector3.RIGHT*.58,q+Vector3.RIGHT*.58,.42,"water" if j==1 else "shell")
	for side in [-1.,1.]:
		t.rod(Vector3(-x+.71,1.,side*1.68),Vector3(x-.71,1.,side*1.68),.106,"copper")
	t.flush(self,true)
	var length:=x-1.17
	t.rod(-Vector3.RIGHT*length,Vector3.RIGHT*length,2.*r,"alloy" if not wrapped else "cold")
	for i in 13:
		var dx:=length*(i-6)/6.
		if wrapped or i%3==0:
			t.rod(Vector3(dx-.05,0,0),Vector3(dx+.05,0,0),2.*r+.07,"copper" if wrapped else "water")
	for a in 5:
		var radial:=Basis(Vector3.RIGHT,TAU*a/5.)
		t.put("box","frost",radial*Vector3.UP*r,Vector3(length*1.87,.034,.059),radial)
	_moving(t,Vector3.UP*y,Vector3.RIGHT)
	t.put("box","shell",Vector3.ZERO,Vector3(.57,.47,.68))
	t.put("box","amber",Vector3.UP*.21,Vector3(.496,.103,.65))
	t.rod(Vector3.ZERO,Vector3.DOWN*.44,.25,"dark")
	_moving(t,Vector3.UP*(y+r+.5),Vector3.ZERO,Vector3.RIGHT*(length-.28))

func _lab(t)->void:
	var panel_z:=z-.62
	t.put("box","shell",Vector3(0,1.01,0),Vector3(x*1.62,.94,z*1.32))
	t.put("box","cold",Vector3(0,h-.97,0),Vector3(x*1.65,.3,z*1.4))
	for side in [-1.,1.]:
		for sign_x in [-1.,1.]:
			var p:=Vector3(sign_x*(x-.87),h*.47,side*panel_z)
			t.put("box","alloy",p,Vector3(.28,h-.93,.28))
			t.put("box","shell",p,Vector3(.32,h-.97,.19))
		t.put("box","dark",Vector3(0,h*.5,side*(panel_z-.23)),Vector3(2*x-1.48,h*.37,.05))
		for i in 9:
			var p:=Vector3((i-4)*.49,h*.51,side*(panel_z-.09))
			t.put("box","cold",p,Vector3(.476,h*.36,.24))
			t.put("box","water",p+Vector3(0,h*.179,side*.12),Vector3(.468,.06,.056))
		t.rod(Vector3(-x+.72,1.43,side*panel_z),Vector3(x-.72,1.43,side*panel_z),.2,"alloy")
	for j in 4:
		var air:=Vector3((j-1.5)*1.36,h-.51,0.)
		t.put("box","frost",air,Vector3(1.28,.66,3.74))
		for i in 12:t.put("box","dark",air+Vector3(0,.332,(i-5.5)*.254),Vector3(.97,.044,.1))
	t.flush(self,true)
	for side in [-1.,1.]:
		t.put("box","shell",Vector3.ZERO,Vector3(.65,2.07,.25))
		t.put("box","water",Vector3(0,.69,.159*side),Vector3(.45,.35,.105))
		t.put("box","dark",Vector3(0,-.25,.127*side),Vector3(.54,.65,.123))
		_moving(t,Vector3(0,2.58,side*(panel_z+.22)),Vector3.ZERO,Vector3.RIGHT*1.8,side*PI*.5)

func _bridge(t)->void:
	var tall:=kind=="shipworks"
	var vehicle:=kind=="coachworks"
	var width:=minf(x*.46,1.82)
	for side:float in [-1.,1.]:
		var dz:=side*(z-.55)
		t.put("box","dark",Vector3(0,h-.71,dz),Vector3(2*x-.52,.56,.56))
		t.put("box","copper",Vector3(0,h-.58,dz+side*.29),Vector3(2*x-.69,.115,.074))
		var span:=3 if tall or vehicle else 2
		for i in span+1:
			var dx:=(2.*i/span-1.)*(x-.71)
			t.put("box","alloy",Vector3(dx,h*.48,dz),Vector3(.39,h-.68,.37))
			t.put("box","shell",Vector3(dx,h*.49,dz+.15*side),Vector3(.52,h-.94,.23))
			for y in [.24,.83]:t.put("box","amber",Vector3(dx,y*h,dz+.26*side),Vector3(.56,.27,.09))
			if i and (tall or vehicle):
				t.rod(Vector3(dx-.14,h-.88,dz),Vector3(dx-1.3,h-2.02,dz),.25,"cold")
		t.rod(Vector3(-x+.81,h-.32,dz),Vector3(x-.81,h-.32,dz),.14,"alloy")
		if vehicle:
			for i in 3:
				var centre:=Vector3((i-1)*x*.48,1.38,dz*.58)
				t.rod(centre-Vector3.BACK*.4,centre+Vector3.BACK*.4,1.51,"rubber")
				t.rod(centre-Vector3.BACK*.45,centre+Vector3.BACK*.45,1.08,"alloy")
				t.rod(centre-Vector3.BACK*.52,centre+Vector3.BACK*.52,.64,"copper")
	if tall:
		var q:=Vector3.UP*(width+1.)
		t.rod(q-Vector3.RIGHT*x*.75,q+Vector3.RIGHT*x*.75,width*2.,"shell")
		for i in 7:
			var centre:=q+Vector3.RIGHT*(i-3)*x*.232
			t.rod(centre-Vector3.RIGHT*.122,centre+Vector3.RIGHT*.122,width*2.+.24,"copper" if i in [1,5] else "cold")
		t.rod(q-Vector3.RIGHT*x*.79,q+Vector3.RIGHT*x*.79,width*1.75,"dark")
	else:
		t.put("box","cold",Vector3(0,1.085,0),Vector3(x*1.47,1.,z))
		t.put("box","shell",Vector3(0,1.62,0),Vector3(x*1.29,.21,z*1.15))
		for i in 9:t.put("box","alloy",Vector3((i-4)*x*.144,1.85,0),Vector3(.096,.21,z*.91))
	t.flush(self,true)
	t.put("box","amber",Vector3.ZERO,Vector3(.77,.51,z*2.-.4))
	t.put("box","shell",Vector3(0,-.52,0),Vector3(1.16,.81,1.66))
	var length:=h-.81-(4.82 if tall else 2.12)
	t.rod(Vector3.DOWN*.62,Vector3.DOWN*length,.45,"alloy")
	t.rod(Vector3.DOWN*(length-.26),Vector3.DOWN*length,.65,"copper")
	_moving(t,Vector3.UP*(h-.38),Vector3.ZERO,Vector3.RIGHT*(x-.98))

func sample(m:Dictionary,elapsed:float)->void:
	lit.visible=m.get("powered",false)
	var angle:float=m.get("progress",0.)*TAU
	if m.get("running",false) and m.progress>0.:angle+=elapsed*TAU
	for drive in motion:
		var node:Node3D=drive.rig
		node.position=drive.rest+drive.offset*sin(angle+drive.phase)
		node.rotation=drive.turn*angle
		if drive.get("tilt",false):node.rotation.z=-.62*pow(maxf(0.,-sin(angle)),2.)
