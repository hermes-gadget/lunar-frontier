extends RefCounted
## The life panel is the same instrument at a field valve and at home.
## A remote view can explain the current readings, never operate the valve.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Loads:=preload("res://scripts/frontier/ui/load_control.gd")
const COPPER:=Color("f6b17b")
const ICE:=Color("96d0e2")

# Orders and Life support share the last dispatch. Only opening the forecast
# samples future sunlight. An installed lead says nothing about current flow.
static func circuit(w:Node,id:int)->Dictionary:
	var m:Dictionary=w.net.machines.get(id,{})
	var bus:Dictionary=w.net.grid.networks.get(m.get("bus",0),{})
	var info:={"id":0,"source":false,"bank":false,"reason":"","label":"Reading grid","gap":"","reserve":"","note":"Waiting for the next power reading."}
	if not bus.has("request") or w.net.grid._revision!=w.net.revision:return info
	info.id=bus.id
	info.source=not bus.sources.is_empty() or not bus.cells.is_empty()
	info.bank=not bus.stores.is_empty()
	var charge:=0.
	var capacity:=0.
	for uid:int in bus.stores:
		var bank:Dictionary=w.net.machines[uid]
		if not bank.enabled or not bank.commissioned or bank.tripped or uid in w.net.grid.held:continue
		charge+=bank.charge
		capacity+=w.net.grid.STORAGE[bank.kind][0]
	var reserve:="No bank"
	if info.bank:
		if capacity==0.:reserve="Bank offline"
		elif bus.bank_in>0.:reserve="Charging"
		elif charge<=.00001:reserve="Bank empty"
		elif charge<.005:reserve="Bank low"
		else:reserve="Stored"
	info.reserve=reserve
	if capacity>0.:info.reserve+="   ·   %.2f / %.2f kWh"%[charge,capacity]
	var deficit:float=bus.request-bus.generation
	var tip:="Hearth tests generation alone for 60 s, then stored power for 60 s."
	if not info.source:
		info.reason="Storage only" if info.bank else "Isolated"
		tip="Connect the station and Hearth to a sunlit array and a reserve bank."
	elif deficit>.00001 or not bus.shed.is_empty():
		var supply:Dictionary=w.net.faults.supply(w.net,bus)
		info.reason=supply.reason
		match supply.reason:
			"Ridge shadow":
				tip="Check for steady sunlight or add an array on higher ground."
				for uid:int in bus.sources:
					var panel:Dictionary=w.net.machines[uid]
					if panel.kind in ["solar","tracking","iris"] and panel.enabled and not panel.tripped and panel.commissioned:
						info.panel=uid
						break
			"Installed power short":tip="%.2f kW peak. Reduce demand or add generation."%supply.peak
			"Cable limit or loss":tip="Check lead limits and losses on the forecast."
			_:tip="Check generation and demand on the forecast."
	elif not info.bank:tip="Connect a bank for the 60 s reserve test."
	var hold:String=w.net.grid.reserve_tests.get(id,{}).get("hold","")
	if hold!="":tip=hold+". Each bank delivers up to %.0f kW."%w.net.grid.STORAGE.battery[2]
	info.label="Grid %03d · %s"%[bus.id,info.reason if info.reason!="" else "Online"]
	if deficit>=.005:info.gap=" · −%.2f kW"%deficit
	info.note="Grid %.2f kW generated   /   %.2f kW requested\n%s\n%s"%[bus.generation,bus.request,info.reserve,tip]
	return info

static func proof_note(reading:Dictionary,grid:Dictionary)->String:
	# The test reports water, safety and reserve failures more precisely.
	if reading.stage==0 and grid.reason!="" and reading.note in ["Restore grid power to Hearth","Supply full load from live generation"]:
		return grid.label+grid.gap
	return reading.note

static func forecast(b,id:int,bus:int)->void:
	var net=b.w.net
	if not bus or net.machines.get(id,{}).get("bus",0)!=bus or net.grid._revision!=net.revision:
		b.tip("Grid changed   ·   Check the reading")
		return
	Loads.forecast(b,id,true)

static func hose_state(w:Node,line:Dictionary)->String:
	if not line.enabled:return "Hose disabled"
	if line.get("water_share",-1)==0:return "Valve closed"
	if line.head<0.:return "Too much rise"
	var pending:String=w.net.Life.water_note(w.net,line)
	if pending!="":return pending
	return "%.1f water / min"%line.rate if line.rate>0. else "Hose connected"

# Resolve the physical feed, not simply the closest station to the player.
# A home with several intakes may name the fault on a different branch.
static func feed(w:Node,id:int)->Dictionary:
	var source:bool=w.works.sites.get(id,{}).get("kind")=="oxy_station"
	var lines:Array=w.net._water_outlets(id) if source else w.net._receivers.get(id,[])
	var selected:Dictionary={}
	var note:String=w.net.life_reading(id).note
	for line:Dictionary in lines:
		if line.kind!="pipe" or line.filter not in ["","water"]:continue
		if w.works.sites.get(line.a,{}).get("kind")!="oxy_station" or w.works.sites.get(line.b,{}).get("kind")!="hearth":continue
		if selected.is_empty():selected=line
		if note in ["Power water supply · %03d"%line.a,"Open water valve · line %03d"%line.id]:
			selected=line
			break
		if line.enabled and line.get("water_share",-1)!=0 and line.head>=0. and w.net.machines[line.a].powered:
			selected=line
	if selected.is_empty():return {}
	return {"station":selected.a,"home":selected.b,"hose":selected.id}

static func bank_limit(reading:Dictionary)->bool:
	return reading.stage==2 and reading.note.begins_with("Add a bank ·")

static func remedy(w:Node,id:int,reading:Dictionary,grid:Dictionary,path:Dictionary)->Dictionary:
	var response:={"key":"","site":id,"verb":"Inspect","short":"Inspect","advice":""}
	if w.hab.seal_stage(id)<4 or (reading.proven and reading.get("online",false)):return response
	if bank_limit(reading):
		response.merge({"key":"bank","verb":"Plan another bank","short":"Plan bank",
			"advice":"%s. The test needs more output, even at full charge."%reading.note},true)
		return response
	if not path.is_empty():
		var hose:Dictionary=w.net.links[path.hose]
		var probe:Dictionary=w.net.machines[path.station]
		if not hose.enabled or hose.get("water_share",-1)==0 or hose.head<0.:
			var control:="valve" if hose.enabled and hose.head>=0. else "line"
			var fix:="Open the valve at the station." if control=="valve" else "Resume the line at the station." if not hose.enabled else "Reroute the hose below 12 m of rise."
			response.merge({"key":control,"site":path.station,"verb":"Inspect "+control,"short":"Valve" if control=="valve" else "Line",
				"advice":"Hose %03d. "%hose.id+fix},true)
			return response
		var station_fault:bool=reading.note=="Power water supply · %03d"%probe.id
		var breaker:bool=not probe.enabled or probe.tripped
		var shared_shade:bool=grid.get("panel",0) and grid.bank and probe.bus==grid.id
		if not breaker and shared_shade and (station_fault or reading.note in ["Supply full load from live generation","Restore grid power to Hearth"]):
			response.merge({"key":"shift","panel":grid.panel,"verb":"View power input","short":"Shift clock",
				"advice":"The grid is in shade. Check the shift clock for steady sunlight. Low air stops the wait."},true)
			return response
		if not probe.powered:
			var source:=circuit(w,path.station)
			if breaker or station_fault or (source.id and (not source.source or source.id!=grid.id)):
				var lead:="Station %03d service"%path.station if breaker else "Power station %03d"%path.station
				response.merge({"key":"station","site":path.station,"verb":lead,"short":"Service" if breaker else "Power %03d"%path.station,
					"advice":"Check the breaker at station %03d. The hose is connected."%path.station if breaker else "Hose %03d connected. Join station %03d to a supply. A power lead can start at either end."%[path.hose,path.station]},true)
				return response
	var shortage:bool=reading.note in ["Restore grid power to Hearth","Supply full load from live generation"]
	var paused:bool=reading.stage==2 and reading.note!="Testing reserve bank"
	if grid.id and (not w.net.machines[id].powered or shortage or paused):
		response.merge({"key":"power","verb":"View power input","short":"Power input","advice":reading.note+". Check the power input and the connected grid."},true)
	return response

static func focus_row(b,key:String)->void:
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			return

static func open_watch(b,panel:int)->void:
	if panel not in b.w.net.machines:
		b.tip("The array changed. Check power input.")
		return
	b.child("shift",{"array":panel})
	focus_row(b,"sunrise")

static func follow(b,action:Dictionary,path:Dictionary,from_order:=false)->void:
	var id:int=action.site
	if id not in b.w.works.sites:
		b.tip("Site changed. Check the connection.")
		return
	match action.key:
		"bank":
			b.child("plan",{"design":"battery","n":1})
			return
		"shift":
			if from_order:
				open_watch(b,action.panel)
				return
		"line":
			if not b.w.ops.within_reach(id):
				b.w.pilot.pin=b.w.works.site_pin(id)
				b.close()
				return
			b.child("station",{"id":id})
			b.change_tab(1-b.tab)
			focus_row(b,"line/"+str(path.hose))
			return
	if from_order or b.subject()!=id:b.child("life",{"id":id})
	focus_row(b,"valve/"+str(path.hose) if action.key=="valve" else "power")

static func can_wire(w:Node,id:int)->bool:
	return not w.actor.comfortable and not w.work.mast and not w.freight.riding \
		and w.net.has_port(id,"power",true) and w.net.port(id,"power",true).distance_to(w.camera.position)<26.

# An engineer beside the supplied end need not walk to the station
# twice. A valid preview starts a local cable, never a remote build.
static func lead_from_home(w:Node,station:int,path:Dictionary)->Dictionary:
	if not path or path.station!=station or w.work.tool!="" or not can_wire(w,path.home):return {}
	# feed() also returns blocked hoses so that the panel can diagnose them.
	var hose:Dictionary=w.net.links.get(path.hose,{})
	if hose.get("a",0)!=station or hose.get("b",0)!=path.home:return {}
	if path.home in w.net.held or not w.net.Life._open(hose):return {}
	var cabin:Dictionary=w.net.machines.get(path.home,{})
	if not cabin.get("commissioned",false) or not cabin.enabled or cabin.tripped:return {}
	if not valve_available(w,station):return {}
	var probe:Dictionary=w.net.machines[station]
	var grid:=circuit(w,path.home)
	if not grid.source or not w.works.power(path.home) or probe.bus==grid.id or circuit(w,station).source:return {}
	var span:={"a":path.home,"b":station,"kind":"power","tier":1,"filter":"","via":[]}
	if w.works.validate_wire(span)!="":return {}
	return {"site":path.home,"hose":path.hose,"cost":w.works.line_cost(span)}

static func power_link(b,id:int,wire:bool)->void:
	var w:Node=b.w
	if not wire:
		w.pilot.pin=w.works.site_pin(id)
		b.close()
		return
	if not can_wire(w,id) or circuit(w,id).source:
		b.tip("Power connection changed   ·   Review the station")
		return
	b.close()
	w.work.select("link","power")
	w.work.start=id

static func valve_available(w:Node,id:int)->bool:
	var m:Dictionary=w.net.machines.get(id,{})
	return m.get("kind")=="oxy_station" and m.commissioned and m.enabled and not m.tripped and id not in w.net.held

static func valve_action(w:Node,id:int)->String:
	if w.net.machines.get(id,{}).get("kind")!="oxy_station":return ""
	if w.survival.station==id:return "Disconnect"
	if not valve_available(w,id):return "Mark station"
	if not w.survival.at_valve(id):return "Mark valve"
	return "Tank full" if w.pilot.reserve>=w.pilot.capacity()-.01 else "Connect"

static func populate(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var site:Dictionary=w.works.sites.get(id,{})
	var station:bool=site.get("kind","")=="oxy_station"
	b.heading("Oxygen station" if station else "Life support","Field systems    /    %03d"%id,[],false)
	if id not in w.net.machines:return
	var r:Dictionary=w.net.life_reading(id)
	var grid:=circuit(w,id)
	var local:bool=w.ops.within_reach(id)
	var path:=feed(w,id)
	var fix:Dictionary={} if station else remedy(w,id,r,grid,path)
	if station:
		var text:="Shallow ice tapped. You can fill your suit by hand without grid power. Power the station to send water to Hearth through a hose."
		if r.online:text="Shallow ice tapped. Grid power speeds up the valve and melts one water unit every 30 seconds. Connect a hose to supply Hearth."
		if w.survival.station==id:text="Stay by the valve until the hose releases. Moving away disconnects it. Your tank keeps the oxygen already transferred."
		var verb:=valve_action(w,id)
		var state:="Filling" if verb=="Disconnect" else "Out of reach" if verb=="Mark valve" else "Tank"
		if not valve_available(w,id):
			state=w.survival.valve_approach(id)
			text="This valve cannot fill your suit. Check Equipment for another air supply."
		b.row("couple","Suit valve",state+"   ·   %d%% full"%w.pilot.oxygen_percent(),text,verb,"","",b.TEXT,{"site":id,"connected":w.survival.station})
		if verb=="Tank full" and b.rows and b.rows.back().id=="couple":b.rows.back().disabled=true
	else:
		var text:="Keep a sealed cabin with a working water line on generation for 60 s. Then run life support from a charged bank for 60 s. The test starts automatically."
		var status:String="Proven" if r.proven else "Awaiting utilities"
		var proof:=proof_note(r,grid)
		if w.hab.seal_stage(id)<4:
			status="Pressure test required"
			text="Go to the striped ramp. Fit the liner and regulator, then admit the cartridge and hold pressure. Cabin gas cannot fill the suit tank."
		elif r.proven:
			status="Working home" if w.survival.usable(id) else "Emergency berth"
			text="Visit a working, proven Hearth to set your preferred home. Your pack stays in a marked case at the incident site if you need recovery."
		elif r.stage==2:
			status="Generation passed"
			text="Keep your water feed powered. The bank must support the life-support load for 60 continuous seconds. Charge it from the grid or use an emergency cell at the bank."
			if r.note!="Testing reserve bank":
				status="Bank test paused"
				text=r.note+". The cabin and water feed need 60 seconds on reserve power. Each charged bank delivers up to %.0f kW."%w.net.grid.STORAGE.battery[2]
		elif r.stage==1:status="Generation under test"
		elif proof!=r.note:
			status="Awaiting generation" if grid.source else "Connect generation"
			text=grid.reserve+". Open Power input for the forecast. The first 60 s need generation alone." if grid.source else grid.note
		var designated:bool=w.survival.home==id and r.proven
		var at_home:bool=w.hab.zone_at(w.actor.position)==id
		var verb:="Designated home" if designated else "Set home" if at_home and w.survival.usable(id) else "Mark entrance"
		var auxiliary:=""
		if fix.key!="":
			verb=fix.verb
			auxiliary="Mark entrance"
			text=fix.advice
			if fix.key=="line" and not w.ops.within_reach(fix.site):verb="Mark station %03d"%fix.site
			if fix.key=="power" and (not grid.source or r.proven):text=grid.note
			elif fix.key=="power":text=proof+". Check the available power and losses on this grid."
		b.row("home","Respawn test",status,text,verb,auxiliary,"",b.OKAY if r.proven else b.WARN,{"designated":designated,"set":verb=="Set home","proof":proof,"fix":fix,"path":path})
		var rack:int=w.districts.migration_rack()
		if rack:
			var reason:="The first successful test ends protection everywhere. Supply this crew before the test finishes or their district will enter refuge."
			b.row("migration","Before the test ends",w.districts.name(rack)+"   ·   No kits",reason,"Supply rack","Plan kits","",b.WARN,{"rack":rack})
		var available:float=r.oxygen
		var tank:="%d%% full   ·   %s stored"%[w.pilot.oxygen_percent(),w.return_walk.duration(ceili(available))]
		var advice:="Enter the cabin to connect automatically. Electrolysis consumes water and power. The compressor draws extra power only while the tank fills. Stored time is measured at walking pace before scrubber upgrades."
		if r.dock_paused:
			tank="Refill paused   ·   %d%% full"%w.pilot.oxygen_percent()
			advice="Cabin power takes priority. Your suit will refill when %.2f kW is free at Hearth. Add a charged bank or wait for sunlight. For air now, use an ice station."%w.net.Life.COMPRESSOR
		b.row("gas","Suit dock",tank,advice,"Equipment","","",b.WARN if r.dock_paused else b.TEXT)
	var connection:="Power melts one unit of ice every 30 s. Connect the outlet to Hearth. No cargo needed." if station else "Connect the oxygen station outlet to this inlet. Powered ice melts every 30 s."
	var hose:Dictionary=w.net.links.get(path.get("hose",0),{})
	if hose.is_empty():
		var lines:Array=w.net._water_outlets(id) if station else w.net._receivers.get(id,[])
		for line:Dictionary in lines:
			if line.kind=="pipe" and line.filter in ["","water"]:
				hose=line
				break
	var price:="Each 24 m of hose costs one insulated harness. Keep the rise under 12 m. Watch the direction arrows."
	var inventory:="%.2f held   ·   %.1f / min"%[r.water,r.flow]
	if station and r.water==0. and r.flow==0.:inventory=r.melt
	if hose:
		connection="Hose %03d   ·   %s\nPower melts one unit of ice every 30 s."%[hose.id,hose_state(w,hose)]
	if path:
		var water_action:="View Hearth" if station else "Inspect station"
		var route:={"key":"endpoint","site":path.home if station else path.station}
		if not station and fix.key in ["station","valve","line","shift"]:
			route=fix
			water_action=fix.verb
			connection=fix.advice
		elif station and not r.online:
			route={"key":"power","site":id}
			water_action="View power input"
		if route.key=="line" and not w.ops.within_reach(route.site):water_action="Mark station %03d"%route.site
		b.row("water","Water supply",inventory,connection,water_action,"","",b.TEXT,{"fix":route,"path":path})
		b.row("extend","Additional hose","1 harness / 24 m",price,"Run hose","Craft harness")
	else:b.row("water","Water supply",inventory,connection+"\n\n"+price,"Run hose","Craft harness")
	var machine:Dictionary=w.net.machines[id]
	if not machine.enabled or machine.tripped:
		var issue:="Thermal trip" if machine.tripped else "Breaker open"
		var detail:="Wait for a safe restart below 45 °C. Keep the connection in place." if machine.tripped else "Open Service at this terminal and switch on the breaker."
		b.row("power","Power input",issue,detail,"Inspect breaker" if local else "Mark site","","",b.WARN,{"breaker":true,"local":local})
	elif not grid.id and path:
		b.row("power","Power input","Reading grid","The power network changed. Check the next reading before adding leads.","Recheck","","",b.TEXT,{"refresh":true})
	elif grid.source:
		if not station and bank_limit(r):
			var next_bank:="Grid %03d   ·   %s\nAdd a bank to this circuit. A single bank supplies up to %.0f kW."%[grid.id,grid.reserve,w.net.grid.STORAGE.battery[2]]
			b.row("power","Power input",r.note,next_bank,"Plan another bank","Forecast","",b.WARN,{"grid":grid.id,"bank":true})
		else:
			var panel:int=grid.get("panel",0)
			b.row("power","Power input",grid.label,grid.note,"Forecast","Shift clock" if panel else "","",b.TEXT,{"grid":grid.id,"panel":panel})
	elif station and path:
		var near:=can_wire(w,id)
		var label:=("Wire station %03d" if near else "Mark station %03d")%id
		b.row("power","Power input",grid.label,"The water hose is in place. Start a power lead at either end. Walk to the other terminal to connect.",label,"Craft wire","",b.WARN,{"source":true,"near":near})
		var start:=lead_from_home(w,id,path)
		if start:
			b.row("home_lead","From Hearth %03d"%start.site,w.goods(start.cost)+"   ·   Direct","Select the local terminal here. Walk to station %03d and connect there. Review the final route cost before paying."%id,"Start here","Craft wire","",b.TEXT,start)
	else:
		b.row("power","Power input",grid.label,grid.note,"Run cable","Craft wire")
	if grid.source:
		b.row("lead","Power leads","1 wire / 60 m","Run a lead to another terminal. Check the preview for the final cost.","Run cable","Craft wire")
	valves(b,id)
	if w.era()>=3 and not station:
		b.row("district","District watch",w.districts.note(id),b.DistrictPanel.RACK,"Open watch","","",b.WARN if w.districts.paused(id) else b.TEXT)
		b.row("cargo","Supply rack","%d / 12 kits"%w.net.machines[id].stock.get("life_kit",0),"Supply the intake with a belt or carry life-support kits to Hearth. Each kit covers 30 minutes for one resident.","Transfer" if local else "Mark entrance")
	b.row("service","Equipment service","Terminals and settings","Inspect this installation, manage its connections and review removal.","Inspect" if local else "Mark site")

static func valves(b,id:int)->void:
	var w:Node=b.w
	var branches:Array=w.net._water_outlets(id)
	for link in branches:
		var initial:int=link.get("water_share",-1)
		var percent:int=initial if initial>=0 else roundi(100./branches.size())
		var pending:String=w.net.Life.water_note(w.net,link)
		var note:="%.1f water / min   ·   %s"%[link.rate,pending if pending!="" else link.status]
		var single:=branches.size()==1
		var verb:="Close" if percent else "Open"
		var name:String=w.works.site_name(link.b) if link.b in w.works.sites else "Outlet"
		if w.works.sites.get(link.b,{}).get("kind")=="hearth":name=w.districts.name(link.b)
		b.row("valve/"+str(link.id),name+"   ·   %d%%"%percent,note,
			"Adjust this branch at the source. The other outlets share what remains. A low split can starve the cabin. Closing a valve leaves parcels already in the hose in transit.",
			verb if single else "Increase 10%", "" if single else "Reduce 10%","%03d"%link.id,b.TEXT,
			{"percent":percent,"initial":initial,"single":single,"out":link.b,"ids":branches.map(func(x):return x.id)})

static func valve(b,key:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var line:int=key.get_slice("/",1).to_int()
	var d:Dictionary=b.current().get("details",{})
	var live:Dictionary=w.net.links.get(line,{})
	if b.current().get("id")!=key or live.get("a",0)!=id or d.get("out")!=live.get("b") or live.get("water_share",-1)!=d.get("initial") or d.get("ids")!=w.net._water_outlets(id).map(func(x):return x.id):
		b.tip("Water network changed   ·   Check outlets")
		return
	if not w.ops.within_reach(id):
		b.tip("Stand at the outlet to turn this valve")
		return
	var changed:=clampi(d.percent+(-10 if aux else 10),0,100)
	if d.single:changed=0 if d.percent else 100
	if w.net.water_split(line,changed):b.tip("Valve %03d    /    %d%%"%[line,changed])
	else:b.tip("Check the water connection")

static func invoke(b,key:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if id not in w.works.sites or b.current().get("id")!=key:return
	if key.begins_with("valve/"):
		valve(b,key,aux)
		return
	match key:
		"home_lead":
			if aux:
				w.open_recipe("field_wire",true)
				return
			var anchor:=lead_from_home(w,id,feed(w,id))
			if not anchor or anchor!=b.current().details:
				b.tip("Power connection changed   ·   Review the station")
				return
			b.close()
			w.work.select("link","power")
			w.work.start=anchor.site
			return
		"migration":
			var rack:int=w.districts.migration_rack()
			if not rack or b.current().details.rack!=rack:
				b.rebuild()
				b.tip("Supply changed   ·   Review the watch")
			elif aux:b.child("plan",{"item":"life_kit","n":w.districts.members(rack).size()})
			else:
				b.child("district",{"id":rack})
				focus_row(b,"rack")
			return
		"district":
			b.child("district",{"id":id})
			return
		"water","power","lead","extend":
			var d:Dictionary=b.current().details
			if d.has("fix"):
				if feed(w,id)!=d.path:
					b.tip("Water connection changed   ·   Review")
					return
				if d.fix.key=="endpoint":b.child("life",{"id":d.fix.site})
				else:follow(b,d.fix,d.path)
				return
			if d.has("refresh"):
				b.rebuild()
				return
			if d.has("breaker"):
				if d.local and w.ops.within_reach(id):
					b.child("station",{"id":id})
					b.change_tab(2-b.tab)
					focus_row(b,"toggle")
				else:
					w.pilot.pin=w.works.site_pin(id)
					b.close()
				return
			if d.has("grid"):
				if d.get("bank",false) and not aux:b.child("plan",{"design":"battery","n":1})
				elif aux and d.get("panel",0):open_watch(b,d.panel)
				else:forecast(b,id,d.grid)
				return
			if d.get("source",false) and not aux:
				power_link(b,id,d.near)
				return
			if aux:
				w.open_recipe("field_cable" if key in ["water","extend"] else "field_wire",true)
			else:
				b.close()
				w.work.select("link","pipe" if key in ["water","extend"] else "power")
				if key in ["water","extend"]:w.work.filter="water"
			return
		"home":
			var detail:Dictionary=b.current().details
			if aux and detail.fix.key!="":
				w.pilot.pin=w.works.site_pin(id)
				b.close()
				return
			if detail.fix.key!="":
				if feed(w,id)!=detail.path:
					b.tip("Water connection changed   ·   Review")
					return
				follow(b,detail.fix,detail.path)
				return
			if detail.get("set",false):
				b.tip(w.survival.set_home(id))
				return
			if b.current().details.get("designated",false):
				b.tip("Already your designated home")
				return
		"couple":
			# connect_suit toggles. A stale Disconnect must never reconnect.
			var shown:Dictionary=b.current()
			var verb:=valve_action(w,id)
			if not verb or verb!=shown.verb or shown.details.site!=id or shown.details.connected!=w.survival.station:
				b.rebuild()
				b.tip("Valve changed   ·   Review the station")
				return
			match verb:
				"Mark valve":
					w.pilot.pin={"id":id,"name":"Oxygen station · valve","pos":w.net_view.valve_at(id),"return":true}
					b.close()
				"Mark station":
					w.pilot.pin=w.works.site_pin(id)
					b.close()
				"Connect","Disconnect":
					var msg:String=w.survival.connect_suit(id)
					if w.survival.station==id or msg=="Suit hose released":b.finish(msg)
					else:b.tip(msg)
				_:b.tip("Suit tank full")
			return
		"gas":
			b.child("inventory")
			b.change_tab(1-b.tab)
			return
		"cargo","service":
			if w.ops.within_reach(id):
				if key=="cargo":b.stores.supply_rack(b,id)
				else:b.child("station",{"id":id})
				return
	w.pilot.pin=w.works.site_pin(id)
	b.close()

# The service card and the order use the same endpoints and the same units.
# The grid requests power for more than just this cabin and its proof loads.
static func diagram(b,r:Rect2,path:Dictionary,dark:bool)->void:
	var w:Node=b.w
	var hose:Dictionary=w.net.links.get(path.hose,{})
	if hose.is_empty() or hose.a!=path.station or hose.b!=path.home:return
	var probe:Dictionary=w.net.machines[hose.a]
	var cabin:Dictionary=w.net.machines[hose.b]
	var ink:Color=D.LIGHT if dark else D.INK
	var warn:Color=COPPER if dark else D.RED
	var ok:=Color("90dfc2") if dark else Color("226757")
	var muted:Color=D.SILVER if dark else D.NOTE
	var width:=r.size.x/3.
	var top:=r.position.y
	var blocked:bool=not hose.enabled or hose.get("water_share",-1)==0 or hose.head<0.
	var state:="Off" if not hose.enabled else "Closed" if hose.get("water_share",-1)==0 else "Rise > 12 m" if hose.head<0. else "Linked"
	var tone:=warn if blocked else ok
	var compact:=r.size.y<145.
	var loads:=r.size.y>=170.
	var progress:=r.size.y>=253.
	var base:=r.end.y-15.-(41. if loads else 0.)-(48. if progress else 0.)
	var centre:=(top+base)*.5+7.
	var names:=["Station %03d"%hose.a,"Hose %03d"%hose.id,"Hearth %03d"%hose.b]
	if r.size.y<66.:
		D.fit(b,r.get_center(),"  →  ".join(names),23,r.size.x,ink,b.strong,.5)
		return
	for i in 3:
		var x:=r.position.x+width*(i+.5)
		D.fit(b,Vector2(x,top+12.),names[i],23,width-6.,ink,b.strong,.5)
		if i==1:
			if not compact:
				var a:=Vector2(x-width*.53,centre)
				var z:=Vector2(x+width*.52,centre)
				b.line(a,z,tone,4.)
				for side in [-1.,1.]:b.line(z,z+Vector2(-12.,side*9.),tone,4.)
				if blocked:b.draw_rect(Rect2(Vector2(x,centre)-Vector2(5.,12.),Vector2(10.,24.)),tone)
			D.fit(b,Vector2(x,base),state,21,width-4.,tone,b.strong,.5)
			continue
		var m:Dictionary=probe if i==0 else cabin
		if not compact:
			var art:=Rect2(x-width*.46,top+33.,width*.92,base-top-57.)
			b.WorkOrder.machine(b,"oxy_station" if i==0 else "hearth",art)
		var output:="%.2f kW"%m.kw if m.powered else "No power"
		if m.powered and i==2 and loads:output="Powered"
		if not m.enabled:output="Breaker open"
		elif m.tripped:output="Cooling"
		D.fit(b,Vector2(x,base),output,23,width-4.,ok if m.powered else warn,b.strong,.5)
	if loads:
		var test:Dictionary=w.net.grid.reserve_tests.get(cabin.id,{})
		var required:=0.
		for uid:int in test.get("loads",[cabin.id,probe.id]):
			required+=w.net.machines.get(uid,{}).get("kw",0.)
		var bus_id:int=probe.bus if b.page=="life" and b.subject()==probe.id else cabin.bus
		var bus:Dictionary=w.net.grid.networks.get(bus_id,{})
		var grid_load:="%03d   %.2f kW"%[bus_id,bus.request] if bus.has("request") and w.net.grid._revision==w.net.revision else "—"
		var readings:=["Cabin %.2f kW"%cabin.kw,"Load %.2f kW"%required,"Grid "+grid_load]
		D.rule(b,Vector2(r.position.x,base+20.),r.size.x,D.STEEL if dark else D.RULE)
		for i in 3:
			D.fit(b,Vector2(r.position.x+width*(i+.5),base+43.),readings[i],20,width-4.,muted,b.strong,.5,16)
	if progress:
		var elapsed:float=w.net.life_reading(cabin.id).seconds
		for i in 2:
			var seconds:=clampf(elapsed-60.*i,0.,60.)
			var p:=Vector2(r.position.x+(width*1.5+8.)*i,r.end.y-24.)
			var span:=width*1.5-12.
			D.fit(b,p,("Generation" if not i else "Reserve")+"    %d / 60 s"%floori(seconds),20,span,ink,b.strong)
			F.band(b,Rect2(p+Vector2.DOWN*17.,Vector2(span,6.)),seconds/60.,ok,12)

# The valve delivers walking seconds at a fixed rate. The time to finish
# depends on the fitted tank, what is left and whether grid power holds.
static func valve_note(w:Node,id:int,powered:bool)->String:
	var m:Dictionary=w.net.machines[id]
	if not m.commissioned:return "Wait for the station to finish commissioning"
	if m.tripped or not m.enabled or id in w.net.held:return "Station paused   ·   Check Equipment service"
	var missing:float=w.pilot.capacity()-w.pilot.reserve
	if missing<=.01:return "Suit tank full"
	if w.survival.station!=id and not w.survival.at_valve(id):return "Mark the valve and move within reach"
	var seconds:=ceili(missing/(w.net.Life.BOOST if powered else w.net.Life.HAND))
	if w.survival.station==id:return "Stay at the valve   ·   %d s to full"%seconds
	return "Connect   ·   %d s to full %s"%[seconds,"on grid power" if powered else "by hand"]

static func box_supports_note(r:Rect2)->bool:
	return (r.size.y-220.)*.54>=266.

static func draw(b,r:Rect2,e:Dictionary)->void:
	var id:int=b.subject()
	var w:Node=b.w
	var data:Dictionary=w.net.life_reading(id)
	var field:bool=w.works.sites.get(id,{}).get("kind")=="oxy_station"
	var status:String=w.survival.home_status(id) if not field else "Powered valve" if data.online else "Hand generator"
	if field and not valve_available(w,id):status=w.survival.valve_approach(id)
	elif field and w.survival.station==id:status+="   ·   Filling suit"
	elif not field and box_supports_note(r):
		status="Respawn available" if w.survival.usable(id) else "Emergency berth" if data.proven else "Reserve test" if data.stage==2 else "Generation test" if data.stage==1 else "Respawn unavailable"
	D.heading(b,r,"Service    /    %03d"%id,e.name)
	F.actions(b,r,e)
	var work:=r.grow_individual(0,-126.,0,-94.)
	var box:=Rect2(work.position,Vector2(work.size.x,clampf(work.size.y*.54,210.,352.)))
	b.draw_rect(box,D.DARK)
	b.draw_rect(Rect2(box.position,Vector2(7.,box.size.y)),D.ORANGE)
	var path:=feed(w,id) if e.id in ["home","power","water"] else {}
	if path:
		diagram(b,box.grow_individual(-18.,-15.,-14.,-13.),path,true)
		var caption:=work.grow_individual(0,-box.size.y-22.,0,0)
		D.fit(b,caption.position+Vector2.DOWN*16.,e.note,26,caption.size.x,D.INK,b.strong)
		D.note(b,caption.grow_individual(0,-49.,0,0),e.description,24)
		return
	var margin:=box.grow(-24.)
	var x:=margin.position.x
	var y:=margin.position.y
	D.fit(b,Vector2(x,y+15.),status,31,margin.size.x,D.MINT if (data.online if field else w.survival.usable(id)) else COPPER,D.TITLE)
	D.rule(b,Vector2(x,y+46.),margin.size.x,D.STEEL)
	var col:=margin.size.x/3.
	var values:=[["WATER","%.2f"%data.water,clampf(data.water/2.,0.,1.),ICE],
		["DRAW","%.2f kW"%data.kw,clampf(data.kw/4.6,0.,1.),COPPER],
		["SUIT O₂",w.return_walk.duration(w.return_walk.walking_seconds(w)),w.pilot.oxygen_fraction(),D.MINT]]
	var labels:=minf(94.,margin.size.y*.39)
	for i in 3:
		var p:=Vector2(x+col*i,y+labels)
		var v:Array=values[i]
		D.fit(b,p,v[0],21,col-10.,D.SILVER,b.strong)
		D.fit(b,p+Vector2.DOWN*38.,v[1],35,col-9.,D.LIGHT,D.TITLE)
		F.band(b,Rect2(p+Vector2.DOWN*65.,Vector2(col-19.,12.)),v[2],v[3],16,true)
	if box.size.y>=266.:
		var note:String=data.note
		if field and e.id=="couple":
			note=valve_note(w,id,data.online)
		elif field:
			note=data.melt
			if data.online:
				if w.net._water_outlets(id).is_empty():note+="   ·   No hose"
				elif data.flow>0.:note+="   ·   %.1f / min out"%data.flow
				else:
					for branch in w.net._water_outlets(id):
						var pending:String=w.net.Life.water_note(w.net,branch)
						if pending.begins_with("Water arriving"):
							note=pending
							break
		elif w.hab.seal_stage(id)<4:note="Commission the airlock at the ramp"
		elif data.proven and w.survival.usable(id):note="Cabin reserve   ·   "+w.return_walk.duration(ceili(data.oxygen))
		elif data.stage in [1,2] and data.note.begins_with("Testing"):note="Automatic test in progress"
		elif data.stage==0 and not b.rows.is_empty():note=b.rows[0].details.get("proof",note)
		D.fit(b,Vector2(x,margin.end.y-15.),note,25,margin.size.x,D.LIGHT,b.strong)
	if not field and box.size.y>=312.:
		var t:float=data.seconds
		for i in 2:
			var p:=Vector2(x+i*margin.size.x*.5,margin.end.y-72.)
			var progress:=clampf(t-i*60.,0.,60.)
			D.fit(b,p,("Generation" if i==0 else "Reserve bank")+"    %d / 60 s"%floori(progress),20,margin.size.x*.5-22.,D.LIGHT,b.strong)
			F.band(b,Rect2(p+Vector2.DOWN*19.,Vector2(margin.size.x*.5-18.,6.)),progress/60.,D.MINT,12,true)
	var text:=work.grow_individual(0,-box.size.y-22.,0,0)
	D.fit(b,text.position+Vector2.DOWN*16.,e.note,26,text.size.x,D.INK,b.strong)
	D.note(b,text.grow_individual(0,-49.,0,0),e.description,24)
