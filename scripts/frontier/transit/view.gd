extends Node3D
## Vehicle rendering samples the authoritative manifest clock. Fixed assets
## remain on the terrain. Parallel guideway pieces share one draw per finish.
const Hauler=preload("res://scripts/vehicles/hauler_art.gd")
const Nadir=preload("res://assets/nadir/nadir.glb")
const Profile=preload("res://scripts/frontier/transit/profile.gd")
const Vestibule=preload("res://scripts/frontier/transit/vestibule.gd")
const Jets=preload("res://scripts/frontier/transit/skipjack_fx.gd")
const Solid=preload("res://scripts/structures/solid.gd")
const Infrastructure=preload("res://assets/frontier_transit/infrastructure.glb")
const FONT=preload("res://assets/identity/transit.ttf")
const PLATFORMS={"terminal":"Exchange","station":"Switchyard","hopper":"LaunchRing"}
var d
var _cranes:={}
var _stops:={}
var _signals:={}
var _vehicles:={}
var _cab:Vestibule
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
	scene=Infrastructure.instantiate()
	for piece:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		_models[String(piece.name)]=piece.mesh
	scene.free()


func _assembly(host:Node3D,key:String,point:=Vector3.ZERO)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=_models[key]
	node.name=key
	node.position=point
	host.add_child(node)
	return node


func _station(s:Dictionary,preview:=false)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.position=s.pos
	body.rotation.y=float(s.yaw)*PI*.5
	body.collision_layer=1
	body.collision_mask=0
	body.set_meta("piece_id",s.id)
	body.name="Freight_%d"%s.id
	if not preview:
		add_child(body)
		_stops[s.id]=body
	if s.kind!="signal":
		var size:Vector3=d.cards[s.kind].size
		var key:String=PLATFORMS[s.kind]
		var near:=_assembly(body,key)
		if not preview:
			var far:=_assembly(body,key+"Far")
			far.visibility_range_begin=82.
			far.visibility_range_begin_margin=6.
			near.visibility_parent=near.get_path_to(far)
			Solid.box(body,Vector3(0,.073,0),Vector3(size.x,.146,size.z))
		if s.kind=="hopper":
			if not preview:
				Solid.column(body,Vector3.UP*.18,2.84,.08)
				for side:float in [-1.,1.]:
					for facing:float in [-1.,1.]:
						Solid.box(body,Vector3(side*3.03,.41,facing*3.12),Vector3(.95,.82,.87))
					Solid.box(body,Vector3(side*3.47,.34,0),Vector3(.19,.3,5.5))
		elif not preview:
			var edge:=3.12 if s.kind=="station" else 3.6
			for side:float in [-1.,1.]:
				Solid.box(body,Vector3(edge*side,.64,0),Vector3(1.08,1.12,4.))
				Solid.box(body,Vector3(edge*side,2.11,0),Vector3(.64,.96,1.52))
				for facing:float in [-1.,1.]:
					Solid.box(body,Vector3(edge*side,2.27,facing*1.97),Vector3(.35,2.42,.4))
				Solid.box(body,Vector3(edge*side,3.637,0),Vector3(1.5,.38,5.56))
		if s.kind=="station":
			var crane:=_assembly(body,"Crane")
			if not preview:
				_cranes[s.id]=crane
				Solid.box(body,Vector3.UP*3.61,Vector3(5.61,.33,.41))
		elif s.kind=="terminal":
			# Carry incoming power across the roof rails so the lane
			# remains open even when the dock turns to face a new route.
			var bridge:=[]
			_span(bridge,Basis.IDENTITY,Vector3.UP*3.66,Vector3(6.34,.27,.44))
			_span(bridge,Basis.IDENTITY,Vector3.UP*3.83,Vector3(.64,.09,.54))
			_batch(body,bridge,"3c4850")
			if not preview:Solid.box(body,Vector3.UP*3.66,Vector3(6.34,.27,.44))
	var post:Vector3={"hopper":Vector3(-2.1,0,-3.43),"terminal":Vector3(3.34,0,-3.52),
		"station":Vector3(3.27,0,-4.61),"signal":Vector3(2.3,0,0)}[s.kind]
	var mast:=_assembly(body,"Semaphore",post)
	if s.kind=="hopper":mast.scale.y=.82
	var go:=_assembly(mast,"Go")
	go.material_override=_paint["89e6dc"]
	if preview:return body
	var stop:=_assembly(mast,"Stop")
	stop.material_override=_paint["ff7041"]
	_signals[s.id]={"go":go,"stop":stop}
	if s.kind=="hopper":_signals[s.id].ring=Jets.deck(body)
	Solid.box(body,post+Vector3.UP*.42,Vector3(.69,.85,.67))
	Solid.column(body,post+Vector3.UP*1.59,.15,1.64)
	Solid.box(body,post+Vector3.UP*2.78*mast.scale.y,Vector3(.71,1.38*mast.scale.y,.52))
	for face:float in [-1.,1.]:
		var glyph:=Label3D.new()
		glyph.text="%s  %02d"%[d.CLASS[s.kind].to_upper(),s.id]
		if s.kind in ["signal","hopper"]:_signals[s.id].get_or_add("labels",[]).append(glyph)
		glyph.font=FONT
		glyph.font_size=42
		glyph.pixel_size=.00245
		glyph.outline_size=13
		glyph.double_sided=false
		glyph.no_depth_test=true
		glyph.position=Vector3(0,1.87,face*.32)
		glyph.rotation.y=PI if face<0. else 0.
		glyph.visibility_range_end=35.
		glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mast.add_child(glyph)
	return body


# A platform is a survey datum. Route construction sets the lane bearing.
# Bend signals belong beside the smoothed curve rather than at a control
# point in empty ground. Restore the survey heading on retirement.
func _align(s:Dictionary)->void:
	var body:Node3D=_stops[s.id]
	body.position=s.pos
	body.rotation.y=float(s.yaw)*PI*.5
	if s.kind=="hopper":return
	for line:Dictionary in d.lines.values():
		var heading:=Vector3.ZERO
		if line.a==s.id or line.b==s.id:
			var at:float=0. if line.a==s.id else line.length
			heading=Profile.sample(line,at+3.5)-Profile.sample(line,at-3.5)
		elif s.kind in ["signal","station"] and line.get("signals",{}).has(s.id):
			var at:float=line.signals[s.id]
			var center:=Profile.sample(line,at)
			body.position=center-Vector3.UP*.44
			heading=Profile.sample(line,at+1.)-Profile.sample(line,at-1.)
		if heading.length_squared()<.001:continue
		body.rotation.y=atan2(-heading.x,-heading.z)
		break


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
	var parts:=StaticBody3D.new()
	parts.collision_layer=1
	parts.collision_mask=0
	parts.set_meta("service_id",line.id)
	add_child(parts)
	var conduit:=[]
	var chairs:=[]
	var braces:=[]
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
		_span(conduit,b,mid-b.y*.23,Vector3(.12,.11,length+.01))
		var n:=ceili(length/1.25)
		for j in n:
			var at:=u.lerp(v,float(j)/n)-b.y*.21
			_span(ties,b,at,Vector3(2.65,.108,.34))
			for side:float in [-1.,1.]:
				_span(chairs,b,at+b.x*side*.972+b.y*.031,Vector3(.341,.126,.258))
		var top:=Solid.box(parts,mid-b.y*.16,Vector3(2.42,.31,length+.02))
		top.basis=b
		var height:float=u.y-d.w.geo.floor_at(u)-.23
		if i%2==0 or height>.24:
			_span(supports,b,u-b.y*.28,Vector3(2.44,.14,.45))
			if height>.12:
				for side in [-1.,1.]:
					_span(supports,Basis.IDENTITY,u+b.x*side*.84-Vector3.UP*(height*.5+.26),Vector3(.19,height+.16,.19))
					var anchor:Vector3=u+b.x*side*.84-Vector3.UP*(height+.19)
					_span(supports,Basis.IDENTITY,anchor,Vector3(.68,.213,.67))
					_span(conduit,Basis.IDENTITY,anchor+Vector3.UP*.14,Vector3(.295,.24,.29))
					if height>.72:Solid.box(parts,u+b.x*side*.84-Vector3.UP*(height*.5+.26),Vector3(.21,height+.16,.21))
			if height>1.15:
				var modules:=maxi(1,ceili(height/2.2))
				var rise:float=height/modules
				for level in modules:
					for side:float in [-1.,1.]:
						var delta:Vector3=b.x*side*1.68+Vector3.UP*rise
						var brace:=Basis(Quaternion(Vector3.UP,delta.normalized()))
						_span(braces,brace,u-Vector3.UP*(.24+rise*(level+.5)),Vector3(.075,delta.length(),.085))
			if i%8==0:
				_span(marks,b,u+b.x*1.29-b.y*.14,Vector3(.09,.14,.27))
	_batch(parts,rails,"d1cbb7")
	_batch(parts,conduit,"de5827")
	_batch(parts,chairs,"98876d")
	_batch(parts,braces,"3c4850")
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
		if id not in d.stops:
			_signals.erase(id)
			_cranes.erase(id)
	for s:Dictionary in d.stops.values():
		if not _stops.has(s.id):_station(s)
		_align(s)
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
	if line.kind=="hopper":shell.add_child(Jets.new())
	return shell


func refresh(eye:Vector3)->void:
	if _revision!=d.revision:_sync()
	var rider:int=d.w.freight.train
	var pads:Dictionary=d.air.pads if d.get("air")!=null else {}
	if rider and rider in d.fleet and d.seat_id==rider:
		if not _cab:
			_cab=Vestibule.new()
			add_child(_cab)
		_cab.show()
		_cab.refresh(d,d.fleet[rider])
	elif _cab:_cab.hide()
	for id in _signals:
		var owner_id:int=d.signal_owner(id) if d.stops[id].kind=="signal" else 0
		if rider and d.stops[id].kind=="signal":owner_id=d.rail.ahead(id,d.fleet[rider])
		var ok:bool=owner_id==0 if d.stops[id].kind=="signal" else d.w.works.power(id)
		if d.stops[id].kind=="hopper":
			var held:int=pads.get(id,0)
			Jets.signal_deck(_signals[id].ring,d.time,ok,held)
			var state:="FLIGHT  %03d"%held if held else "OPEN" if ok else "OFFLINE"
			ok=ok and not held
			for glyph:Label3D in _signals[id].labels:
				var text:="PAD  %02d   /   %s"%[id,state]
				if glyph.text!=text:
					glyph.text=text
					glyph.modulate=Color("89e6dc" if ok else "ffad64")
		if d.stops[id].kind=="signal":
			var mode:="PATH" if d.stops[id].path else "BLOCK"
			for glyph:Label3D in _signals[id].labels:
				var text:="%s   %02d   /   %s"%[mode,id,"CLEAR" if ok else "HOLD  %03d"%owner_id]
				if glyph.text!=text:
					glyph.text=text
					glyph.modulate=Color("89e6dc" if ok else "ff8c5a")
		_signals[id].go.visible=ok
		_signals[id].stop.visible=not ok
		if _cranes.has(id):_cranes[id].position.z=-1.87
	var berths:={}
	# Parked stock is held in sidings. Keep the arrival/departure lane
	# clear of the next vehicle while a train is still crossing the apron.
	for v:Dictionary in d.fleet.values():
		if d.lines[v.line].kind!="station":continue
		var line:Dictionary=d.lines[v.line]
		if v.mode in ["home","away"]:
			if v.id==rider:berths[line.a if v.mode=="home" else line.b]=true
			continue
		if v.has("doors"):berths[v.doors]=true
		if v.s<9.:berths[line.a]=true
		if line.length-v.s<9.:berths[line.b]=true
	for v:Dictionary in d.fleet.values():
		var line:Dictionary=d.lines[v.line]
		var pos:Transform3D=d.pose(v.id)
		var hidden:bool=pos.origin.distance_squared_to(eye)>1400.*1400. or rider==v.id
		var berth_id:=0
		if v.mode in ["home","away"]:
			var berth:int=line.a if v.mode=="home" else line.b
			berth_id=berth
			if pads.has(berth):
				if pads[berth]!=v.id:hidden=true
			else:
				if berths.has(berth) and v.id!=d.w.freight.train:hidden=true
				berths[berth]=true
			if berth in _cranes and v.get("timer",0.)>0. and d.w.works.power(berth):
				_cranes[berth].position.z=-1.87*cos(v.timer*1.52)
		if hidden:
			if v.id in _vehicles:
				_vehicles[v.id].hide()
				_vehicles[v.id].get_node("Docked").collision_layer=0
			continue
		if v.id not in _vehicles:
			var vehicle:=_vehicle(line)
			var bounds:=Solid.fixed(vehicle,"Docked")
			var size:Vector3={"station":Vector3(2.65,2.64,8.09),"terminal":d.Road.HAULER,"hopper":Vector3(2.83,2.06,2.47)}[line.kind]
			Solid.box(bounds,Vector3.UP*(size.y*.5+(.0 if line.kind=="hopper" else .16)),size)
			_vehicles[v.id]=vehicle
		var node:Node3D=_vehicles[v.id]
		var body:=node.get_node("Docked") as StaticBody3D
		body.collision_layer=1 if berth_id>0 or (v.has("road_hold") and v.speed==0.) else 0
		if berth_id>0:body.set_meta("piece_id",berth_id)
		elif body.has_meta("piece_id"):body.remove_meta("piece_id")
		node.show()
		node.transform=pos
		if line.kind=="terminal":
			var art:=node as Hauler
			var charging:bool=v.mode=="home" and v.get("plug_kw",0.)>0.
			var working:bool=berth_id>0 and (charging or v.get("timer",0.)>0.) and d.w.works.power(berth_id)
			var runout:float=minf(v.s,line.length-v.s)
			art.position.y+=.14-.125*smoothstep(2.,7.,runout)
			if charging:
				art.set_tether(_stops[berth_id].to_global(Vector3(3.42,1.08,1.88)))
			else:art.stow_tether()
			var tray:float=smoothstep(0.,1.6,v.timer) if working and v.load>0 else 0.
			art.set_transfer(1,tray,-1,.85)
			art.set_work_lights(working)
			art.set_scanner(sin(d.time*1.6)*.53 if working else 0.)
			art.set_travel(lerpf(v.previous,v.s,clampf(d._fraction/d.TICK,0.,1.)))
			art.set_lights(true,v.mode=="return")
			art.set_cargo(v.load,d.capacity(line.kind,v.get("return_item",line.item)))
		if line.kind=="hopper":
			var t:float=d.air.seconds(line,v,d.frame_fraction(line)) if line.has("duration") else 0.
			node.get_node("EngineRack").refresh(line,v,t,d.time+d._fraction)
