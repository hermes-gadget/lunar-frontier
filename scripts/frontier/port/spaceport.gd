extends Node3D
## Pad manifest and flights are authoritative here. The director is a replayable
## view of an accepted manifest, never a second place that can spend inventory.
signal delivered
signal cargo_loaded(line:String,count:int)
const Payload:=preload("res://scripts/frontier/port/payload.gd")
var freight:=Payload.new()
const Coatings:=preload("res://scripts/frontier/industry/coatings.gd")
const Hardware:=preload("res://scripts/frontier/port/launch_hardware.gd")
const Site=preload("res://scripts/structures/launch_site.gd")
const Plant=preload("res://scripts/structures/plant.gd")
const Film=preload("res://scripts/frontier/port/flight.gd")
const Vehicle=preload("res://scripts/vehicles/flight_art.gd")
const Checklist=preload("res://scripts/frontier/port/checklist.gd")
const Service=preload("res://scripts/frontier/port/service_watch.gd")
const Desk=preload("res://scripts/frontier/port/service_desk.gd")
const Trials:=preload("res://scripts/frontier/port/service_trials.gd")
const PARTS:=Trials.PARTS
const RANGE:=110.
const AIRSIDE:={
	"pad":{"name":"Harrier launch pad","category":"Spaceport","size":Vector3(26,15.46,26),
		"cost":{"pad":4,"truss":3,"railstock":2,"motor":2,"breaker":1},"era":6,"kw":20.,
		"description":"Permanent tower, service lift and apron. Grade a clear site under open sky. Supply 20 kW and radiator cooling on the same grid."},
	"assembly_hall":{"name":"Flight integration hall","category":"Spaceport","size":Vector3(9,7.32,12),
		"cost":{"frame":8,"truss":2,"controller":1,"motor":1},"era":6,"kw":4.4,
		"description":"Mate tanker stages and install flight systems within 110 m of a launch pad."},
	"telemetry":{"name":"Mission control","category":"Spaceport","size":Vector3(13,4.32,13.8),
		"cost":{"frame":5,"glass":4,"flight_rack":1,"cable":3},"era":6,"kw":2.4,
		"description":"Clear flights from a powered tracking station within 110 m of the pad. Observe from Orders."}
}
var cards:=AIRSIDE.duplicate(true)
var w:Node
var flights:=0
var _selected_pad:=0
var stations:={}
var manifests:={}
var rigs:={}
var history:=[]
var _clock:=0.
var _film:Node3D
var _voyage:={}
var _hardware:=Hardware.new()


func setup(owner:Node)->void:
	w=owner


func install(p:Dictionary)->void:
	stations[p.id]={"id":p.id,"kind":p.kind,"pos":p.pos,"yaw":p.yaw}
	if p.kind=="pad":
		manifests[p.id]={"stock":{},"automatic":false,"loading":false,"paid":{},"reloaded":false}
	w.net.consumer(p.id,p.pos,cards[p.kind].kw,1,cards[p.kind].size,p)
	_mount(stations[p.id])


func _mount(p:Dictionary)->void:
	var rig:Node3D
	match p.kind:
		"pad":
			rig=Site.make("launch")
			Payload.fittings(rig)
		"telemetry":
			rig=Site.make("gallery")
			rig.set_doors(1.,1.)
		"assembly_hall":
			rig=Plant.new()
			rig.make("dispatch")
	rigs[p.id]=rig
	rig.position=p.pos
	rig.rotation.y=p.yaw*PI*.5
	for body:StaticBody3D in rig.find_children("*","StaticBody3D",true,false):body.set_meta(&"piece_id",p.id)
	add_child(rig)
	if p.kind!="assembly_hall":rig.set_quality(w.quality)
	Coatings.apply(rig,w.quality)
	_hardware.configure(rig,w.quality)
	_pose(p.id)


func set_quality(level:int)->void:
	# Also refresh the active launch rig. Posing it again would reset the
	# sequence's arm positions and issue a second power/manifest update.
	for id:int in rigs:
		var rig:Node3D=rigs[id]
		if stations[id].kind!="assembly_hall":rig.set_quality(level)
		Coatings.apply(rig,level)
		_hardware.configure(rig,level)
	if _film:_film.refresh_graphics()


func _pose(id:int)->void:
	if id not in rigs or _voyage.get("id",-1)==id:return
	var rig:Node3D=rigs[id]
	var on:bool=w.works.power(id)
	var p:Dictionary=stations[id]
	if p.kind=="assembly_hall":
		rig.sample(w.elapsed,0.,on,0.,"live" if on else "off")
		rig.park_lift()
		return
	rig.set_power(on)
	if p.kind=="telemetry":
		var nearest:=_pad(id)
		if nearest in rigs:rig.aim_scope(rigs[nearest].socket("TankerAim"))
	else:
		var manifest:Dictionary=manifests[id]
		var receipt:Dictionary={}
		if manifest.stock.has("tanker") and not carrier(id):
			receipt=Vehicle.HOLD.duplicate()
			for product:String in ["oxygen_liquid","hydrogen_liquid"]:
				receipt[product]=manifest.stock.get(product,0)
		rig.show_load(receipt,on,receipt.is_empty(),manifest.loading)


func carrier(id:int)->bool:
	return w.get("orbit")!=null and w.orbit.routes.fleet.get(id,{}).get("installed",false)

func can_remove(_id:int)->String:
	if w.get("orbit"):
		var issue:String=w.orbit.routes.release_reason(_id)
		if issue:return issue
	return "Flight in progress" if in_flight() else ""


func remove(id:int)->Dictionary:
	if can_remove(id)!="":return {}
	var stock:Dictionary=manifests.get(id,{}).get("paid",{})
	manifests.erase(id)
	if id==_selected_pad:_selected_pad=0
	stations.erase(id)
	if id in rigs:
		rigs[id].queue_free()
		rigs.erase(id)
	return stock


func _pad(id:int=0)->int:
	if id in manifests:return id
	if not id and _selected_pad in manifests:return _selected_pad
	if manifests.is_empty():return 0
	var focus:Vector3=stations[id].pos if id in stations else w.actor.position
	var best:=INF
	var chosen:=0
	for uid:int in manifests:
		var d:=focus.distance_squared_to(stations[uid].pos)
		if d<best:
			best=d
			chosen=uid
	return chosen


func _sources(id:int,include_offline:=false)->Array:
	var result:=[]
	if id not in stations:return result
	for m:Dictionary in w.net.machines.values():
		if m.kind not in ["depot","tank"] or not (include_offline or w.works.power(m.id)):continue
		if m.pos.distance_to(stations[id].pos)<=RANGE:result.append(m)
	return result


func _utility(id:int)->String:
	var m:Dictionary=w.net.machines[id]
	# Support buildings can be on a different watch to the launch pad.
	# Check each one as a candidate so a second live station can take over.
	var closed:String=w.districts.hold(id) if w.get("districts") else ""
	if closed=="" and not m.tripped and m.enabled and w.works.power(id):return ""
	var tag:String={"pad":"Pad","assembly_hall":"Hall","telemetry":"Control"}[stations[id].kind]+" %03d"%id
	if closed!="":return closed if id in manifests else tag+"  ·  "+closed
	if w.works.timers.has(id):return tag+"  ·  commissioning %d s"%ceili(w.works.timers[id])
	if not m.enabled:return tag+"  ·  breaker open"
	if m.tripped:return tag+"  ·  trip %d °C  /  reset <45 °C"%ceili(m.heat)
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	var shortfall:float=bus.get("shortfall",{}).get(id,0.)
	if shortfall>0.:return tag+"  ·  %.1f kW short"%shortfall
	return tag+"  ·  supply %.1f kW"%m.demand


func _service_note(id:int)->String:
	var m:Dictionary=w.net.machines[id]
	var forecast:Dictionary=w.net.drive_estimate(m)
	if m.tripped:
		var correction:="Connect another powered radiator to the pad grid." if forecast.trip else "Cooling is sufficient at the current load."
		return "Thermal trip at 90 °C. Now %d °C. Resets automatically below 45 °C. "%ceili(m.heat)+correction
	if not m.enabled and not w.works.timers.has(id):return "Close the pad breaker in Power and service to restore ground operations."
	if forecast.trip:
		return "At this load the pad will reach %d °C and trip at 90 °C. Connect a powered radiator to the pad grid."%ceili(forecast.heat)
	return "Within 110 m, power a hall, mission control, a depot and two tanks. Pad   /   20 kW   ·   %d °C   ·   %d °C sustained"%[ceili(m.heat),ceili(forecast.heat)]


func _support(id:int,kind:String)->int:
	var fallback:=0
	var distance:=INF
	for p:Dictionary in stations.values():
		if p.kind!=kind:continue
		var gap:float=p.pos.distance_to(stations[id].pos)
		if gap>RANGE:continue
		if _utility(p.id)=="":return p.id
		if gap<distance:
			fallback=p.id
			distance=gap
	return fallback


func _obstruction(id:int)->int:
	if w.geo.has_method("solid"):
		for rise in range(4,125,4):
			if w.geo.solid(stations[id].pos+Vector3.UP*rise):return rise
	return 0


func _block(id:int)->String:
	if id not in manifests:return "Build a launch pad"
	var fault:=_utility(id)
	if fault!="":return fault
	for kind:String in ["assembly_hall","telemetry"]:
		var site:=_support(id,kind)
		if not site:return "Power "+cards[kind].name+" within 110 m"
		fault=_utility(site)
		if fault!="":return fault
	var tanks:=0
	var depot:=false
	for m:Dictionary in _sources(id):
		if m.kind=="tank":tanks+=1
		else:depot=true
	if not depot:return "Power a construction depot within 110 m"
	if tanks<2:return "Power two cryogenic reservoirs within 110 m"
	if _obstruction(id):return "Clear the space above the tower"
	return ""


# Milestones count the entire colony. Return the site that earned each
# check without changing the pad selected for service or launch.
func commissioned_pad(preferred:=0)->int:
	if preferred in manifests and _block(preferred)=="":return preferred
	for uid:int in manifests:
		if uid!=preferred and _block(uid)=="":return uid
	return 0


func ready_site()->bool:
	return commissioned_pad()!=0


func stocked_pad(preferred:=0)->int:
	if preferred in manifests and loaded(preferred):return preferred
	for uid:int in manifests:
		if uid!=preferred and loaded(uid):return uid
	return 0


func loaded(id:int=0)->bool:
	if id==0:return stocked_pad()!=0
	if id not in manifests:return false
	for key:String in PARTS:
		if manifests[id].stock.get(key,0)<PARTS[key]:return false
	return true


func _transfer()->bool:
	if not _has_voyage():return false
	var v=w.orbit.voyage
	return not v.departed and (v.sections>0 or not v.job.is_empty() or (not w.sandbox and w.career.era<9))

# Earlier sandbox or pre-upgrade flights do not count towards Halcyon.
func _deliveries()->int:
	return w.orbit.voyage.fills() if _transfer() else flights

func _second()->bool:
	return _deliveries()==1

func _paid_load()->bool:
	return _transfer() and w.orbit.voyage.fills()<3

func free_load()->bool:
	return w.unlimited and not _paid_load()

func clear_needed(id:int)->bool:
	return _paid_load() and manifests[id].stock!=manifests[id].paid


func _fill(id:int)->void:
	if carrier(id) or clear_needed(id):return
	var manifest:Dictionary=manifests[id]
	if (not manifest.loading and not manifest.automatic) or loaded(id):return
	if _second() and not manifest.automatic:return
	if _block(id)!="":return
	var sources:=_sources(id)
	for key:String in PARTS:
		if key!="tanker" and not manifest.stock.has("tanker"):return
		if manifest.stock.get(key,0)>=PARTS[key]:continue
		var waived:=free_load()
		var sent:=waived
		if not sent:
			for m:Dictionary in sources:
				if w.net.withdraw(m.id,key,1)==1:
					sent=true
					manifest.paid[key]=manifest.paid.get(key,0)+1
					break
		if sent:
			manifest.stock[key]=manifest.stock.get(key,0)+1
			if not waived:cargo_loaded.emit("item/"+key,1)
	if loaded(id):
		manifest.loading=false
		manifest.reloaded=manifest.automatic and _deliveries()>=1
		w.report("Harrier loaded","Review the launch checklist in Spaceport.")


# A status is a read-only quote for one particular pad. A distant loaded
# pad cannot clear this one, and a vanished selection must never retarget.
func flight_status(id:=0)->Dictionary:
	if not id:id=_pad()
	var issue:=_block(id)
	var hold:=_clearance(id,issue)
	var stock:={}
	for key in PARTS:stock[key]=manifests.get(id,{}).get("stock",{}).get(key,0)
	return {"pad":id if id in manifests else 0,"facility_hold":issue,"hold":hold,
		"number":flights+1,"title":_title(flights+1),"ready":hold=="",
		"stock":stock,"required":PARTS.duplicate()}

func open_checklist(panel,id:=0)->void:
	if not id:id=_pad()
	panel.child("port",{"id":id,"checklist":true})
	Checklist.first_hold(panel)

func _clearance(id:int,issue:String)->String:
	if carrier(id):return "Unberth Oriole in Shuttle service first"
	if w.get("orbit") and w.orbit.routes.aloft():return "Shuttle using the range"
	if w.get("orbit") and (w.orbit.away() or w.orbit.boarding()):return "Passenger crossing in progress"
	if in_flight():return "Another flight is in progress"
	if issue!="":return issue
	var m:Dictionary=manifests[id]
	if _transfer():
		if not w.sandbox and w.career.era<8:return "Complete Gateway at Cairn first"
		if clear_needed(id):return "Remove free supplies, then load a paid tanker"
		var ship:String=w.orbit.voyage.fuel_hold()
		if ship:return ship
	if _second() and not m.reloaded and not m.automatic:return "Enable automatic turnaround for delivery 02"
	if not loaded(id):
		if not m.automatic and not m.loading:return "Start ground service"
		for key:String in PARTS:
			var n:int=m.stock.get(key,0)
			if n<PARTS[key]:return "%s   ·   %d / %d loaded"%[Service.LABEL[key],n,PARTS[key]]
	if _second() and not m.reloaded:return "Automatic turnaround check pending"
	var crew:=_crew_hold()
	if crew!="":return crew
	return freight.quote(w.net,id,m).issue

func _launch_hold(id:int)->String:
	return _clearance(id,_block(id))


func crew_issue()->String:
	if w.sandbox or not flights or w.career.crew<3 or not w.get("districts"):return ""
	return w.districts.watch_issue()


static func flight_seconds(number:int)->int:
	return 106 if number==3 else 78


func kit_warning()->String:
	# Freight can still deliver during flight. Warn before authorisation,
	# without holding an otherwise qualified continuous supply line.
	if w.sandbox or _deliveries()!=2 or not w.get("districts"):return ""
	var lowest:=INF
	var home:=0
	for id:int in w.districts.roster.values():
		var left:float=w.districts.duration(id)
		if left<lowest:
			lowest=left
			home=id
	var duration:=78 if _has_voyage() else flight_seconds(flights+1)
	if not home or lowest>duration:return ""
	return "%s has %d s of kits for a %d s flight. Top up the rack or keep the supply line running."%[w.districts.name(home),floori(lowest),duration]


func _crew_hold()->String:
	if not w.sandbox and flights>0:
		if w.career.era<8:return "Complete Gateway qualification"
		var issue:=crew_issue()
		if issue!="":return issue
		if w.career.crew<3 or not w.career.staff_ok:return "Restore life support for all three specialists"
		if _deliveries()==2 and w.career.stable<300.:return "Crew supplied   ·   %d / 300 s continuous"%int(w.career.stable)
	return ""


func _has_voyage()->bool:
	return w!=null and w.get("orbit")!=null and w.orbit.get("voyage")!=null


# Legacy Flight 03 may deliver successfully while a district is in refuge.
# Surface objectives then need a watch, never a fourth payload.
func needs_watch_after_flight()->bool:
	return not w.sandbox and flights>=3 and w.career.era==8 and not _has_voyage()


func in_flight()->bool:
	return not _voyage.is_empty()


func live_voyage()->bool:
	return in_flight() and not _voyage.replay


func launch(id:int,replay:=false,recording:=0)->String:
	if in_flight():return "Flight already in progress"
	if w.get("orbit") and (w.orbit.boarding() or w.orbit.away()):return "Finish passenger travel first"
	var number:=flights+1
	if replay:
		number=recording if recording else flights
		if number<=0 or number>history.size() or history[number-1].flight!=number:return "Complete a flight first"
		var original:int=history[number-1].pad
		if original in manifests:id=original
		if id not in manifests:return "Build a launch pad to replay the flight"
	else:
		var issue:=_launch_hold(id)
		if issue!="":return issue
	_voyage={"id":id,"number":number,"replay":replay,"seconds":0.,"view":0}
	if replay:_voyage["radio"]=w.channel.snapshot()
	else:
		var rejected:=freight.seal(w.net,id,manifests[id],_voyage)
		if rejected!="":
			_voyage.clear()
			return rejected
	if not _begin():
		_abort()
		return "Launch held • check flight instruments"
	return ""


func _begin()->bool:
	if _voyage.id not in rigs:return false
	_film=Film.new()
	add_child(_film)
	if not _film.begin(w,rigs[_voyage.id],_voyage.number,_voyage.seconds,_voyage.get("view",0),_voyage.replay):return false
	_voyage.view=_film.views.mode
	return true


func cycle_view()->void:
	if not in_flight():return
	if _film:_voyage.view=_film.views.cycle()
	else:_voyage.view=(int(_voyage.get("view",0))+1)%Film.Views.NAMES.size()


func _abort()->void:
	var pad:int=_voyage.id
	if _film:
		_film.stop()
		_film.queue_free()
		_film=null
	if _voyage.has("radio"):w.channel.restore(_voyage.radio)
	if pad in w.net.machines:w.net.machines[pad].erase("lashed")
	_voyage.clear()
	_pose(pad)


func _finish()->void:
	var pad:int=_voyage.id
	var number:int=_voyage.number
	var replay:bool=_voyage.replay
	# A skipped or restored flight must pass the same mechanical handoff.
	var received:bool=_film.delivered()
	var shipment:Dictionary=_voyage.get("freight",{})
	_abort()
	if replay:return
	if not received or number!=flights+1 or not loaded(pad) or not freight.receive(w.net,pad,shipment):
		w.report("Launch held","Transfer unconfirmed. The load is still on the pad.")
		return
	var m:Dictionary=manifests[pad]
	var previous:=Trials.earned(history) if number>3 else []
	var entry:={"flight":number,"pad":pad,"elapsed":w.elapsed,"spent":m.paid.duplicate()}
	var modern:=_transfer()
	var prior:int=w.orbit.voyage.fills() if modern else 0
	if modern:entry.auto=m.reloaded
	if shipment.get("send",{}):entry.sent=shipment.send.duplicate()
	if entry.has("sent") and w.get("legacy"):w.legacy.delivered(entry.sent)
	if shipment.get("collect",{}):entry.received=shipment.collect.duplicate()
	m.erase("collect")
	history.append(entry)
	if modern:w.orbit.voyage.note_delivery(entry)
	m.paid.clear()
	m.stock.clear()
	m.reloaded=false
	m.loading=false
	flights=number
	# A second pad stocked before the maiden flight still needs an automated
	# handover. Reinspect its payload under power instead of discarding it.
	_pose(pad)
	# Resolve career receipts before the synchronous departure autosave.
	# Archive replays and aborted launches never reach this boundary.
	delivered.emit()
	var message:=["","Qualification complete","Tanker service certified","Halcyon is bound for Mars"]
	var follow:="Enable automatic turnaround at a supplied pad." if number==1 else "Return to Orders for the next commission."
	if number==3:
		follow="Open Service trials at the spaceport for optional delivery records."
		if _has_voyage():
			message[3]="Third tanker delivered"
			follow="Open Mars programme to review departure clearance." if modern else "See Mars programme for shipyard projects."
	var pending:=needs_watch_after_flight()
	if pending:follow="Delivery confirmed. Finish the crew watch in Orders. No further launch needed."
	# Crews may resume work before the continuous watch is complete.
	# A paid optional flight during that window can still earn its print.
	if number>3:
		var prizes:=PackedStringArray()
		for index in Trials.earned(history):
			if index not in previous:prizes.append(Trials.JOBS[index].print)
		if prizes:
			follow="New wall art   ·   "+", ".join(prizes)
			if pending:follow+="   /   Finish the crew watch in Orders."
		elif not pending:
			follow="Check your delivery times under Service trials."
	if modern and w.orbit.voyage.fills()>prior:
		var n:int=w.orbit.voyage.fills()
		w.report("Propellant   /   %d of 3 deliveries"%n,
			"Review departure in Mars programme." if n==3 else "Enable automatic turnaround at a supplied pad." if n==1 else "Supply both watches for 300 s before the last delivery.")
	else:w.report(message[number] if number<=3 else "Contract flight %d delivered"%number,follow)
	w.milestone.emit("departure" if number==3 and not _has_voyage() else "tanker_"+str(number))


func skip()->void:
	if not in_flight():return
	if not _film and not _begin():
		_abort()
		return
	_finish()


func step(dt:float)->void:
	if in_flight():
		if not _film and not _begin():
			_abort()
			return
		_voyage.seconds+=dt
		if not _film.advance(_voyage.seconds):
			_abort()
			w.report("Launch held","Orbital instruments unavailable. The shipment is secure.")
		elif _voyage.seconds>=_film.duration():_finish()
		return
	_clock+=dt
	if _clock<1.:return
	var steps:=mini(24,floori(_clock))
	_clock=fmod(_clock,1.)
	for id:int in manifests:
		var m:Dictionary=manifests[id]
		if carrier(id) or clear_needed(id):continue
		if _second() and m.automatic and loaded(id) and _block(id)=="":m.reloaded=true
		var passes:=steps
		if m.automatic and w.get("districts") and w.districts.town.enabled(9):
			var home:int=w.districts.owner(id)
			if home and w.districts.town.enabled(9,home):passes*=2
		for _tick in passes:
			if loaded(id):break
			_fill(id)
	for id:int in rigs:_pose(id)


func snapshot()->Dictionary:
	return {"sites":stations.duplicate(true),"loads":manifests.duplicate(true),"flights":flights,
		"history":history.duplicate(true),"orbital_store":freight.stock.duplicate(),"voyage":_voyage.duplicate(true),"clock":_clock,"selected_pad":_selected_pad}


func restore(data:Dictionary)->void:
	if in_flight():_abort()
	for rig:Node3D in rigs.values():rig.queue_free()
	rigs.clear()
	stations=data.sites.duplicate(true)
	manifests=data.loads.duplicate(true)
	var chosen=data.get("selected_pad",0)
	_selected_pad=chosen if chosen is int and chosen in manifests else 0
	flights=data.flights
	history=data.history.duplicate(true)
	_clock=data.clock
	for p:Dictionary in stations.values():_mount(p)
	# Fleet installation flags restore later in the same load. Avoid
	# a second hull on the stand until the next service tick.
	if w.get("orbit"):
		for id:int in manifests:
			if manifests[id].stock:_pose.call_deferred(id)
	freight.stock=data.get("orbital_store",{}).duplicate()
	_voyage=data.voyage.duplicate(true)
	if _voyage.has("freight"):w.net.machines[_voyage.id].lashed=true


func draw(canvas:Control)->void:
	if _film:_film.draw(canvas)


func _programme(panel:Control)->void:
	if not _has_voyage() or (not w.sandbox and w.career.era<7):return
	var v=w.orbit.voyage
	var note:="%d / 5 sections   ·   %d / 3 tankers"%[v.sections,v.fills()]
	var detail:="Fit Halcyon at Cairn before the first tanker flight. After three deliveries, check clearance and choose a departure view."
	if v.departed:
		note="Bound for Mars"
		detail="Replay the departure or expand the orbital shipyard."
	panel.row("voyage","Mars programme",note,detail,"Shipyard")


func populate(panel:Control)->void:
	if panel.context.get("payload",false) and panel.subject() in manifests:
		freight.panel(self,panel,panel.subject())
		return
	if panel.context.get("turnaround",false):
		Desk.populate(self,panel,panel.context.get("id",0))
		return
	var requested:int=panel.context.get("id",0)
	if panel.context.get("checklist",false):
		Checklist.populate(self,panel,requested if requested in manifests else 0)
		return
	var id:=_pad(requested)
	if requested and requested not in stations and panel.tab==0:
		panel.heading("Lunar spaceport","Pad removed",[],false)
		panel.row("reselect","Choose a pad","Pad %03d removed"%requested,"Open Operations again to choose a different pad.","Operations")
		return
	var pages:=["Operations","Flight log"]
	if flights>=3:pages.append("Service trials")
	panel.heading("Lunar spaceport","Harrier  /  %02d %s"%[flights,"flight" if flights==1 else "flights"],pages,false)
	if panel.tab==2:
		Trials.populate(self,panel)
		return
	if panel.tab==1:
		# The log can be opened without visiting Operations. Record the
		# fallback shown for historic launches whose apron was removed.
		# This must never authorise a fresh launch from a different pad.
		panel.context["replay_at"]=id
		if history.is_empty():panel.row("info","No flights yet","Start with qualification","Complete the launch checklist on the Operations tab.","")
		for i in range(history.size()-1,-1,-1):
			var entry:Dictionary=history[i]
			var cargo:String=w.goods(entry.spent) if not entry.spent.is_empty() else "Unlimited materials"
			if entry.has("sent"):cargo+="\nPayload   "+w.goods(entry.sent)
			if entry.has("received"):cargo+="\nReturned   "+w.goods(entry.received)
			var note:="Replay over your current settlement. No cargo is spent."
			if not id:note="Build a launch pad to replay this flight."
			elif entry.pad not in manifests:note="Original pad removed. Replay from pad %d at no cost."%id
			var stamp:="%02dh %02dm"%[int(entry.elapsed/3600.),int(entry.elapsed/60.)%60]
			panel.row("replay_%d"%entry.flight,"Flight %02d   ·   %s"%[entry.flight,_title(entry.flight)],"Pad %03d  ·  %s"%[entry.pad,stamp],
				"Delivered to orbit   /   "+cargo+"\n"+note,"Replay" if id else "","","",panel.TEXT,{"spent":entry.spent,"note":note})
		return
	# The pad selector can change independently of the facility being serviced.
	var site:int=panel.context.get("site",0)
	if site in stations:
		var card:Dictionary=cards[stations[site].kind]
		var load_point:Dictionary=w.net.machines[site]
		panel.row("facility",card.name+"   /   %03d"%site,"%.1f kW   ·   "%card.kw+load_point.status,
			"Inspect this facility’s breaker, grid priority and network connections.","Power and service")
	if id==0:
		_programme(panel)
		panel.row("info","Commission a launch pad","Independence technology","Build the apron, integration hall and mission control. Supply two tanks and a depot within 110 m.","")
		return
	panel.context["id"]=id
	if site in stations:_selected_pad=id
	var m:Dictionary=manifests[id]
	var status:=flight_status(id)
	var hold:String=status.hold
	var reason:String=status.facility_hold
	panel.context.cleared=status.ready
	var pad:Dictionary=w.net.machines[id]
	var state:="Facilities online  ·  %d °C"%ceili(pad.heat) if reason=="" else reason
	if reason=="" and w.net.drive_estimate(pad).trip:state="Cooling needed  ·  %d °C"%ceili(pad.heat)
	panel.row("select","Pad %03d   ·   %s"%[id,status.title],state,_service_note(id),
		"Next pad" if manifests.size()>1 else "Flight checks","Mark pad","",panel.TEXT,{"online":reason=="","pad":id})
	if w.get("orbit"):
		var call:="Oriole at pad %03d"%id if carrier(id) else "Commission Cairn" if not w.orbit.online() else "Cargo and passengers"
		panel.row("spaceway","Shuttle service",call,"Schedule cargo and seats between the Moon and Cairn. A separate flight can deploy the station core.","Schedule")
	_programme(panel)
	var purpose:="Optional tanker delivery. See Service trials for flight records." if w.sandbox else "Optional supply flight. Surface contracts continue separately in Orders."
	match _deliveries():
		0:purpose="Dock the first tanker to qualify Harrier."
		1:purpose="Dock the second tanker to prove automatic turnaround."
		2:purpose="Deliver the third fuel load. Authorise departure separately in Mars programme." if _has_voyage() else "Flight 03 sends Halcyon to Mars."
	if _paid_load():purpose+=" Mars requires local tanker stock and both cryogens, including in unlimited sandboxes."
	if _transfer() and w.orbit.voyage.fills()==3:
		purpose="Mars fuel deliveries complete. Review departure in Mars programme."
	# A live ledger refresh can change a held reading while the pointer or
	# controller is still on it. Require a fresh review before it can launch.
	if hold!="":panel.context.review_hold=id
	var review:bool=panel.context.get("review_hold",0)==id
	var warning:=kit_warning() if hold=="" else ""
	panel.row("launch","Launch Harrier","Cleared for flight" if hold=="" else hold,
		purpose+" "+(warning if warning!="" else "Watch from the ground, control room or orbit. Change views during flight or skip to the handover."),
		"Check hold" if hold!="" else "Review clearance" if review else "Launch","Flight checks","",panel.TEXT,
		{"held":hold!="","review":review,"pad":id,"number":status.number,"ready":status.ready})
	var shipment:=freight.quote(w.net,id,m)
	var gauge:=Payload.Holds.ledger(w.net,id)
	var load_note:="Out   "+str(w.goods(shipment.send))+"\nBack   "+str(w.goods(shipment.collect))+"\n\nStage goods on belts or by hand, independently of tanker supplies."
	panel.row("freight","Launch cargo","%d / 32 slots   ·   "%gauge.stored+Payload.Holds.payload(gauge),load_note,"Review","","SEND" if m.get("ship",true) else "HOLD")
	if clear_needed(id):
		panel.row("clear_free","Remove free supplies","Keep paid cargo","Unpaid stock cannot fuel a Mars transfer. Clear the free materials, then restart ground service to load from local stores. Paid cargo stays on this pad.","Clear free stock")
	panel.row("auto","Automatic turnaround","Enabled" if m.automatic else "Disabled",
		"Refill this pad from nearby powered stock after each docking. Delivery 02 requires automatic turnaround. Every launch still needs your command.","Disable" if m.automatic else "Enable")
	var activity:="Flight set complete" if loaded(id) else "Loading" if m.loading or m.automatic else "Standing by"
	if activity=="Loading" and reason!="":activity="Held  ·  "+reason
	var procedure:="Move one tanker from a local depot, then one parcel per second of each cryogen from nearby reservoirs."
	var outlets:=_sources(id)
	var sharing:={}
	for key:String in PARTS:
		var other:=Service.shared_loader(self,id,key,outlets)
		if other:sharing[key]=other
	if free_load():
		procedure="Unlimited supply. Keep facilities powered during loading. Each cryogen loads at one unit per second."
	elif sharing:
		procedure=Service.sharing_note(sharing.values()[0])
	if w.unlimited and _paid_load():procedure="Mars uses local stock even in unlimited sandbox. "+procedure
	if clear_needed(id):
		activity="Free stock on hold"
		procedure="Select Remove free supplies first."
	elif carrier(id):
		activity="Harrier stowed"
		procedure="Unberth Oriole in Shuttle service to resume. All loaded Harrier supplies stay on this pad."
	panel.row("load","Ground service",activity,procedure,"Shuttle service" if carrier(id) else "On hold" if clear_needed(id) else "Pause" if m.loading or m.automatic else "Load")
	panel.row("turnaround","Service watch",Service.stage_label(Service.stage(self,id)),
		"Trace missing supplies. Wait for one step with Grid watch for up to 30 minutes. Every launch needs your command.","Review")
	for key:String in PARTS:
		var count:=0
		for source:Dictionary in outlets:count+=int(source.stock.get(key,0))
		var supply:="Unlimited supply" if free_load() else "%d in stores"%count
		if sharing.has(key):supply="%d local   ·   shared"%count
		panel.row("stock_"+key,w.net.items[key].name,"%d / %d loaded   ·   %s"%[m.stock.get(key,0),PARTS[key],supply],
			Service.sharing_note(sharing[key]) if sharing.has(key) else "Feed solid parts by belt into the depot. Feed oxygen and hydrogen through separate pipes to the two cryogenic reservoirs.","Find stock")
	if flights>=1 and not w.sandbox:
		var active:bool=w.career.era>=8
		var service:="Starts after Gateway"
		if active:service="%d / 3 crew"%w.career.crew
		if active and (_deliveries()==2 or needs_watch_after_flight()):service+="   ·   %d / 300 s"%mini(300,int(w.career.stable))
		var note:="Delivery 02 requires three supplied specialists. Keep both watches supplied for five minutes before delivery 03."
		if _deliveries()==2:note="Keep the three specialists supplied continuously for five minutes. Service watch tracks this countdown once cargo is aboard."
		if needs_watch_after_flight():
			note=Desk.crew_advice(self)
		elif w.career.era>=9:
			service="Watch complete   ·   %d / 3 crew"%w.career.crew
			note="Mars service certified. Keep all three specialists supplied for future contract launches."
		if active and (w.career.crew<3 or not w.career.staff_ok or crew_issue()!=""):
			service="Restore crew support   ·   %d / 3 crew"%w.career.crew
			note=Desk.crew_advice(self)
		elif warning!="":note=warning
		panel.row("crew","Crew service",service,note,"Crew quarters")


func _title(number:int)->String:
	if _has_voyage():
		var slot:int=w.orbit.voyage.tickets.find(number)
		if slot>=0:return "Mars delivery %02d"%(slot+1)
	if number==flights+1 and _paid_load():return "Mars delivery %02d"%(_deliveries()+1)
	match number:
		1:return "Qualification"
		2:return "Repeat service"
		3:return "Tanker delivery" if _has_voyage() else "Mars departure"
	return "Supply contract"


func invoke(panel:Control,id:String,_aux:bool)->void:
	if panel.context.get("payload",false):
		freight.invoke(self,panel,panel.subject(),id,_aux)
		return
	if id=="voyage" and _has_voyage():
		panel.child("orbit",{"id":_pad(panel.subject()),"mode":"voyage"})
		return
	if id=="spaceway":
		panel.child("orbit",{"id":_pad(panel.subject())})
		return
	if id=="freight":
		panel.child("port",{"id":panel.subject(),"payload":true})
		return
	if id=="reselect":
		panel.context.erase("id")
		panel.context.erase("site")
		panel.rebuild()
		return
	if id.begins_with("service_trial/"):
		Trials.visit(panel)
		return
	if panel.context.get("turnaround",false):
		Desk.invoke(self,panel,id,_aux)
		return
	if not _aux and id.begins_with("stock_") and id.trim_prefix("stock_") in PARTS:
		panel.child("sources",{"item":id.trim_prefix("stock_"),"exclude":0})
		return
	if id=="crew":
		if not _aux and panel.current().details.get("timed",false):
			panel.child("port",{"id":panel.subject(),"turnaround":true})
			return
		panel.child("orders")
		panel.change_tab(4)
		return
	if panel.context.get("checklist",false):
		Checklist.invoke(self,panel,id,_aux)
		return
	if id=="facility":
		var site:int=panel.context.get("site",0)
		if site in stations:
			panel.child("station",{"id":site})
			panel.change_tab(-1)
		return
	var uid:int=panel.context.get("id",0)
	if id.begins_with("replay_"):
		var number:=id.trim_prefix("replay_").to_int()
		if panel.tab!=1 or number<=0 or id!="replay_%d"%number:return
		var replay_error:=launch(panel.context.get("replay_at",0),true,number)
		if replay_error!="":panel.tip(replay_error)
		else:panel.close()
		return
	if uid not in manifests:
		panel.tip("Selected pad removed. Review Operations.")
		return
	if id=="launch":
		var data:Dictionary=panel.current().get("details",{})
		if _aux:
			open_checklist(panel,uid)
			return
		if data.get("held",false) or data.get("review",false):
			if _launch_hold(uid).is_empty():
				panel.context.erase("review_hold")
				panel.tip("Ready now. Select Launch to confirm.")
			else:open_checklist(panel,uid)
			return
		if panel.current().get("id","")!="launch" or data.get("pad")!=uid or data.get("number")!=flights+1 or not data.get("ready",false):
			panel.tip("Flight changed. Review the selected pad.")
			return
		var error:=launch(uid)
		if error!="":w.report("Launch held",error)
		else:panel.close()
		return
	var m:Dictionary=manifests[uid]
	if carrier(uid) and id=="load":
		panel.child("orbit",{"id":uid})
		return
	if id in ["load","auto"] and clear_needed(uid):
		panel.tip("Choose Remove free supplies first.")
		return
	if carrier(uid) and id=="auto":
		panel.tip("Unberth Oriole in Shuttle service first")
		return
	match id:
		"clear_free":
			if not in_flight() and clear_needed(uid):
				m.stock=m.paid.duplicate()
				m.reloaded=false
				m.loading=false
				m.automatic=false
		"turnaround":
			panel.child("port",{"id":uid,"turnaround":true})
			return
		"select":
			if _aux:
				mark_site(panel,uid)
				return
			if manifests.size()==1:
				open_checklist(panel,uid)
				return
			var keys:=manifests.keys()
			_selected_pad=keys[(keys.find(uid)+1)%keys.size()]
			panel.context["id"]=_selected_pad
		"load":
			if _second() and not m.automatic:
				w.report("Automatic turnaround required","Enable service at this pad.")
				return
			if m.automatic:
				m.automatic=false
				m.loading=false
			else:m.loading=not m.loading
		"auto":
			m.automatic=not m.automatic
			m.loading=false
	panel.rebuild()

func mark_site(panel,site:int)->void:
	if site not in w.works.sites:
		panel.tip("Site removed")
		return
	var piece:Dictionary=w.works.sites[site]
	w.pilot.pin={"site":site,"name":w.works.site_name(site),"pos":piece.pos}
	panel.tip("Marked   /   "+w.pilot.pin.name)
