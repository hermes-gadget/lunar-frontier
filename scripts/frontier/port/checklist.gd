extends RefCounted
## One glance at the entire launch chain, even when the first failed
## circuit prevents the ground crew from finding the next shortage.
static func _check(b,key:String,name:String,ok:bool,state:String,body:String,action:="",detail:Dictionary={})->void:
	detail.go=ok
	b.row(key,name,state,body,action,"","GO" if ok else "HOLD",b.OKAY if ok else b.WARN,detail)

static func _station(port,b,kind:String,site:int,label:String,slot:int=0)->void:
	var w:Node=port.w
	var key:="service/"+kind+str(slot)
	var detail:={"kind":kind,"site":site}
	if not site:
		_check(b,key,label,false,"None within 110 m","Place and power this facility within 110 m of the launch pad.","Plan parts",detail)
		return
	var fault:=""
	if site in port.stations:fault=port._utility(site)
	elif not w.works.power(site):
		var m:Dictionary=w.net.machines[site]
		fault="Not powered" if m.enabled else "Breaker open"
		if w.works.timers.has(site):fault="Commissioning"
		elif m.tripped:fault="Thermal trip"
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
	_check(b,key,label,fault=="",state,hint+"\n\n"+intro,"Power and service",detail)

static func populate(port,b,id:int)->void:
	b.heading("Flight checks","Harrier    /    Flight %02d"%(port.flights+1),[],false)
	if not id:
		_check(b,"back","Pad removed",false,"Select another pad","Return to the operating desk.","Back")
		return
	b.context.id=id
	_station(port,b,"pad",id,"Launch pad")
	_station(port,b,"assembly_hall",port._support(id,"assembly_hall"),"Integration hall")
	_station(port,b,"telemetry",port._support(id,"telemetry"),"Mission control")
	var stores:={"depot":[],"tank":[]}
	var stock:={}
	for m:Dictionary in port._sources(id,true):
		if not port.w.works.power(m.id):
			stores[m.kind].append(m.id)
			continue
		stores[m.kind].push_front(m.id)
		for item in port.PARTS:stock[item]=stock.get(item,0)+int(m.stock.get(item,0))
	for kind:String in ["depot","tank"]:
		for slot in (2 if kind=="tank" else 1):
			var label:="Flight set depot" if kind=="depot" else "Reservoir %02d"%(slot+1)
			_station(port,b,kind,stores[kind][slot] if slot<stores[kind].size() else 0,label,slot)
	var rise:int=port._obstruction(id)
	_check(b,"sky","Ascent corridor",not rise,"Obstruction at %d m"%rise if rise else "Clear to 124 m",
		"Clear the terrain above the launch tower. The pad needs a vertical path through the first 124 metres of ascent." if rise else "The terrain check found no rock in the vertical path above the pad.","",{"icon":"moon"})
	var manifest:Dictionary=port.manifests[id]
	var complete:bool=port.loaded(id)
	var automatic:bool=port.flights==1
	var running:bool=manifest.automatic or manifest.loading and not automatic
	var state:="Ready" if complete else "Automatic" if manifest.automatic else "Loading" if running else "Off"
	var correct:bool=(manifest.reloaded or not automatic) if complete else running
	if automatic and not correct:state="Automatic refill required"
	var reason:="Start ground service after the depot and tanks are powered. One complete tanker is loaded first, followed by one unit of each cryogen per second."
	if automatic:reason="The second flight tests repeat service. Enable automatic turnaround on this pad and keep the loading facilities powered until the refill completes."
	var control:="auto" if automatic or manifest.automatic else "load"
	_check(b,"refill","Ground service",correct,state,reason,"Review controls",{"icon":"repeat","target":control})
	for key in port.PARTS:
		var qty:int=manifest.stock.get(key,0)
		var needed:int=port.PARTS[key]
		var ready:int=stock.get(key,0)
		var shortfall:=maxi(0,needed-qty-ready)
		var source:="construction depots" if key=="tanker" else "cryogenic reservoirs"
		var detail:="Ground service draws from nearby powered "+source+"."
		if port.w.unlimited:detail="Unlimited materials are enabled. Service facilities still need power."
		elif shortfall:detail+=" Deliver %d more."%shortfall
		var item:={"item":key,"loaded":qty,"required":needed,"ready":ready}
		_check(b,"stock_"+key,port.w.item(key),qty>=needed,"%d / %d loaded"%[qty,needed],detail,"Find stock",item)
	if port.flights>=1 and not port.w.sandbox:
		var fault:String=port._crew_hold()
		var crew=port.w.career
		var service:="%d / 3 on station"%crew.crew
		if port.flights==2:service+="    ·    %d / 300 s"%mini(300,int(crew.stable))
		_check(b,"crew","Crew clearance",fault=="",service,fault if fault else "The specialist team is supplied and ready for launch.","Crew quarters",{"icon":"crew"})
	if port.in_flight():
		_check(b,"airborne","Approach occupied",false,"Flight in progress","Wait for the current flight to finish before committing another tanker.","",{"icon":"port"})

static func first_hold(b)->void:
	for i in b.rows.size():
		if not b.rows[i].details.get("go",true):
			b.choose(i)
			b._reveal()
			return

static func invoke(port,b,id:String)->void:
	var data:Dictionary=b.current().get("details",{})
	if id=="back":b.back()
	elif id.begins_with("service/"):
		if data.get("site",0) in port.w.works.sites:
			b.child("station",{"id":data.site})
			b.change_tab(-1)
		elif data.get("site",0)==0 and data.has("kind"):
			b.child("plan",{"design":data.kind,"n":1})
		else:b.rebuild()
	elif id=="refill":
		b.back()
		for i in b.rows.size():
			if b.rows[i].id==data.target:
				b.choose(i)
				b._reveal()
				break
