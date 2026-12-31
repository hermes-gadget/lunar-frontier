extends RefCounted
## Owns world-side life support. Suit contents live on the pilot, gas and
## qualifying electrical work live on the supplying machines.
const Run:=preload("res://scripts/storage/expedition_record.gd")
const Life:=preload("res://scripts/frontier/industry/life_support.gd")
const START_AIR:=900.
const DOCK_REACH:=3.4
const SUFFOCATION:=100./60.
var w:Node
var run_id:=""
var converted:=false
var grace:=0.
var protected_home:=false
var home:=0
var station:=0
var source:=0
var last_harm:=""
var _last_station:=0
var _last_velocity:=Vector3.ZERO
var _driving:=false
var _checkpoint:=0.
var _heat_check:=0.
var _warning_time:=0.
var _hot:=false
var _heat_delay:=0.
var _last_air:=0
var _terminal:=false

func setup(owner:Node)->void:
	w=owner
	w.hab.water_supply=irrigate
	run_id=Run.fresh()

func snapshot()->Dictionary:
	var valve:=station if station and w.net.machines.has(station) else 0
	return {"run":run_id,"home":home,"station":valve,"protected":protected_home,"grace":grace,
		"converted":converted,"last_harm":last_harm}

func restore(data:Dictionary)->void:
	var record:Dictionary=data.get("survival",{})
	run_id=Run.id_for(data)
	converted=record.get("converted",record.is_empty() and not w.sandbox)
	protected_home=record.get("protected",false)
	home=record.get("home",0)
	last_harm=str(record.get("last_harm","")).left(64)
	grace=Run.remaining(run_id,record.get("grace",Run.GRACE)) if converted and not protected_home else 0.
	_checkpoint=grace
	# Restore precedes the terrain, equipment and actor. The scene rechecks
	# reach after installation, before the first life-support dispatch.
	station=record.get("station",0)
	_last_station=0
	source=0
	_terminal=false
	_driving=false

func checkpoint()->void:
	if converted and not protected_home and _checkpoint!=grace:
		if Run.checkpoint(run_id,grace):_checkpoint=grace

func select_project(kind:String)->void:
	if kind not in ["hearth","oxy_station"]:return
	w.pilot.project=kind
	w.job_part=""
	w.job_design=""
	w.resume_recipe=""
	w._recipe_path.clear()
	w.career.refresh(w)

func proven(id:=0)->bool:
	if id==0:return protected_home
	if not w.hab.pieces.has(id) or w.hab.pieces[id].kind!="hearth":return false
	return w.net.life_reading(id).get("proven",false)

func home_step(id:=0,test_only:=false)->Dictionary:
	if not id:
		id=home if w.hab.pieces.has(home) else 0
		if not id:
			for p in w.hab.pieces.values():
				if p.kind=="hearth":
					id=p.id
					break
	var info:Dictionary={"stage":0,"seconds":0.,"note":"Build Hearth","proven":false,
		"bank_paused":false,"test_seconds":0}
	if not id or id not in w.hab.state:return info
	if w.hab.seal_stage(id)<4:info.note="Finish the pressure test"
	elif test_only:
		var state:Dictionary=w.net.machines.get(id,{}).get("life",{})
		if state.has("seconds"):Life.read_test(info,state)
		else:info.note="No service"
	else:info.merge(w.net.life_reading(id),true)
	# The visor and Orders share the phase clock. Never round up into a
	# pass that the utility circuit has not actually earned.
	info.bank_paused=info.stage==2 and info.note!="Testing reserve bank"
	if info.stage in [1,2]:
		info.test_seconds=clampi(floori(info.seconds)-(60 if info.stage==2 else 0),0,60)
	return info

func home_status(id:=0)->String:
	var info:=home_step(id)
	if info.proven:return "Respawn available" if not id or usable(id) else "Emergency berth   ·   Restore utilities"
	if info.bank_paused:
		return "Bank test paused   ·   "+info.note
	if info.stage in [1,2]:
		return "Testing life support   ·   %s  %d / 60 s"%["Grid" if info.stage==1 else "Bank",info.test_seconds]
	return "Respawn unavailable   ·   "+info.note

func usable(id:int)->bool:
	return proven(id) and w.hab.working(id) and w.net.life_reading(id).get("online",false)

func set_home(id:int)->String:
	if not usable(id):return "Prove this home and restore its utilities"
	if w.hab.zone_at(w.actor.position)!=id or w.freight.riding:return "Use the console inside this Hearth"
	home=id
	return "Home set   ·   Hearth %03d"%id

func can_return()->bool:
	return w.sandbox or protected_home or grace>0.

func return_home(origin:Vector3)->int:
	if home and usable(home):return home
	var working:=0
	var best:=INF
	var backup:=0
	var distance:=INF
	for p in w.hab.pieces.values():
		if p.kind!="hearth" or w.hab.seal_stage(p.id)<4 or not (proven(p.id) or w.sandbox or grace>0.):continue
		var d:float=origin.distance_squared_to(p.pos)
		if (usable(p.id) or ((w.sandbox or grace>0.) and w.hab.working(p.id))) and d<best:
			working=p.id
			best=d
		if d<distance or p.id==home:
			backup=p.id
			distance=-1. if p.id==home else d
	if working:return working
	return backup

func status_hint(clock_shown:=false)->String:
	if w.sandbox or protected_home:return ""
	if grace>0.:return "Migration protection   %02d:%02d"%[ceili(grace)/60,ceili(grace)%60]
	return "No respawn   ·   "+_home_hint(home_step(0,true),clock_shown)

# The station and Hearth are both valid starts. Explain the risk at touchdown,
# then show the same live test and elapsed seconds as Orders once a home exists.
func _home_hint(step:Dictionary,clock_shown:=false)->String:
	var note:String=step.note
	if note.begins_with("Open water valve"):return "Open water valve"
	if note.begins_with("Power water supply"):return "Power water feed"
	if note.begins_with("Melting ice · "):return "Ice melt "+note.trim_prefix("Melting ice · ")
	if note.begins_with("Water arriving · "):return "Water in "+note.trim_prefix("Water arriving · ")
	if step.bank_paused:
		if step.note.begins_with("Connect a reserve bank"):return "Connect a bank"
		if step.note.begins_with("Charge reserve banks"):return "Charge the bank"
		if step.note.begins_with("Add a bank"):return "Add a bank"
		return "Check the bank" if clock_shown else "Bank test paused"
	if step.stage in [1,2]:
		# The programme tile already counts seconds. Keep a single clock
		# and explain how many tests the home still has to pass.
		if clock_shown:return "Test %d of 2"%step.stage
		return "%s %d/60 s"%["Grid" if step.stage==1 else "Bank",step.test_seconds]
	match step.note:
		"Build Hearth":return "Death ends run"
		"Finish the pressure test","Seal and pressurise Hearth":return "Seal Hearth"
		"Restore grid power to Hearth":return "Power Hearth"
		"Connect a working water supply":return "Pipe in water"
		"Supply full load from live generation":return "Need live power"
	return "Check Hearth"

func active_time(dt:float)->void:
	if grace<=0. or protected_home:return
	# Real unpaused time, irrespective of accelerated simulation quanta.
	var old:=grace
	grace=maxf(0.,grace-dt)
	if _checkpoint-grace>=20. or grace<=0.:checkpoint()
	for limit in [1800.,600.,120.,0.]:
		if old>limit and grace<=limit:
			w._halt("Home test required")
			w.report("Prove your home",status_hint() if grace>0. else "Protection ended   ·   Death will end this expedition")

func at_valve(id:int)->bool:
	if w.freight.riding or w.work.mast or id not in w.net.machines:return false
	var m:Dictionary=w.net.machines[id]
	if m.kind!="oxy_station" or not m.commissioned or not m.enabled or m.tripped or id in w.net.held:return false
	var point:Vector3=w.net_view.valve_at(id)
	if not point.is_finite():point=m.pos+Vector3.UP
	if w.actor.position.distance_to(point)>DOCK_REACH:return false
	var block:Dictionary=w.cast_ray(w.actor.position+Vector3.UP*1.4,point,false)
	return block.is_empty() or w.hit_id(block)==id

func valve_approach(id:int)->String:
	if id not in w.net.machines:return "Move within reach of the valve"
	var m:Dictionary=w.net.machines[id]
	if m.kind!="oxy_station":return "Move within reach of the valve"
	if not m.commissioned:return "Station starting"
	if m.tripped:return "Station tripped"
	if not m.enabled or id in w.net.held:return "Station paused"
	var point:Vector3=w.net_view.valve_at(id)
	if not point.is_finite():return "Approach valve"
	var feet:Vector3=w.actor.position
	var distance:=feet.distance_to(point)
	if distance<=DOCK_REACH:return "Clear the path to the valve"
	# Compare the actual hose port with the side the engineer can see.
	var arm:Vector3=(point-m.pos).slide(Vector3.UP).normalized()
	var facing:float=arm.dot((feet-m.pos).slide(Vector3.UP).normalized())
	var label:="Valve ahead"
	if facing<-.55:label="Valve on far side"
	elif facing<.55:label="Valve on right" if arm.dot(w.camera.global_basis.x)>0. else "Valve on left"
	return "%s   ·   %.1f m"%[label,distance]

func connect_suit(id:int)->String:
	if station==id and id!=0:
		disconnect_suit()
		return "Suit hose released"
	if not at_valve(id):return valve_approach(id)
	if w.pilot.reserve>=w.pilot.capacity()-.01:return "Suit tank full"
	disconnect_suit()
	station=id
	w.fast=0
	w._held=""
	w.mining_t=0.
	w.audio.one("latch")
	return "Connected   ·   Stay at the valve"

func disconnect_suit()->void:
	if station and w.net.machines.has(station):w.net.life_request(station,true,0.)
	station=0

func _release_full_hose()->void:
	if not station or w.pilot.reserve<w.pilot.capacity()-.001:return
	disconnect_suit()
	w.audio.one("latch")
	w.report("Tank full","Hose released")

func _check_hose()->void:
	if station and not at_valve(station):disconnect_suit()
	else:_release_full_hose()

func refresh_hose()->void:
	if not station and not _last_station:return
	_check_hose()
	var shoulder:Vector3=w.camera.position+w.camera.basis*Vector3(.24,-.31,-.32)
	w.net_view.dock(station,w.pilot.oxygen_fraction(),shoulder)
	_last_station=station

func suit_dock()->int:
	if station and at_valve(station):return station
	if w.freight.riding or not w.hab.can_stow(w.actor.position):return 0
	var zone:int=w.hab.zone_at(w.actor.position)
	if w.hab.pieces.get(zone,{}).get("kind")=="hearth":return zone
	return 0

# The dry room can still shelter a pilot. Suit refilling has its own
# power and feed requirements. Stored oxygen works during a water outage.
func dock_issue(id:int)->String:
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("site_kind")!="hearth":return "No suit dock"
	if not m.commissioned or not m.enabled or m.tripped or id in w.net.held:return "Refill dock offline"
	if m.powered and w.net.grid.paused_docks.has(id):return "Refill paused for cabin power"
	var dry:bool=m.life.oxygen<=0. and w.net.life_reading(id).water<=.0000001
	if not m.powered:return "Refill needs water and power" if dry else "Refill needs power"
	return "Refill needs water" if dry else ""

func stow_note()->String:
	# Breathable cabin gas and a functioning suit refill are separate supplies.
	if w.unlimited:return "Suit stowed"
	var id:=suit_dock()
	if not id or id not in w.net.machines:return "Suit stowed   ·   Battery charging"
	var m:Dictionary=w.net.machines[id]
	if m.get("site_kind","")!="hearth":return "Suit stowed"
	if w.pilot.reserve>=w.pilot.capacity()-.01:return "Suit stowed   ·   Tank full"
	var issue:=dock_issue(id)
	return "Suit stowed   ·   "+(issue if issue else "Oxygen dock connected")

func prepare(demand:Dictionary,allow_suit:bool)->void:
	_check_hose()
	source=suit_dock() if allow_suit else 0
	var need:float=maxf(0.,w.pilot.capacity()-w.pilot.reserve)
	if station:w.net.life_request(station,true,need if source==station else 0.)
	for id in demand:
		if w.hab.pieces[id].kind!="hearth":continue
		var safe:bool=w.hab.seal_stage(id)==4 and w.hab.breathable(w.hab.inside(id))
		w.net.life_request(id,safe,need if source==id else 0.)

func supplied(demand:Dictionary)->void:
	for id in demand:
		if w.hab.pieces[id].kind!="hearth":continue
		if not proven(id):continue
		if not protected_home:
			# Proof belongs to this branch. Flush only the active time already
			# spent, so older saves keep their balance even if we quit unsaved.
			checkpoint()
			protected_home=true
			home=id
			grace=0.
			w._halt("Home proven")
			w.report("Hearth proven","Respawn available   ·   Home %03d"%id)
			w.milestone.emit("home_proven")
		elif home not in w.hab.pieces:home=id
	if not source:return
	var delivered:float=w.net.life_take(source)
	if delivered>0.:w.pilot.reserve=minf(w.pilot.capacity(),w.pilot.reserve+delivered)
	_release_full_hose()

func use_reserve(reviewed:int=-1)->String:
	if not w.pilot.emergency:return "Fit an oxygen cartridge at a powered dock"
	var added:float=w.pilot.reserve_gain()
	if floori(added)==0:return "Suit tank full"
	# Menus stay live. Ordinary breathing may make room for more oxygen,
	# but a refill must never silently reduce the yield the player saw.
	if reviewed==0 or floori(added)<reviewed:return "Tank changed   ·   Review the reserve"
	w.pilot.emergency=false
	w.pilot.reserve+=added
	_release_full_hose()
	return "Reserve released   ·   +%d s   ·   Reload at a powered dock"%floori(added)

# The pack, departure warning and actual fitting must agree even if
# power changes between opening Equipment and confirming the action.
func powered_fitting()->bool:
	var dock:=suit_dock()
	# Fitting equipment never requires wasting some air to connect a full tank.
	if not dock:
		for site in w.works.sites.values():
			if site.kind=="oxy_station" and at_valve(site.id) and w.net.life_reading(site.id).online:
				dock=site.id
				break
	# A closed water line stops oxygen production, not the powered fittings.
	# suit_dock() has already checked room access or valve proximity.
	var m:Dictionary=w.net.machines.get(dock,{})
	return m.has("life") and m.powered and m.enabled and not m.tripped and m.commissioned and not w.net.held.has(dock)

func can_fit_cartridge()->bool:
	return not w.pilot.emergency and w.era()>=3 and w.pilot.cargo.get("oxygen_pack",0)>0 and powered_fitting()

func equip(key:String)->String:
	var p=w.pilot
	if not powered_fitting():return "Use a powered station or Hearth dock"
	if key=="oxygen_pack":
		if p.emergency:return "Emergency socket already loaded"
		if w.era()<3:return "Requires Water and Air"
		if not p.consume(key,1):return "Bring an oxygen cartridge"
		p.emergency=true
		return "Reserve armed   ·   5 min of air"
	var tier:=1 if key=="tank_mk2" else 2 if key=="tank_mk3" else 0
	if tier<=p.tank:return "This tank is already fitted or superseded"
	if w.era()<tier*2:return "Upgrade not yet unlocked"
	if not p.consume(key,1):return "Bring the tank to fit"
	p.tank=tier
	return "Larger tank fitted   ·   Existing oxygen retained"

func irrigate(sources:Array,amount:float)->bool:
	# Every tray draws from its own connected habitat circuit. Ripe or
	# unpowered trays never call this method.
	for id:int in sources:
		if w.net.life_draw_water(id,amount):return true
	return false

func kitchen(kind:String,id:int)->String:
	var appliance:={"harvest":"greenhouse","cook":"mess","treat":"clinic"}
	if not appliance.has(kind) or w.freight.riding or id not in w.hab.stations_at(w.actor.position,appliance[kind]):
		return "Use the fitting in a working, breathable room"
	var p=w.pilot
	match kind:
		"harvest":
			if not w.hab.galley.ripe(id):return "Wait for the next crop"
			if not p.retain("produce",1):return "Free 250 g in your pack"
			w.hab.galley.pick(id)
			return "Produce packed   ·   Eat fresh or cook at a galley"
		"cook":
			# Validate room against the combined exchange before using either crop.
			if p.cargo.get("produce",0)<2:return "Bring two fresh crops"
			if p.load_kg()+p.items.meal.kg-2.*p.items.produce.kg>p.load_limit+.0001:return "Free space in your pack"
			p.consume("produce",2)
			p.retain("meal",1)
			return "Meal packed   ·   Restores full health"
		"treat":
			if p.health>=100.:return "Already at full health"
			var home:int=w.hab._source(w.hab.zone_at(w.actor.position))
			var clinical:bool=home and ((w.get("districts") and w.districts.town.enabled(1,home)) or (w.get("expeditions") and w.expeditions.clinic_help(home)))
			if not clinical and not p.consume("medical",1):return "Bring medical supplies"
			p.health=100.
			return "Treatment complete   ·   Full health"
	return ""

func eat(key:String)->String:
	if key not in w.pilot.FOOD:return "Select food"
	if w.freight.riding or not (w.hab.can_stow(w.actor.position) or w.get("expeditions") and w.expeditions.sealed()):return "Eat indoors in breathable air"
	if w.pilot.health>=w.pilot.MAX_HEALTH:return "Already at full health"
	if not w.pilot.consume(key,1):return "No food remaining"
	w.pilot.health=w.pilot.health_after(key)
	return "Health restored   ·   %d / 100"%w.pilot.health_points()

func hurt(amount:float,reason:String)->void:
	if w.unlimited or _terminal or w.port.in_flight() or amount<=0. or w.pilot.health<=0.:return
	last_harm=reason
	w.pilot.health=maxf(0.,w.pilot.health-amount)
	w._halt(reason)
	if _warning_time<=0. or amount>=5.:
		w.report(reason,"Health   %d / 100"%w.pilot.health_points())
		w.controls.rumble(.35,.3,.17)
		_warning_time=4.

func vehicle_sample()->void:
	if not w.freight.driving or not w.freight.rover:
		_driving=false
		return
	var velocity:Vector3=w.freight.rover.linear_velocity
	if _driving:
		var impact:=velocity.distance_to(_last_velocity)
		if impact>5.5 and _last_velocity.length()>6. and velocity.length()<_last_velocity.length()*.8:
			hurt((impact-5.)*5.,"Kestrel impact")
	_last_velocity=velocity
	_driving=true

func _exposure(dt:float)->void:
	_heat_check-=dt
	if _heat_check<=0.:
		_heat_check=.35
		_hot=false
		# Do not transmit contact heat through an intact room or a vehicle.
		for site in w.works.sites.values():
			if site.id not in w.net.machines:continue
			if float(w.net.machines[site.id].heat)<80.:continue
			if not w.works.box(site).grow(1.1).has_point(w.actor.position):continue
			_hot=true
			break
	if not _hot:
		_heat_delay=0.
		return
	if _heat_delay<=0.:
		w._halt("Heat exposure")
		w.report("Hot surface","Move clear of the machine")
	_heat_delay+=dt
	if _heat_delay>2.:hurt(dt*5.,"Heat exposure")

func vitals(dt:float,safe:bool)->void:
	var p=w.pilot
	_warning_time=maxf(0.,_warning_time-dt)
	if safe or w.unlimited:
		_heat_delay=0.
		return
	if not w.freight.riding:_exposure(dt)
	var before:float=p.reserve
	var rate:float=p.air_rate(w.career.has("life"),w.freight.riding)
	if not station:p.reserve=maxf(0.,before-dt*rate)
	if p.lamp:p.charge=maxf(0.,p.charge-dt/(4800. if w.career.has("energy") else 2400.))
	for fraction in [.30,.15,.05]:
		var limit:float=p.capacity()*fraction
		if before>limit and p.reserve<=limit:
			w._halt("Low oxygen")
			w.report("Oxygen   %d%%"%roundi(fraction*100.),w.return_walk.summary() if w.return_walk.safe else "Find shallow ice   ·   Build an oxygen station")
	if before>0. and p.reserve<=0.:
		w._halt("Out of oxygen")
		w.report("Oxygen exhausted","Return to air now   ·   Sprint disabled")
	if p.reserve<=0. and not station:hurt(SUFFOCATION*maxf(0.,dt-before/rate),"Oxygen deprivation")
	if p.health<.0001:p.health=0.
