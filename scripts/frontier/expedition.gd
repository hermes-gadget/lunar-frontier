extends Node3D
## Offline authority for a 16 km expedition. Input owns no material accounts.
## A single clock drives every district, including those outside the camera.
signal screen_requested(which:String)
signal pointer_requested(visible:bool)
signal milestone(id:String)
signal incident(report:Dictionary)
const Visit:=preload("res://scripts/frontier/crew/visit.gd")
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const RecipePath:=preload("res://scripts/frontier/ui/recipe_path.gd")
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Suit:=preload("res://scripts/crew/field_body.gd")
const Craft:=preload("res://assets/nadir/nadir.glb")
const Lighting:=preload("res://scripts/world/lighting.gd")
const Channel:=preload("res://scripts/audio/watch_channel.gd")
const Observations:=preload("res://scripts/frontier/crew/observations.gd")
const Inputs:=preload("res://scripts/input/bindings.gd")
const Audio:=preload("res://scripts/audio/mix.gd")
const SunCycle:=2160.
const Arrival:=preload("res://scripts/frontier/play/arrival.gd")
const TOUCHDOWN:=Arrival.CONTACT+Arrival.HOLD
var controls:Inputs
var audio:Audio
var geo:=preload("res://scripts/frontier/geo/region.gd").new()
var lighting:=Lighting.new()
var _exterior:=preload("res://scripts/world/exterior_optics.gd").new()
var _lock_air:=preload("res://scripts/frontier/hab/lock_atmosphere.gd").new()
var _lens:=preload("res://scripts/world/field_lens.gd").new()
var _optics:=preload("res://scripts/world/field_optics.gd").new()
var _deck_contacts:=preload("res://scripts/frontier/hab/deck_contacts.gd").new()
var traces:=preload("res://scripts/frontier/geo/contact.gd").new()
var actor:=preload("res://scripts/actors/eva.gd").new()
var camera:=Camera3D.new()
var lamp:=SpotLight3D.new()
var _beam_target:=18.
var channel:=Channel.new()
var hands:=preload("res://scripts/crew/field_hands.gd").new()
var lower:=preload("res://scripts/crew/field_lower.gd").new()
var silhouette:Suit
var districts:=preload("res://scripts/frontier/sim/districts.gd").new()
var survival:=preload("res://scripts/frontier/sim/survival.gd").new()
var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
var ops:=preload("res://scripts/frontier/sim/field_ops.gd").new()
var commission:=preload("res://scripts/frontier/sim/commission.gd").new()
var return_walk:=preload("res://scripts/frontier/sim/return_walk.gd").new()
var career:=preload("res://scripts/frontier/sim/career.gd").new()
var hab:=preload("res://scripts/frontier/hab/habitat.gd").new()
var hab_view:=preload("res://scripts/frontier/hab/view.gd").new()
var net:=preload("res://scripts/frontier/industry/network.gd").new()
var net_view:=preload("res://scripts/frontier/industry/view.gd").new()
var works:=preload("res://scripts/frontier/sim/works.gd").new()
var work:=preload("res://scripts/frontier/play/projector.gd").new()
var expeditions:=preload("res://scripts/frontier/range/fieldwork.gd").new()
var freight:=preload("res://scripts/frontier/play/freight.gd").new()
var crew:=preload("res://scripts/frontier/play/specialists.gd").new()
var orbit:=preload("res://scripts/frontier/orbit/control.gd").new()
var legacy:=preload("res://scripts/frontier/legacy/projects.gd").new()
var port:=preload("res://scripts/frontier/port/spaceport.gd").new()
var visor:=preload("res://scripts/frontier/ui/visor.gd").new()
var book:=preload("res://scripts/frontier/ui/book.gd").new()
var wheel:=preload("res://scripts/frontier/ui/radial.gd").new()
var map:=preload("res://scripts/frontier/ui/chart.gd").new()
var pod:StaticBody3D
var arrival:Arrival
var quality:=2
var particles:=1
var stabilise:=.8
var fov:=72.
var show_hands:=true
var sandbox:=false
var unlimited:=false
var world_seed:=0
var district:=0
var next_id:=2
var elapsed:=0.
var live:=false
var descent:=0.
var fast:=0
var free_look:=true
var thrust:=false
var flight_pack:=preload("res://scripts/frontier/play/flight_pack.gd").new()
var caches:={}
var pulse:=0.
var returns:=[]
var readings:={}
## The one contact the visor follows; set by a scan (nearest) or chosen in the
## survey list. Retained through the turn until arrival, cancel or a new scan.
var focus:Dictionary={}
var _outlined_id:=""
var _outline_left:=0.
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
var marking_home:=false
var welcome_delay:=0.
var _recipe_path:Array=[]
var job_part:=""
var job_design:=""
var home_site:Dictionary={}
var resume_recipe:=""
var prompt:=""
var detail:=""
var mining_t:=0.
var _career_t:=0.
var _cache_nodes:={}
var _jump:=false
var _target:=0
var _survey_station:=0
var _resource:={}
var _held:=""
var _timer:=0.
var _sim_dt:=0.
var _advance:=0.
var _shift_start:=0.
var _advance_power:={}
var _remote_cuts:={}
var _watch:=preload("res://scripts/frontier/industry/watch_order.gd").new()
var _tracked_shift:=false
var _service_watch:=preload("res://scripts/frontier/port/service_watch.gd").new()
var _service_shift:=false
var _kit_shift:={}
var _mine_wait:=0.
var _mesh:={}
var _rng:=RandomNumberGenerator.new()
var daylight:=preload("res://scripts/frontier/industry/daylight.gd").new()
var _solar_alert:=false
var _last_inside:=false
var _speaker:=-1
var _dock:=0
var guiding_hatch:=false
var _landing:=Vector3.ZERO
var _touchdown:=false
var _flight_active:=false
var _simulated:=0.

func begin(input:Inputs,mix:Audio,level:int,entry:int,code:int,creative:bool,free_stock:bool,save:Dictionary={})->void:
	controls=input
	audio=mix
	quality=level
	district=save.get("district",entry)
	world_seed=save.get("seed",code)
	sandbox=save.get("sandbox",creative)
	unlimited=save.get("unlimited",free_stock)
	_rng.seed=world_seed
	geo.configure(world_seed,district,save.get("geography",{}))
	geo.set_quality(quality)
	add_child(geo)
	add_child(lighting)
	lighting.setup(geo.material,quality,geo.rock_material,camera)
	hab.height_at=geo.height_at
	hab.floor_at=geo.floor_at
	hab.solid=geo.solid
	pilot.items=net.items
	var kit:=Craft.instantiate()
	for part in kit.find_children("*","MeshInstance3D",true,false):_mesh[str(part.name)]=part.mesh
	kit.free()
	pod=Solid.fixed(self,"Nadir")
	_module(pod,"Nadir")
	Solid.column(pod,Vector3(0,1.72,0),1.29,2.8)
	for i in 4:
		var foot:=Vector3.FORWARD.rotated(Vector3.UP,PI*.25+i*PI*.5)
		Solid.strut(pod,foot*1.1+Vector3.UP*1.4,foot*2.16+Vector3.UP*.13,.12)
	pod.position=geo.spawn
	_landing=geo.ground(Vector2(geo.spawn.x,geo.spawn.z-3.45))+Vector3.UP*.12
	actor.make()
	add_child(actor)
	actor.warp(_landing)
	actor.step.connect(_footfall)
	add_child(traces)
	traces.setup(geo,actor,particles)
	actor.impact.connect(_impact)
	actor.push_off.connect(func():audio.one("glove","Suit",-6.))
	actor.rail_miss.connect(func():report("Conveyor crossing","Stand close and face straight across a low span. Press "+controls.hint("jump")+" to vault."))
	add_child(camera)
	add_child(_lens)
	camera.near=.045
	camera.far=21000.
	camera.fov=fov
	camera.transform=actor.eye_transform()
	camera.current=true
	camera.add_child(lamp)
	lamp.position=Vector3(-.15,.1,0.)
	lamp.spot_range=47.
	lamp.spot_angle=35.
	lamp.spot_attenuation=.9
	lamp.light_energy=18.
	lamp.light_color=Color("f5fbff")
	lamp.shadow_enabled=quality>=2
	lamp.visible=false
	hands.setup(camera,quality)
	lower.setup(actor,camera,quality)
	add_child(channel)
	channel.started.connect(_subtitle)
	add_child(expeditions)
	expeditions.setup(self)
	add_child(freight)
	freight.setup(self)
	add_child(port)
	port.setup(self)
	add_child(orbit)
	orbit.setup(self)
	add_child(legacy)
	legacy.setup(self)
	port.cargo_loaded.connect(pilot.credit)
	port.delivered.connect(career.review.bind(self))
	add_child(crew)
	crew.setup(self)
	works.setup(self)
	ops.setup(self)
	commission.setup(self)
	survival.setup(self)
	districts.setup(self)
	add_child(hab_view)
	add_child(net_view)
	net_view.support_height=conveyor_floor
	add_child(work)
	work.setup(self)
	var overlay:=CanvasLayer.new()
	overlay.layer=20
	add_child(overlay)
	for ui in [visor,wheel,map,book]:overlay.add_child(ui)
	visor.w=self
	milestone.connect(visor.on_milestone)
	wheel.w=self
	wheel.hide()
	map.setup(self)
	book.setup(self)
	if save.is_empty():
		_seed_stores()
		descent=TOUCHDOWN
		actor.seat(true)
		if sandbox:
			pilot.propellant=180.
			for id in career.TECH:career.tech[id]=true
			pilot.load_limit=195.
	else:
		restore(save)
		_clear_pads(works.sites.keys())
	geo.follow(actor.position,camera.position)
	_deck_contacts.clear()
	hab_view.set_quality(quality)
	hab_view.setup(hab,net,works.sites,geo)
	net_view.setup(net,quality)
	net_view.refresh(camera.position)
	if survival.station:survival.refresh_hose()
	visor.order=career.name_for()
	# A fresh start has no restored hint: derive the opening task now.
	career.refresh(self)
	return_walk.update(self,true)
	_update_sun()
	live=true
	if descent>0.:
		arrival=Arrival.new()
		add_child(arrival)
		arrival.mount(self)
		_descend(0.)
	else:_survey()

func _seed_stores()->void:
	# Fixed negative identities keep supply caches out of the construction
	# ID stream. A consumed case never reappears when the save is reopened.
	var id:=-10001
	for at:Vector3 in geo.rescue_sites():
		var box:={"id":id,"pos":at,"stock":{"ration":2},"rescue":false,"rescue_cache":true}
		caches[id]=box
		_render_case(box)
		id-=1

func _module(parent:Node3D,key:String)->void:
	var part:=MeshInstance3D.new()
	part.mesh=_mesh[key]
	parent.add_child(part)

func apply_preferences(data:Dictionary,native:bool,level:int)->void:
	quality=level
	fov=data.fov
	if is_instance_valid(port._film):port._film.saved.fov=fov
	else:camera.fov=fov
	show_hands=data.view_hands
	stabilise=data.horizon*.01
	actor.view_motion=data.motion*.01
	particles=data.particles
	traces.set_detail(particles)
	if arrival:arrival.configure(particles)
	geo.set_quality(data.relief,data.debris)
	_optics.configure(lighting,data,native)
	_optics.sync_contacts(self)
	_lens.configure(camera,data)
	_exterior.configure(data.get("exterior_reflections",false) and native)
	port.set_quality(level)
	lamp.shadow_enabled=data.lights>=2
	_deck_contacts.clear()
	hab_view.set_quality(level)
	hab_view.set_lighting(data.lights)
	net_view.setup(net,level)
	net_view.set_lighting(data.lights)
	net_view.set_particles(particles)
	freight.terrain_assist=data.assist
	hands.setup(camera,level)
	lower.set_detail(level)
	freight.apply_vehicle_settings()
	for ui in [visor,wheel,book,map]:ui.interface_scale=data.ui_scale*.01
	visor.guidance=data.objectives
	visor.subtitles=data.subtitles
	visor.caption_scale=data.caption_size*.01
	visor.contrast=data.contrast
	visor.flashes=data.flashes
	visor.ok=[Color("87e2c3"),Color("6cc5ff"),Color("a8f6c1")][data.color_mode]
	visor.warn=[Color("ff8549"),Color("ffc45c"),Color("dcacff")][data.color_mode]

func snapshot()->Dictionary:
	return {"schema":Manifest.FORMAT,"seed":world_seed,"district":district,"pilot":pilot.snapshot(),"survival":survival.snapshot(),"districts":districts.snapshot(),
		"actor":{"p":actor.position,"v":actor.velocity,"pitch":actor.pitch,"yaw":actor.yaw,
			"rail_step":actor.rail_step,"crouched":actor.crouched,"tucked":actor.tucked},
		"next_id":next_id,"seconds":elapsed,"sandbox":sandbox,"unlimited":unlimited,
		"geography":geo.snapshot(),"construction":works.snapshot(),"industry":net.snapshot(),
		"hab":hab.save(),"range":expeditions.snapshot(),"freight":freight.snapshot(),"port":port.snapshot(),"orbit":orbit.snapshot(),"legacy":legacy.snapshot(),"career":career.snapshot(),
		"crew":crew.staff,"caches":caches,"ops":ops.snapshot(),"channel":channel.snapshot(),
		"flight_kj":commission.flight_kj,"thrust":thrust,"auto_land":thrust and flight_pack.automatic,
		"descent":descent,"pending":_sim_dt,"seams":wheel.seam,
		"task":{"site":home_site.duplicate(),"part":job_part,"design":job_design,
			"recipe":resume_recipe,"path":RecipePath.clean(self,_recipe_path) if resume_recipe!="" else [],
			"focus":focus.get("id"),"welcome":welcome_delay}}

func restore(s:Dictionary)->void:
	survival.restore(s)
	next_id=s.next_id
	elapsed=s.seconds
	actor.warp(s.actor.p,s.actor.yaw,s.actor.pitch)
	actor.resume_crouch(s.actor.get("crouched",false),s.actor.get("tucked",false))
	actor.velocity=s.actor.v
	actor.resume_step(s.actor.get("rail_step"))
	camera.transform=actor.eye_transform()
	pilot.restore(s.pilot)
	ops.restore(s.ops)
	works.restore(s.construction)
	net.restore(s.industry,works.sites)
	preload("res://scripts/frontier/geo/provinces.gd").restore_grades(self)
	hab.restore(s.hab)
	career.restore(s.career)
	career.Proof.apply(self)
	commission.restore(s)
	districts.restore(s,true)
	freight.restore(s.freight)
	port.restore(s.port)
	expeditions.restore(s.get("range",{}))
	caches=s.caches
	for cache in caches.values():_render_case(cache)
	if not s.has("survival"):_seed_stores()
	channel.restore(s.channel)
	thrust=s.thrust
	flight_pack.reset()
	flight_pack.automatic=thrust and s.get("auto_land",false)
	descent=s.descent
	_sim_dt=s.get("pending",0.)
	wheel.seam=s.get("seams",false)
	var task=s.get("task",{})
	if task is Dictionary:
		var site=task.get("site",{})
		if site is Dictionary and site.get("pos") is Vector3 and site.pos.is_finite() and site.pos.length()<12000. and site.get("yaw") is int:
			home_site={"kind":"hearth","pos":site.pos,"yaw":posmod(site.yaw,4),"color":0}
		if str(task.get("part","")) in net.items:job_part=str(task.part)
		if str(task.get("design","")) in works.cards:job_design=str(task.design)
		if net.recipes.get(str(task.get("recipe","")),{}).get("maker")=="field":
			resume_recipe=str(task.recipe)
			_recipe_path=RecipePath.clean(self,task.get("path",[]))
		for d in geo.deposits:
			if is_same(d.id,task.get("focus")) and int(d.get("amount",1))!=0:focus=d
		if task.get("welcome") is float and is_finite(task.welcome):welcome_delay=clampf(task.welcome,0.,5.)
	if descent>0.:actor.seat(true)
	actor.comfortable=hab.can_stow(actor.position) or expeditions.sealed()
	_last_inside=actor.comfortable
	hands.room(_last_inside,true)
	orbit.restore(s.get("orbit",{}))
	legacy.restore(s.get("legacy",{}))
	career.refresh(self,true)

func sector()->String:
	if orbit.away():return "Cairn" if orbit.where=="orbit" else "Shuttle crossing"
	var which:=district
	var distance:=INF
	for i in geo.survey.landings.size():
		var p:Vector3=geo.survey.landings[i]
		var dist:=actor.position.distance_squared_to(p)
		if dist<distance:
			distance=dist
			which=i
	return Manifest.DISTRICTS[which]

func allocate()->int:
	next_id+=1
	return next_id-1

func item(key:String)->String:return net.items.get(key,{}).get("name",key.capitalize())
func goods(stock:Dictionary)->String:
	var labels:PackedStringArray=[]
	for k in stock:
		var count:String=("%.1f"%stock[k]) if stock[k] is float else str(stock[k])
		labels.append(count+" × "+item(k))
	return "   ·   ".join(labels) if labels.size() else "None"

func era()->int:return 8 if sandbox else mini(maxi(career.era,career.project),8)
func occupants()->Array:return ([] if orbit.away() else [actor.position])+crew.positions()
func report(label:String,note:="")->void:visor.notify(label,note)
func _subtitle(key:String)->void:
	# The flight deck captions its own channel, including restored calls.
	if not port.in_flight():visor.radio(channel.title()+"   ·   "+Channel.LINES[key])

func _footfall(_pos:Vector3,_normal:Vector3,_left:bool,metal:bool,force:float)->void:
	audio.pace(metal or actor.comfortable,force)
func _impact(speed:float)->void:
	hands.event("land")
	controls.rumble(.2,.25,.14)
	if speed>7.:survival.hurt((speed-7.)*7.5,"Hard landing")

func _descend(dt:float)->void:
	descent=maxf(0.,descent-dt)
	var t:=TOUCHDOWN-descent
	var h:=Arrival.height(descent)
	pod.position=geo.spawn+Vector3.UP*h
	if arrival:arrival.frame(self,t,h)
	hands.hide()
	lower.hide()
	if t>=Arrival.CONTACT and not _touchdown:
		audio.one("crane","Suit",-2.,.74)
		controls.rumble(.5,.7,.48)
		_touchdown=true
	if descent<=0.:
		if arrival:
			arrival.hide()
			arrival.queue_free()
			arrival=null
		actor.seat(false)
		actor.warp(_landing)
		camera.transform=actor.eye_transform()
		camera.fov=fov
		camera.reset_physics_interpolation()
		# The landing order carries the opening copy; no caption competes with it.
		audio.one("pressure_release")
		milestone.emit("arrival")

func set_pointer(enabled:bool)->void:
	free_look=not enabled
	controls.clear()
	pointer_requested.emit(enabled)

func _render_case(cache:Dictionary)->void:
	var body:=Solid.fixed(self,"FieldCase")
	_module(body,"DropCase")
	var height:=.53
	if not cache.get("rescue",false):
		body.collision_layer=actor.STEP_CARGO
		height=.28
		body.get_child(0).scale.y=height/.53
	Solid.box(body,Vector3.UP*(height*.5),Vector3(.78,height,.59))
	body.position=cache.pos
	body.set_meta("piece_id",cache.id)
	preload("res://scripts/frontier/geo/relief_case.gd").decorate(body,cache)
	_cache_nodes[cache.id]=body

func make_cache(stock:Dictionary,p:Vector3,rescue:=false,personal:=false)->void:
	if stock.is_empty():return
	var hit:=cast_ray(p+Vector3.UP*.6,p-Vector3.UP*5.,false)
	if not hit.is_empty():p=hit.position
	else:p.y=geo.floor_at(p+Vector3.UP)
	if personal and not rescue:
		# Only reuse a case from this kind of drop on the same patch of
		# ground. Keep incident caches and construction refunds separate.
		for box:Dictionary in caches.values():
			if not box.get("personal",false) or box.get("rescue",false):continue
			if absf(box.pos.y-p.y)>.28 or box.pos.distance_to(p)>1.15:continue
			if not cast_ray(p+Vector3.UP*.32,box.pos+Vector3.UP*.32,false).is_empty():continue
			net.merge(box.stock,stock)
			return
	var id:=allocate()
	caches[id]={"id":id,"pos":p,"stock":stock,"rescue":rescue}
	if personal:caches[id].personal=true
	_render_case(caches[id])

func remove_cache(id:int)->void:
	caches.erase(id)
	_cache_nodes[id].queue_free()
	_cache_nodes.erase(id)
	if is_same(pilot.pin.get("id"),id):pilot.pin={}

func refund(stock:Dictionary,pos:Vector3)->void:
	var extra:={}
	for k in stock:
		# Process counters can supply StringNames. Both the pack and
		# the on-site case persist item IDs as ordinary strings.
		var item:=String(k)
		var held:=0
		if actor.position.distance_to(pos)<30.:held=pilot.retain(item,stock[k])
		var left:int=stock[k]-held
		if left>0:extra[item]=left
	make_cache(extra,pos+Vector3.RIGHT*1.5)

func _nearest_home(origin:Vector3)->int:
	var home:=0
	var distance:=INF
	for p in hab.pieces.values():
		if p.kind!="hearth" or p.pos.distance_to(origin)>=distance or not hab.inspect(p.id).safe:continue
		distance=p.pos.distance_to(origin)
		home=p.id
	return home

func _recovery_point(origin:Vector3)->Vector3:
	# Try the actual death location first. A buried player, a cliff lip,
	# broken deck or a wreck can require moving the case to the next ledge.
	if not origin.is_finite() or origin.y< -3500.:origin=geo.ground(Vector2(actor.position.x,actor.position.z))
	var space:=get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=actor.shape.shape
	query.collision_mask=5
	query.exclude=[actor.get_rid()]
	for ring in 9:
		for i in (1 if not ring else 12):
			var test:=origin+Vector3.RIGHT.rotated(Vector3.UP,TAU*float(i)/12.)*(ring*1.35)
			var hit:=cast_ray(test+Vector3.UP*1.1,test-Vector3.UP*12.,false)
			if hit.is_empty() or hit.normal.y<.65:continue
			var at:Vector3=hit.position
			if geo.solid(at+Vector3.UP*.3):continue
			query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*1.08)
			if space.intersect_shape(query,1).is_empty():return at
	return geo.ground(Vector2(origin.x,origin.z))

func recover(reason:String)->void:
	if port.in_flight() or survival._terminal:return
	if descent>0.:
		descent=0.
		_descend(0.)
		return
	if reason=="Manual recovery requested" and not survival.can_return():
		report("Recovery unavailable","Prove a home to enable emergency return")
		return
	var died:=pilot.health<=0.
	# Freeze commands and refund unfinished suit work before taking the
	# incident inventory. Never refund an already finished batch twice.
	expeditions.departure()
	freight.leave(true)
	book.close()
	if map.visible:map.back()
	work.cancel()
	wheel.dismiss()
	survival.disconnect_suit()
	thrust=false
	flight_pack.reset()
	fast=0
	_sim_dt=0.
	_held=""
	mining_t=0.
	ops.cancel_craft()
	var origin:=actor.position
	var detail_report:={"cause":reason,"sector":sector(),"seconds":elapsed,"seed":world_seed,"district":district,
		"era":career.name_for(),"travel":pilot.travel,"count":pilot.rescued+1,"fatal":not survival.can_return(),
		"stored":true,"case":0,"home":0,"run":survival.run_id}
	if detail_report.fatal:
		survival._terminal=true
		live=false
		detail_report.stored=survival.Run.end_run(survival.run_id,detail_report)
		incident.emit(detail_report)
		return
	var goods_lost:=pilot.recover()
	if not goods_lost.is_empty():
		var case_id:=next_id
		make_cache(goods_lost,_recovery_point(origin),true)
		detail_report.case=case_id
		if not ops.fragments.is_empty():
			caches[case_id].specimens=ops.fragments.duplicate()
			ops.fragments.clear()
	var home:=survival.return_home(origin)
	if home and districts.town.enabled(8,home):pilot.health=75.
	detail_report.home=home
	var point:=hab.inside(home) if home else _landing
	actor.warp(point)
	actor.comfortable=hab.can_stow(point)
	hands.room(actor.comfortable,true)
	camera.transform=actor.eye_transform()
	camera.reset_physics_interpolation()
	geo.follow(point)
	return_walk.update(self,true)
	set_pointer(false)
	survival.last_harm=""
	survival._driving=false
	var recovery:="Home %03d"%home if home else "Landing site"
	if home and not survival.usable(home):recovery="Emergency berth   ·   Hearth %03d"%home
	detail_report.destination=recovery
	report(recovery,"Health 50 / 100   ·   "+("Pack marked at the incident" if detail_report.case else "Empty pack"))
	milestone.emit("recovery")
	if died:incident.emit(detail_report)

func conveyor_floor(at:Vector3)->float:
	var level:float=geo.floor_at(at)
	for piece in hab.near(at,24.):
		if hab.shape(piece) not in ["floor","roof"] or piece.pos.y>=at.y:continue
		var deck:Vector3=at
		deck.y=piece.pos.y
		if hab.bounds(piece).grow(.01).has_point(deck):level=maxf(level,deck.y)
	return level

func cast_ray(a:Vector3,b:Vector3,loose_cargo:=true)->Dictionary:
	var layers:=5
	if loose_cargo:layers|=actor.STEP_CARGO
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,layers))

func hit_id(hit:Dictionary)->int:
	if hit.is_empty():return 0
	var node:Node=hit.collider
	while node and node!=self:
		if node.has_meta("piece_id"):return node.get_meta("piece_id")
		node=node.get_parent()
	return 0

# The launch apron and the integration hall have open bays. A ray aimed
# through one can miss every structural member. Clip the fallback to the
# first physical obstruction and preserve direct hits on real equipment.
func port_target(eye:Vector3,end:Vector3)->Dictionary:
	var best:=INF
	var result:={}
	for site:Dictionary in port.stations.values():
		if site.kind not in ["pad","assembly_hall"]:continue
		var bounds:=works.box(site)
		var crossing:Variant=bounds.intersects_segment(eye,end)
		if crossing==null:continue
		if bounds.has_point(eye):
			var inward:Vector3=site.pos-eye
			inward.y=0.
			if inward.dot(end-eye)<=0.:continue
		var d:=eye.distance_squared_to(crossing)
		if d<best:
			result={"id":site.id,"position":crossing}
			best=d
	return result

func nearest_terminal(point:Vector3,radius:float,network_only:=false)->int:
	var best:=radius
	var id:=0
	for p in works.sites.values():
		if network_only and not net.machines.has(p.id):continue
		var box:=works.box(p)
		var d:=point.distance_to(point.clamp(box.position,box.end))
		if d<best:
			id=p.id
			best=d
	return id

func _clear_pads(ids:Array)->void:
	var pads:Array[AABB]=[]
	for id in ids:
		var piece:Dictionary=works.sites[id]
		if piece.kind in freight.cards or piece.kind in ["pylon","sign"]:continue
		if piece.kind in hab.catalog and hab.shape(piece) not in ["module","lock","floor","lift"]:continue
		var box:AABB=works.box(piece)
		if piece.kind=="hearth":
			var entry:Vector3=hab.entry(id)
			box=box.merge(AABB(entry-Vector3(1.7,.5,1.7),Vector3(3.4,3.,3.4)))
			for step:AABB in hab.Approach.passage(hab,piece):pads.append(step.grow(.35))
		pads.append(box)
	geo.settle_foundations(pads)

func on_constructed(ids:Array)->void:
	_clear_pads(ids)
	return_walk.update(self,true)
	works.credit_construction(pilot.checklist,ids)
	hab_view.sync()
	net_view.refresh(camera.position)
	hands.event("place")
	var p:Dictionary=works.sites[ids.front()]
	# The two opening projects live on the order, so opening a station
	# ingredient from Orders can leave job_design empty until placement.
	if p.kind==job_design or (job_design=="" and p.kind=="oxy_station" and Job.opening(self) and Job.project(self)==p.kind):
		job_design=""
		job_part=""
		resume_recipe=""
		_recipe_path.clear()
	if p.kind=="hearth":
		home_site={}
		job_part=""
		resume_recipe=""
		_recipe_path.clear()
		if pilot.pin.is_empty():pilot.pin={"name":"Hearth · airlock","pos":works.site_pin(p.id).pos,"id":p.id}
		if commission.pending.has(p.id):report("Hearth shell installed","Fit the liner and regulator at the marked ramp")
		else:report("Hearth online","Approach the marked ramp and cycle the lock")
	elif work.tool=="stamp" and work.plan_index>=0 and work.plan_index<works.templates.size():
		var template:Dictionary=works.templates[work.plan_index]
		var remaining:int=template.outside.size()
		report("Installed",template.name+("    /    %d to reconnect"%remaining if remaining else ""))
	else:report("Installed",works.cards[p.kind].name+("   × %d"%ids.size() if ids.size()>1 else ""))
	milestone.emit("construction")

func shortcuts()->Array:
	if freight.driving:
		# Stick Y is never a throttle. Only the two analogue triggers
		# and the configurable forward/reverse keys drive Kestrel.
		var pad:bool=controls.pad
		return [["north","Drive","RT" if pad else controls.hint("north")],
			["south","Reverse","LT" if pad else controls.hint("south")],
			["west","Steer","LS" if pad else controls.hint("west")+"  "+controls.hint("east")],
			["jump","Brake"],["run","High range" if freight.rover.low_range else "Low range"],
			["use","Dismount"],["camera","Change view"],["log","Vehicle"]]
	if freight.train:return [["use","Dismount"],["map","Map"],["log","Orders"]]
	var catalogue:="Design library" if work.remote else "Catalogue"
	if work.tool!="":return [["build",catalogue],["wheel","Tool options"],["back",work.back_action()]]
	if work.mast:return [["build",catalogue],["camera","Leave mast"]]
	return [["survey","Scan  /  hold"],["wheel","Field kit"],["build","Build"],["log","Orders"]]

func scan_for_recipe(item_id:String,recipe_id:String,from_bill:=false)->void:
	if net.recipes.get(recipe_id,{}).get("maker")!="field":return
	job_part=net.recipes[recipe_id].outputs.keys()[0]
	resume_recipe=recipe_id
	_recipe_path=book.history.duplicate(true)
	if from_bill:_recipe_path.append(book.location().duplicate(true))
	book.close()
	pilot.preferred=item_id
	wheel.seam=false
	focus={}
	scan()

func open_recipe(key:="",nested:=false)->void:
	if key=="":key=resume_recipe
	if key=="" and job_part!="":key=Job.recipe(self,job_part)
	if key=="" and career.era==1 and not sandbox and (job_design!="" or pilot.checklist.has("design")):
		key=Job.recipe(self,Job.next_part(self))
	if key=="" and career.era==0 and not sandbox:key=Job.recipe(self,Job.next_part(self))
	book.open("craft",{},nested)
	if not nested and key!="" and key==resume_recipe and not _recipe_path.is_empty():
		book.history=_recipe_path.duplicate(true)
	if key!="":
		for i in 3:
			for j in book.rows.size():
				if book.rows[j].id==key:
					if ops.receipt.get("key")==key:book.selected=j
					else:book.choose(j)
					book._reveal()
					return
			book.change_tab(1)
		book.change_tab(1)

# Keep the bearing after the sweep. On approach, briefly reveal the actual
# surface. A deliberate repeat scan can renew the silhouette at the seam.
func _contact_step(dt:float)->void:
	if not focus.is_empty():
		var contact:Dictionary=geo.survey.catalog.get(focus.get("id",""),{})
		if contact.is_empty() or contact.amount==0:focus={}
		else:
			focus=contact
			var distance:float=actor.position.distance_to(contact.pos)
			if distance<24. and _outlined_id!=contact.id:
				_outlined_id=contact.id
				_outline_left=6.
			if distance<2.5:focus={}
	if _outline_left<=0.:return
	var shown:Dictionary=geo.survey.catalog.get(_outlined_id,{})
	_outline_left=maxf(0.,_outline_left-dt)
	if shown.is_empty() or shown.amount==0 or (not focus.is_empty() and focus.id!=_outlined_id):
		_outline_left=0.
	geo.highlight(shown,minf(1.,_outline_left*2.))

func cycle_contact(direction:int)->void:
	_outlined_id=""
	var current:=-1
	for i in returns.size():
		if is_same(returns[i].get("id"),focus.get("id")):current=i
	if direction==0:
		focus={}
		pulse=0.
		visor.duration=0.
		return
	if returns.is_empty():return
	for i in returns.size():
		current=posmod(current+direction,returns.size())
		var d:Dictionary=returns[current]
		if int(d.get("amount",1))==0:continue
		focus=d
		pulse=15.
		visor.notify(item(d.item),"Contact %d / %d   ·   %s"%[current+1,returns.size(),book.Seam.method(self,d.item)],2.,true)
		return

func scan()->void:
	_outlined_id=""
	# A miner physically covers its deposit. Keep the site on the map,
	# but lead a new survey to places the engineer can still work.
	var occupied:={}
	for site in works.sites.values():
		if site.has("seam"):occupied[site.seam]=true
	if _held!="":
		_held=""
		mining_t=0.
	returns=geo.nearest(pilot.preferred,actor.position,3,"frost" if pilot.preferred=="frost" else "seam" if wheel.seam else "",occupied)
	for d in returns:pilot.visited[d.id]=true
	career.record("surveys")
	# On arrival the contact is done: a new scan follows the nearest again.
	if not focus.is_empty() and focus.pos.distance_to(actor.position)<6.:focus={}
	# Keep the focused contact while it still exists; otherwise follow the nearest.
	if not focus.is_empty():
		var still:bool=false
		for d in returns:
			if is_same(d.id,focus.get("id")) and int(d.amount)!=0:
				still=true
				focus=d
		if not still:focus={}
	if focus.is_empty() and not returns.is_empty():focus=returns[0].duplicate()
	if career.has("geology"):
		for find in geo.nearest("",actor.position,2,"rare"):
			if find.pos.distance_to(actor.position)<350.:
				pilot.visited[find.id]=true
				returns.append(find)
	readings=Sounding.observe(geo,actor.position+Vector3.UP*(1. if actor.crouched else 1.56),returns)
	pulse=15.
	hands.event("survey")
	audio.one("scan","Interface")
	controls.rumble(.14,.13,.19)
	var result:="%d returns   ·   %s   Map"%[returns.size(),controls.hint("map")]
	if controls.pad and returns.size()>1:
		result+="   ·   Hold "+controls.hint("survey")+" + "+controls.scan_hint("next")+"   Next hit"
	if not controls.pad and not controls.keys.find_key(KEY_BRACKETLEFT) and not controls.keys.find_key(KEY_BRACKETRIGHT):
		result+="   ·   [ ]   Cycle   ·   "+controls.hint("back")+"   Clear"
	var natural:float=returns.front().pos.distance_to(actor.position) if not returns.is_empty() and returns.front().item==pilot.preferred else INF
	if not wheel.seam and natural>80.:
		var saved:Dictionary=wheel.Locator.summary(self,pilot.preferred).get(pilot.preferred,{})
		if not saved.is_empty() and saved.nearest+40.<natural:
			result="Stock at %s   ·   Hold %s + %s   Find stock"%[wheel.distance_text(saved.nearest),controls.hint("survey"),controls.scan_hint("stock")]
	var method:String=book.Seam.method(self,pilot.preferred)
	visor.notify(item(pilot.preferred)+"  /  "+method,result,4.,true)

# Compensate the near field of the EVA light. A close ceramic face needs
# a fraction of the light used to inspect a ridge or a tunnel wall.
static func lamp_power(distance:float)->float:
	var ratio:=clampf(distance/7.,0.,1.)
	return .2+17.8*ratio*ratio

func _approach_bearing(label:String,point:Vector3)->String:
	var delta:Vector3=point-actor.position
	return "%s   ·   %d m   ·   %s"%[label,maxi(1,roundi(delta.length())),_turn_hint(delta)]

func _turn_hint(delta:Vector3)->String:
	var sight:Vector3=-camera.global_basis.z
	var turn:float=wrapf(rad_to_deg(atan2(delta.x,-delta.z)-atan2(sight.x,-sight.z)),-180.,180.)
	var cue:="Ahead"
	if absf(turn)>165.:cue="Turn around"
	elif absf(turn)>15.:cue="Turn %s %d°"%["left" if turn<0. else "right",roundi(absf(turn))]
	return cue

func _survey()->void:
	_survey_station=survival.station
	var feet:=actor.position
	var sight:=-camera.global_basis.z
	var look:=cast_ray(camera.position,camera.position+sight*8.)
	_beam_target=lamp_power(camera.position.distance_to(look.position)) if not look.is_empty() else 18.
	_target=hit_id(look)
	_dock=0
	_speaker=-1
	guiding_hatch=false
	_resource={}
	prompt=""
	detail=""
	if expeditions.focus(look):
		if not expeditions.driving or expeditions.mobile.parked():prompt=controls.hint("use")+"   "+prompt
		return
	if freight.riding:
		if freight.train:
			var rail:=freight.instruments()
			prompt=rail.prompt
			detail=rail.detail
		elif freight.driving and freight.energy<.15:
			prompt="Traction pack empty" if freight.energy<=0. else "Low traction charge"
			detail="Park near a reserve bank or fit a cell at the parked vehicle"
		elif freight.driving and freight.rover.high_centered:
			prompt="Chassis grounded"
			detail="Step out to deploy the recovery jacks"
			if freight.rover.jacked:
				if freight.rover.jack_stroke<freight.rover.JACK_LIFT:detail="Raising the chassis"
				elif freight.rover.keel_on_rock:detail="Step out   /   Kestrel   /   Split trapped boulder"
				else:detail="Jacks at full travel   /   Check the ground under the chassis"
		return
	if survival.station:
		_target=survival.station
		prompt=controls.hint("use")+"   Disconnect suit"
		detail="Oxygen   %d%%   ·   "%pilot.oxygen_percent()+("Grid compression" if net.life_reading(_target).online else "Hand generator")
		return
	if work.mast or work.tool!="":return
	var distance:=5.
	for d in geo.deposits:
		if d.amount==0:continue
		if d.kind=="frost" and works.sites.values().any(func(site):return site.get("seam")==d.id):continue
		var dist:=feet.distance_to(d.pos)
		if dist>distance:continue
		var dp:=sight.dot(camera.position.direction_to(d.pos+Vector3.UP*.42))
		if dp<.38 and dist>1.7:continue
		if geo.covers_ray(camera.position,d.pos+Vector3.UP*.48,.32):continue
		distance=dist
		_resource=d
	var outside_lock:=false
	for p in hab.near(feet,16.):
		if p.kind not in ["hearth","airlock","gate","lift","shaft"]:continue
		var local:=hab.turn(feet-p.pos,-p.yaw)
		if commission.pending.has(p.id):
			if commission.at_ramp(p.id):
				_dock=p.id
				break
			continue
		if p.kind in ["hearth","airlock"]:
			if p.kind=="hearth":local.z+=6.8
			if absf(local.x)<2.15 and absf(local.z)<8.4 and absf(local.y)<2.3:
				var threshold:float=1.65 if p.kind=="hearth" else 1.85
				var on_sill:bool=absf(local.z-threshold)<.665 and absf(local.x)<1.4 and hab.state[p.id].inner>=.999
				if not on_sill and local.z>1.8 and (local.z>4.1 or sight.dot(feet.direction_to(hab.entry(p.id)))<.15):continue
				outside_lock=local.z< -1.85
				_dock=p.id
				break
		elif _target==p.id:_dock=p.id
	if _dock:
		detail=controls.hint("action")+"   Inspect"
		if commission.pending.has(_dock):
			var test:=commission.hint(_dock)
			prompt=(controls.hint("use")+"   " if test.enabled else "")+test.message
			detail=test.detail
		elif hab.pieces[_dock].kind in ["airlock","hearth"]:
			var control:Dictionary=hab.lock_control(_dock,feet)
			prompt=(controls.hint("use")+"   " if control.enabled else "")+control.message
			detail="Lock pressure   %.0f%%     ·     "%[hab.state[_dock].chamber/hab.LOCK_VOLUME*100.]+detail
			if control.has("crossing"):
				# A player may be following a marker on the other side of
				# the wall. Show which way to walk before offering a reversal.
				guiding_hatch=true
				var step:String=_turn_hint(control.crossing.point-feet)
				var pressure:float=hab.state[_dock].chamber/hab.LOCK_VOLUME*100.
				detail="%s   ·   Lock %.0f%%"%[step,pressure]
				if control.enabled:detail+="   ·   "+prompt
				prompt=control.crossing.label
			if control.get("ramp",false):
				detail=_approach_bearing("Ramp",works.site_pin(_dock).pos)
			elif control.get("approach",false):
				detail=_approach_bearing("Airlock",hab.lock_center(_dock))
			elif outside_lock and control.enabled and not guiding_hatch:
				# The ramp switch works even when the door is behind you.
				var chamber:Vector3=hab.lock_center(_dock)
				if sight.dot(feet.direction_to(chamber))<.7:
					detail=_approach_bearing("Airlock",chamber)
			if not control.get("ramp",false) and is_same(pilot.pin.get("id"),_dock) and (pilot.pin.get("return",false) or pilot.pin.get("name")=="Hearth · airlock"):pilot.pin={}
		else:prompt=controls.hint("use")+"   "+hab.hint(_dock,feet)
		_target=_dock
		return
	if actor.comfortable and (not crew.staff.is_empty() or crew.residents.agents):
		_speaker=Visit.aim(self,look.get("position",camera.position+sight*4.))
		if _speaker>=0:
			prompt=controls.hint("use")+"   Talk to "+Visit.person_name(self,_speaker)
			detail=districts.name(Visit.home_of(self,_speaker))
			if _target:detail+="   ·   "+controls.hint("action")+"   Inspect equipment"
			return
	if not _target and _resource.is_empty() and not port.stations.is_empty():
		_target=port_target(camera.position,look.get("position",camera.position+sight*8.)).get("id",0)
	if _target in caches:
		prompt=controls.hint("use")+("   Emergency supply case" if caches[_target].get("rescue_cache",false) else "   Recover cargo")
		detail=goods(caches[_target].stock)
		return
	if _target in works.sites:
		var site:Dictionary=works.sites[_target]
		if site.kind=="oxy_station":
			prompt=controls.hint("use")+"   Connect suit" if survival.at_valve(_target) else survival.valve_approach(_target)
			detail=controls.hint("action")+"   Inspect   ·   "+("Powered" if net.life_reading(_target).online else "Hand generator")
			return
		prompt=controls.hint("use")+"   "+works.site_name(_target)
		if _target in net.machines:
			var machine:Dictionary=net.machines[_target]
			detail=machine.status
			if machine.recipe!="" and works.cards[site.kind].category=="Production":
				# Match the console's number and primary product, even for
				# alternative dies. The count is on hand at this station.
				var product:String=net.recipes[machine.recipe].outputs.keys()[0]
				prompt+="  ·  %03d"%_target
				detail+="   ·   "
				if machine.status in ["Order complete","Output blocked"]:
					detail+="%d × "%machine.stock.get(product,0)
				detail+=item(product)
		else:detail=works.cards[site.kind].category
		if _target in hab.pieces:
			detail=hab.site_hint(_target,net.life_reading(_target) if site.kind=="hearth" else {})
		if site.kind in ["hearth","airlock"] and not actor.comfortable and _target in hab.pieces:
			prompt=controls.hint("use")+"   Inspect "+works.site_name(_target)
			var approach:=works.walk_pin(works.site_pin(_target),actor.position)
			if approach:
				detail=_approach_bearing("Airlock" if approach.get("hatch",false) else "Ramp",approach.pos)
		if _target in works.timers:detail="Commissioning in %.1f s"%works.timers[_target]
		return
	if _target in net.links:
		prompt=controls.hint("use")+"   Inspect "+net.links[_target].kind
		detail=net.links[_target].status
		return
	if not _resource.is_empty():
		var d:=_resource
		if d.kind=="frost":
			prompt=controls.hint("use")+"   Oxygen station"
			detail="Shallow ice   ·   Place the probe here"
			return
		if pilot.room(d.item)==0:
			# No room: do not offer an action that cannot be taken.
			prompt="Pack full"
			detail=controls.hint("inventory")+"   Make room"
		elif d.kind=="expedition":
			prompt=controls.hint("use")+"   Recover   /   "+item(d.item)
			detail="Hold to recover   ·   0.7 s   ·   Analyse in a powered lab"
		elif d.kind=="seam" and not net.hand_mineable(d.item):
			prompt=controls.hint("use")+"   Mining kit   /   "+item(d.item)
			detail="%d%% grade   ·   "%d.get("grade",100)+book.Seam.method(self,d.item)+"   /   Cut core"
		else:
			var kind_word:="Permanent seam   ·   %d%%"%d.get("grade",100) if d.amount<0 else ("Sample" if d.kind=="sample" else "Seam")+" · %d remaining"%d.amount
			var rate:String="3.25" if d.kind=="seam" else "0.7"
			prompt=controls.hint("use")+"   "+("Recover" if d.kind=="rare" else "Mine")+"   /   "+item(d.item)
			detail=kind_word+"   ·   Hold to extract   ·   "+rate+" s per unit"
		return
	if not look.is_empty() and not actor.comfortable:
		var rock:=geo.target_rock(camera.position,sight,actor.get_rid(),8.)
		if not rock.is_empty():
			_resource={"kind":"clast","rock":rock,"pos":rock.contact,"id":"rock/"+str(rock.id)}
			prompt=controls.hint("use")+"   Hold to split boulder"
			detail="%.1f m   ·   Cutter   %d%% charge   ·   Recover loose fill"%[rock.width,rock.cost]
			if not unlimited and pilot.charge<rock.cost*.01:detail="Cutter depleted   ·   Fit a cell in Inventory"
			return
	if not look.is_empty() and look.collider==pod:
		prompt="Nadir   /   Descent stage spent"
		detail="No life support   ·   Choose an oxygen station or Hearth"
	elif not ops.forge.is_empty():
		prompt=net.recipes[ops.forge.key].name+"   /   Fabricating"
		detail="%d remaining"%ops.forge.remaining

func _visit_mast(site:Dictionary)->void:
	# The network register and the survey lens can both inspect distant sites.
	if site.kind=="mast" and site.pos.distance_to(actor.position)<16.:pilot.visited[site.id]=true

func inspect(id:int)->void:
	if id in caches:book.open("transfer",{"id":id})
	elif id in net.links:book.open("line",{"id":id})
	elif id in works.sites:
		var kind:String=works.sites[id].kind
		var page:="station"
		if kind=="oxy_station":page="life"
		elif kind=="wayfarer":
			book.open("expedition",{"car":true})
			return
		elif kind=="kestrel":page="vehicle"
		elif kind in freight.cards:page="dispatch"
		elif kind in port.cards:
			book.open("port",{"id":id,"site":id})
			return
		_visit_mast(works.sites[id])
		book.open(page,{"id":id})

func _interact(primary:bool)->void:
	if fast:
		fast=0
		report("Shift ended","Returned to real time")
		return
	if freight.riding:
		if primary:freight.leave()
		return
	# The lens has its own construction controls. It cannot operate a
	# physical panel, collect cargo or open a valve under its reticle.
	if work.mast:return
	_survey()
	if primary and expeditions.interact():return
	if primary and (survival.station or works.sites.get(_target,{}).get("kind")=="oxy_station"):
		report(survival.connect_suit(_target))
		_timer=0.
		return
	if _speaker>=0 and primary:
		Visit.enter(self,_speaker)
		return
	if _dock and primary:
		if commission.pending.has(_dock):
			commission.use(_dock)
			return
		if hab.pieces[_dock].kind in ["airlock","hearth"]:
			if not hab.lock_control(_dock,actor.position).enabled:return
		hab.interact(_dock,actor.position)
		audio.one("latch")
	elif _target:
		inspect(_target)
	elif not _resource.is_empty():
		if _resource.kind=="frost":
			if not sandbox and career.era==0:survival.select_project("oxy_station")
			work.select("place","oxy_station")
			return
		if _resource.kind=="seam" and not net.hand_mineable(_resource.item):
			_held=""
			mining_t=0.
			book.open("seam",{"item":_resource.item})
			return
		_held=_resource.id
		mining_t=.01
		hands.event("grab")
	elif primary:
		var room:=hab.zone_at(actor.position)
		if room in works.sites:inspect(room)

func _mining(dt:float)->void:
	_mine_wait-=dt
	if _mine_wait>0. and not controls.tool_held():_held=""
	if _held=="" or _mine_wait>0.:return
	if _resource.is_empty() or _resource.id!=_held or not free_look:
		if _held!="" and mining_t>.04:report("Target lost","Aim at the seam")
		_held=""
		mining_t=0.
		return
	if _resource.kind=="clast":
		if not controls.tool_held():
			_held=""
			mining_t=0.
			return
		mining_t+=dt/(.6+.33*_resource.rock.cost)
		if mining_t>=1.:
			report(ops.cut_rock(_resource.rock),"%.2f m³ loose spoil   ·   Cutter   %d%%"%[ops.spoil,roundi(pilot.charge*100.)])
			_held=""
			mining_t=0.
			_timer=0.
		return
	mining_t+=dt/(3.25 if _resource.kind=="seam" else .7)
	if mining_t<1:return
	var message:=ops.collect(_resource)
	report(message,"%.1f kg carried"%pilot.load_kg())
	mining_t=0.
	if controls.tool_held() and message.begins_with("+") and _resource.amount!=0:
		_mine_wait=.21
		hands.event("grab")
	else:_held=""

func tool_command(key:String)->void:
	match key:
		"craft":open_recipe()
		"blueprints","links","earth":book.open(key)
		"jet":
			if not sandbox and not career.has("orbit"):report("Flight unavailable","Research orbital engineering inside a lab")
			elif not thrust and actor.crouched:report("Stand up before flight","Move clear of overhead equipment")
			elif not thrust and (pilot.propellant<=0. or pilot.load_kg()>flight_pack.LIMIT_KG or actor.comfortable):report("Flight unavailable","Go outside · load hydrogen · carry up to 90 kg")
			else:
				thrust=not thrust
				flight_pack.reset()
				report("Flight pack","Thrust enabled · Jump climbs, Precision descends" if thrust else "Thrust off")
		"mast":work.survey()
		"dismantle","sample","selection","relocate":work.select(key)
		"settings":book.open("tools")

func open_screen(key:String)->bool:
	if key=="log":book.open("desk")
	elif key=="map":map.open()
	else:book.open(key)
	return true

func cancel_tool()->bool:
	if orbit.voyage.film:orbit.voyage.finish()
	elif orbit.broadcast.film:orbit.broadcast.finish(self)
	elif book.visible:book.back()
	elif orbit.away():
		if orbit.where=="orbit" and orbit.room.survey.stop(orbit.room):return true
		if orbit.where=="orbit" and orbit.room.hand.cancel(orbit.room):return true
		if orbit._advance<=0.:return false
		orbit.advance_stop()
	elif map.visible:map.back()
	elif wheel.pressed_at>=0:wheel.dismiss()
	elif fast:fast=0
	elif visor.dismiss_receipt():return true
	elif not work.undo_step():return false
	return true

func input(event:InputEvent)->void:
	if not live:return
	if orbit.handle(event):return
	if port.in_flight():
		if controls.pressed(event,"use"):port.skip()
		elif controls.pressed(event,"camera"):port.cycle_view()
		return
	if descent>0.:
		if controls.pressed(event,"use"):
			descent=0.
			_descend(0.)
		return
	if book.visible:
		book.feed(event)
		return
	if map.visible:
		map.feed(event)
		return
	if wheel.pressed_at>=0:
		wheel.feed(event)
		return
	if fast:
		if controls.pressed(event,"use") or controls.pressed(event,"back"):fast=0
		return
	if expeditions.handle(event):return
	if controls.pressed(event,"back") and visor.dismiss_receipt():return
	if work.tool=="" and not freight.riding and (pulse>0. or not focus.is_empty()):
		var shortcut:=controls.shortcut_key(event)
		if shortcut in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT] and not returns.is_empty():
			cycle_contact(-1 if shortcut==KEY_BRACKETLEFT else 1)
			return
		if controls.pressed(event,"back"):
			cycle_contact(0)
			return
	if work.input(event):return
	if controls.pressed(event,"log"):
		book.open("vehicle" if freight.driving else "desk")
	elif controls.pressed(event,"map"):map.open()
	elif controls.pressed(event,"use"):_interact(true)
	elif controls.pressed(event,"camera"):
		if freight.driving:freight.switch_view()
		elif work.tool!="" or work.mast:work.survey()
		else:visor.minimal=not visor.minimal
	elif controls.pressed(event,"light"):
		if freight.driving:
			freight.lamps=not freight.lamps
			freight.rover.set_lights(freight.lamps)
		else:pilot.lamp=not pilot.lamp
	elif controls.pressed(event,"run") and freight.driving:freight.rover.low_range=not freight.rover.low_range
	elif freight.riding:return
	elif wheel.shortcut(event):return
	elif controls.pressed(event,"inventory") or (controls.pad and controls.pressed(event,"right")):book.open("inventory")
	elif controls.pad and controls.pressed(event,"left"):wheel.quick_build(true)
	elif controls.pressed(event,"wheel"):wheel.begin(false)
	elif controls.pressed(event,"survey"):wheel.begin(true)
	elif controls.pressed(event,"jump"):_jump=true
	elif controls.pressed(event,"build"):book.open("blueprints" if work.remote else "build")
	elif controls.pressed(event,"back"):work.undo_step()
	elif controls.tool_pressed(event):_interact(false)
	elif controls.pressed(event,"craft"):open_recipe()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key:=controls.shortcut_key(event)
		if key in range(KEY_0,KEY_9+1) and pilot.hotbar.has(key-KEY_0):
			var design:String=pilot.hotbar[key-KEY_0]
			if design in works.cards and works.cards[design].era<=era():work.select("place",design)
			else:report("Slot unavailable","Choose a design from the current era")
		elif key==KEY_T:book.open("links")
		elif key==KEY_DELETE:work.select("dismantle")

func _update_sun()->void:
	lighting.set_phase(fposmod(elapsed,SunCycle)/SunCycle,elapsed/SunCycle)
	geo.illuminate(lighting.direction)
	net.sun_direction=lighting.direction
	net.solar_position=solar_position
	net.terrain_blocked=geo.covers_ray

func solar_position(offset:float)->Vector3:
	return daylight.direction(elapsed+offset)

func sunlight(point:Vector3,offset:=0.)->float:
	return daylight.light(self,point,offset)

func wait_for_kit(quote:Dictionary)->void:
	if quote.is_empty() or districts.kit_watch(quote.home)!=quote:
		report("Kit supply changed","Check the rack and emergency circuit")
		return
	advance(600)
	if fast:_kit_shift=quote

func advance(seconds:int,tracked:=false,guarded:=false,pad_id:=0,goal:="")->void:
	_kit_shift={}
	var zone:=hab.zone_at(actor.position)
	if zone in hab.pieces and hab.pieces[zone].kind=="shaft":
		report("Shift clock","Step onto the landing before advancing time")
		return
	if freight.riding or expeditions.driving or expeditions.tools.clip or port.in_flight() or not actor.is_on_floor():
		report("Shift clock","Reach stable ground first")
		return
	_service_shift=pad_id>0 and _service_watch.begin(port,pad_id,goal)
	if pad_id and not _service_shift:
		report("Service watch","Cargo or clearance changed. Check the selected pad.")
		return
	_tracked_shift=tracked and _watch.begin(self)
	if tracked and not _tracked_shift:
		report("No active parts list","Track a design or programme shipment first")
		return
	visor.begin_shift()
	daylight.begin_shift(guarded)
	fast=60
	_advance=seconds
	_shift_start=elapsed
	_advance_power={}
	# A panel entering shadow, a full bank switching off and a relay's
	# scheduled pass ending are harmless while the loads remain supplied.
	for m in net.machines.values():
		var backup:Dictionary=hab.state.get(m.id,{})
		if m.demand>0. and (m.powered or backup.get("power",false)):
			# An occupied pressure circuit can switch to its local cell with
			# no interruption of service. Warn on crossing two minutes left.
			_advance_power[m.id]=backup.get("charge",0.)>=120.*m.demand

# A marginal grid can flicker dozens of times at the same ridge crossing.
# Announce the first loss, then group repeat losses at that remote load
# until supply has been stable for two minutes. Never group a local loss.
func _remote_load(id:int)->bool:
	if id not in net.machines or net.machines[id].pos.distance_squared_to(actor.position)<=120.*120.:return false
	if id in hab.state:
		var room:int=hab.zone_at(actor.position)
		if room and id in hab._circuit(room).get("sources",[]):return false
	return true

func _age_remote_cuts()->void:
	if _remote_cuts.is_empty():return
	for id in _remote_cuts.keys():
		if not _remote_load(id):
			_remote_cuts.erase(id)
		elif not works.power(id) and not hab.state.get(id,{}).get("power",false):
			_remote_cuts[id]=elapsed
		elif elapsed-_remote_cuts[id]>=120.:
			_remote_cuts.erase(id)

func shift_warnings()->String:
	var labels:=PackedStringArray()
	for id in _remote_cuts:
		labels.append("%03d"%id)
		if labels.size()==4:break
	return ", ".join(labels)+("   +%d"%(_remote_cuts.size()-4) if _remote_cuts.size()>4 else "")

func reset_warnings()->void:
	_remote_cuts.clear()

func _shift_power()->String:
	# A single ridge can darken several machines in the same dispatch.
	# Announce the affected group once. Keep each load's own recovery timer.
	var grid_id:=0
	var remote:Array[int]=[]
	for id in _advance_power:
		if works.power(id):continue
		# A planned stop is not a network outage. A manual disconnect or
		# a real thermal trip still interrupts the shift.
		if net.machines.get(id,{}).get("hold_reason","")!="":continue
		var backup:Dictionary=hab.state.get(id,{})
		if not backup.get("power",false):
			if _remote_load(id):
				if _remote_cuts.has(id):continue
				var grid:int=net.machines[id].bus
				if not remote.is_empty() and (grid<=0 or grid!=grid_id):continue
				grid_id=grid
				remote.append(id)
				continue
			# A local loss takes priority over distant machinery.
			return net.grid.interruption(net,id)
		var draw:float=net.machines[id].demand
		if _advance_power[id] and backup.charge<120.*draw:
			return "Air supply %03d   ·   Under 2 min of backup power"%id
	if remote.is_empty():return ""
	for id in remote:_remote_cuts[id]=elapsed
	return net.grid.interruption(net,remote[0],remote.size()-1)

func _halt(detail_text:String)->void:
	if not fast:return
	fast=0
	if detail_text in ["Low oxygen","Low return margin"]:
		# Use simulated time, which can stop between two one-second ticks.
		var ran:=maxi(0,floori(elapsed-_shift_start+.000001))
		var duration:="<1 s" if ran==0 else "%d s"%ran if ran<60 else "%d:%02d"%[ran/60,ran%60]
		detail_text+="   ·   Waited "+duration
	report("Shift interrupted",detail_text)

func _simulate(dt:float,suit:=true)->void:
	elapsed+=dt
	_simulated+=dt
	if _simulated>=.25:
		_update_sun()
		_simulated=0.
	works.step(dt)
	var demand:=hab.demand()
	for key in demand:
		var p:Dictionary=hab.pieces[key]
		net.consumer(key,p.pos,demand[key],0,hab.catalog[p.kind].size)
	districts.step(dt)
	survival.prepare(demand,suit)
	freight.prepare_charge()
	net.grid.backup_need=hab.backup_requests()
	net.step(dt,sunlight)
	hab.store_surplus(net.grid.backup_kj)
	daylight.watch(self)
	var power:={}
	for key in demand:power[key]=works.power(key)
	hab.tick(dt,power,occupants())
	survival.supplied(demand)
	ops.step(dt)
	_age_remote_cuts()
	commission.step(dt)
	freight.step(dt)
	expeditions.step(dt,suit)
	crew.step(dt)
	career.step(self,dt)
	if not port.in_flight():port.step(dt)
	orbit.step(dt)
	legacy.step(dt)
	if orbit.away():return
	if suit:
		var safe:=(hab.can_stow(actor.position) or expeditions.sealed()) and not freight.riding
		var was_urgent:=return_walk.urgent
		return_walk.update(self)
		if not was_urgent and return_walk.urgent and return_walk.safe and not freight.riding and not safe:
			_halt("Low return margin")
			report("Low return margin","Direct walk and lock   "+return_walk.duration(return_walk.seconds)+"   ·   Check Inventory → Equipment")
		if safe!=actor.comfortable:
			actor.comfortable=safe
			hands.room(safe)
			audio.one("regulator")
			if safe:
				thrust=false
				flight_pack.reset()
				if pilot.pin.get("name")=="Hearth · airlock":pilot.pin={}
				report("Breathable","Field life support   ·   limited air" if expeditions.sealed() else survival.stow_note())
			else:report("EVA","Suit sealed")
		if safe and not expeditions.sealed():
			var rest:=dt*hab.recovery_rate(actor.position)
			pilot.charge=minf(1.,pilot.charge+rest*.018)
		survival.vitals(dt,safe)
		if fast:
			if not safe and not unlimited and pilot.oxygen_fraction()<=.3:_halt("Low oxygen")
			if fast:
				var interruption:=_shift_power()
				if interruption!="":_halt(interruption)
			if fast and _tracked_shift:
				var stop:=_watch.check(self)
				if stop=="Ready":
					fast=0
					report("Order ready",works.target_name(pilot.checklist)+"   ·   All parts available here")
				elif stop!="":_halt(stop)
			if fast and not _kit_shift.is_empty():
				var result:=districts.kit_stop(_kit_shift)
				if result in ["Made","Delivered"]:
					fast=0
					var location:="Delivered to the Hearth rack" if result=="Delivered" else "Cell %03d finished a kit"%_kit_shift.site
					report("Kit ready",location+"   ·   Review District service")
				elif result!="":_halt(result)
			if fast and _service_shift:
				var result:=_service_watch.check(port)
				if result in ["Installed","Loaded","Cleared"]:
					fast=0
					var note:String={"Installed":"Flight set installed","Loaded":"Both tanks filled","Cleared":"Service checks passed"}[result]
					report(note,"Pad %03d   /   Review Spaceport before launch"%_service_watch.pad)
				elif result!="":_halt(result)
	if net.event_in()<=120. and not _solar_alert:
		_solar_alert=true
		_halt("Solar warning")
		report("Solar event approaching","Solar output will fall · check reserves and standby circuits")
	elif net.event_in()>120.:_solar_alert=false

func _tick_clock(dt:float)->void:
	if not fast:
		_sim_dt+=dt
		while _sim_dt>=.1:
			_sim_dt-=.1
			_simulate(.1)
			if pilot.health<=0.:return
		return

	# Life support consumes supplies before each dispatch. Do not charge
	# beyond a delivery, or a timely kit can arrive after a false outage.
	# Preserve the ordinary unsimulated fraction across the whole shift.
	# On interruption, discard only the unused accelerated time.
	var budget:=minf(dt*fast,_advance)
	while fast and budget>.0000001:
		var quantum:=minf(budget,net.until_dispatch())
		budget-=quantum
		_advance-=quantum
		_simulate(quantum)
		if pilot.health<=0.:return
	if fast and _advance<=.0000001:
		_advance=0.
		fast=0
		if _kit_shift.is_empty():report("Shift ended","Requested interval complete")
		else:report("Kit wait ended","10 min elapsed   ·   Check cell %03d"%_kit_shift.site)

func _pilot(dt:float,active:bool)->void:
	pilot.sprinting=false
	survival.vehicle_sample()
	if expeditions.pilot(dt,active):return
	if freight.riding:
		freight.drive(dt,active)
		return
	if active and not work.mast:actor.look(controls.look(dt))
	var motion:=active and not work.mast
	var axis:=controls.walk() if motion else Vector2.ZERO
	var before:=actor.position
	if thrust:flight_pack.step(self,dt,axis,motion)
	else:
		# A line can cross an existing pipe aisle. Precision adjusts the
		# projection when placing structures, but a live cable has no grid.
		var duck:bool=work.tool=="" or (work.tool=="link" and not work.mast)
		var running:=motion and controls.sprint() and not controls.held("slow") and (pilot.reserve>0. or actor.comfortable)
		actor.travel(dt,axis,running,motion and _jump,motion and controls.held("slow"),duck)
		var delta:=actor.position-before
		pilot.sprinting=running and not actor.crouched and not axis.is_zero_approx() and actor.is_on_floor() and Vector2(delta.x,delta.z).length()>dt*.3
	_jump=false
	# Include the first step after loading a moving engineer. Only an actual
	# displacement through the open inner hatch can complete First Breath.
	career.observe_entry(self,before)
	pilot.travel+=before.distance_to(actor.position)
	if maxf(absf(actor.position.x),absf(actor.position.z))>7985.:
		actor.position.x=clampf(actor.position.x,-7985.,7985.)
		actor.position.z=clampf(actor.position.z,-7985.,7985.)
		actor.velocity=Vector3.ZERO
		report("Survey boundary","Return to the mapped region")
	if work.mast:work.orbit(dt,active)
	else:camera.transform=actor.eye_transform()

func _refresh_yard()->void:
	net_view.refresh(camera.position)
	survival.refresh_hose()
	daylight.shade_rigs(self)
	freight.transit.refresh(camera.position)

func _physics_process(dt:float)->void:
	if not live:return
	if orbit.voyage.resume:orbit.voyage.restore_view()
	if orbit.voyage.film:
		orbit.voyage.play(dt)
		return
	if orbit.broadcast.film:
		orbit.broadcast.step(self,dt)
		return
	if orbit.away():
		orbit.travel(dt)
		return
	orbit.animate(dt)
	_optics.tick(self,dt)
	_deck_contacts.tick(self,dt)
	_exterior.tick(self,dt)
	_lens.tick(self,dt)
	_lock_air.update(self,dt)
	traces.dressing(works,camera.position)
	traces.update(dt,camera.transform,freight.rover)
	if descent>0.:
		_descend(dt)
		geo.follow(actor.position,camera.position)
		return
	if port.in_flight():
		_flight_active=true
		# A real launch is part of the same shift. The operator has no
		# movement controls while watching, so protect their suit reserve.
		# Archive footage must never run the colony clock a second time.
		if port.live_voyage():
			_sim_dt+=dt
			while _sim_dt>=.1:
				_sim_dt-=.1
				_simulate(.1,false)
		port.step(dt)
		_refresh_yard()
		channel.tick(dt,true)
		geo.follow(actor.position,camera.position)
		hands.hide()
		lower.hide()
		if silhouette:silhouette.sample(dt,Suit.View.OFF,lower,hands,actor.pitch)
		lamp.visible=false
		return
	if _flight_active:
		_flight_active=false
		camera.fov=fov
		set_pointer(false)
	_timer-=dt
	pulse=maxf(0.,pulse-dt)
	_career_t-=dt
	if _career_t<=0.:
		_career_t=.2
		career.refresh(self)
	_contact_step(dt)
	var active:=free_look and not wheel.visible and not fast
	_pilot(dt,active)
	survival.active_time(dt)
	if pilot.health<=0.:
		recover(survival.last_harm)
		return
	if welcome_delay>0. and active:
		welcome_delay=maxf(0.,welcome_delay-dt)
		if welcome_delay==0.:
			channel.offer("survey_hearth")
			career.refresh(self)
	geo.follow(actor.position,camera.position,works.sites[work.mast].pos if work.mast else Vector3.INF)
	if _timer<=0.:
		_timer=.13
		_survey()
		for site in works.sites.values():_visit_mast(site)
		for cave in geo.caves:
			if minf(cave.pos.distance_to(actor.position),cave.exit.distance_to(actor.position))<150.:pilot.visited[cave.name]=true
	_mining(dt)
	_tick_clock(dt)
	if orbit.away():return
	if pilot.health<=0.:
		recover(survival.last_harm)
		return
	if actor.position.y< -3500.:
		if not survival.can_return():
			actor.warp(_landing)
			geo.follow(_landing)
			report("Position recovered","Returned to solid ground")
		else:recover("Emergency beacon")
		return
	work.preview(dt)
	_refresh_yard()
	# A powered fill can finish on the same tick as the key press. Reflect
	# the actual coupling before drawing another interaction prompt.
	if _survey_station!=survival.station:_survey()
	var lit:=pilot.lamp and pilot.charge>0. and not freight.riding and not work.mast
	if lit:
		# Dim quickly on approach, recover gently as the player looks away.
		var speed:=22. if _beam_target<lamp.light_energy else 5.
		lamp.light_energy=lerpf(lamp.light_energy,_beam_target,1.-exp(-speed*dt)) if lamp.visible else _beam_target
	lamp.visible=lit
	var show:=not freight.riding and not expeditions.driving and not work.mast
	if show and show_hands and not actor.comfortable:_optics.light_hands(self,dt)
	var gathering:bool=_held!="" and _resource.get("id")==_held and show and show_hands
	hands.harvesting(gathering,mining_t,_resource.get("pos",Vector3.ZERO),_resource.get("kind")=="seam")
	hands.sample(dt,actor,work.tool!="",show and show_hands,actor.view_motion)
	var view:=Suit.View.OFF
	if not freight.riding and not expeditions.driving and not actor.comfortable:
		if work.mast:view=Suit.View.SURVEY
		elif show_hands and lighting.sun.shadow_enabled:view=Suit.View.SHADOW
	if view!=Suit.View.OFF and not silhouette:
		silhouette=Suit.new()
		silhouette.setup(actor,lower,hands,lamp)
	lower.sample(dt,show and show_hands,actor.comfortable,view!=Suit.View.OFF,view==Suit.View.SURVEY)
	if silhouette:silhouette.sample(dt,view,lower,hands,actor.pitch)
	var audible:=not book.visible and not map.visible
	Observations.sample(self,audible)
	channel.tick(dt,audible)
	var speed:=freight.rover.speed_mps if freight.driving else 0.
	if freight.train:speed=freight.instruments().speed
	if expeditions.driving:speed=absf(expeditions.car.speed)
	audio.surroundings(dt,actor.comfortable,not actor.comfortable and not freight.riding,freight.riding or expeditions.driving,speed,actor.velocity.length()/5.,.36 if works.nearest("press",actor.position,16.) else 0.,channel.current!="")
