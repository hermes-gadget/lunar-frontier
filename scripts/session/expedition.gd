class_name LunarExpedition
extends Node3D
## One live field session. Controls and mixing belong to the application.
## The terrain, suit, vehicles, work sites and all simulation clocks belong here.
const Region := preload("res://scripts/world/region.gd")
const SurfaceTraces := preload("res://scripts/world/surface_traces.gd")
const Valley := preload("res://scripts/world/valley.gd")
const Lander := preload("res://scripts/structures/lander.gd")
const EVA := preload("res://scripts/actors/eva.gd")
const Arrival := preload("res://scripts/session/arrival.gd")
const Pilot := preload("res://scripts/session/pilot.gd")
const Instruments:=preload("res://scripts/vehicles/instruments.gd")
const HUD := preload("res://scripts/ui/visor.gd")
const Controls := preload("res://scripts/input/bindings.gd")
const Mix := preload("res://scripts/audio/mix.gd")
const Yard := preload("res://scripts/sim/yard.gd")
const Power := preload("res://scripts/sim/grid.gd")
const Works := preload("res://scripts/structures/field_works.gd")
const Line := preload("res://scripts/sim/production.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Fabricator := preload("res://scripts/session/fabricator.gd")
const Book := preload("res://scripts/ui/construction.gd")
const ToolViz := preload("res://scripts/ui/site_overlay.gd")
const Orders := preload("res://scripts/session/orders.gd")
const Terminal := preload("res://scripts/ui/terminal.gd")
const Desk := preload("res://scripts/ui/desk.gd")
const ProcessIndex := preload("res://scripts/ui/processes.gd")
const RoadPanel:=preload("res://scripts/ui/dispatch.gd")
const WorkshopPanel:=preload("res://scripts/ui/production_orders.gd")
const Clock := preload("res://scripts/session/shift.gd")
const Radio := preload("res://scripts/sim/radio.gd")
const Survey := preload("res://scripts/session/cartography.gd")
const Inventory:=preload("res://scripts/ui/inventory.gd")
const Scanner:=preload("res://scripts/ui/material_scanner.gd")
const Atlas := preload("res://scripts/ui/atlas.gd")
const Wheel := preload("res://scripts/ui/wheel.gd")
const Services:=preload("res://scripts/session/utilities.gd")
const DriverHands:=preload("res://scripts/crew/driver_hands.gd")
const FieldHands:=preload("res://scripts/crew/field_hands.gd")
const FieldLower:=preload("res://scripts/crew/field_lower.gd")
const FieldBody:=preload("res://scripts/crew/field_body.gd")
const Routines:=preload("res://scripts/crew/routines.gd")
const Channel:=preload("res://scripts/audio/watch_channel.gd")
const Pantry:=preload("res://scripts/sim/provisions.gd")
var provisions:=Pantry.new()
var channel:=Channel.new()
var crew:=Routines.new()
var services:=Services.new()
var hands:=FieldHands.new()
var lower:=FieldLower.new()
var silhouette:=FieldBody.new()
var seat:=DriverHands.new()
var show_hands:=true

signal screen_requested(id: String)
signal pointer_requested(show: bool)
signal milestone(id: String)

var field: Region
var valley := Valley.new()
var ship := Lander.new()
var actor := EVA.new()
var pilot := Pilot.new()
var camera := Camera3D.new()
var lamp := SpotLight3D.new()
var arrival := Arrival.new()
var yard := Yard.new()
var camp := Works.new()
var orders := Orders.new()
var fabricator:= Fabricator.new()
var build_book:= Book.new()
var overlay:= ToolViz.new()
const WatchPanel:=preload("res://scripts/ui/quarters.gd")
var household:=WatchPanel.new()
var projects:=preload("res://scripts/ui/commissions.gd").new()
var terminal:=Terminal.new()
var desk:=Desk.new()
var processes:=ProcessIndex.new()
var workshop:=WorkshopPanel.new()
var dispatch:=RoadPanel.new()
var shift:=Clock.new()
var network:=Radio.new()
var chart:=Survey.new()
var relics:=preload("res://scripts/session/survey_sites.gd").new()
var atlas:=Atlas.new()
var wheel:=Wheel.new()
var scanner:=Scanner.new()
var inventory:=Inventory.new()
var panel: Control
var target:=0
var colleague:Routines.Watch
var visor := HUD.new()
var instruments:=Instruments.new()
var inputs: Controls
var audio: Mix
const Departure:=preload("res://scripts/session/departure.gd")
var flight:Departure
var particles:=3
var tracks:=SurfaceTraces.new()
var quality := 2
var frames: int:
	get: return yard.frames
	set(amount): yard.frames=amount
var oxygen := 1.
var energy := 1.
var suit_condition := 1.
var elapsed := 0.
var fov := 71.
var stabilise := .45
var creative := false
var unlimited := false
var ready_to_play := false
var free_look := true
var _jump := false
var _operate := false
var _scan := false
var _scan_time:=-1.
var _lens := 0.
var scope_ready:=false
var scope_view:=0.
var _tool_trigger:=false
var _rail_tip_seen:=false
var _turn := 0.
var _warn_level := 0
var _onboard := true
var _last_recovery := 0.
var _mode := ""


func begin(region: Region, controls: Controls, mixer: Mix, level: int,
		sandbox := false, waive_cost := false) -> void:
	name = "Expedition"
	field = region
	inputs = controls
	audio = mixer
	quality = level
	creative = sandbox
	unlimited = sandbox and waive_cost
	add_child(valley)
	valley.prepare(region,level)
	yard.setup(field,valley.geology,creative,unlimited)
	provisions.setup(yard)
	provisions.call_crew.connect(channel.offer)
	provisions.alert.connect(_crew_alert)
	orders.setup(yard)
	orders.provisions=provisions
	yard.fleet.signed.connect(_schedule)
	yard.fleet.unloaded.connect(_on_delivery)
	yard.fleet.alert.connect(_freight_attention)
	orders.announced.connect(report)
	orders.unlocked.connect(_unlocked)
	orders.requisition.connect(_requisition)
	network.setup(yard)
	shift.setup(self)
	chart.setup(self)
	add_child(relics)
	relics.setup(self)
	add_child(camp)
	camp.operations=orders
	camp.setup(yard,level)
	add_child(crew)
	crew.setup(camp)
	add_child(channel)
	yard.changed.connect(_yard_changed)
	add_child(ship)
	ship.make()
	ship.fit_physics()
	arrival.make(ship,audio,creative)
	arrival.announce.connect(report)
	arrival.kit_received.connect(_receive)
	arrival.first_steps.connect(_land)
	add_child(actor)
	actor.make()
	actor.warp(ship.BERTH)
	actor.step.connect(_step)
	actor.push_off.connect(_jumped)
	actor.rail_miss.connect(_rail_miss)
	actor.impact.connect(_impact)
	add_child(camera)
	camera.name = "Helmet"
	camera.near = .043
	camera.far = 8500.
	camera.fov = fov
	camera.transform = actor.eye_transform()
	camera.current = true
	hands.setup(camera,level)
	lower.setup(actor,camera,level)
	silhouette.setup(actor,lower,hands,lamp)
	camera.add_child(lamp)
	lamp.position = Vector3(.12,.05,.035)
	lamp.visible = false
	lamp.light_color = Color("f3fcff")
	lamp.light_energy = 21.
	lamp.light_specular = .16
	lamp.spot_angle = 38.
	lamp.spot_range = 39.
	lamp.spot_attenuation = 1.52
	lamp.spot_angle_attenuation = 1.23
	lamp.shadow_enabled = level>1
	valley.update_view(camera.position,actor.position)
	add_child(tracks)
	tracks.setup(valley.terrain.material,field,particles)
	pilot.setup(self,actor,audio,field,level)
	services.setup(self)
	pilot.unlocked = creative
	pilot.alert.connect(func(note: String) -> void: report("Kestrel S6",note))
	pilot.board.connect(_seated)
	var layer := CanvasLayer.new()
	layer.name = "HelmetDisplay"
	add_child(layer)
	layer.add_child(visor)
	visor.setup(self,inputs)
	add_child(instruments)
	if instruments.setup(pilot.rover,level):
		instruments.bind_inset(visor.aft)
		instruments.bind_navigation(chart)
	if not seat.setup(pilot.rover,level):
		add_child(seat)
		push_error("Missing Kestrel control yoke")
	add_child(fabricator)
	fabricator.setup(self)
	fabricator.placed.connect(func(_id:int):hands.event(&"place"))
	layer.add_child(overlay)
	overlay.setup(self)
	layer.add_child(build_book)
	build_book.setup(self)
	build_book.closed.connect(close_panel)
	build_book.chosen.connect(equip)
	for page in [terminal,desk,processes,workshop,atlas,wheel,scanner,inventory,household,dispatch,projects]:
		layer.add_child(page)
		page.setup(self)
	ready_to_play = true
	_feedback(0.)


func report(title: String, note: String) -> void:
	if flight:
		if title in ["Save failed","Colony saved","Unable to load","Load quick save?"]:
			flight.monitor.notice(title,note)
		return
	visor.notify(title,note)


func show_panel(which: Control) -> void:
	shift.stop()
	if panel!=null: panel.hide()
	panel=which
	visor.visible=false
	overlay.hide()
	free_look=false
	_jump=false
	_operate=false
	_scan=false
	_scan_time=-1.
	inputs.clear()
	pointer_requested.emit(true)


func close_panel() -> void:
	shift.stop()
	if panel: panel.hide()
	panel=null
	free_look=true
	inputs.clear()
	pointer_requested.emit(false)
	visor.visible=not fabricator.operating()


func cancel_tool() -> bool:
	if panel:
		panel.back()
		return true
	if fabricator.operating():
		fabricator.cancel()
		return true
	return false


func equip(kind: String, from := 0) -> void:
	close_panel()
	fabricator.equip(kind,from)


func open_screen(key: String) -> bool:
	match key:
		"map":
			atlas.open()
			return true
		"inventory":
			inventory.open()
			return true
		"materials":
			scanner.open()
			return true
		"wheel":
			wheel.open()
			return true
		"log":
			desk.open()
			return true
		"build":
			if not arrival.deployed(): return false
			if pilot.driving:
				report("Construction","Stop and dismount to use the field kit.")
				return true
			show_panel(build_book)
			build_book.open()
			return true
	return false


func inspect(id: int) -> void:
	if yard.units.has(id) or yard.caches.has(id):
		terminal.open(id)


func open_recipe(id:=0, key:="", full_order:=false) -> void:
	processes.open(id,key,full_order)


func can_reach(id:int) -> bool:
	return camp.cabin==id or network.contact(id,actor.position)


func _yard_changed(reason: String, _id: int) -> void:
	if reason in ["transfer","restore"] and pilot.rover.is_inside_tree():
		pilot.rover.set_load(Line.mass(yard.truck))
		pilot.rover.art.show_load(yard.truck)
	if reason=="install" and yard.units.size()==1: milestone.emit("first_install")


func _requisition() -> void:
	if not pilot.unlocked and orders.delivered.get("frame",0)>=Orders.RESERVE:
		pilot.unlocked=true
		report("Kestrel released","The transport lock is off. Board at the driver's hatch.")
		milestone.emit("rover")
	audio.one("submit","Interface")


func _schedule(_id:int) -> void:
	orders.registered+=1
	if not crew.team.is_empty():channel.offer("inez_dispatch")
	audio.one("lock","Machinery",-2.)


func _freight_attention(id:int,note:String) -> void:
	var title:="Tern %02d"%id
	var task:Dictionary=yard.fleet.lines.get(id,{})
	# At night an unpowered loading berth is a consequence of the outage
	# the player is already waiting through. Keep it on the service board.
	var waiting_for_power:=shift.until_sun!=0 or shift.until_pass!=0
	var dark:bool=not task.is_empty() and task.stage!="moving" and not yard.units[yard.fleet.where(task)].powered
	if shift.remaining>0. and not (waiting_for_power and dark):shift.stop(title+"   /   "+note)
	elif panel:panel.tip(title+"   /   "+note,5.)
	else:report(title,note)


func _on_delivery(id:int,station:int,cargo:Dictionary) -> void:
	var task:Dictionary=yard.fleet.lines[id]
	if orders.postflight and not yard.sandbox:yard.commissions.receive(task,station,cargo)
	var n:=Line.count(cargo)
	orders.consignments+=1
	var label:="Tern %02d   /   %s"%[id,fabricator.tag(station)]
	var note:=Catalog.freight(cargo.keys()[0],n) if cargo.size()==1 else "%d mixed pallets"%n
	if shift.remaining>0. and (shift.until_truck==id or (not shift.until_truck and task.journeys==1)):
		shift.stop(label+"   /   "+note)
	elif panel:panel.tip(label+"   /   "+note)
	else:report(label,note)
	audio.one("submit","Interface",-3.,.87)


func _crew_alert(subject:String,note:String) -> void:
	if subject!="Nursery harvest" and shift.remaining>0.:
		shift.stop(subject+". "+note)
	elif panel:panel.tip(subject+". "+note,6.)
	else:report(subject,note)
	audio.one("select","Interface",0.,.8)


func _crew_stores(dt:float) -> void:
	if not camp.residents and not provisions.enrolled:return
	var here:=0
	for member in crew.team:
		if not member.entering:here+=1
	provisions.attach(crew.quarters,crew.lab,camp.residents,here)
	provisions.advance(dt)
	camp.dinner=provisions.meal_mask


func _unlocked(order: int) -> void:
	camp.residents=orders.residents
	report("Order %02d   /   "%order+orders.stage().name,Orders.STAGES[order-2].reward)
	audio.one("scan","Interface",-2.,.84)
	inputs.rumble(.4,.21,.25)
	milestone.emit("phase_%d"%order)


func _receive(amount: int) -> void:
	hands.event(&"grab")
	frames += amount
	inputs.rumble(.31,.21,.09)
	if arrival.deployed():
		milestone.emit("unloaded")


func _land() -> void:
	milestone.emit("first_steps")


func _seated(inside: bool) -> void:
	inputs.clear()
	lamp.visible = false
	if inside:
		pilot.reset_gaze()
		pilot.tick(0.,inputs,false)
	else:services.dismounted()
	camera.reset_physics_interpolation()


func _step(foot: Vector3, normal: Vector3, left: bool, metal: bool, force: float) -> void:
	audio.pace(metal,force)
	tracks.foot(foot,normal,left,metal,force,actor.yaw)


func _jumped() -> void:
	audio.one("glove","Suit",-4.,1.06)


func _rail_miss() -> void:
	if _rail_tip_seen or not (visor.guidance_enabled or visor.order_enabled):return
	_rail_tip_seen=true
	visor.notify("Crossing a low rail","Stand close, face the rail and jump (%s) between loads. Or take a running jump from 6 m out."%inputs.hint("jump"),7.)


func _impact(speed: float) -> void:
	if speed>1.:hands.event(&"land")
	inputs.rumble(.11+speed*.07,speed*.105,.08+minf(speed,6.)*.02)
	if speed>4.7:
		suit_condition = maxf(.1,suit_condition-(speed-4.7)*.05)
		report("Hard landing","Check suit integrity at a pressure station.")


func depart() -> void:
	if not ready_to_play or flight or not orders.qualified():return
	var backup:=snapshot().duplicate(true)
	var attempt:=Departure.new()
	add_child(attempt)
	if not attempt.start(self,backup):
		attempt.queue_free()
		report("Flight control unavailable","Check the apron and the gallery supply.")
		return
	flight=attempt
	milestone.emit("range_clear")


func input(event: InputEvent) -> void:
	if not ready_to_play or flight: return
	if panel:
		panel.feed(event)
		return
	if fabricator.input(event):
		if inputs.pressed(event,"action"): _tool_trigger=true
		return
	if inputs.pressed(event,"use"):
		_operate = true
	elif inputs.pressed(event,"survey"):
		_scan_time=0.
	elif inputs.released(event,"survey") and _scan_time>=0.:
		_scan=true
		_scan_time=-1.
	elif inputs.pressed(event,"light"):
		if pilot.driving: pilot.toggle_lights()
		else: lamp.visible = not lamp.visible
		audio.one("select","Interface")
	elif inputs.pressed(event,"jump") and not pilot.driving:
		_jump = true
	elif pilot.driving and inputs.pressed(event,"run"):
		pilot.rover.low_range=not pilot.rover.low_range
		audio.one("select","Interface")
		inputs.rumble(.17,.06,.105)
		if pilot.rover.low_range:report("Low range","3.2 m/s forward   /   2.2 m/s reverse")
		else:report("High range","Full travel speed available.")
	elif inputs.pressed(event,"camera"):
		if pilot.driving:
			pilot.toggle_camera()
			audio.one("select","Interface")
		else:
			visor.compact = not visor.compact
	elif inputs.pressed(event,"map"): screen_requested.emit("map")
	elif inputs.pressed(event,"inventory") or (event is InputEventJoypadButton and inputs.pressed(event,"right") and not fabricator.operating()):
		screen_requested.emit("inventory")
	elif inputs.pressed(event,"log"): screen_requested.emit("log")
	elif inputs.pressed(event,"build"): screen_requested.emit("build")
	elif inputs.pressed(event,"wheel"): screen_requested.emit("wheel")


func _physics_process(dt: float) -> void:
	if not ready_to_play: return
	elapsed += dt
	_last_recovery = maxf(0.,_last_recovery-dt)
	if flight:
		services.tick(dt)
		_advance_colony(dt)
		flight.tick(dt)
		valley.lighting.rim.observe(self)
		tracks.update(dt,camera.global_transform,pilot.rover,camp.trucks)
		valley.terrain.follow(camera.position,actor.position)
		valley.geology.refresh(flight.rocks_at() if flight else actor.position)
		if valley.lighting.contacts.enabled:
			valley.lighting.contacts.update_camera(camera,valley.lighting.direction,0.)
		return
	if free_look and _operate:
		interact()
	if free_look and _scan_time>=0.:
		_scan_time+=dt
		if _scan_time>=Scanner.HOLD:
			if not fabricator.operating():scanner.open(true)
			else:_scan=true
			_scan_time=-1.
	if free_look and _scan:survey()
	scanner.tick(dt)
	_operate = false
	_scan = false
	if not pilot.driving:
		var control:=free_look and fabricator.aerial==0
		if control: actor.look(inputs.look(dt,(1.-_lens*.71)*(1.-scope_view)))
		actor.travel(dt,inputs.walk() if control else Vector2.ZERO,
			control and inputs.sprint(),control and _jump,inputs.held("slow"))
	_jump = false
	pilot.tick(dt,inputs,free_look,yard.phase>=2 or yard.sandbox)
	var in_cab:=free_look and pilot.driving and not pilot.chase and not fabricator.operating()
	instruments.sample(dt,in_cab,pilot.throttle,in_cab and inputs.held("back"))
	var seated:=in_cab and show_hands
	var steer:=Instruments.steering_curvature(pilot.rover.wheel_yaw)/pilot.rover.MAX_CURVATURE if seated else 0.
	seat.sample(steer,pilot.brake,instruments.gear_code=="R",seated,dt)
	services.tick(dt)
	chart.tick(dt)
	arrival.advance(dt,actor.position)
	var passed:=shift.scale(dt)
	if arrival.deployed():
		_advance_colony(passed)
		channel.monitor(self)
	channel.tick(dt,free_look and not fabricator.operating())
	_life_support(passed)
	_view(dt)
	relics.tick(dt)
	fabricator.step(dt)
	hands.room(camp.cabin>0)
	hands.sample(dt,actor,fabricator.operating(),show_hands and not pilot.driving and fabricator.aerial==0 and _lens<.5,actor.view_motion)
	var body_view:=FieldBody.View.OFF
	if not pilot.driving:
		if fabricator.aerial:body_view=FieldBody.View.SURVEY
		elif show_hands and valley.lighting.sun.shadow_enabled:body_view=FieldBody.View.SHADOW
	lower.sample(dt,hands.visible,camp.cabin>0,body_view!=FieldBody.View.OFF,body_view==FieldBody.View.SURVEY)
	silhouette.sample(dt,body_view,lower,hands,actor.pitch)
	colleague=null
	if free_look and not fabricator.operating() and not pilot.driving and (not yard.units.is_empty() or not yard.caches.is_empty()):
		target=camp.aim(camera,actor,9.,false,true)
		colleague=crew.nearby(camera,actor)
	else: target=0
	if lamp.visible:
		# The same helmet rangefinder that picks panels backs off the
		# work light at arm's length. Keep the previous range in menus.
		var near:=smoothstep(.55,4.8,camp.face_distance)
		var strength:=lerpf(.78,21.,near)
		if camp.cabin:strength=minf(strength,2.8)
		if scope_view>0. or fabricator.aerial!=0:strength=0.
		var response:=26. if lamp.light_energy>strength else 5.
		lamp.light_energy=lerpf(lamp.light_energy,strength,1.-exp(-dt*response))
	valley.update_view(camera.position,actor.position)
	valley.lighting.rim.observe(self)
	tracks.update(passed,camera.global_transform,pilot.rover,camp.trucks)
	if valley.lighting.contacts.enabled:
		var intensity:=0. if camp.cabin or _onboard and arrival.hatch<2. else .53
		valley.lighting.contacts.update_camera(camera,valley.lighting.direction,intensity)
	_feedback(dt)


func _advance_colony(passed:float) -> void:
	yard.fleet.rover=pilot.rover.position
	yard.parked=pilot.rover.position if pilot.unlocked and pilot.rover.speed_mps<=.5 else Vector3.INF
	yard.fleet.boots=Vector3.INF if pilot.driving else actor.position
	yard.tick(passed)
	crew.advance(passed,actor.eye_transform().origin if fabricator.aerial else camera.position,actor.position)
	_crew_stores(passed)
	orders.monitor(passed,actor.position,pilot.driving,provisions.supplied and provisions.operational)
	if orders.postflight and not yard.sandbox:
		for note:Dictionary in yard.commissions.advance(yard,provisions,passed):_crew_alert(note.title,note.detail)
	camp.update(passed,camera.position,actor.position)
	valley.lighting.set_phase(Power.cycle(yard.time+yard._accum))


func _view(dt: float) -> void:
	scope_ready=false
	if fabricator.aerial!=0 or pilot.driving or camp.zone!="gallery":scope_view=0.
	if fabricator.aerial!=0:
		fabricator.survey_camera(dt,free_look)
	elif pilot.driving:
		camera.transform = pilot.view(dt,stabilise)
		camera.fov = fov if not pilot.chase else fov*.91
	else:
		if not inputs.held("action"): _tool_trigger=false
		var focus := free_look and not _tool_trigger and not fabricator.operating() and inputs.held("action") and arrival.hatch>1.4
		_lens = move_toward(_lens,float(focus),dt*4.)
		camera.transform = actor.eye_transform()
		var opening := 1.-smoothstep(2.3,4.2,arrival.hatch)
		camera.fov = lerpf(lerpf(fov,minf(fov,58.),opening),16.,smoothstep(0.,1.,_lens))
		if camp.zone=="gallery":
			var gallery:Works.RangeWorks=camp.rigs[camp.cabin]
			scope_ready=gallery.at_scope(camera.transform)
			scope_view=move_toward(scope_view,1. if scope_ready and focus else 0.,dt*4.)
			if scope_view>0.:
				var travel:=smoothstep(0.,1.,scope_view)
				camera.transform=camera.transform.interpolate_with(gallery.sight_camera,travel)
				camera.fov=lerpf(camera.fov,gallery.sight_fov,travel)


func _life_support(dt: float) -> void:
	var feet := actor.position
	var on_deck := arrival.on_deck(feet)
	_onboard = on_deck
	var breathable := camp.pressure>=.82
	var supply := on_deck or pilot.driving or breathable
	var sealed := (on_deck and arrival.hatch<.9) or breathable
	actor.comfortable = on_deck or camp.zone!=""
	var effort := clampf(actor.velocity.length()/actor.RUN,0.,1.)
	actor.fatigue = maxf(0.,1.-energy*8.)
	if supply:
		oxygen = minf(1.,oxygen+dt*.085)
		energy = minf(1.,energy+dt*.073)
		if on_deck or breathable: suit_condition = minf(1.,suit_condition+dt*.05)
	else:
		oxygen = maxf(0.,oxygen-dt*(1.+.42*effort+(1.-suit_condition)*.6)/2220.)
		energy = maxf(0.,energy-dt*(.8+effort*.48+float(lamp.visible)*.5)/2380.)
	var reserve := minf(energy,oxygen)
	var stage := 2 if reserve<.1 else (1 if reserve<.25 else 0)
	if stage>_warn_level:
		report("Low suit reserve","Return to the rover, habitat or lander. Recovery is available at the field desk.")
	_warn_level = stage
	if reserve<=0.: recover("Suit reserve exhausted")
	elif absf(feet.x)>field.SAFE_LIMIT or absf(feet.z)>field.SAFE_LIMIT:
		recover("Outside the safe survey area")
	elif feet.y<field.height(feet.x,feet.z)-3.:
		recover("Tracking lost")
	audio.surroundings(dt,sealed,not sealed and not pilot.driving,pilot.driving,
			pilot.rover.speed_mps,pilot.throttle if pilot.driving else effort,
			_industry_feedback(),channel.current!="" and free_look)


func _industry_feedback() -> float:
	# A short-range service feed at the loading station. Outside a
	# vehicle or powered workshop, the only path is through contact.
	if pilot.driving or not arrival.deployed():return 0.
	if camp.cabin>0 and camp.zone=="workshop":return .48 if yard.units[camp.cabin].powered else 0.
	if camp.cabin>0 or not actor.is_on_floor():return 0.
	var strength:=0.
	for unit:Dictionary in yard.units.values():
		if not unit.running:continue
		var d:=actor.position.distance_squared_to(unit.position)
		if d>=36.:continue
		strength=maxf(strength,.36*(1.-smoothstep(5.,36.,d)))
	return strength


func recover(reason: String) -> void:
	if _last_recovery>0.: return
	_last_recovery = 2.
	if flight:flight.close("Manual recovery requested.")
	if panel: close_panel()
	fabricator.cancel(true)
	chart.break_trace()
	if pilot.driving:
		pilot.driving = false
		actor.seat(false)
		pilot.rover.drive(0,0,1.,true)
	actor.warp(ship.BERTH)
	oxygen = 1.
	energy = 1.
	suit_condition = 1.
	lamp.visible = false
	inputs.clear()
	audio.one("regulator")
	report("Safe at Shearwater",reason+". Field pack recovered.")
	camera.reset_physics_interpolation()


func interact() -> void:
	if pilot.driving:
		pilot.toggle_seat()
		return
	var opened_before:=arrival.opened
	if arrival.operate(actor.position):
		if arrival.opened==opened_before:hands.event(&"reach")
		return
	if colleague:
		if camp.zone!="airlock":household.open(camp.cabin,0,colleague.index)
		return
	if relics.operate():return
	if target!=0:
		hands.event(&"reach")
		if yard.fleet.lines.has(target):dispatch.open(yard.fleet.lines[target].a)
		else:inspect(target)
		return
	if camp.cabin and camp.zone!="airlock":
		inspect(camp.cabin)
		return
	if not pilot.offer().is_empty():
		pilot.toggle_seat()
		return
	if _onboard and arrival.hatch>=arrival.HATCH_TIME:
		screen_requested.emit("log")
		return


func survey() -> void:
	hands.event(&"survey")
	visor.pulse = 1.2
	overlay.scan=6.4
	inputs.rumble(.23,.08,.13)
	audio.one("scan","Interface")
	if relics.survey():return
	if arrival.deployed() or scanner.resource_id!="":
		scanner.sound_out(false,false)
		return
	var closest := ""
	var d := INF
	for label: String in field.SITES:
		var distance := field.site(label).distance_to(actor.position)
		if distance<d:
			d = distance
			closest = label
	report(closest,"Elevation %.1f m    /    Slope %.1f°" % [actor.position.y,
			rad_to_deg(field.up(actor.position.x,actor.position.z).angle_to(Vector3.UP))])


func _feedback(dt: float) -> void:
	visor.visible=free_look and not fabricator.operating()
	visor.speaker=channel.title()
	visor.subtitle=Channel.LINES.get(channel.current,"")
	overlay.refresh(dt)
	visor.location = "KESTREL S6" if pilot.driving else ("SHEARWATER 07" if _onboard else "FIELD SUIT")
	if camp.cabin>0:
		visor.location="AIRLOCK" if camp.zone=="airlock" else Catalog.noun(yard.units[camp.cabin].kind).to_upper()
	visor.offer = arrival.offer(actor.position)
	if colleague:
		visor.offer="Check in with "+colleague.call_name if camp.zone!="airlock" else ""
	elif not relics.focus.is_empty():
		visor.offer=relics.offer()
	elif visor.offer.is_empty() and yard.fleet.lines.has(target):
		visor.offer="Tern %02d    /    %s"%[target,yard.fleet.lines[target].status]
	elif visor.offer.is_empty() and yard.units.has(target):
		var u: Dictionary=yard.units[target]
		visor.offer=Catalog.noun(u.kind)+"    /    "+Line.STATUS.get(u.duty,u.duty)
	elif visor.offer.is_empty() and yard.caches.has(target):
		visor.offer="Collect returned stock"
	elif visor.offer.is_empty() and camp.cabin and camp.zone!="airlock":
		visor.offer="Open "+Catalog.noun(yard.units[camp.cabin].kind).to_lower()+" console"
	if visor.offer.is_empty() and not pilot.driving: visor.offer=pilot.offer()
	visor.show_steps=visor.offer.is_empty() and pilot.facing_service_panel()
	visor.active_key = "use"
	visor.nav = arrival.visited or pilot.driving
	visor.show_meters = arrival.hatch>.7
	visor.order = orders.title()
	visor.guidance = arrival.guidance()
	if visor.guidance.is_empty():
		visor.guidance = orders.guidance(actor.position,chart.waypoint)
	visor.hint = camp.door_status
	if pilot.driving and pilot.needs_jacks:visor.hint="Use the recovery jacks to set Kestrel upright"
	visor.subsystem = ""
	if frames>0 and not pilot.driving:
		visor.subsystem = "%d  BUILD FRAME" % frames+("" if frames==1 else "S")
	if not arrival.visited and not pilot.driving and arrival.hatch>=2.82:
		visor.hint = "Left stick to walk" if inputs.pad else "W A S D   /   Move"
	visor.refresh(dt)


func sector() -> String:
	var here := "Rook Highlands"
	var best := 208.
	for label: String in field.SITES:
		var d := field.site(label).distance_to(actor.position)
		if d<best:
			here = label
			best = d
	return here


func snapshot() -> Dictionary:
	if flight:return flight.before.duplicate(true)
	return {
		"seconds":elapsed,"sandbox":creative,"unlimited":unlimited,"frames":frames,
		"imprints":tracks.maps.snapshot(),
		"arrival":arrival.record(),"pilot":pilot.record(),"yard":yard.snapshot(),"orders":orders.snapshot(),"map":chart.snapshot(),"material":scanner.resource_id,"channels":scanner.channels.duplicate(),
		"watch":crew.snapshot(),"channel":channel.snapshot(),"pantry":provisions.snapshot(),
		"actor":{"p":actor.position,"v":actor.velocity,"rail_step":actor.rail_step,"yaw":actor.yaw,"pitch":actor.pitch,
			"o2":oxygen,"battery":energy,"condition":suit_condition,"lamp":lamp.visible}
	}


func restore(data: Dictionary) -> void:
	elapsed = data.seconds
	creative = data.sandbox
	unlimited = data.unlimited
	frames = data.frames
	arrival.restore(data.arrival)
	if data.has("imprints"):tracks.maps.restore(data.imprints)
	var body: Dictionary = data.actor
	actor.warp(body.p,body.yaw,body.pitch)
	oxygen = body.o2
	energy = body.battery
	suit_condition = body.condition
	lamp.visible = body.lamp
	pilot.restore(data.pilot)
	chart.restore(data.get("map",{}))
	scanner.restore(data.get("material",""),data.get("channels",[]))
	if data.has("yard"):
		yard.restore(data.yard)
		if data.has("orders"):
			orders.restore(data.orders)
			camp.residents=orders.residents
		provisions.restore(data.get("pantry",{}))
		channel.restore(data.get("channel",{}))
		crew.restore(data.get("watch",[]))
		crew.advance(0.,actor.eye_transform().origin,actor.position)
		_crew_stores(0.)
		camp.update(0.,actor.eye_transform().origin,actor.position)
		valley.lighting.set_phase(Power.cycle(yard.time+yard._accum))
	# Seating resets suit motion, including when loading a dismounted pilot.
	if not pilot.driving:
		actor.velocity = body.v
		actor.resume_step(body.get("rail_step"))
	_view(0.)
	valley.update_view(camera.position,actor.position)
	valley.lighting.rim.observe(self)
	camera.reset_physics_interpolation()
	_feedback(0.)
