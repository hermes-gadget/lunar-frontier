extends Node3D
## Pad manifest and flights are authoritative here. The director is a replayable
## view of an accepted manifest, never a second place that can spend inventory.
signal delivered
signal cargo_loaded(line:String,count:int)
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
		"cost":{"pad":4,"truss":3,"railstock":2,"motor":2,"breaker":1},"era":7,"kw":20.,
		"description":"Permanent tower, service lift and apron. Grade a clear site under open sky. Supply 20 kW and radiator cooling on the same grid."},
	"assembly_hall":{"name":"Flight integration hall","category":"Spaceport","size":Vector3(9,7.32,12),
		"cost":{"frame":8,"truss":2,"controller":1,"motor":1},"era":7,"kw":4.4,
		"description":"Mate tanker stages and install flight systems within 110 m of a launch pad."},
	"telemetry":{"name":"Mission control","category":"Spaceport","size":Vector3(13,4.32,13.8),
		"cost":{"frame":5,"glass":4,"flight_rack":1,"cable":3},"era":7,"kw":2.4,
		"description":"Clear flights from a powered tracking station within 110 m of the pad. Observe from the field desk."}
}
var cards:=AIRSIDE.duplicate(true)
var w:Node
var flights:=0
var stations:={}
var manifests:={}
var rigs:={}
var history:=[]
var _clock:=0.
var _film:Node3D
var _voyage:={}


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
		"pad":rig=Site.make("launch")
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
	_pose(p.id)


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
		if manifest.stock.has("tanker"):
			receipt=Vehicle.HOLD.duplicate()
			for product:String in ["oxygen_liquid","hydrogen_liquid"]:
				receipt[product]=manifest.stock.get(product,0)
		rig.show_load(receipt,on,receipt.is_empty(),manifest.loading)


func can_remove(_id:int)->String:
	return "Flight in progress" if in_flight() else ""


func remove(id:int)->Dictionary:
	if can_remove(id)!="":return {}
	var stock:Dictionary=manifests.get(id,{}).get("paid",{})
	manifests.erase(id)
	stations.erase(id)
	if id in rigs:
		rigs[id].queue_free()
		rigs.erase(id)
	return stock


func _pad(id:int=0)->int:
	if id in manifests:return id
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
	if not m.tripped and m.enabled and w.works.power(id):return ""
	var tag:String={"pad":"Pad","assembly_hall":"Hall","telemetry":"Control"}[stations[id].kind]+" %03d"%id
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


func ready_site()->bool:
	for id:int in manifests:
		if _block(id)=="":return true
	return false


func loaded(id:int=0)->bool:
	if id==0:
		for uid:int in manifests:
			if loaded(uid):return true
		return false
	if id not in manifests:return false
	for key:String in PARTS:
		if manifests[id].stock.get(key,0)<PARTS[key]:return false
	return true


func _fill(id:int)->void:
	var manifest:Dictionary=manifests[id]
	if (not manifest.loading and not manifest.automatic) or loaded(id):return
	if flights==1 and not manifest.automatic:return
	if _block(id)!="":return
	var sources:=_sources(id)
	for key:String in PARTS:
		if key!="tanker" and not manifest.stock.has("tanker"):return
		if manifest.stock.get(key,0)>=PARTS[key]:continue
		var sent:bool=w.unlimited
		if not sent:
			for m:Dictionary in sources:
				if w.net.withdraw(m.id,key,1)==1:
					sent=true
					manifest.paid[key]=manifest.paid.get(key,0)+1
					break
		if sent:
			manifest.stock[key]=manifest.stock.get(key,0)+1
			if not w.unlimited:cargo_loaded.emit("item/"+key,1)
	if loaded(id):
		manifest.loading=false
		manifest.reloaded=manifest.automatic and flights>=1
		w.report("Harrier loaded","Review the launch checklist in Spaceport.")


func _launch_hold(id:int)->String:
	if in_flight():return "Another flight is in progress"
	var issue:=_block(id)
	if issue!="":return issue
	if not loaded(id):return "Finish loading the flight set and cryogens"
	if flights==1 and not manifests[id].reloaded:return "Complete automatic turnaround after qualification"
	return _crew_hold()


func _crew_hold()->String:
	if not w.sandbox and flights>0:
		if w.career.era<8:return "Complete Gateway qualification"
		if w.career.crew<3 or not w.career.staff_ok:return "Restore life support for all three specialists"
		if flights==2 and w.career.stable<300.:return "Keep the crew supplied for five continuous minutes"
	return ""


func in_flight()->bool:
	return not _voyage.is_empty()


func live_voyage()->bool:
	return in_flight() and not _voyage.replay


func launch(id:int,replay:=false,recording:=0)->String:
	if in_flight():return "Flight already in progress"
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
	_voyage.clear()
	_pose(pad)


func _finish()->void:
	var pad:int=_voyage.id
	var number:int=_voyage.number
	var replay:bool=_voyage.replay
	# A skipped or restored flight must pass the same mechanical handoff.
	var received:bool=_film.delivered()
	_abort()
	if replay:return
	if not received or number!=flights+1 or not loaded(pad):
		w.report("Launch held","Transfer unconfirmed. The load is still on the pad.")
		return
	var m:Dictionary=manifests[pad]
	var previous:=Trials.earned(history) if number>3 else []
	history.append({"flight":number,"pad":pad,"elapsed":w.elapsed,"spent":m.paid.duplicate()})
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
	var follow:="Enable automatic turnaround at a supplied pad." if number==1 else "Return to the field desk for the next commission."
	if number==3:follow="Open Service trials at the spaceport for optional delivery records."
	if number>3:
		var prizes:=PackedStringArray()
		for index in Trials.earned(history):
			if index not in previous:prizes.append(Trials.JOBS[index].print)
		follow="New wall art   ·   "+", ".join(prizes) if prizes else "Check your delivery times under Service trials."
	w.report(message[number] if number<=3 else "Contract flight %d delivered"%number,follow)
	w.milestone.emit("departure" if number==3 else "tanker_"+str(number))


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
		elif _voyage.seconds>=(106. if _voyage.number==3 else 78.):_finish()
		return
	_clock+=dt
	if _clock<1.:return
	var steps:=mini(24,floori(_clock))
	_clock=fmod(_clock,1.)
	for id:int in manifests:
		var m:Dictionary=manifests[id]
		if flights==1 and m.automatic and loaded(id) and _block(id)=="":m.reloaded=true
		for _tick in steps:
			if loaded(id):break
			_fill(id)
	for id:int in rigs:_pose(id)


func snapshot()->Dictionary:
	return {"sites":stations.duplicate(true),"loads":manifests.duplicate(true),"flights":flights,
		"history":history.duplicate(true),"voyage":_voyage.duplicate(),"clock":_clock}


func restore(data:Dictionary)->void:
	if in_flight():_abort()
	for rig:Node3D in rigs.values():rig.queue_free()
	rigs.clear()
	stations=data.sites.duplicate(true)
	manifests=data.loads.duplicate(true)
	flights=data.flights
	history=data.history.duplicate(true)
	_clock=data.clock
	for p:Dictionary in stations.values():_mount(p)
	_voyage=data.voyage.duplicate()


func draw(canvas:Control)->void:
	if _film:_film.draw(canvas)


func populate(panel:Control)->void:
	if panel.context.get("turnaround",false):
		Desk.populate(self,panel,panel.context.get("id",0))
		return
	var id:=_pad(panel.context.get("id",0))
	if panel.context.get("checklist",false):
		Checklist.populate(self,panel,id)
		return
	var pages:=["Operations","Flight log"]
	if flights>=3:pages.append("Service trials")
	panel.heading("Lunar spaceport","Harrier  /  %02d %s"%[flights,"flight" if flights==1 else "flights"],pages,false)
	if panel.tab==2:
		Trials.populate(self,panel)
		return
	if panel.tab==1:
		if history.is_empty():panel.row("info","No flights yet","Start with qualification","Complete the launch checklist on the Operations tab.","")
		for i in range(history.size()-1,-1,-1):
			var entry:Dictionary=history[i]
			var cargo:String=w.goods(entry.spent) if not entry.spent.is_empty() else "Unlimited materials"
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
		panel.row("info","Commission a launch pad","Gateway technology","Build the apron, integration hall and mission control. Supply two tanks and a depot within 110 m.","")
		return
	panel.context["id"]=id
	var m:Dictionary=manifests[id]
	var hold:=_launch_hold(id)
	var reason:=_block(id)
	var pad:Dictionary=w.net.machines[id]
	var state:="Ready  ·  %d °C"%ceili(pad.heat) if reason=="" else reason
	if reason=="" and w.net.drive_estimate(pad).trip:state="Cooling needed  ·  %d °C"%ceili(pad.heat)
	panel.row("select","Pad %d   ·   %s"%[id,_title(flights+1)],state,_service_note(id),
		"Next pad" if manifests.size()>1 else "")
	var purpose:="Flight 03 sends Halcyon to Mars." if flights<3 else "The next tanker supplies a new orbital contract. Halcyon has departed."
	panel.row("launch","Launch Harrier","Cleared for flight" if hold=="" else hold,
		purpose+" Watch from the ground, control room or orbit. Change views during flight or skip to the handover.","Launch" if hold=="" else "Check hold","","",panel.TEXT,{"held":hold!=""})
	panel.row("auto","Automatic turnaround","Enabled" if m.automatic else "Disabled",
		"Refill this pad from nearby powered stock after each docking. Flight 02 requires automatic turnaround. Every launch still needs your command.","Disable" if m.automatic else "Enable")
	var activity:="Flight set complete" if loaded(id) else "Loading" if m.loading or m.automatic else "Standing by"
	if activity=="Loading" and reason!="":activity="Held  ·  "+reason
	panel.row("load","Ground service",activity,
		"Move one tanker from a local depot, then one parcel per second of each cryogen from nearby reservoirs.","Pause" if m.loading or m.automatic else "Load")
	panel.row("turnaround","Service watch",Service.stage_label(Service.stage(self,id)),
		"Inspect cargo on the pad, trace shortages or advance to the next handover. Check solar warnings before a long watch.","Review")
	for key:String in PARTS:
		var count:=0
		for source:Dictionary in _sources(id):count+=int(source.stock.get(key,0))
		panel.row("stock_"+key,w.net.items[key].name,"%d / %d loaded   ·   %d in stores"%[m.stock.get(key,0),PARTS[key],count],
			"Feed solid parts by belt into the depot. Feed oxygen and hydrogen through separate pipes to the two cryogenic reservoirs.","Find stock")
	if flights>=1 and not w.sandbox:
		var active:bool=w.career.era>=8
		var service:="Starts after Gateway"
		if active:service="%d / 300 s  ·  %d / 3 crew"%[mini(300,int(w.career.stable)),w.career.crew]
		var note:="The five-minute watch starts when Gateway is complete. Maintain breathable crew quarters, bunks, cultivation and mess service through the transfer burn."
		if w.career.era>=9:
			service="Watch complete   ·   %d / 3 crew"%w.career.crew
			note="Mars service certified. Keep all three specialists supplied for future contract launches."
			if not w.career.staff_ok:service="Restore crew support"
		panel.row("crew","Crew service",service,note,"Crew quarters")


static func _title(number:int)->String:
	match number:
		1:return "Qualification"
		2:return "Repeat service"
		3:return "Mars departure"
	return "Supply contract"


func invoke(panel:Control,id:String,_aux:bool)->void:
	if id.begins_with("service_trial/"):
		Trials.visit(panel)
		return
	if panel.context.get("turnaround",false):
		Desk.invoke(self,panel,id,_aux)
		return
	if id.begins_with("stock_") and id.trim_prefix("stock_") in PARTS:
		panel.child("sources",{"item":id.trim_prefix("stock_"),"exclude":0})
		return
	if id=="crew":
		panel.child("orders")
		panel.change_tab(4)
		return
	if panel.context.get("checklist",false):
		Checklist.invoke(self,panel,id)
		return
	if id=="facility":
		var site:int=panel.context.get("site",0)
		if site in stations:
			panel.child("station",{"id":site})
			panel.change_tab(-1)
		return
	var uid:=_pad(panel.context.get("id",0))
	if uid==0:return
	if id=="launch" and panel.current().get("details",{}).get("held",false):
		# A stale click on a diagnostic must never start a newly cleared flight.
		if _launch_hold(uid).is_empty():panel.tip("Ready now. Select Launch to confirm.")
		else:
			panel.child("port",{"id":uid,"checklist":true})
			Checklist.first_hold(panel)
		return
	if id=="launch" or id.begins_with("replay_"):
		var error:=launch(uid,id!="launch",id.get_slice("_",1).to_int())
		if error!="":w.report("Launch held",error)
		else:panel.close()
		return
	var m:Dictionary=manifests[uid]
	match id:
		"turnaround":
			panel.child("port",{"id":uid,"turnaround":true})
			return
		"select":
			var keys:=manifests.keys()
			panel.context["id"]=keys[(keys.find(uid)+1)%keys.size()]
		"load":
			if flights==1 and not m.automatic:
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
