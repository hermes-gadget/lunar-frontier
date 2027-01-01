extends RefCounted
## One glance at the entire launch chain, even when the first failed
## circuit prevents the ground crew from finding the next shortage.
static func _check(b,key:String,name:String,ok:bool,state:String,body:String,action:="",detail:Dictionary={},aux:="")->void:
	detail.go=ok
	b.row(key,name,state,body,action,aux,"GO" if ok else "HOLD",b.OKAY if ok else b.WARN,detail)

static func _station(port,b,kind:String,site:int,label:String,slot:int=0)->void:
	var w:Node=port.w
	var key:="service/"+kind+str(slot)
	var detail:={"kind":kind,"site":site}
	if not site:
		_check(b,key,label,false,"None within 110 m","Place and power this facility within 110 m of the launch pad.","Plan parts",detail)
		return
	var fault:=""
	if site in port.stations:fault=port._utility(site)
	elif not w.works.power(site):fault=port.Desk.store_fault(w,site)
	var machine:Dictionary=w.net.machines[site]
	var gap:float=machine.pos.distance_to(port.stations[b.subject()].pos)
	var status:=fault.get_slice("·",1).strip_edges() if "·" in fault else fault
	var state:="%03d   /   "%site+("Online" if fault=="" else status.left(1).to_upper()+status.substr(1))
	var hint:="%.1f kW   /   %d °C   /   %d m from launch pad"%[machine.demand,ceili(machine.heat),roundi(gap)]
	var intro:=""
	match kind:
		"pad":
			hint="%.1f kW demand   /   %d °C"%[machine.demand,ceili(machine.heat)]
			intro=port._service_note(site)
		"telemetry":intro="Mission control tracks Harrier from ignition to handover. Keep this station powered throughout ground service."
		"assembly_hall":intro="The hall mates the flight set with its upper stage. Stock the complete set in a powered construction depot."
		"depot":intro="Feed one complete tanker flight set by belt. Ground service can draw from any powered construction depot within 110 m."
		"tank":intro="Bring liquid oxygen and hydrogen in separate pipes. Keep at least two reservoirs powered within 110 m."
	_check(b,key,label,fault=="",state,hint+"\n\n"+intro,"Power and service",detail,"Mark pad" if kind=="pad" else "Mark site")

static func populate(port,b,id:int)->void:
	b.heading("Flight checks","Pad %03d    /    Flight %02d"%[id,port.flights+1] if id else "Harrier",[],false)
	if not id:
		if b.subject():
			_check(b,"back","Pad removed",false,"Select another pad","Return to the operating desk.","Back")
		else:
			_check(b,"plan_pad","Launch pad",false,"Pad required","Build the pad under open sky with a hall, control, a depot and two tanks within 110 m.","Plan parts",{"kind":"pad"})
		return
	b.context.id=id
	_station(port,b,"pad",id,"Launch pad")
	_station(port,b,"assembly_hall",port._support(id,"assembly_hall"),"Integration hall")
	_station(port,b,"telemetry",port._support(id,"telemetry"),"Mission control")
	var stores:={"depot":[],"tank":[]}
	var stock:={}
	var source_id:={}
	var offline:={}
	var sources:Array=port._sources(id,true)
	for m:Dictionary in sources:
		if not port.w.works.power(m.id):
			stores[m.kind].append(m.id)
			for item in port.PARTS:
				if m.stock.get(item,0)>0 and not offline.has(item):offline[item]=m
			continue
		stores[m.kind].push_front(m.id)
		for item in port.PARTS:
			var n:int=m.stock.get(item,0)
			stock[item]=stock.get(item,0)+n
			if n>0 and not source_id.has(item):source_id[item]=m.id
	for kind:String in ["depot","tank"]:
		for slot in (2 if kind=="tank" else 1):
			var label:="Flight set depot" if kind=="depot" else "Reservoir %02d"%(slot+1)
			_station(port,b,kind,stores[kind][slot] if slot<stores[kind].size() else 0,label,slot)
	var rise:int=port._obstruction(id)
	_check(b,"sky","Ascent corridor",not rise,"Obstruction at %d m"%rise if rise else "Clear to 124 m",
		"Clear the terrain above the launch tower. The pad needs a vertical path through the first 124 metres of ascent." if rise else "The terrain check found no rock in the vertical path above the pad.","Mark pad" if rise else "",{"icon":"moon","site":id})
	var manifest:Dictionary=port.manifests[id]
	var complete:bool=port.loaded(id)
	var automatic:bool=port._second()
	var running:bool=manifest.automatic or manifest.loading and not automatic
	var state:="Ready" if complete else "Automatic" if manifest.automatic else "Loading" if running else "Off"
	var correct:bool=(manifest.reloaded or not automatic) if complete else running
	if automatic and not correct:state="Automatic check pending" if manifest.automatic else "Automatic refill required"
	var reason:="Start ground service after the depot and tanks are powered. One complete tanker is loaded first, followed by one unit of each cryogen per second."
	if automatic:reason="The second delivery tests repeat service. Enable automatic turnaround on this pad and keep the loading facilities powered until the refill completes."
	var control:="auto" if automatic or manifest.automatic else "load"
	var hold:String=port._launch_hold(id)
	var clear:=hold==""
	if automatic and complete and not correct and manifest.automatic:
		control="turnaround"
		reason="The loaded tanker stays on this pad. Service watch checks the automatic handover under power."
	if clear:
		control="launch"
		state="Flight cleared"
		reason=port.Desk.clearance(port,id)
	elif complete and correct:
		reason="Load complete on pad %03d. Launch held. %s."%[id,hold]
	if port.clear_needed(id) and not port.carrier(id):
		correct=false
		control="clear_free"
		state="Free supplies on hold"
		reason="Remove free supplies in Operations. This keeps all paid stock."
	elif port.carrier(id):
		correct=false
		control="spaceway"
		state="Harrier stowed"
		reason="Unberth Oriole to resume service. Harrier stock stays with this pad."
	elif port.w.unlimited and not port.free_load():
		reason+=" Mars deliveries draw from local stores even in unlimited sandbox."
	_check(b,"refill","Ground service",correct,state,reason,"Review launch" if clear else "Review controls",{"icon":"repeat","target":control},"Service watch")
	for key in port.PARTS:
		var qty:int=manifest.stock.get(key,0)
		var needed:int=port.PARTS[key]
		var ready:int=stock.get(key,0)
		var shortfall:=maxi(0,needed-qty-ready)
		var source:="construction depots" if key=="tanker" else "cryogenic reservoirs"
		var detail:="Load from powered "+source+" within 110 m."
		var site:int=source_id.get(key,0)
		if port.carrier(id):detail="Harrier is stowed. Unberth Oriole before resuming service."
		elif port.clear_needed(id):detail="Remove free supplies before resuming ground service."
		elif qty>=needed:detail="On board pad %03d. No further transfer needed for this flight."%id
		elif port.free_load():detail="Unlimited materials are enabled. Service facilities still need power."
		elif shortfall and offline.has(key):
			var store:Dictionary=offline[key]
			site=store.id
			detail="%03d   /   %s. Restore power for %d here."%[site,port.Desk.store_fault(port.w,site),store.stock[key]]
		else:
			if shortfall:detail+=" Deliver %d more."%shortfall
			if site:detail+=" First supply   /   %03d"%site
		var other:int=port.Service.shared_loader(port,id,key,sources)
		if other and not port.clear_needed(id):
			if shortfall:detail+=" Shared with pad %03d."%other
			else:detail=port.Service.sharing_note(other)
		if key!="tanker" and qty<needed:detail="%d left to fill. "%[needed-qty]+detail
		var item:={"item":key,"loaded":qty,"required":needed,"ready":ready,"site":site}
		_check(b,"stock_"+key,port.w.item(key),qty>=needed,"%d / %d loaded"%[qty,needed],detail,"Find stock",item,"Mark supply" if item.site else "Service watch")
	if port.flights>=1 and not port.w.sandbox:
		var fault:String=port._crew_hold()
		var crew=port.w.career
		var service:="%d / 3 on station"%crew.crew
		if port._deliveries()==2 or port.needs_watch_after_flight():service+="    ·    %d / 300 s"%mini(300,int(crew.stable))
		var timed:bool=port._deliveries()==2 and crew.era>=8 and crew.staff_ok and crew.crew>=3 and crew.stable<300. and port.crew_issue()==""
		_check(b,"crew","Crew clearance",fault=="",service,port.Desk.crew_advice(port),
			"Service watch" if timed else "Crew quarters",{"icon":"crew","timed":timed},"Crew quarters" if timed else "")
	if port.in_flight():
		_check(b,"airborne","Approach occupied",false,"Flight in progress","Wait for the current flight to finish before committing another tanker.","",{"icon":"port"})

static func first_hold(b)->void:
	var focus:=0
	for i in b.rows.size():
		if b.rows[i].id=="refill":focus=i
		if not b.rows[i].details.get("go",true):
			focus=i
			break
	if b.rows:
		b.choose(focus)
		b._reveal()

static func invoke(port,b,id:String,aux:=false)->void:
	var data:Dictionary=b.current().get("details",{})
	if (aux or id=="sky") and data.get("site",0):port.mark_site(b,data.site)
	elif aux and (id=="refill" or id.begins_with("stock_")):b.child("port",{"id":b.subject(),"turnaround":true})
	elif id=="plan_pad":b.child("plan",{"design":"pad","n":1})
	elif id=="back":b.back()
	elif id.begins_with("service/"):
		if data.get("site",0) in port.w.works.sites:
			b.child("station",{"id":data.site})
			b.change_tab(-1)
		elif data.get("site",0)==0 and data.has("kind"):
			b.child("plan",{"design":data.kind,"n":1})
		else:b.rebuild()
	elif id=="refill":
		port.Desk._operations(b,b.subject(),data.target)
