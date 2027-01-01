extends Node3D
## Brick red thermal pipework, white ceramic headstocks, cyan return
## lines. Moving panels share the same support geometry in the catalogue.
const Utility:=preload("res://scripts/frontier/industry/utilities.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
var carrier:=Node3D.new()
var light:=Node3D.new()
var kind:String
var size:Vector3

func build(t,m:Dictionary,preview:bool)->void:
	kind=m.kind
	size=m.size
	var x:=size.x*.5
	var z:=size.z*.5
	add_child(carrier)
	add_child(light)
	t.put("box","dark",Vector3.UP*.32,Vector3(size.x-.22,.35,size.z-.22))
	t.put("box","alloy",Vector3.UP*.54,Vector3(size.x-.42,.12,size.z-.42))
	for s:float in [-1.,1.]:
		for h:float in [-1.,1.]:
			var at:=Vector3((x-.47)*s,.22,(z-.47)*h)
			t.put("tube","rubber",at,Vector3(.78,.44,.78))
			t.put("tube","amber",at+Vector3.UP*.22,Vector3(.73,.13,.73))
		for i in 5:
			t.put("box","amber",Vector3(s*(x-.14),.355,(i-2)*.31),Vector3(.05,.25,.135),Basis(Vector3.RIGHT,.34))
	var kiosk:=Vector3(-x+.72,1.19,z-.54)
	t.put("box","enamel",kiosk,Vector3(1.,1.38,.6))
	t.put("box","shell",kiosk+Vector3.UP*.69,Vector3(1.12,.13,.74))
	t.put("box","amber",kiosk+Vector3(.336,.02,.34),Vector3(.071,.52,.055))
	for i in 3:t.put("box","alloy",kiosk+Vector3(-.29+i*.16,-.36,.31),Vector3(.1,.1,.05))
	t.flush(self,not preview)
	for i in 3:t.put("box","glow",kiosk+Vector3(-.23+i*.17,.17,.31),Vector3(.135,.36-i*.066,.06))
	t.flush(light)
	match kind:
		"beam_dish","rectenna","heliostat":_tracker(t,preview)
		"substation":_coils(t)
		"solar_tower":_spire(t)
		"reactor_hall","reactor_pod":_nuclear(t)
		"district_heat":_exchanger(t)
	t.flush(self,not preview)
	if not preview:
		var body:=Solid.fixed(self,"Plant")
		if kind in ["heliostat","beam_dish","rectenna"]:
			Solid.box(body,Vector3.UP*.29,Vector3(size.x-.12,.58,size.z-.12))
			Solid.box(body,carrier.position*.5,Vector3(2.1,carrier.position.y,2.1))
			Solid.box(body,kiosk,Vector3(1.1,1.43,.7))
			# A low tracking mirror sweeps an area a person cannot enter.
			if kind=="heliostat":Solid.box(body,Vector3.UP*2.33,Vector3(5.62,3.5,4.62))
		elif kind=="solar_tower":
			Solid.box(body,Vector3.UP*2.42,Vector3(6.1,4.84,6.1))
			Solid.box(body,Vector3.UP*11.,Vector3(3.45,22.,3.45))
		else:Solid.box(body,Vector3.UP*size.y*.49,size-Vector3(.14,.04,.14))
	sample(m,Vector3(.18,.52,.83),Vector3(.44,.17,.88),0.)

func _coils(t)->void:
	for i in 3:
		var at:=Vector3((i-1)*1.24,0.,-.12)
		t.put("box","cold",at+Vector3.UP*1.28,Vector3(1.1,1.35,1.96))
		t.put("box","shell",at+Vector3.UP*2.,Vector3(1.16,.21,2.04))
		for n in 9:
			t.put("box","alloy",at+Vector3((n-4)*.12,1.3,0),Vector3(.046,1.,2.18))
		for s:float in [-1.,1.]:
			at.z=s*.58
			t.put("tube","rubber",at+Vector3.UP*2.98,Vector3(.231,1.83,.231))
			for j in 7:t.put("tube","shell",at+Vector3.UP*(2.36+j*.2),Vector3(.46,.088,.46))
			t.put("tube","copper",at+Vector3.UP*3.94,Vector3(.32,.21,.32))
		t.rod(Vector3(at.x,3.97,-.58),Vector3(at.x,3.97,.58),.12,"copper")
		t.put("box","amber",Vector3(at.x,2.,1.),Vector3(.44,.15,.12))

func _tracker(t,preview:bool)->void:
	var h:=size.y*.62
	carrier.position=Vector3.UP*h
	for spec in [[1.,.8,3.,"dark"],[1.32,.16,2.4,"amber"],[(h+1.15)*.5,h-1.2,1.5,"shell"],[h-.31,.32,2.1,"enamel"]]:
		t.put("tube",spec[3],Vector3.UP*spec[0],Vector3(spec[2],spec[1],spec[2]))
	for i in 8:
		var axis:=Vector3.RIGHT.rotated(Vector3.UP,i*PI*.25)
		t.rod(axis*1.53+Vector3.UP*.64,axis*.72+Vector3.UP*(h-.5),.145,"alloy")
	t.flush(self,not preview)
	if kind=="heliostat":
		for i in 6:
			for j in 4:
				var at:=Vector3((i-2.5)*1.023,0.,(j-1.5)*1.131)
				t.put("box","shell",at,Vector3(1.,.15,1.108))
				t.put("box","frost" if (i+j)%4 else "alloy",at+Vector3.UP*.1,Vector3(.97,.065,1.07))
			t.put("box","enamel",Vector3((i-2.5)*1.023,-.16,0.),Vector3(.105,.18,4.43))
		for s in [-1.,1.]:t.put("box","copper",Vector3(0,-.3,s),Vector3(5.83,.13,.16))
	elif kind=="beam_dish":
		# Piecewise parabolic dish. The feed is at the optical focus.
		for i in 20:
			var phi:=i*TAU/20.
			var base:=Basis(Vector3.UP,phi)
			var dir:=base*Vector3.RIGHT
			var prev:=Vector3.ZERO
			for j in 6:
				var r:=.36+j*.407
				var at:=dir*r+Vector3.UP*(.135*r*r)
				t.put("box","shell" if j<5 else "copper",at,Vector3(.43*sqrt(1.+pow(.27*r,2)),.084,r*.304),base*Basis(Vector3.BACK,atan(.27*r)))
				t.rod(prev-Vector3.UP*.12,at-Vector3.UP*.12,.071,"alloy")
				prev=at
			if i%5==0:t.rod(prev,Vector3.UP*1.84,.058,"enamel")
		t.put("tube","amber",Vector3.UP*1.84,Vector3(.58,.59,.58))
		t.put("tube","dark",Vector3.UP*2.14,Vector3(.38,.1,.38))
	else:
		for i in 7:
			for j in 6:
				var at:=Vector3((i-3)*.86,0.,(j-2.5)*.84)
				t.put("box","cold",at,Vector3(.831,.14,.81))
				for a in 3:t.put("box","copper",at+Vector3((a-1)*.235,.106,0),Vector3(.048,.066,.68))
		for side in [-1.,1.]:
			t.put("box","shell",Vector3(0.,0.,side*2.59),Vector3(6.25,.24,.15))
			t.put("box","alloy",Vector3(side*3.07,0.,0.),Vector3(.118,.24,5.31))
	t.flush(carrier)

func _spire(t)->void:
	t.put("tube","shell",Vector3.UP*1.85,Vector3(5.88,2.59,5.88))
	t.put("tube","dark",Vector3.UP*3.,Vector3(5.97,.54,5.97))
	for n in 4:
		var base:=Basis(Vector3.UP,n*PI*.5)
		var axis:=base*Vector3.RIGHT
		var side:=base*Vector3.BACK
		t.rod(axis*2.46+Vector3.UP*2.19,axis*1.24+Vector3.UP*19.,.44,"shell")
		t.rod(axis*1.1+Vector3.UP*2.19,axis*1.1+Vector3.UP*18.,.36,"copper")
		for i in 5:
			var r:=2.37-i*.232
			var at:=Vector3.UP*(3.3+i*3.02)
			t.rod(at+axis*r,at+side*(r-.21)+Vector3.UP*3.,.177,"alloy")
			t.rod(at+axis*r,at+side*r,.156,"dark")
	for item in [[18.,.8,4.4,"enamel"],[19.74,2.84,3.61,"copper"],[21.24,.22,3.98,"amber"],[21.59,.48,4.45,"shell"]]:
		t.put("tube",item[3],Vector3.UP*item[0],Vector3(item[2],item[1],item[2]))
	for n in 24:
		var dir:=Vector3.RIGHT.rotated(Vector3.UP,n*PI/12.)
		t.rod(dir*1.8+Vector3.UP*18.33,dir*1.8+Vector3.UP*21.1,.167,"dark" if n%3 else "amber")
	t.flush(self)
	for i in 4:t.put("tube","glow",Vector3.UP*(18.67+i*.54),Vector3(3.82,.076,3.82))
	t.flush(light)

func _nuclear(t)->void:
	var hall:=kind=="reactor_hall"
	var h:=size.y
	var r:=size.z*.38
	t.put("box","enamel",Vector3.UP*1.37,Vector3(size.x-.54,1.56,size.z-.64))
	if hall:
		for s in [-1.,1.]:
			t.put("box","cold",Vector3(3.52*s,4.65,0.),Vector3(2.83,5.42,6.94))
			t.put("box","shell",Vector3(3.52*s,7.49,0.),Vector3(3.1,.56,7.36))
			for i in 8:
				t.put("box","alloy",Vector3(3.52*s,2.66+i*.53,0.),Vector3(3.1,.26,7.17))
			for j in 4:t.rod(Vector3(4.68*s,1.,(j-1.5)*1.3),Vector3(4.68*s,7.46,(j-1.5)*1.3),.21,"copper")
	for item in [[.49,.48,1.89,"shell"],[.754,.13,1.86,"dark"],[.822,.046,1.99,"amber"],[.894,.12,1.6,"shell"],[.959,.043,1.38,"enamel"]]:
		t.put("tube",item[3],Vector3.UP*h*item[0],Vector3(r*item[2],h*item[1],r*item[2]))
	for n in 16:
		var axis:=Vector3.RIGHT.rotated(Vector3.UP,n*PI*.125)
		var base:=axis*r
		t.rod(base+Vector3.UP*1.46,base+Vector3.UP*h*.81,.23,"alloy")
		t.put("tube","copper",base+Vector3.UP*h*.56,Vector3(.31,h*.12,.31))
		t.rod(axis*r*.35+Vector3.UP*h*.988,axis*r*.61+Vector3.UP*h*.988,.09,"copper")
	carrier.position.y=h*.989
	t.flush(self)
	for n in 10:
		var base:=Basis(Vector3.UP,n*TAU/10.)
		t.put("box","alloy",base*Vector3.RIGHT*r*.31,Vector3(r*.42,.048,r*.09),base*Basis(Vector3.RIGHT,.41))
	t.flush(carrier)

func _exchanger(t)->void:
	for s in [-1.,1.]:
		var side:=Vector3(1.29*s,0.,0.)
		for row in [[1.92,2.64,1.51,"shell"],[.77,.46,1.7,"alloy"],[2.95,.38,1.67,"enamel"],[3.29,.24,1.39,"copper" if s<0 else "water"]]:
			t.put("tube",row[3],side+Vector3.UP*row[0],Vector3(row[2],row[1],row[2]))
		for i in 3:
			var off:=Vector3((i-1)*.29,0.,.764)
			t.rod(side+off+Vector3.UP*.8,side+off+Vector3.UP*2.64,.15,"copper" if s<0 else "water")
	for i in 8:t.put("box","cold",Vector3(0.,1.97+i*.21,0.),Vector3(1.,.1,2.84))
	t.rod(Vector3(-1.29,3.3,0),Vector3(1.29,3.3,0),.26,"copper")

func sample(m:Dictionary,sun:Vector3,axis:Vector3,clock:float)->void:
	# Catalogue and placement models have no grid state, but still aim their panels.
	var powered:bool=m.get("powered",false)
	light.visible=powered and (kind!="solar_tower" or m.get("generation",0.)>0.)
	if kind in ["reactor_pod","reactor_hall"]:
		carrier.rotation.y=fmod(clock*1.24,TAU) if powered else 0.
	if kind not in ["heliostat","rectenna","beam_dish"]:return
	if axis.length_squared()<.01:axis=Vector3(0.,.82,-.58)
	var normal:Vector3=axis.normalized()
	if kind=="heliostat":normal=(normal+sun.normalized()).normalized()
	if normal.length_squared()<.1:normal=Vector3.UP
	carrier.basis=Basis(Quaternion(Vector3.UP,normal))
