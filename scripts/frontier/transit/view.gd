extends Node3D
## Vehicle rendering samples the authoritative manifest clock. Fixed assets
## remain on the terrain. Parallel guideway pieces share one draw per finish.
const Hauler=preload("res://scripts/vehicles/hauler_art.gd")
const Nadir=preload("res://assets/nadir/nadir.glb")
var d
var _stops:={}
var _signals:={}
var _vehicles:={}
var _tracks:={}
var _models:={}
var _paint:={}
var _revision:=-1
var _box:=BoxMesh.new()

func _init()->void:
	for color:String in ["d1cbb7","de5827","3c4850","182127","98876d","89e6dc","ff7041","ffe0a3"]:
		var surface:=StandardMaterial3D.new()
		surface.albedo_color=Color(color)
		surface.roughness=.53
		surface.metallic=.65 if color=="3c4850" else .27
		if color in ["89e6dc","ff7041","ffe0a3"]:
			surface.emission_enabled=true
			surface.emission=Color(color)
			surface.emission_energy_multiplier=2.
		_paint[color]=surface
	var scene:=Nadir.instantiate()
	for label in ["Switchback","Skipjack"]:
		_models[label]=scene.find_child(label,true,false).mesh
	scene.free()


func _piece(host:Node3D,center:Vector3,size:Vector3,tone:String,solid:=false)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=_box
	part.position=center
	part.scale=size
	part.material_override=_paint[tone]
	host.add_child(part)
	if solid:
		var bound:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=size
		bound.shape=shape
		bound.position=center
		host.add_child(bound)
	return part


func _station(s:Dictionary,preview:=false)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.position=s.pos
	body.rotation.y=float(s.yaw)*PI*.5
	body.collision_layer=1
	body.set_meta("piece_id",s.id)
	body.name="Freight_%d"%s.id
	if not preview:
		add_child(body)
		_stops[s.id]=body
	if s.kind!="signal":
		var size:Vector3=d.cards[s.kind].size
		_piece(body,Vector3(0,.06,0),Vector3(size.x,.12,size.z),"3c4850",true)
		for i in [-1,1]:
			_piece(body,Vector3(i*(size.x*.5-.12),.126,0),Vector3(.155,.025,size.z-.1),"de5827")
			for j in range(-6,7):
				_piece(body,Vector3(i*(size.x*.5-.34),.133,j*.52),Vector3(.28,.031,.14),"d1cbb7")
		for i in range(-3,4):
			_piece(body,Vector3(i*.77,.124,0),Vector3(.75,.014,size.z-.12),"182127")
		if s.kind=="hopper":
			for k in 24:
				var pt:=Vector3(0,.142,2.52).rotated(Vector3.UP,k*TAU/24.)
				_piece(body,pt,Vector3(.58,.024,.12),"d1cbb7").rotation.y=k*TAU/24.
		# Gantry stays open to the approach axis. Both side islands repeat
		# the alternating copper, enamel and dark rail-car sight lines.
		if s.kind!="hopper":
			for side in [-1.,1.]:
				var x:float=side*(size.x*.5-.37)
				var face:=Vector3(x,0,-1.85)
				_piece(body,face+Vector3.UP*.52,Vector3(.66,.92,4.12),"182127",true)
				_piece(body,face+Vector3.UP*1.02,Vector3(.73,.14,4.23),"de5827")
				for j in 4:
					var panel:=face+Vector3(0,.61,-1.55+j*1.03)
					_piece(body,panel,Vector3(.7,.59,.96),"d1cbb7")
					_piece(body,panel+Vector3(0,.13,0),Vector3(.72,.14,.44),"3c4850")
				if s.kind=="station":
					for j in [-1.,1.]:
						_piece(body,face+Vector3(0,2.06,j*1.71),Vector3(.18,2.22,.18),"3c4850",true)
					_piece(body,face+Vector3(0,3.24,0),Vector3(.94,.21,4.48),"d1cbb7")
					_piece(body,face+Vector3(0,3.09,0),Vector3(.34,.08,3.31),"ffe0a3")
	# Off-axis signal lights keep the route centre unobstructed.
	var post:=Vector3(3.32,0,2.7) if s.kind!="signal" else Vector3(2.3,0,0)
	_piece(body,post+Vector3.UP*.55,Vector3(.6,1.1,.7),"3c4850",true)
	_piece(body,post+Vector3.UP*.68,Vector3(.68,.66,.77),"d1cbb7")
	_piece(body,post+Vector3.UP*1.95,Vector3(.16,2.45,.19),"98876d",true)
	_piece(body,post+Vector3.UP*2.93,Vector3(.52,.96,.44),"182127")
	for y in [.41,.95,2.53,3.35]:_piece(body,post+Vector3.UP*y,Vector3(.63,.061,.46),"de5827")
	var signal_light:=_piece(body,post+Vector3.UP*2.96,Vector3(.34,.44,.47),"89e6dc")
	if preview:return body
	_signals[s.id]=signal_light
	var glyph:=Label3D.new()
	glyph.text="%s  •  %02d"%[d.CLASS[s.kind].to_upper(),s.id]
	glyph.font_size=54
	glyph.pixel_size=.0025
	glyph.position=post+Vector3(0,1.25,.28)
	body.add_child(glyph)
	return body


func _batch(root:Node3D,items:Array,finish:String)->void:
	if items.is_empty():return
	var node:=MultiMeshInstance3D.new()
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=_box
	mesh.instance_count=items.size()
	for i in items.size():mesh.set_instance_transform(i,items[i])
	node.multimesh=mesh
	node.material_override=_paint[finish]
	root.add_child(node)


func _span(parts:Array,basis:Basis,point:Vector3,size:Vector3)->void:
	parts.append(Transform3D(basis*Basis.from_scale(size),point))


func _track(line:Dictionary)->void:
	var parts:=Node3D.new()
	add_child(parts)
	var rails:=[]
	var ties:=[]
	var supports:=[]
	var marks:=[]
	var path:PackedVector3Array=line.path
	for i in range(1,path.size()):
		var u:=path[i-1]
		var v:=path[i]
		var b:=Basis.looking_at(v-u)
		var mid:=(u+v)*.5
		var length:=u.distance_to(v)
		for side in [-1.,1.]:
			_span(rails,b,mid+b.x*side*.972-b.y*.084,Vector3(.15,.168,length+.07))
		var n:=ceili(length/1.7)
		for j in n:
			var at:=u.lerp(v,float(j)/n)-b.y*.21
			_span(ties,b,at,Vector3(2.65,.108,.34))
		var height:float=u.y-d.w.geo.floor_at(u)-.23
		if i%2==0 or height>.24:
			_span(supports,b,u-b.y*.28,Vector3(2.44,.14,.45))
			if height>.12:
				for side in [-1.,1.]:
					_span(supports,Basis.IDENTITY,u+b.x*side*.84-Vector3.UP*(height*.5+.26),Vector3(.19,height+.16,.19))
			if i%8==0:
				_span(marks,b,u+b.x*1.29-b.y*.14,Vector3(.09,.14,.27))
	_batch(parts,rails,"98876d")
	_batch(parts,ties,"3c4850")
	_batch(parts,supports,"d1cbb7")
	_batch(parts,marks,"ffe0a3")
	_tracks[line.id]=parts


func _sync()->void:
	for pair in [[_stops,d.stops],[_tracks,d.lines],[_vehicles,d.fleet]]:
		var nodes:Dictionary=pair[0]
		for id in nodes.keys():
			if id not in pair[1]:
				nodes[id].queue_free()
				nodes.erase(id)
	for id in _signals.keys():
		if id not in d.stops:_signals.erase(id)
	for s:Dictionary in d.stops.values():
		if not _stops.has(s.id):_station(s)
	for line:Dictionary in d.lines.values():
		if line.kind=="station" and line.id not in _tracks:_track(line)
	_revision=d.revision


func _vehicle(line:Dictionary)->Node3D:
	if line.kind=="terminal":
		var rig:=Hauler.new()
		rig.make(1)
		add_child(rig)
		return rig
	var shell:=MeshInstance3D.new()
	shell.mesh=_models[d.CLASS[line.kind]]
	add_child(shell)
	if line.kind=="hopper":
		var torches:=Node3D.new()
		torches.name="Burn"
		shell.add_child(torches)
		var emission:=StandardMaterial3D.new()
		emission.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		emission.albedo_color=Color("a4ceff")
		for i in [-1.,1.]:
			for j in [-1.,1.]:
				var plume:=MeshInstance3D.new()
				var cone:=CylinderMesh.new()
				cone.top_radius=.125
				cone.bottom_radius=.018
				cone.height=1.4
				plume.mesh=cone
				plume.material_override=emission
				plume.position=Vector3(i*1.157,-.51,j*.764)
				torches.add_child(plume)
	return shell


func refresh(eye:Vector3)->void:
	if _revision!=d.revision:_sync()
	for id in _signals:
		var ok:bool=d.signal_owner(id)==0 if d.stops[id].kind=="signal" else d.w.works.power(id)
		_signals[id].material_override=_paint["89e6dc" if ok else "ff7041"]
	var berths:={}
	for v:Dictionary in d.fleet.values():
		var line:Dictionary=d.lines[v.line]
		var pos:Transform3D=d.pose(v.id)
		var hidden:=pos.origin.distance_squared_to(eye)>1400.*1400.
		if v.mode in ["home","away"]:
			var berth:int=line.a if v.mode=="home" else line.b
			if berths.has(berth) and v.id!=d.w.freight.train:hidden=true
			berths[berth]=true
		if hidden:
			if v.id in _vehicles:_vehicles[v.id].hide()
			continue
		if v.id not in _vehicles:_vehicles[v.id]=_vehicle(line)
		var node:Node3D=_vehicles[v.id]
		node.show()
		node.transform=pos
		if line.kind=="terminal":
			var art:=node as Hauler
			art.position.y+=.095
			art.set_travel(lerpf(v.previous,v.s,clampf(d._fraction/d.TICK,0.,1.)))
			art.set_lights(true,v.mode=="return")
			art.set_cargo(v.load,d.capacity(line.kind,line.item))
		if line.kind=="hopper":
			var flame:=node.get_node("Burn") as Node3D
			flame.visible=v.mode in ["out","return"] and (v.phase<.14 or v.phase>.82)
			flame.scale.y=.87+.12*sin(d.time*47.)
