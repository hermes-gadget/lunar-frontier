extends Node3D
## A staged, alt-azimuth reflector on the paid relay footprint. All gears,
## struts and instrument pods use the same stock as the surface workshops.
## No second camera, physics world, imported model or observing timer.
const Fittings:=preload("res://scripts/frontier/industry/fittings.gd")
const FOCUS:=5.8
const EDGE:=8.65
const CELL:=1.11
const PIVOT:=14.3
var _w:Node
var _tier:=-1
var _live:=false
var _ground:=false
var _yaw:Node3D
var _tilt:Node3D
var _lights:Node3D
var _kit:=Fittings.new()
var _az:=0.
var _alt:=0.
var field:=-1

func mount(w:Node,id:int,tier:int,active:bool,away:bool)->void:
	_w=w
	name="LongNight"
	position=w.works.sites[id].pos
	_live=active
	_ground=not away
	if _tier!=tier:_assemble(tier)
	if _lights:_lights.visible=active
	_sample(0.)

func _process(dt:float)->void:
	if _w:_sample(dt)

func _sample(dt:float)->void:
	# Keep remote construction sight lines usable when looking straight
	# down through this relay. Ground observers see one articulated array.
	visible=_ground and not _w.work.mast and _w.actor.position.distance_squared_to(position)<1600.*1600.
	if not visible or not _tilt:return
	var phase:=fposmod(float(_w.elapsed),1020.)*TAU/1020.
	var target_yaw:float=phase if _live else 0.
	var target_alt:float=.74+sin(phase*2.)*.31 if _live else .12
	if _live and field>=0:
		var pointing:=preload("res://scripts/frontier/legacy/sky_fields.gd").aim(field)
		target_yaw=pointing.x
		target_alt=pointing.y
	if dt<=0. and is_zero_approx(_alt):
		_az=target_yaw
		_alt=target_alt
	else:
		_az=rotate_toward(_az,target_yaw,dt*.12)
		_alt=move_toward(_alt,target_alt,dt*.16)
	_yaw.rotation.y=_az
	_tilt.rotation.x=_alt

func _node(parent:Node3D,label:String,at:=Vector3.ZERO)->Node3D:
	var part:=Node3D.new()
	part.name=label
	part.position=at
	parent.add_child(part)
	return part

func _circle(a:float,r:float,y:float)->Vector3:
	return Vector3(cos(a)*r,y,sin(a)*r)

func _ring(y:float,radius:float,width:float,finish:String,n:=24)->void:
	for i in n:
		_kit.rod(_circle(TAU*i/n,radius,y),_circle(TAU*(i+1)/n,radius,y),width,finish)

func _round(y:float,d:float,h:float,finish:String)->void:
	_kit.put("tube",finish,Vector3.UP*y,Vector3(d,h,d))

func _assemble(tier:int)->void:
	for child in get_children():
		child.hide()
		child.queue_free()
	_tier=tier
	_yaw=null
	_tilt=null
	_lights=null
	var base:=_node(self,"Concourse")
	for i in 4:
		var a:=TAU*(i+.5)/4.
		var p:=_circle(a,1.77,.04)
		var q:=_circle(a,1.77,7.2)
		_kit.rod(p,q,.24,"shell")
		_kit.rod(p,p+Vector3.UP*.86,.39,"amber")
		_kit.rod(q,_circle(a,1.16,10.8),.29,"shell")
		for j in 3:
			var height:=.8+j*2.12
			_kit.rod(_circle(a,1.77,height),_circle(a+PI*.5,1.77,height+2.12),.096,"alloy")
			_kit.rod(_circle(a,1.77,height+2.12),_circle(a+PI*.5,1.77,height),.084,"alloy")
		_kit.rod(q,_circle(a+PI*.5,1.16,10.7),.123,"copper")
	_ring(7.2,1.77,.26,"amber",4)
	_round(10.72,3.52,.64,"dark")
	_round(11.02,3.64,.13,"copper")
	_round(11.23,3.18,.33,"alloy")
	_kit.flush(base,true)
	if tier==0:return
	_yaw=_node(self,"Azimuth",Vector3.UP*PIVOT)
	_round(-2.72,4.11,.39,"shell")
	_round(-2.47,3.4,.16,"amber")
	for side:float in [-1.,1.]:
		var axle:=Vector3(side*3.65,0.,0.)
		for fore:float in [-1.,1.]:
			var foot:=Vector3(side*1.25,-2.68,fore*.85)
			_kit.rod(foot,axle,.56,"shell")
			_kit.rod(foot,axle+Vector3.DOWN*.95,.27,"alloy")
		_kit.rod(axle*.79,axle*1.08,1.28,"dark")
		_kit.rod(axle*1.08,axle*1.12,.89,"amber")
	_kit.flush(_yaw,true)
	_tilt=_node(_yaw,"Elevation")
	_kit.rod(Vector3.LEFT*3.5,Vector3.RIGHT*3.5,.62,"alloy")
	_round(0.,2.98,.69,"dark")
	_round(.45,2.64,.24,"copper")
	_kit.flush(_tilt,true)
	if tier==1:return
	var dish:=_node(_tilt,"Primary",Vector3.UP*.86)
	_dish(dish)
	if tier==2:return
	_detector(dish)

func _dish(dish:Node3D)->void:
	# 60 individually tilted hexagons. Their normals follow the gradient
	# of y = (x²+z²) / 4f. Leave the central return path open.
	var cells:=[]
	for q in range(-4,5):
		for r in range(-4,5):
			if maxi(maxi(absi(q),absi(r)),absi(q+r))>4 or (q==0 and r==0):continue
			var x:float=sqrt(3.)*CELL*(q+r*.5)
			var z:float=1.5*CELL*r
			var radius2:=x*x+z*z
			var normal:=Vector3(-x,2.*FOCUS,-z).normalized()
			var p:=Vector3(x,radius2/(4.*FOCUS),z)
			cells.append(Transform3D(Basis(Quaternion(Vector3.UP,normal)),p))
	_hexes(dish,cells,.98,.06,.076,true)
	_hexes(dish,cells,1.,.24,-.084,false)
	for radius:float in [2.25,5.1,EDGE]:
		var y:=radius*radius/(4.*FOCUS)-.24
		_ring(y,radius,.12,"shell")
		_ring(y-.52,radius,.089,"copper")
		for k in 12:
			var a:=TAU*k/12.
			_kit.rod(_circle(a,radius,y-.52),_circle(a+PI/12.,radius,y),.071,"alloy")
	for k in 12:
		var a:=TAU*k/12.
		var prev:=_circle(a,.38,-.48)
		for r:float in [2.25,5.1,EDGE]:
			var next:=_circle(a,r,r*r/(4.*FOCUS)-.46)
			_kit.rod(prev,next,.167,"dark")
			_kit.rod(prev,next+Vector3.DOWN*.39,.076,"alloy")
			prev=next
	_round(.02,1.56,.23,"dark")
	_round(.17,1.24,.14,"cold")
	_kit.flush(dish,true)

func _hexes(parent:Node3D,cells:Array,scale_factor:float,height:float,lift:float,gold:bool)->void:
	var mesh:=CylinderMesh.new()
	mesh.radial_segments=6
	mesh.rings=0
	mesh.top_radius=CELL*scale_factor
	mesh.bottom_radius=mesh.top_radius
	mesh.height=height
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.26 if gold else .51
	mat.metallic=.73 if gold else .37
	mesh.material=mat
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=mesh
	batch.instance_count=cells.size()
	for i in cells.size():
		var at:Transform3D=cells[i]
		batch.set_instance_transform(i,at.translated_local(Vector3.UP*lift))
		var face:=Color("f6c77b").lerp(Color("d99c49"),float((i*17)%13)/20.)
		batch.set_instance_color(i,face if gold else Color("677580"))
	var part:=MultiMeshInstance3D.new()
	part.name="CoatedOptics" if gold else "CellFrames"
	part.multimesh=batch
	parent.add_child(part)

func _detector(dish:Node3D)->void:
	for k in 3:
		var a:=TAU*k/3.+.5
		for side:float in [-1.,1.]:
			var foot:=_circle(a+side*.14,EDGE,EDGE*EDGE/(4.*FOCUS)-.19)
			_kit.rod(foot,_circle(a,.63,FOCUS),.096,"shell")
			_kit.rod(foot,_circle(a,.44,FOCUS+.74),.059,"copper")
	_round(FOCUS-.31,1.12,.27,"dark")
	_round(FOCUS,1.48,.38,"copper")
	_round(FOCUS+.39,1.19,.42,"shell")
	_round(FOCUS+.75,.65,.32,"dark")
	_kit.flush(dish,true)
	_lights=_node(dish,"OnTarget")
	_round(FOCUS+.93,.55,.095,"glow")
	for k in 3:
		var at:=_circle(TAU*k/3.+.5,EDGE,EDGE*EDGE/(4.*FOCUS)-.19)
		_kit.put("dome","locator",at,Vector3(.23,.23,.23))
	_kit.flush(_lights)
