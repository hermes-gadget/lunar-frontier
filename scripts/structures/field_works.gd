class_name FieldWorks
extends Node3D
## World presentation of a FieldYard. Stations, moving payloads, supply
## leads, caches and pressurised living spaces share a stable installation ID.
const Yard := preload("res://scripts/sim/yard.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Line := preload("res://scripts/sim/production.gd")
const Pressure := preload("res://scripts/sim/pressure.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
const RangeWorks:=preload("res://scripts/structures/launch_site.gd")
const Annex := preload("res://scripts/structures/annex.gd")
const Luminaires := preload("res://scripts/structures/luminaires.gd")
const RoadGuides := preload("res://scripts/structures/road_guides.gd")
const Tern := preload("res://scripts/vehicles/tern.gd")
const Iris:=preload("res://scripts/structures/iris.gd")
const Helios:=preload("res://scripts/structures/field_generator.gd")
const Receiver:=preload("res://scripts/structures/receiver.gd")
const Plant := preload("res://scripts/structures/plant.gd")
const Overpass:=preload("res://scripts/structures/overpass.gd")
const Footing:=preload("res://scripts/structures/footing.gd")
const Lead := preload("res://scripts/structures/lead.gd")
const CableBed := preload("res://scripts/structures/power_bed.gd")
const Track := preload("res://scripts/structures/track.gd")
const Sled := preload("res://scripts/structures/sled.gd")
const Freight := preload("res://scripts/structures/freight.gd")
const Turnout := preload("res://scripts/sim/turnout.gd")
const PROJECTION := preload("res://shaders/projection.gdshader")
var yard: Yard
var operations:RefCounted
var quality := 1
var rigs := {}
var trucks:={}
var road_guides: RoadGuides
var luminaires := Luminaires.new()
var wires := {}
var tracks := {}
var parcels := {}
var effects := {}
var next_rooms := {}
var crew_passage := {}
var inbound := {}
var residents := 0
var dinner := 0
var zone := ""
var cabin := 0
var pressure := 0.
var door_status := ""
var face_distance:=9.
var _focus := Vector3.ZERO
var _optical_shade:={}
var _wire_sample := -INF
var _wire_count := 0
var _reel: Lead
var _cable_bed := {}


func _init() -> void:
	add_child(luminaires)


func setup(data: Yard, detail: int) -> void:
	name="Field works"
	yard=data
	quality=detail
	luminaires.setup(detail)
	yard.changed.connect(_edited)
	_sync()


func set_light_quality(level: int) -> void:
	luminaires.set_light_quality(level)


func resolution(detail: int) -> void:
	if quality==detail: return
	quality=detail
	luminaires.set_detail(detail)
	if road_guides: road_guides.set_quality(detail)
	for t: Track in tracks.values(): t.set_detail(quality)
	for cable: Lead in wires.values(): cable.set_detail(quality)
	if is_instance_valid(_reel):_reel.set_detail(quality)
	for obj:Node3D in rigs.values():
		var footing:=obj.get_node_or_null("RegolithContact") as Footing
		if footing:footing.set_quality(quality)
		if obj is Receiver or obj is Helios or obj is Iris or obj is Overpass or obj is RangeWorks:obj.set_quality(quality)
		elif obj is Plant and obj.handler:obj.handler.set_quality(quality)


static func assembly(kind: String, mineral: String, physical: bool) -> Node3D:
	if kind in ["launch","gallery"]:return RangeWorks.make(kind,physical)
	if kind=="helios":return Helios.make(physical)
	if kind=="iris":return Iris.make(physical)
	if kind=="receiver":return Receiver.make(physical)
	if kind=="overpass":return Overpass.make(physical)
	if kind=="hearth":
		var home:=Hearth.new()
		home.make()
		if physical: home.fit_physics()
		return home
	if kind in ["crew_wing","workshop"]:
		var room:=Annex.new()
		room.make(kind,physical)
		return room
	var machine:=Plant.new()
	machine.make(kind,mineral,physical)
	return machine


func _install(u: Dictionary) -> void:
	var obj:=assembly(u.kind,u.mineral,true)
	obj.transform=Transform3D(Basis(Vector3.UP,u.yaw),u.position)
	obj.set_meta("work_id",u.id)
	rigs[u.id]=obj
	add_child(obj)
	if obj is Overpass or obj is Helios or obj is Iris or obj is RangeWorks:obj.set_quality(quality)
	if obj is Receiver:
		obj.set_quality(quality)
		_track_orbit(obj,u,0.)
	if u.kind=="junction":
		var car:=Sled.new()
		car.name="Deck"
		obj.add_child(car)
		car.make({},[21.,36.,58.,88.][clampi(quality,0,3)])
		car.hide()
	obj.reset_physics_interpolation()
	if u.deploy>0.:
		var effect:=ShaderMaterial.new()
		effect.shader=PROJECTION
		effect.set_shader_parameter("deployment",true)
		effect.set_shader_parameter("elevation",u.position.y)
		effect.set_shader_parameter("height",Catalog.CARDS[u.kind].height)
		# A renderer-less simulation has no material storage or shader
		# parameters. Mechanical deployment still runs in these builds.
		var geometry:=[] if DisplayServer.get_name()=="headless" else obj.find_children("*","GeometryInstance3D",true,false)
		for item: GeometryInstance3D in geometry:
			item.material_overlay=effect
		effects[u.id]={"material":effect,"pieces":geometry}
	# The disturbed soil remains outside the machine's deployment effect.
	obj.add_child(Footing.make(u,yard.field,quality))


func _reveal(u: Dictionary, machine: Node3D) -> void:
	var t:=clampf(1.-(u.deploy-yard._accum)/float(Yard.ERECT.get(u.kind,2.55)),0.,1.)
	var fx: Dictionary=effects[u.id]
	if machine is Plant: machine.set_unfolded(smoothstep(.17,.97,t))
	fx.material.set_shader_parameter("progress",t)
	if t>=1.:
		for item: GeometryInstance3D in fx.pieces:
			item.material_overlay=null
		effects.erase(u.id)


func _harnesses() -> void:
	var plan:=Lead.layout(yard.leads,yard.units,rigs)
	var revised:=plan.size()!=_wire_count
	for id:int in plan:
		var slot:Lead.Connection=plan[id]
		var existing:Lead=wires.get(id)
		if existing:
			if existing.fits(slot,yard.field):continue
			remove_child(existing)
			existing.queue_free()
		revised=true
		var harness:=Lead.new()
		add_child(harness)
		harness.install(slot,yard.field,quality,yard.fleet.traffic)
		harness.set_meta("work_id",id)
		wires[id]=harness
	if revised:
		_cable_bed=CableBed.seat(wires)
		_wire_count=wires.size()
		_sample_reel(true)
	_sample_leads()


func bind_reel(lead: Lead) -> bool:
	if not yard or not rigs.has(yard.grid.service.station):return false
	_reel=lead
	_sample_reel(true)
	return true


func _sample_reel(force:=false) -> void:
	if not is_instance_valid(_reel) or _reel.is_queued_for_deletion():return
	var station:=yard.grid.service.station
	if not rigs.has(station) or not is_instance_valid(_reel.rover):return
	var pickup:=_reel.pickup()
	var prev:=_reel.socket_a.port
	if force or pickup.origin.distance_squared_to(prev.origin)>.000002 or pickup.basis.z.distance_squared_to(prev.basis.z)>.000009:
		var unit:Dictionary=yard.units[station]
		# Service picks a side of multi-port habitats using the rover centre.
		var target:=Lead.terminal(rigs[station],unit.kind,_reel.rover.global_position)
		var occupied:=0
		var tap_depth:=0.
		for fixed: Lead in wires.values():
			if fixed.contact_a!=target.origin and fixed.contact_b!=target.origin:continue
			occupied+=1
			if fixed.ground_run.is_empty():tap_depth=fixed.socket_a.depth
		_reel.remount(pickup,target,unit,occupied,yard.field,quality,yard.fleet.traffic,tap_depth)
		CableBed.plug(_cable_bed,_reel)
	var bus:=yard.grid.bus_for(station)
	_reel.set_circuit(true,bus.get("available_kw",0.)>.0001)


func _sample_leads() -> void:
	_wire_sample=yard.time
	for id:int in wires:
		var link:Dictionary=yard.leads[id]
		var bus:Dictionary=yard.grid.bus_for(link.a)
		wires[id].set_circuit(yard.grid.conducts(link),bus.get("available_kw",0.)>.0001)


func _rail(link: Dictionary) -> void:
	var rail:=Track.new()
	add_child(rail)
	rail.make(link.path,yard.field,quality)
	rail.set_meta("work_id",link.id)
	tracks[link.id]=rail


func _parcel(cache: Dictionary) -> void:
	var stack:=Node3D.new()
	stack.name="Returned stock"
	stack.position=cache.position
	stack.set_meta("work_id",cache.id)
	add_child(stack)
	parcels[cache.id]=stack
	var i:=0
	for item: String in cache.stock:
		var box:=Freight.item(item)
		box.position.x=.89*(i%2)
		box.position.z=1.17*floori(i/2.)
		stack.add_child(box)
		i+=1
		if i>=4: break


func _prune(nodes: Dictionary, state: Dictionary) -> void:
	for key: int in nodes.keys():
		if state.has(key): continue
		var obj: Node=nodes[key]
		remove_child(obj)
		obj.queue_free()
		nodes.erase(key)


func _edited(reason: String, _id: int) -> void:
	if reason in ["restore","install","remove"]:_optical_shade.clear()
	if reason in ["switch","breaker","line_switch"]:
		luminaires.observe(_focus)
		_sample_leads()
	if reason=="turn":
		var panel: Node3D=rigs[_id]
		panel.rotation.y=yard.units[_id].yaw
		for wire in yard.adjacent(_id,yard.leads):
			if not wires.has(wire): continue
			var old: Node=wires[wire]
			remove_child(old)
			old.queue_free()
			wires.erase(wire)
		_sync()
	if reason=="restore":
		for collection in [rigs,wires,tracks,parcels,trucks]: _prune(collection,{})
		effects.clear()
	if reason in ["schedule","retire"]:
		# Keep the cable continuous through each ground crossing without
		# rebuilding lead meshes on the untouched side of the region.
		for wire:int in wires.keys():
			var lead:Lead=wires[wire]
			if reason=="schedule" and not lead.requires_trench(yard.fleet.traffic):continue
			if reason=="retire" and lead.buried.is_empty():continue
			remove_child(lead)
			lead.queue_free()
			wires.erase(wire)
	if reason=="retire" and trucks.has(_id):
		var bay:int=trucks[_id].cradle
		if bay and rigs.has(bay):rigs[bay].park_lift()
	if reason in ["install","restore","wire","rail","remove","improve","release","schedule","retire"]: _sync()
	if reason=="transfer":
		if parcels.has(_id):
			parcels[_id].queue_free()
			parcels.erase(_id)
			if yard.caches.has(_id): _parcel(yard.caches[_id])
			elif road_guides: road_guides.invalidate()


func _sync() -> void:
	_prune(rigs,yard.units)
	_prune(wires,yard.leads)
	_prune(tracks,yard.lines)
	_prune(parcels,yard.caches)
	_prune(trucks,yard.fleet.lines)
	next_rooms.clear()
	for id in effects.keys():
		if not yard.units.has(id): effects.erase(id)
	for u: Dictionary in yard.units.values():
		if not rigs.has(u.id): _install(u)
		if u.kind=="depot":rigs[u.id].berth(yard.fleet.berths.has(u.id),quality)
		if u.get("parent",0)!=0: next_rooms[u.parent]=u.id
	luminaires.fit(yard.units,rigs,next_rooms)
	var gallery:=yard.closest("gallery",Vector3.ZERO)
	if gallery:
		var launch:=yard.closest("launch",Vector3.ZERO)
		if launch:rigs[gallery].aim_scope(rigs[launch].socket("TankerAim"))
	_harnesses()
	for link: Dictionary in yard.lines.values():
		if tracks.has(link.id) and tracks[link.id].route.points!=link.path.points:
			var old: Node=tracks[link.id]
			remove_child(old)
			old.queue_free()
			tracks.erase(link.id)
		if not tracks.has(link.id): _rail(link)
	for task:Dictionary in yard.fleet.lines.values():
		if trucks.has(task.id):continue
		var truck:=Tern.new()
		add_child(truck)
		truck.make(task.id,quality)
		trucks[task.id]=truck
		truck.sample(yard.fleet,task,rigs,_focus,yard._accum,quality)
		truck.reset_physics_interpolation()
	for cache: Dictionary in yard.caches.values():
		if not parcels.has(cache.id): _parcel(cache)
	if not road_guides and not yard.fleet.lines.is_empty():
		road_guides=RoadGuides.make(quality) as RoadGuides
		if road_guides:
			add_child(road_guides)
			if yard.rocks: yard.rocks.cuts_changed.connect(road_guides.invalidate)
	if road_guides: road_guides.invalidate()


func _track_orbit(rig:Receiver,u:Dictionary,dt:float) -> void:
	var now:=yard.time+yard._accum
	var aim:=Yard.Power.Meridian.from_head(u.position,now)
	if not u.enabled or u.deploy>0. or aim.normalized().y<0.:aim=Vector3.ZERO
	var local:=rig.basis.inverse()*aim
	var sample:Dictionary=_optical_shade.get(u.id,{})
	if sample.is_empty() or absf(now-sample.time)>Yard.Power.RECHECK:
		var light:=Yard.Power.sun(now)
		var exposed:=yard.field.sun_visible(u.position+Vector3.UP*2.5,light)
		sample={"time":now,"level":.15 if exposed else 1.}
		_optical_shade[u.id]=sample
	rig.set_link(local,u.get("link",0),sample.level,dt)


func update(dt: float, eye: Vector3, feet: Vector3) -> void:
	_focus=eye
	if _wire_sample!=yard.time:_sample_leads()
	_sample_reel()
	luminaires.observe(eye)
	if road_guides: road_guides.follow(yard,wires,eye)
	zone=""
	cabin=0
	door_status=""
	pressure=0.
	for u: Dictionary in yard.units.values():
		var obj: Node3D=rigs[u.id]
		if effects.has(u.id): _reveal(u,obj)
		var distance:=eye.distance_squared_to(obj.position)
		if distance>2250000. and quality<2 and u.kind not in Yard.HABITABLE:
			if obj.visible: obj.hide()
			continue
		if not obj.visible: obj.show()
		if u.kind in Yard.HABITABLE:
			_room(u,obj,feet,dt)
		elif obj is RangeWorks:
			obj.set_power(u.powered)
			var receipts:Dictionary=operations.delivered if operations and yard.phase==5 and not yard.sandbox else {}
			obj.show_load(receipts,u.powered,operations!=null and operations.postflight,u.get("conditioning",false))
		elif obj is Iris:
			var now:=yard.time+yard._accum
			var progress:=1.-maxf(0.,u.deploy-yard._accum)/Yard.ERECT.iris
			obj.sample(progress,obj.basis.inverse()*Yard.Power.sun(now),u.powered and u.sun_kw>0.,u.flow,u.hot_kwh,now)
		elif obj is Helios:
			obj.sample(u.powered,u.flow,yard.time+yard._accum)
		elif obj is Receiver:
			_track_orbit(obj,u,dt)
		elif obj is Overpass:
			if distance<640000.:obj.sample(u,yard._accum,eye)
		elif distance<202500.:
			var spin: float = u.shaft
			var phase: float=u.phase
			if u.running or (u.kind=="mast" and u.powered):
				var extra: float=yard._accum*u.multiplier
				if u.kind=="cell":extra*=u.flow/yard.Generator.CELL_KW
				elif u.kind=="fission":extra*=.38
				spin+=extra
				var rule := Line.recipe(u)
				if not rule.is_empty(): phase=minf(1.,phase+extra/rule.time)
			var water:float=float(u.stock.get("water",0))/Catalog.CARDS.cell.capacity if u.kind=="cell" else 0.
			obj.sample(spin,phase,u.running,Line.fill(u),Line.light(u),Line.fill(u,true),water,"lifting" if u.get("road_lift",false) else Line.recipe_id(u))
			if u.kind=="junction":
				var pose:=Turnout.pose(u,yard._accum)
				obj.set_route(pose.angle,u.merge,pose.port if u.powered else "")
				var car: Sled=obj.get_node("Deck")
				car.visible=pose.payload!=""
				if car.visible:
					car.load_carrier(pose.payload)
					car.transform=pose.frame
					car.observe(eye)
	for line: Dictionary in yard.lines.values():
		var obj: Track=tracks[line.id]
		obj.display(line,yard._accum,eye)
	for task:Dictionary in yard.fleet.lines.values():
		trucks[task.id].sample(yard.fleet,task,rigs,eye,yard._accum,quality)


func _room(u: Dictionary, obj: Node3D, feet: Vector3, dt: float) -> void:
	var successor: int=next_rooms.get(u.id,0)
	var linked: bool=successor>0 and yard.units[successor].deploy<=0. and u.deploy<=0.
	var message:=Pressure.cycle(u,obj.to_local(feet),linked,dt,crew_passage.has(u.id),inbound.get(u.id,INF))
	if message!="": door_status=message
	var c: Dictionary=u.lock
	var lamp_power: bool=u.powered or (u.enabled and c.backup>0. and u.deploy<=0.)
	if obj is RangeWorks:
		obj.set_doors(c.inner,c.outer)
		obj.set_power(lamp_power)
	elif obj is Hearth:
		if obj.is_powered!=lamp_power: obj.set_power(lamp_power)
		obj.set_doors(c.inner,c.outer,c.rear)
		obj.set_crew(residents)
	else:
		obj.set_rear(c.rear)
		if u.kind=="workshop":obj.set_canopy(u.get("canopy",true))
		obj.set_power(lamp_power)
		obj.set_crew(residents,dinner)
		obj.sample(u.shaft+(yard._accum if u.powered else 0.))
	var where: String=obj.zone(feet)
	if where!="":
		cabin=u.id
		zone=where
		pressure=c.chamber if zone=="airlock" else u.pressure


func aim(camera: Camera3D, operator: CharacterBody3D, reach:=9., include_lines:=false, include_vehicles:=false) -> int:
	var src:=camera.global_position
	var fwd: Vector3 = -camera.global_basis.z
	var query:=PhysicsRayQueryParameters3D.create(src,src+fwd*reach,1,[operator.get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if include_vehicles:face_distance=reach if hit.is_empty() else src.distance_to(hit.position)
	if not hit.is_empty():
		var node: Node=hit.collider
		while is_instance_valid(node) and node!=self:
			if include_vehicles and node.has_meta("truck_id"):return node.get_meta("truck_id")
			if node.has_meta("work_id"):
				var id: int=node.get_meta("work_id")
				if not yard.lines.has(id) or include_lines: return id
				break
			node=node.get_parent()
		reach=minf(reach,src.distance_to(hit.position)+.2)
	# Aiming close to a loose package or a panel's open truss is sufficient.
	var nearest:=0
	var best:=.015
	for entries: Dictionary in [yard.caches,yard.units]:
		for u: Dictionary in entries.values():
			var pos: Vector3=u.position+Vector3.UP*(1.51 if u.has("kind") else .43)
			if u.get("kind","") in ["overpass","iris","helios","launch","gallery"]:pos=Catalog.panel(u)
			var d: float=pos.distance_to(src)
			if d>reach or d<.04: continue
			var score:=1.-fwd.dot(src.direction_to(pos))+.000004*d
			if score<best:
				nearest=u.id
				best=score
	return nearest
