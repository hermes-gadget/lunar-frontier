extends "res://scripts/frontier/orbit/ride_forms.gd"
## A paired cryogenic store, compact thrust structure and folding heat
## exchangers for the yard-built Halcyon. Local +Z always points aft.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const ALONG:=Basis(X,PI*.5)
const AXIS:=6.12
const FIN:=6.42
const HINGE:=Vector3(9.332,-.92,19.04)
const LEVEL:=Vector3(9.561,.63,13.24)
const PAD:=Vector3(2.637,2.372,30.136)
const LIP:=1.158
const NOZZLE:=.215
const MARK:=Vector3(.106,.426,.331)


func _draw(key:String)->void:
	match key:
		"Power":
			for s:float in SIDES:
				_pod(s)
				_frame(s)
				_turbines(s*5.155,37.8,3.057)
			_turbines(0.,35.821,1.703)
			_trim()
			if detailed:
				finer(.114)
				for s:float in SIDES:_services(s)
		"Panel":_exchanger()


func _pod(s:float)->void:
	var p:=X*AXIS*s
	var n:=28 if detailed else 20
	_skin(p,[[0.,8.19],[.693,8.19,"dark"],[.722,8.58,"alloy"],[1.63,8.616,"copper"],
		[2.436,9.163],[2.926,9.88],[3.066,10.796,"dark"],[3.066,11.073,"amber"],
		[3.066,11.629,"alloy"],[3.066,12.176,"dark"],[3.006,12.221,"rubber"],
		[3.006,25.961,"shell"],[3.061,26.061,"rubber"],[3.061,26.576,"dark"],
		[3.061,26.951,"amber"],[2.967,27.564,"copper"],[2.61,28.396],
		[2.092,28.918,"alloy"],[1.414,29.176,"dark"],[0.,29.176]],n,ALONG)
	# A pressure vessel with three broad blanket spans. Short bronze
	# bands pick up the same colour as the sealed fuel spheres at each end.
	for j in 4:
		var q:=p+Z*(12.384+j*4.445)
		_skin(q,[[2.981,-.209],[3.094,-.209,"dark"],[3.147,-.155,"alloy"],
			[3.147,-.094],[3.142,-.081,"copper"],[3.142,.081],
			[3.147,.094,"alloy"],[3.147,.155],[3.094,.209,"rubber"],[2.981,.209]],n,ALONG)
		for h:float in SIDES:
			var shoe:=q+Vector3(-1.933*s,h*2.476,0.)
			put("panel","dark",shoe,Vector3(.828,.444,.618))
			put("box","amber",shoe+Y*h*.204,Vector3(.634,.079,.413))
			rod(shoe,Vector3(s*2.637,h*2.372,shoe.z),.344,"alloy")
			rod(shoe,Vector3(s*2.637,h*2.372,shoe.z+1.216),.207,"dark")
	for i in 7:
		var side:=(i+1)*PI/4.
		var frame:=Basis(Z,s*side)
		put("box","alloy",p+frame.x*s*3.012+Z*19.042,Vector3(.04,.084,12.958),frame)
	for h:float in SIDES:
		var rail:=p+Y*h*3.189
		pipe([p+Y*h*1.77+Z*8.847,rail+Z*10.247,rail+Z*27.556,
			p+Y*h*2.02+Z*29.417],.137,"copper",.53)
		for j in 3:
			var shoe:=rail+Z*(j*4.445+14.65)
			var wing:=shoe-X*s*.877-Y*h*.162
			put("panel","shell",wing,Vector3(1.043,.496,3.218))
			put("panel","dark",wing+Y*h*.248,Vector3(.864,.078,2.69))
			put("box","amber",wing+Y*h*.29+Z*1.103,Vector3(.788,.027,.149))
			for l in 7:
				put("box","alloy",wing+Y*h*.31+Z*(l*.278-.99),
					Vector3(.724,.049,.124))
	_spillway(s)
	_plate(s)


func _spillway(s:float)->void:
	# Compare one bank of eight marks per authenticated delivery.
	var axis:=X*s
	var hinge:=Vector3(HINGE.x*s,HINGE.y,HINGE.z)
	rod(hinge-Z*5.621,hinge+Z*5.621,.254,"alloy")
	for j in 4:
		var cap:=hinge+Z*(j-1.5)*3.495
		put("panel","dark",cap-axis*.277,Vector3(.716,.603,.612))
		rod(cap-Z*.233,cap+Z*.233,.427,"amber")
		bolt(cap+axis*.21,axis,.226,"alloy")
	for j in 3:
		var bank:=Vector3(s*9.285,LEVEL.y,LEVEL.z+4.437*j+1.792)
		put("panel","alloy",bank,Vector3(.496,1.381,4.188))
		put("panel","rubber",bank+axis*.219,Vector3(.092,.932,3.749))
		put("box","dark",bank+axis*.267-Y*.151,Vector3(.032,.491,3.629))
		# A one, two or three-index stamp identifies the delivery.
		for k in j+1:
			put("box","shell",bank+axis*.274+Y*.339+Z*(k*.189-1.63),
				Vector3(.029,.106,.126))
		var tone:="water" if s>0. else "amber"
		put("box",tone,bank+axis*.275+Y*.318+Z*.472,Vector3(.035,.072,2.549))
		for h:float in SIDES:
			bolt(bank+axis*.23+Z*h*1.938,axis,.1)
	# Two feed lines cross the articulated ring above the dock.
	var trip:=Vector3(AXIS*s,.112,8.1)
	pipe([trip+Z*.239,trip-Z*.69,trip-Z*.69-axis*2.47,
		Vector3(2.437*s,-1.638,6.762)],.312,"dark",.55)
	rod(trip-Z*.126,trip+Z*.176,.459,"amber")
	pipe([trip+Z*.221+Y*.417,trip-Z*.367+Y*.417,
		trip-Z*.367+Y*.417-axis*2.553,Vector3(2.677*s,-1.226,6.984)],.16,"copper",.361)


func _services(s:float)->void:
	var p:=X*AXIS*s
	for j in 4:
		var q:=p+Z*(12.384+j*4.445)
		for k in 14:
			var out:=Y.rotated(Z,k*TAU/14.)
			bolt(q+out*3.136,out,.126,"rubber")
	for h:float in SIDES:
		var outer:=Vector3(2.402*s,h*1.929,0.)
		var start:=p+outer+Z*11.286
		rod(start,start+Z*15.566,.177,"copper")
		for i in 11:
			rod(start+Z*i*1.472,start+Z*(i*1.472+.166),.273,"dark")
		var pin:=p+Z*26.513+outer
		pipe([pin,pin+Z*1.923,pin+Z*3.588-X*s*1.628,
			Vector3(5.155*s,h*2.626,30.919)],.187,"alloy",.311)


func _frame(s:float)->void:
	var bell:=X*s*5.155
	_skin(bell,[[0.,29.596],[2.228,29.596,"dark"],[2.706,29.901,"alloy"],
		[2.814,30.339,"rubber"],[2.838,30.442,"shell"],[2.838,30.774],
		[2.731,30.924,"alloy"],[2.154,31.251,"dark"],[0.,31.251]],24,ALONG)
	var p:=X*s*AXIS
	for h:float in SIDES:
		var foot:=Vector3(PAD.x*s,PAD.y*h,PAD.z)
		var lug:=Vector3(6.39*s,2.401*h,30.55)
		put("panel","amber",foot,Vector3(.877,.808,1.074))
		_skin(foot,[[0.,.453],[.294,.453,"dark"],[.294,.612],[.219,.694,"alloy"],
			[.124,.765,"copper"],[.242,1.124,"dark"],[.243,LIP,"alloy"],
			[NOZZLE,LIP],[.095,.806,"rubber"],[0.,.805]],16,ALONG)
		_strut(foot,lug,.578,.379,Z,"shell")
		rod(lug,Vector3(5.155*s,1.506*h,32.64),.307,"alloy")
		rod(foot,Vector3(s*.644,h*1.941,31.438),.417,"dark")
		rod(lug,p+Vector3(1.138*s,h*2.127,28.277),.514,"alloy")
		rod(lug,p+Vector3(-1.494*s,h*2.019,28.277),.367,"dark")
		put("panel","dark",lug,Vector3(.713,.553,.653))
		bolt(lug+Y*h*.276,Y*h,.327,"copper")
		pipe([p+Vector3(1.675*s,h*1.246,28.336),Vector3(7.432*s,h*1.55,29.234),
			Vector3(7.432*s,h*1.55,31.22),Vector3(6.748*s,h*1.148,31.639)],
			.265,"copper",.497)
	rod(p+Z*28.842,bell+Z*29.813,2.136,"alloy")


func _trim()->void:
	_skin(Vector3.ZERO,[[1.994,29.732],[2.177,29.989,"dark"],[2.28,30.721,"shell"],
		[2.252,31.316,"dark"],[1.951,31.894,"alloy"],[1.569,32.028,"copper"],
		[1.224,32.17,"dark"],[0.,32.17]],20,ALONG)


func _turbines(x:float,z:float,r:float)->void:
	# These shoulders replace the hidden, far wider 2.2 thrust frame.
	# The imported bell lips and their sockets remain in the same mesh.
	var p:=Vector3(x,0.,z)
	_skin(p,[[.728*r,-2.402*r],[.728*r,-1.988*r,"dark"],
		[.688*r,-1.899*r,"copper"],[.453*r,-1.836*r,"alloy"],
		[.427*r,-1.622*r,"rubber"],[.351*r,-1.577*r,"alloy"],
		[.319*r,-1.267*r,"copper"],[.28*r,-1.267*r,"dark"]],24,ALONG)
	for j in 6:
		var radial:=Y.rotated(Z,j*PI/3.)
		rod(p+(radial*.363-Z*1.459)*r,p+(radial*.832-Z*2.214)*r,.072*r,"alloy")
	for i in 5:
		var level:float=[.192,.418,.661,.823,1.082][i]
		var band:float=[.944,.844,.708,.594,.401][i]
		ring(p-Z*level*r,Z,band*r,.053*r,"dark" if i<4 else "copper",24)


func _exchanger()->void:
	# Deliberate gaps between heat pipes cast alternating slivers of
	# light on the far radiator. Upper and lower faces differ in finish.
	for h:float in SIDES:
		var corner:=X*h*(FIN*.5-.068)
		rod(corner-Z*5.414,corner+Z*5.414,.179,"alloy")
		put("box","dark",Z*h*5.392,Vector3(FIN,.28,.184))
		rod(Z*h*5.401-X*2.921,Z*h*5.401+X*2.921,.306,"copper")
		for j in 5:
			var lug:=corner+Z*(j-2.)*2.41
			put("panel","dark",lug,Vector3(.314,.363,.537))
			put("box","amber",lug+Y*.187,Vector3(.261,.029,.35))
	for j in 14:
		var p:=Z*(j-6.5)*.752
		put("box","dark",p,Vector3(FIN-.369,.147,.659))
		put("box","shell",p+Y*.074,Vector3(FIN-.499,.034,.621))
		put("box","alloy",p-Y*.078,Vector3(FIN-.494,.043,.269))
		if not detailed:continue
		rod(p-X*3.084-Y*.113,p+X*3.084-Y*.113,.088,"copper")
	for h:float in SIDES:
		put("box","alloy",X*h*1.802+Y*.121,Vector3(.128,.121,10.734))


static func plate(s:float)->Transform3D:
	var out:=Vector3(.8*s,-.6,0.)
	var face:=Basis(-Z*s,Vector3(.6*s,.8,0.),out)
	var centre:=Vector3(s*AXIS,0.,19.075)+out*3.192
	return Transform3D(face,centre)


func _plate(s:float)->void:
	var frame:=plate(s)
	put("panel","dark",frame.origin,Vector3(12.49,1.633,.409),frame.basis)
	put("panel","shell",frame*Vector3(0.,0.,.211),Vector3(12.102,1.473,.144),frame.basis)
	for j in 2:
		var tip:=-5.466+j*.407
		for h:float in SIDES:
			var run:=frame*Vector3(tip,.011*h,.292)
			var foot:=frame*Vector3(tip+.318,.543*h,.292)
			_strut(run,foot,.317,.031,frame.basis.z,"amber" if j else "dark")
	for h:float in SIDES:
		bolt(frame*Vector3(5.642,h*.438,.285),frame.basis.z,.154,"dark")


static func wafers()->ArrayMesh:
	# Two strips on each face, split to let the centre busbar come through.
	var pts:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var normals:=PackedVector3Array()
	var ids:=PackedInt32Array()
	for side:float in SIDES:
		for h:float in SIDES:
			var base:=pts.size()
			for corner:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				pts.append(Vector3((corner.x-.5)*3.165,side*.046,(corner.y-.5)*6.573+h*3.434))
				uv.append(corner)
				normals.append(Y*side)
			for i:int in [0,1,2,0,2,3]:
				ids.append(base+(i if side>0. else 3-i))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=ids
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var material:=StandardMaterial3D.new()
	material.albedo_texture=load("res://assets/tanker/halcyon_field_wafers.png") as Texture2D
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.metallic=.286
	material.roughness=.264
	mesh.surface_set_material(0,material)
	return mesh
