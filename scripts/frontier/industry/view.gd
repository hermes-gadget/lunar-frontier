extends Node3D
## Editable world presentation of the industrial network. Simulation continues
## when a site is outside the camera's streaming radius.
const Plant=preload("res://scripts/structures/plant.gd")
const Iris=preload("res://scripts/structures/iris.gd")
const Receiver=preload("res://scripts/structures/receiver.gd")
const Sled=preload("res://scripts/structures/sled.gd")
const Old=preload("res://scripts/sim/catalog.gd")
const Fittings=preload("res://scripts/frontier/industry/fittings.gd")
const Detail=preload("res://scripts/frontier/industry/detail.gd")
const Screen=preload("res://scripts/frontier/industry/hearth_screen.gd")
const Mole=preload("res://scripts/frontier/dig/machine.gd")
const Borer=preload("res://scripts/frontier/industry/borer.gd")
const FONT=preload("res://assets/identity/transit.ttf")
const PROXY:={"cast":"plate","electronics":"processor","refractory":"ceramic","reservoir":"drum","dewar":"tank","cable":"cable"}
var net:RefCounted
var tools:=Fittings.new()
var detail:=Detail.new()
var _screen:Screen
var stations:={}
var runs:={}
var insulators:={}
var support_height:=Callable()
var _markers:={}
var _mode:=""
var _origin:=Vector3.INF
var _version:=-1
var _quality:=1


func setup(model:RefCounted,quality:=1)->void:
	net=model
	if _screen and quality!=0:_screen.watch(null,[])
	if _quality!=quality:
		for entry in stations.values():
			if entry.rig is Borer:entry.rig.set_quality(quality)
			Detail.configure(entry.rig,quality)
		for run in runs.values():Detail.configure(run.rig,quality)
		for rig in insulators.values():Detail.configure(rig,quality)
	_quality=quality
	_version=-1


func ports(kind:String="")->void:
	if _mode==kind:return
	_mode=kind
	_relabel()

func focus_ports(a:int,b:int)->void:
	for id in _markers:
		for label in _markers[id]:label.visible=id!=a and id!=b


func _relabel()->void:
	for list:Array in _markers.values():
		for old:Node in list:old.queue_free()
	_markers.clear()
	if _mode=="":return
	for id:int in net.machines:
		if id not in stations and net.machines[id].kind!="consumer":continue
		if net.machines[id].pos.distance_squared_to(_origin)>360000.:continue
		_markers[id]=[]
		for outlet:bool in [false,true]:
			if not net.has_port(id,_mode,outlet) or (_mode=="power" and not outlet):continue
			var signpost:=Label3D.new()
			signpost.text="⚡" if _mode=="power" else "OUT  ›" if outlet else "›  IN"
			signpost.font=FONT
			signpost.font_size=62
			signpost.pixel_size=.0033
			signpost.outline_size=14
			signpost.position=net.port(id,_mode,outlet)+Vector3.UP*.18
			signpost.modulate=Color("ffe18f") if _mode=="power" else Color("ff9955") if outlet else Color("82e7fa")
			signpost.no_depth_test=true
			signpost.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			signpost.visibility_range_end=65.
			add_child(signpost)
			_markers[id].append(signpost)


func _station(m:Dictionary,preview:=false)->Node3D:
	var rig:Node3D
	var art:String=net.cards[m.kind].art
	if art=="iris":rig=Iris.make(true,_quality)
	elif art=="receiver":rig=Receiver.make(true,_quality)
	elif art=="roadheader":
		rig=Mole.new()
		rig.build(preview,_quality)
	elif art=="borer":
		rig=Borer.new()
		rig.build(m.size,preview,_quality)
	elif art in Old.CARDS:
		rig=Plant.new()
		rig.make(art,m.ore,not preview)
	else:rig=tools.equipment(m.kind,m.size,not preview)
	rig.position=m.pos
	rig.rotation.y=m.yaw
	rig.set_meta(&"piece_id",m.id)
	for body:StaticBody3D in rig.find_children("*","StaticBody3D",true,false):body.set_meta(&"piece_id",m.id)
	if not preview:
		if rig is Plant:detail.install(rig)
		Detail.configure(rig,_quality)
		add_child(rig)
	return rig


func _sync(eye:Vector3)->void:
	_origin=eye
	_version=net.revision
	var radius:float=[370.,480.,625.,900.][clampi(_quality,0,3)]
	for id:int in stations.keys():
		var entry:Dictionary=stations[id]
		if id not in net.machines or not is_same(entry.model,net.machines[id]) or eye.distance_to(entry.model.pos)>radius+60.:
			entry.rig.queue_free()
			stations.erase(id)
	var homes:=[]
	for m:Dictionary in net.machines.values():
		if m.kind=="consumer":
			if _quality==0 and m.get("site_kind")=="hearth" and eye.distance_squared_to(m.pos)<1024.:homes.append(m.id)
			continue
		if m.id in stations or eye.distance_to(m.pos)>radius:continue
		stations[m.id]={"rig":_station(m),"model":m}
	if not homes.is_empty() and not _screen and get_parent() and "hab_view" in get_parent():
		_screen=Screen.new()
		add_child(_screen)
	if _screen:_screen.watch(get_parent(),homes)
	for id:int in runs.keys():
		var run:Dictionary=runs[id]
		if id not in net.links or not is_same(run.line,net.links[id]) or run.path!=net.links[id].path or not _near(run.path,eye,radius+60.):
			run.rig.queue_free()
			runs.erase(id)
	for line:Dictionary in net.links.values():
		if line.id in runs or not _near(line.path,eye,radius):continue
		var rig:=tools.route(line,support_height,true)
		Detail.configure(rig,_quality)
		add_child(rig)
		runs[line.id]={"rig":rig,"line":line,"path":line.path.duplicate(),"cars":[]}
	var sockets:={}
	for run in runs.values():
		if run.line.kind!="power":continue
		for id in [run.line.a,run.line.b]:
			if id in sockets:continue
			var m:Dictionary=net.machines[id]
			if m.kind=="pylon":continue
			var at:Vector3=net.port(id,"power",true)
			sockets[id]=at
			if id in insulators and insulators[id].position==at:continue
			if id in insulators:insulators[id].queue_free()
			var rig:=tools.insulator(m,at,true)
			Detail.configure(rig,_quality)
			add_child(rig)
			insulators[id]=rig
	for id in insulators.keys():
		if id not in sockets:
			insulators[id].queue_free()
			insulators.erase(id)
	_relabel()


static func _near(points:PackedVector3Array,eye:Vector3,radius:float)->bool:
	for i in range(1,points.size()):
		if Geometry3D.get_closest_point_to_segment(eye,points[i-1],points[i]).distance_to(eye)<radius:return true
	return false


func refresh(eye:Vector3)->void:
	if _version!=net.revision or eye.distance_squared_to(_origin)>400.:_sync(eye)
	for entry:Dictionary in stations.values():
		var m:Dictionary=entry.model
		if eye.distance_squared_to(m.pos)>57600.:continue
		var rig:Node3D=entry.rig
		var direction:Vector3=net.sun_direction
		if direction.length_squared()<.001:direction=Vector3.FORWARD
		if m.kind=="iris":rig.sample(1.,rig.basis.inverse()*direction,m.generation>0.,m.generation,m.charge,net.clock)
		elif m.kind=="roadheader":rig.sample(m,get_process_delta_time())
		elif m.kind=="receiver":
			var orbital:=Vector3(sin(net.clock*.015),.68,-.6).normalized()
			rig.set_link(rig.basis.inverse()*orbital,2 if m.generation>0. else 1,0.,get_process_delta_time())
		elif rig is Plant or rig is Borer:_sample(rig,m,direction)
	for run:Dictionary in runs.values():
		if run.line.kind in ["belt","lift"]:_traffic(run,eye)


func _sample(rig:Node3D,m:Dictionary,direction:Vector3)->void:
	var lamp:="live" if m.running else "idle"
	if not m.enabled:lamp="off"
	elif m.tripped or not m.powered:lamp="fault"
	elif m.status.begins_with("Needs"):lamp="starved"
	elif m.status=="Output blocked":lamp="full"
	if rig is Borer:
		var phase:float=m.progress
		if m.running and m.recipe!="":phase=minf(1.,phase+net._pending/net._interval(m,net.recipes[m.recipe]))
		rig.sample(phase,m.heat,lamp)
		return
	var fill:float=float(net.total(m.stock))/maxi(1,m.capacity)
	var secondary:=0.
	if m.kind in net.Grid.STORAGE:fill=m.charge/net.Grid.STORAGE[m.kind][0]
	if m.kind=="fission":fill=m.heat/90.
	if m.kind in ["fuel_cell","electrolyser"]:
		fill=m.stock.get("oxygen",0)/10.
		secondary=m.stock.get("hydrogen",0)/10.
	if m.kind=="tracking":rig.hinge.SolarPitch.rotation.y=atan2(-direction.x,-direction.z)-m.yaw
	var seconds:float=m.shaft+(net._pending if m.running else 0.)
	var cycle:float=m.progress
	if m.running and m.recipe!="":cycle=minf(1.,m.progress+net._pending/net.recipes[m.recipe].seconds)
	rig.sample(seconds,cycle,m.running,fill,lamp,secondary,m.stock.get("water",0)/12.,m.recipe)


func _traffic(run:Dictionary,eye:Vector3)->void:
	var line:Dictionary=run.line
	var used:=0
	var last:float=line.length+1.5
	for packet:Dictionary in line.packets:
		var travelled:=minf(last-1.5,line.length*clampf((net.clock+(net._pending if line.enabled else 0.)-packet.sent)/packet.duration,0.,1.))
		if travelled<0.:break
		last=travelled
		var p:PackedVector3Array=line.path
		for i in range(1,p.size()):
			var span:=p[i-1].distance_to(p[i])
			if span<.0001:continue
			if travelled>span and i<p.size()-1:
				travelled-=span
				continue
			var point:=p[i-1].lerp(p[i],clampf(travelled/span,0.,1.))
			if point.distance_squared_to(eye)>25600.:break
			if used==run.cars.size():
				var s:=Sled.new()
				run.rig.add_child(s)
				s.make({},60.)
				run.cars.append(s)
			var sled:Node3D=run.cars[used]
			sled.show()
			used+=1
			var axis:=p[i-1].direction_to(p[i])
			var basis:=Basis.looking_at(axis,Vector3.BACK if absf(axis.y)>.9 else Vector3.UP)
			if absf(axis.y)>.9:basis=Basis.IDENTITY
			sled.transform=Transform3D(basis,point-basis.y*1.05)
			var cargo:String=packet.item
			if cargo not in Old.CARGO:cargo=PROXY.get(net.items[cargo].group,"plate")
			sled.load_carrier(cargo)
			sled.observe(eye)
			break
	for i in range(used,run.cars.size()):run.cars[i].hide()
