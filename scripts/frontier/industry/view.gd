extends Node3D
## Editable world presentation of the industrial network. Simulation continues
## when a site is outside the camera's streaming radius.
const Plant=preload("res://scripts/structures/plant.gd")
const Iris=preload("res://scripts/structures/iris.gd")
const Receiver=preload("res://scripts/structures/receiver.gd")
const Sled=preload("res://scripts/structures/sled.gd")
const Old=preload("res://scripts/sim/catalog.gd")
const UtilityArt:=preload("res://scripts/frontier/industry/utility_art.gd")
const Workshop:=preload("res://scripts/frontier/industry/workshop_art.gd")
const HoldArt=preload("res://scripts/frontier/industry/hold_art.gd")
const Fittings=preload("res://scripts/frontier/industry/fittings.gd")
const Hardware=preload("res://scripts/frontier/industry/service_hardware.gd")
const Transport=preload("res://scripts/frontier/industry/transport_hardware.gd")
const Detail=preload("res://scripts/frontier/industry/detail.gd")
const Mounts=preload("res://scripts/frontier/industry/mounts.gd")
const Rim=preload("res://scripts/world/rim_light.gd")
const Lamps=preload("res://scripts/frontier/industry/task_lamps.gd")
const Cuttings=preload("res://scripts/frontier/industry/cuttings.gd")
const Screen=preload("res://scripts/frontier/industry/hearth_screen.gd")
const Mole=preload("res://scripts/frontier/dig/machine.gd")
const Borer=preload("res://scripts/frontier/industry/borer.gd")
const IceTap=preload("res://scripts/frontier/industry/ice_tap.gd")
const Exchanger=preload("res://scripts/frontier/industry/recuperator.gd")
const RateDisplay:=preload("res://scripts/frontier/industry/rate_display.gd")
const FONT=preload("res://assets/identity/transit.ttf")
const PROXY:={"cast":"plate","electronics":"processor","refractory":"ceramic","reservoir":"drum","dewar":"tank","cable":"cable"}
var net:RefCounted
var tools:=Fittings.new()
var detail:=Detail.new()
var _hardware:=Hardware.new()
var _transport:=Transport.new()
var _tasks:=Lamps.new()
var _cuttings:=Cuttings.new()
var _screen:Screen
var _mounts:Mounts
var stations:={}
var runs:={}
var insulators:={}
var support_height:=Callable()
var _markers:={}
var _mode:=""
var _origin:=Vector3.INF
var _version:=-1
var _quality:=1
var _lighting:=-1
var _dock_id:=0
var _meters:={}
var _meter_poll:=0


func setup(model:RefCounted,quality:=1)->void:
	net=model
	if _lighting<0:_tasks.set_level(quality)
	_meter_poll=0
	if _screen and quality!=0:_screen.watch(null,[])
	if _quality!=quality:
		for entry in stations.values():
			if entry.rig is Borer or entry.rig is Iris or entry.rig is Receiver:
				entry.rig.set_quality(quality)
			Detail.configure(entry.rig,quality)
			if entry.rig is Mole and (_quality>=2)!=(quality>=2):entry.rig.set_quality(quality)
			_hardware.configure(entry.rig,net.cards[entry.model.kind].art,quality)
			# Daylight only propagates *changes* of terrain shade. On a live
			# upgrade, newly mounted fittings need the current mask as well.
			if _quality<2 and quality>=2 and entry.rig.get_meta(&"in_terrain_shadow",false):
				Rim.new()._set_layers(entry.rig,true)
		for run in runs.values():
			Detail.configure(run.rig,quality)
			_transport.route(run.rig,quality)
			for sled in run.cars:_transport.car(sled,quality)
		for rig in insulators.values():Detail.configure(rig,quality)
	_quality=quality
	_version=-1


func set_lighting(level:int)->void:
	_lighting=clampi(level,0,3)
	_tasks.set_level(_lighting)


func set_particles(level:int)->void:
	_cuttings.configure(level)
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
	if art=="iris":rig=Iris.make(not preview,_quality)
	elif m.kind in UtilityArt.Utility.KINDS:
		rig=UtilityArt.new()
		rig.build(tools,m,preview)
	elif m.kind in Workshop.Shops.LINES:
		rig=Workshop.new()
		rig.build(tools,m,preview)
	elif m.kind in HoldArt.Holds.SLOTS:
		rig=HoldArt.new()
		rig.build(tools,m,net.items,preview)
	elif art=="oxy_station":
		rig=IceTap.new()
		rig.build(tools,preview)
	elif art=="heat_exchanger":
		rig=Exchanger.new()
		rig.build(tools,preview)
	elif art=="receiver":rig=Receiver.make(not preview,_quality)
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
		_hardware.configure(rig,art,_quality)
		add_child(rig)
	return rig


func valve_at(id:int)->Vector3:
	if id not in net.machines:return Vector3.INF
	var m:Dictionary=net.machines[id]
	if m.kind!="oxy_station":return Vector3.INF
	return m.pos+IceTap.COUPLING.rotated(Vector3.UP,m.yaw)


func dock(id:int,tank_fraction:float,suit_point:Vector3)->void:
	if _dock_id!=id and _dock_id in stations:
		var previous:Node3D=stations[_dock_id].rig
		if previous is IceTap:previous.release()
	_dock_id=id
	if id not in stations:return
	var rig:Node3D=stations[id].rig
	if rig is IceTap:
		rig.connect_suit(tank_fraction,rig.transform.affine_inverse()*suit_point,net.clock+net._pending)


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
	if _quality==0 and not _screen and get_parent() and "hab_view" in get_parent():
		_screen=Screen.new()
		add_child(_screen)
	if _screen and _quality==0:_screen.watch(get_parent(),homes,eye)
	for id:int in runs.keys():
		var run:Dictionary=runs[id]
		if id not in net.links or not is_same(run.line,net.links[id]) or run.path!=net.links[id].path or not _near(run.path,eye,radius+60.):
			run.rig.queue_free()
			runs.erase(id)
	for line:Dictionary in net.links.values():
		if line.id in runs or not _near(line.path,eye,radius):continue
		var rig:=tools.route(line,support_height,true)
		Detail.configure(rig,_quality)
		_transport.route(rig,_quality)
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
	_tasks.survey(stations,eye,_quality)
	_cuttings.survey(stations,eye)
	_relabel()


static func _near(points:PackedVector3Array,eye:Vector3,radius:float)->bool:
	for i in range(1,points.size()):
		if Geometry3D.get_closest_point_to_segment(eye,points[i-1],points[i]).distance_to(eye)<radius:return true
	return false


func _seats(eye:Vector3,changed:bool)->void:
	if not support_height.is_valid():
		if _mounts:_mounts.hide()
		return
	var host:=get_parent()
	var stamp:=Vector2i.ZERO
	if host and "geo" in host and "hab" in host:stamp=Vector2i(host.geo.revision,host.hab.revision)
	if not _mounts:
		_mounts=Mounts.new()
		add_child(_mounts)
	if changed or stamp!=_mounts.revision:
		_mounts.rebuild(stations,net.cards,support_height,stamp,eye,_quality)


func refresh(eye:Vector3)->void:
	var changed:bool=_version!=net.revision or eye.distance_squared_to(_origin)>400.
	if changed:_sync(eye)
	elif _quality==0 and _screen:_screen.refresh_modules(_origin)
	_seats(eye,changed)
	_tasks.update(self,eye,get_physics_process_delta_time())
	var now:=Time.get_ticks_msec()
	if now>=_meter_poll:
		_meter_poll=now+500
		_refresh_meters(eye)
	for entry:Dictionary in stations.values():
		var m:Dictionary=entry.model
		if eye.distance_squared_to(m.pos)>57600.:continue
		var rig:Node3D=entry.rig
		var direction:Vector3=net.sun_direction
		if direction.length_squared()<.001:direction=Vector3.FORWARD
		if m.kind=="iris":rig.sample(1.,rig.basis.inverse()*direction,m.generation>0.,m.generation,m.charge,net.clock)
		elif rig is IceTap:rig.sample(net.life_reading(m.id),net.clock+net._pending)
		elif rig is Exchanger:rig.sample(m.get("batch_kj",0.)+m.get("water_kj",0.),m.running)
		elif rig is Fittings.Skid or rig is HoldArt:rig.sample(m)
		elif rig is UtilityArt:
			var parent:int=m.get("header",m.get("target",m.get("incident",0)))
			var axis:=Vector3.ZERO
			if parent in net.machines:
				var head:Dictionary=net.machines[parent]
				axis=UtilityArt.Utility.aim(head)-UtilityArt.Utility.aim(m)
			rig.sample(m,rig.basis.inverse()*direction,rig.basis.inverse()*axis,net.clock+net._pending)
		elif rig is Workshop:rig.sample(m,net._pending/maxf(.5,net.cycle_seconds(m)))
		elif m.kind=="roadheader":rig.sample(m,get_process_delta_time())
		elif m.kind=="receiver":
			var orbital:=Vector3(sin(net.clock*.015),.68,-.6).normalized()
			rig.set_link(rig.basis.inverse()*orbital,2 if m.generation>0. else 1,0.,get_process_delta_time())
		elif rig is Plant or rig is Borer:_sample(rig,m,direction)
	_cuttings.update(self,eye,net._pending)
	for run:Dictionary in runs.values():
		if run.line.kind in ["belt","lift"]:_traffic(run,eye)

func _refresh_meters(eye:Vector3)->void:
	# Reading the full sixty-second traces is intentionally bounded even
	# within a dense bank of small machines. No clocks on individual rigs.
	var candidates:=[]
	for entry:Dictionary in stations.values():
		var m:Dictionary=entry.model
		var distance:=eye.distance_squared_to(m.pos)
		if _quality>=2 and distance<6400.:Detail.Coatings.weather(entry.rig,m)
		if m.recipe=="" or distance>RateDisplay.LIMIT*RateDisplay.LIMIT:continue
		candidates.append(m.id)
	candidates.sort_custom(func(a,b):
		return eye.distance_squared_to(stations[a].model.pos)<eye.distance_squared_to(stations[b].model.pos))
	var cap:=4 if _quality==0 else 6
	if candidates.size()>cap:candidates.resize(cap)
	for id in _meters.keys():
		var display:RateDisplay=_meters[id] if is_instance_valid(_meters[id]) else null
		if id not in candidates or not display or display.get_parent()!=stations[id].rig:
			if display:display.free()
			_meters.erase(id)
	for id:int in candidates:
		var reading:Dictionary=net.meter_reading(id)
		if reading.is_empty():continue
		if not _meters.has(id):
			var display:=RateDisplay.new()
			display.install(stations[id].rig,stations[id].model)
			_meters[id]=display
		var meter:RateDisplay=_meters[id]
		meter.sample(reading)
		if meter.plate:
			meter.plate.sample(eye,stations[id].model,reading.product,net.items[reading.product].name)


func _sample(rig:Node3D,m:Dictionary,direction:Vector3)->void:
	var lamp:="live" if m.running else "idle"
	if not m.enabled:lamp="off"
	elif m.tripped or not m.powered:lamp="fault"
	elif m.status.begins_with("Needs"):lamp="starved"
	elif m.status=="Output blocked":lamp="full"
	# Extrapolate at the same pace and boost as the next production tick.
	var cycle:float=m.progress
	if m.running and m.recipe!="":cycle=minf(1.,cycle+net._pending/net._interval(m,net.recipes[m.recipe]))
	if rig is Borer:
		rig.sample(cycle,m.heat,lamp)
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
	rig.sample(seconds,cycle,m.running,fill,lamp,secondary,m.stock.get("water",0)/12.,m.recipe)


func _traffic(run:Dictionary,eye:Vector3)->void:
	var line:Dictionary=run.line
	var used:=0
	var last:float=line.length+1.5
	# Held drives advance the dispatch stamp on every industrial tick.
	# Extrapolating between those ticks made a stationary carrier stutter.
	var now:float=net.clock
	if line.enabled and not line.packets.is_empty() and not net._line_held(line):
		now+=net._pending
	for packet:Dictionary in line.packets:
		var travelled:=minf(last-1.5,line.length*clampf((now-packet.sent)/packet.duration,0.,1.))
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
				s.make({},Transport.CAR_RANGE[clampi(_quality,0,3)])
				_transport.car(s,_quality)
				run.cars.append(s)
			var sled:Sled=run.cars[used]
			sled.show()
			used+=1
			var axis:=_carriage_heading(p,i,travelled,span)
			var basis:=Basis.IDENTITY if absf(axis.y)>.9 else Basis.looking_at(axis,Vector3.UP)
			sled.transform=Transform3D(basis,point-basis.y*1.05)
			var cargo:String=packet.item
			if cargo not in Old.CARGO:cargo=PROXY.get(net.items[cargo].group,"plate")
			sled.load_carrier(cargo)
			sled.observe(eye)
			# Match both 95 mm rollers to the parcel's full arc length,
			# including after pooling or a return from the distance mesh.
			if sled.car[0].visible:
				var spin:=fmod(-last/.095,TAU)
				for roller in sled.wheels:roller.rotation.x=spin
			break
	for i in range(used,run.cars.size()):run.cars[i].hide()

# Bring the two axles onto the bend before the centre passes the joint.
# Only attitude changes. The actual manifest and contact point still follow
# the exact polyline, and vertical elevators keep a level payload deck.
static func _carriage_heading(path:PackedVector3Array,index:int,along:float,span:float)->Vector3:
	var axis:=path[index-1].direction_to(path[index])
	if absf(axis.y)>.9:return axis
	var reach:=minf(.46,.5*span)
	var offset:=minf(along,span-along)
	if offset>=reach:return axis
	var other:=axis
	if along<reach and index>1:
		other=path[index-2].direction_to(path[index-1])
	elif span-along<reach and index+1<path.size():
		other=path[index].direction_to(path[index+1])
	if absf(other.y)>.9 or axis.dot(other)<-.95:return axis
	return axis.lerp(other,.5*(1.-smoothstep(0.,reach,offset))).normalized()
