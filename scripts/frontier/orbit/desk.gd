extends RefCounted
## A timetable has one home pad. Switching rows, searching the catalogue or
## opening an order does not spend parts or begin a launch.
const S:=preload("res://scripts/frontier/orbit/services.gd")
const M:=S.M
const H:=M.Holds
const Rules:=preload("res://scripts/frontier/orbit/itinerary.gd")
const Nav:=preload("res://scripts/frontier/orbit/wayboard.gd")
const Programme:=preload("res://scripts/frontier/orbit/programme.gd")
const StationDesk:=preload("res://scripts/frontier/orbit/station_desk.gd")
const Card:=preload("res://scripts/frontier/orbit/flight_card.gd")
const MODES:=["Departures","Route","Cargo","Flight log"]
const BAY:="Build a launch pad, assembly hall, mission control, two reservoirs and a depot within 110 m. Power all six. Connect a belt to the blue inlet on the pad or deliver by hand."
const FLIGHT:="A carrier takes only the cargo already in the selected hold. Belts release only unreserved surplus while waiting. Only one ship can launch in a window."
const SEAT:="One seat with a 45 kg pack. Stow freight leaves personal finds in your pack. A suit and life support are provided. The station and lunar factories keep running during the crossing."
const BLUE:=Color("91d9df")
const NEW:=Color("ffac71")

static func _craft(b,r:Dictionary)->void:
	var w=b.w
	var hold:Dictionary=w.net.machines[r.pad].stock if r else {}
	var given:Dictionary=w.net.machines[r.stand].stock if r else {}
	var title:="Manufacture Oriole" if not hold.get(M.SHIP,0) else "Fit Oriole"
	var text:="Queue the ribs, then Oriole. Filter the spacecraft hall’s output belt to Oriole so the ribs stay in the machine. Fit the 1,320 kg hull from the pad before loading Cairn."
	if not r or not r.installed:
		b.row("install",title,"Ready in pad hold" if M.SHIP in hold else "Spacecraft hall",text,
			"Fit" if M.SHIP in hold else "Recipe","Hold" if r else "","01",NEW,{"part":M.SHIP})
	if not w.orbit.online():
		var launch:bool=not r.is_empty() and r.installed and M.CORE in given
		var hint:="Load at pad" if not r else "Load at Hold %03d"%r.stand
		if M.CORE in given:hint="Core stowed   /   995 kg"
		b.row("core","Launch Cairn" if launch else "Manufacture Cairn",hint,
			"Set the hall’s output filter to Cairn. Allow 995 kg for the core. Deployment costs 20 of each cryogen. Keep the tanks filling for later flights.",
			"Review" if launch else "Recipe","Hold" if r else "","02",NEW,{"part":M.CORE})

static func _title(o,r:Dictionary)->String:
	var s=o.routes
	if r.phase!="stand":return S.NAMES[S.PHASES.find(r.phase)]
	if r.mode=="off":return "Parked" if r.installed else "Pad available"
	return s.alerts.get(r.pad,"Awaiting clearance")

static func _summary(b,r:Dictionary)->void:
	var w=b.w
	var o=w.orbit
	var s=o.routes
	var surface:bool=o.where=="moon"
	var boarding:="Approach within 38 m of the pad. Stand clear of the engines." if surface else "Wait at the Dock %02d collar. Find it in Cabin routes."%(r.dock+1)
	var live:bool=s.active(r.pad)
	var away:bool=r.phase!="stand"
	var note:=_title(o,r)
	var id:int=r.pad
	var text:="Dock %02d   /   " % (r.dock+1)
	text+="Normal window every %ds."%int(s.clock_period()) if s.clock_period()>90. else "Relay restored. Window every 90s."
	text+="\n%d complete trips. %d windows missed. "%[r.returned,r.skipped]
	var blocked:String=w.port._block(id)
	if blocked!="":text+="\n"+blocked+". "+BAY
	if not r.installed:text+="\n"+BAY
	b.row("select","Lunar pad   %03d"%id,note,text,"Next pad" if w.port.manifests.size()>1 else "Inspect","Mark pad" if surface else "", "LIVE" if live else "",BLUE)
	if surface and o.online():
		b.row("downlink","Watch Cairn unfold","Core deployment   ·   12 s","Replay the moment your folded cabin separated from Oriole and came under pressure. You can return at any time.","Play")
	if live:
		var state:String=s.alerts.get(id,note)
		var cargo:Dictionary=M.solids(r.load)
		M.add(cargo,r.load.bulk)
		var detail:String="On board   /   "+(w.goods(cargo) if cargo else "Empty")
		if r.request:detail+="\nSeat reserved to "+("Cairn" if r.request=="up" else "the Moon")
		if s.alerts.get(id,"")!="":detail+="\n"+state
		detail+="\nAdvance until the next shuttle event or a safety interruption. You may stop early."
		b.row("wait_for","Stand by",state,detail,"Wait", "","%d"%M.count(r.load),NEW)
		if r.mode=="repeat" and r.phase=="stand":
			if not r.request:
				b.row("seat","Ride next departure","%.1f / 45 kg luggage"%o.fare(),SEAT+" Your seat can release a part load.\n"+boarding,"Review","Stow freight")
			else:b.row("cancel_seat","Release seat","Keep regular service","Cancel only your seat. The ship resumes waiting for its scheduled cargo.","Release")
		if not surface and r.phase=="berth" and not r.request:
			b.row("berth","Return now","Oriole at Dock %02d"%(r.dock+1),SEAT+" Board at the collar to leave on the current flight.","Board")
		if r.mode!="off" and not (away and r.request):
			b.row("stop","Stop after trip" if away else "Cancel departure","Repeating" if r.mode=="repeat" else "Single trip",
				"In transit, finish this trip and park. A stopped ship at the collar returns without taking more cargo. A launch on the ground is cancelled immediately.","Stop")
		if r.phase in ["climb","approach","berth"] and not r.request and not r.core and not r.recall:
			b.row("recall","Recall shuttle","Keep its cargo aboard","Turn around before unloading. Goods already unloaded stay at the station.","Recall")
	else:
		if surface:_craft(b,r)
		if r.installed and o.online():
			var destination:="Cairn" if surface else "the Moon"
			b.row("seat","Travel to "+destination,"%.1f / 45 kg luggage"%o.fare(),SEAT+"\n"+boarding,"Review","Stow freight","",BLUE)
			b.row("once","Send freight","One round trip",FLIGHT,"Review")
			b.row("repeat","Start regular service","Repeat at every window",FLIGHT+" Confirm a maximum wait and return cargo in Route.","Review","Route")
		if r.installed and surface:
			b.row("detach","Unberth Oriole","Free this pad for Harrier","Park the vehicle in the pad hold. Allow at least one slot and 1,320 kg.","Unberth")
	if surface:
		b.row("hold","Open hold   %03d"%r.stand,"%d / 32 slots"%H.used(w.net.items,w.net.machines[r.stand].stock),
			"Close by, open the freight terminal to transfer goods by hand. Set limits and belt outlets independently for this hold.","Open","Mark")
		if w.sandbox and w.unlimited and not live:b.row("sandbox","Supply flight kit","Unlimited sandbox","Stock the pad with missing components for Oriole and a new core. Refill both cryogens to 48 in powered tanks.","Stage kit")
	b.row("course","Route and manifest",Rules.timing(r.up),FLIGHT,"Route")
	var supplies:Dictionary=s.stocks(id)
	var need:=20 if not o.online() else 16
	var total:="%d oxygen   /   %d hydrogen"%[supplies.get(S.FUEL[0],0),supplies.get(S.FUEL[1],0)]
	b.row("tanks","Cryogenic stores",total,"Reserve up to %d units of each cryogen in powered tanks within 110 m. A light flight takes less. The entire return journey is paid for at liftoff."%need,"Oxygen" if surface else "","Hydrogen" if surface else "")
	if not surface:_home(b)
	elif o.online():
		b.row("station","Cairn   /   operations","Station link online","Review construction costs, trade and service conditions from the Moon.","Open")

static func _home(b)->void:
	b.row("station","Cairn   /   operations","Station controls","Check the hull and utilities, inventory and surface operations.","Open")
	b.row("surface_watch","Surface watch",b.w.orbit.surface.summary(),"Inspect lunar factories, towns, power and train services. Set alert thresholds.","Monitor")
	b.row("escape","Emergency capsule","Return to landing bench","A one-person capsule takes you to the Moon. All luggage stays in a personal locker aboard Cairn. No commercial cargo.","Review")

static func _log(b)->void:
	var history:Array=b.w.orbit.routes.logbook
	if not history:b.row("empty","No flights logged","Receipts appear on landing","Each signed receipt records the actual cargo flown on both legs. No cargo is moved by reading a receipt.","")
	for i in history.size():
		var q:Dictionary=history[i]
		var outward:Dictionary=q.up.duplicate()
		M.add(outward,q.bulk)
		var received:Dictionary=q.returned.duplicate()
		M.add(received,q.pumped)
		var title:="Core deployment" if q.core else "Recalled" if q.recall else "Shuttle"
		var msg:="Dock %02d   /   %d of each cryogen paid\n"%[q.dock+1,q.fuel]
		if q.box:msg+="Container %04d\n"%q.box
		msg+="Out   "+(b.w.goods(outward) if outward else "Empty")+"\nBack   "+(b.w.goods(received) if received else "Empty")
		if q.passenger:msg+="\nPassenger    "+("ascent" if q.passenger=="up" else "descent")
		b.row("receipt/"+str(q.id),"%03d    %s"%[q.id,title],"Pad %03d    ·    %.0f s"%[q.pad,q.finish-q.start],msg,"","","",BLUE,{"ticket":q})

static func _stock(b)->void:
	var o=b.w.orbit
	var rack:Dictionary=o.dry()
	var local:bool=o.where=="orbit" and o.room.safe()
	var status:="%d / %d slots    ·    %.0f / %d kg"%[H.used(b.w.net.items,rack),o.cells(),H.mass(b.w.net.items,rack),o.limit()]
	b.row("racks","Cairn stores",status,"Build with delivered cargo. Stow freight moves goods from your pack to these racks. Personal finds stay with you. From the Moon, request returns in Route.","Stow freight" if local else "")
	for list in [o.locker,rack,o.bulk]:
		var scope:="locker" if is_same(list,o.locker) else "bulk" if is_same(list,o.bulk) else "pickup"
		if scope=="locker" and not local:continue
		for k:String in list:
			var label:String={"locker":"Personal locker","bulk":"Reservoir","pickup":"Cargo rack"}[scope]
			var msg:="Carry the selected quantity in your pack." if local else "Select this part on a return order, then dispatch an Oriole."
			if scope=="bulk":msg="Use a return tank cell in Route. Raw fluids cannot travel in your backpack."
			var take:=local and scope!="bulk"
			b.row(scope+"/"+k,b.w.item(k),label,msg,"Collect" if take else "","",str(list[k]),BLUE,{"amount":take,"part":k})

static func _review(b,r:Dictionary,mode:String)->void:
	var o=b.w.orbit
	var join:bool=mode=="seat" and r.phase=="stand" and r.mode=="repeat" and not r.request
	if not r.installed or (o.routes.active(r.pad) and not join) or mode=="core" and o.online():
		b.row("cancel","Flight changed","Return to departures","The ship, its schedule or its destination has changed. Review the new flight.","Back")
		return
	var request:="up" if o.where=="moon" else "back"
	var intent:Dictionary=r.duplicate(true)
	intent.request=request if mode=="seat" else ""
	intent.core=mode=="core"
	var q:Dictionary=o.routes.quote(intent)
	var load:Dictionary=q.load
	var freight:Dictionary=M.solids(load)
	M.add(freight,load.bulk)
	var cabin:float=o.routes.cargo_capacity(intent)
	var kg:float=M.kg(b.w.net.items,load)+cabin
	var title:String={"core":"Deploy Cairn","seat":"Reserve one seat","once":"Send once","repeat":"Repeat service"}[mode]
	if join:title="Ride next departure"
	var when:String="Open now" if not o.routes.window() else "Window in %d s"%ceili(o.routes.window())
	var issues:String=q.issue if q.issue else when
	var text:="Maximum %d stacks   /   %.1f kg including fixtures and occupants\n"%[M.SLOTS,kg]
	if cabin and not intent.request:text+="Three residents booked   /   %.0f kg\n"%cabin
	text+="Forecast   "+(b.w.goods(freight) if freight else "No freight")
	if not intent.core:text+="\nReturn   "+Rules.timing(r.back)
	text+="\nOnly actual loads at liftoff are charged. "
	if q.issue:text+="Queue now and the ship waits for clearance."
	b.row("commit",title,issues,text,"Schedule","Back","%d / 32"%M.slots(b.w.net.items,load),BLUE if q.ready else NEW,{"intent":mode,"forecast":q,"launch_kg":kg})
	b.row("fuel","Propellant needed","%d of each liquid"%q.fuel,"Verify the powered oxygen and hydrogen reservoirs. Fuel includes the return leg. Cargo and seat mass affect the quote.","")
	if intent.request:b.row("stow","Personal pack","%.1f / 45 kg"%o.fare(),SEAT,"Stow freight")

const VoyageDesk:=preload("res://scripts/frontier/orbit/voyage_desk.gd")

static func populate(b)->void:
	var w=b.w
	var o=w.orbit
	var mode:String=b.context.get("mode","port")
	if mode=="voyage":
		VoyageDesk.populate(b)
		return
	if mode=="navigate":
		Nav.populate(b)
		return
	if mode=="programme":
		Programme.populate(b)
		return
	if mode=="resupply":
		StationDesk.Resupply.populate(b)
		return
	if mode=="surface_watch":
		o.surface.populate(b)
		return
	if StationDesk.handles(mode):
		if not b.subject():b.context.id=o.origin if o.origin else w.port._pad()
		StationDesk.populate(b)
		return
	var pad:int=b.context.get("id",0)
	if pad not in w.port.manifests:pad=w.port._pad()
	var r:Dictionary=o.routes.order(pad) if pad else {}
	if pad:b.context.id=pad
	if mode=="escape":
		b.heading("Return capsule","Cairn   /   Rescue",[],false)
		b.row("evacuate","Leave in the capsule","All luggage stays in orbit",
			"Leave your pack in a personal locker, then land beside the original pad. The core remains livable. To collect these items, return by shuttle.","Launch capsule","Back")
		return
	if mode=="stock":
		b.heading("Station stores","Cairn    /    Personal locker and racks",[])
		_stock(b)
		return
	if mode=="station":
		var g=o.station.life
		b.heading("Cairn orbital station","%d modules    /    %d residents"%[o.station.modules.size(),g.crew],[],false)
		var jobs:=Programme.list(o)
		var i:=jobs.find_custom(func(j):return not j.done)
		b.row("programme","Orbital programme","Commissioned" if i<0 else jobs[i].title,"Choose an engineering goal to inspect it. Your colony keeps working while you plan.","Review","","",b.OKAY if i<0 else b.TEXT,{"unit":1})
		if o.station.count("gantry") or w.sandbox or w.career.era>=8:
			b.row("voyage","Mars programme","Halcyon   /   %d of 5 sections"%o.voyage.sections,
				"Inspect the ship in its berth. Deliver components, check propellant and direct the departure from here or from the Moon.","Shipyard")
		b.row("construction","Extend the station","%d open sockets"%o.station.sockets().size(),
			"Begin with a pressure spine. Place modules with the crane from inside, or step outside on a tether. Parts come from the orbital racks.","Designs")
		b.row("utilities","Power and life support","%.1f kW   /   %d residents"%[g.load_kw,g.crew],
			"Inspect heat, charge, air and food. Switch modules or call a paid crew transfer.","Review")
		b.row("exchange","Orbital industry","%d jobs"%o.trade.jobs.size(),
			"Grow food, draw fibre, float glass and build precision components. Schedule return loads for your lunar machines.","Workshops")
		if o.where=="orbit":
			b.row("navigate","Cabin routes","Pressure deck   /   Visor","Pick a pressure module, a docking collar or the wheel. The visor will point through open hatches. Your lunar pin stays unchanged.","Destinations")
			b.row("survey","Inspect the station","Free-flying service camera","Orbit your working station. Select the wheel, yard or a dock for a close inspection. Your pilot stays inside.","View")
			b.row("airlock","Reel in tether" if o.room.eva else "Go outside","Exterior airlock   /   Core",
				"86 m safety line. Use Construction beside a free face. Interact to return at any time.","Return" if o.room.eva else "Begin EVA")
			b.row("suit","Suit manifold","%d%%   /   %ds of cabin air"%[w.pilot.oxygen_percent(),floori(g.water)],
				"Draw from the orbital air reserve. Keep at least one minute per resident aboard.","Fill tank")
			b.row("surface_watch","Surface watch",o.surface.summary(),"Check lunar operations and change alert thresholds.","Monitor")
			b.row("timer","Advance one watch","120 s   /   Live simulation","Wait in a pressure cabin. Stop early with Interact. Active alerts and crew faults interrupt the watch.","Advance")
		b.row("stock","Open the racks","Air, power and emergency boat online",
			"Move with your normal movement keys. Use jump and Precision to move vertically. The orange collar is your departure gate. The red cabinet contains a return capsule.","Stores")
		if o.where=="orbit":b.row("escape","Emergency capsule","One emergency seat","Your pack stays on the station.","Review")
		return
	if mode in ["up","back"] and r:
		Rules.filter_menu(b,r,mode=="up")
		return
	if mode in ["core","seat","once","repeat"] and r:
		b.heading("Check departure","Pad %03d    /    Dock %02d"%[r.pad,r.dock+1],[],false)
		_review(b,r,mode)
		return
	b.heading("Shuttle service",o.position_name()+"    /    Oriole",MODES,b.tab>1)
	if b.tab==3:_log(b)
	elif b.tab==2:_stock(b)
	elif not r:
		if o.away():_home(b)
		else:
			for kind:String in ["pad","assembly_hall","telemetry","tank","depot","shipworks"]:
				b.row("build/"+kind,w.works.cards[kind].name,"Build at your launch site",BAY,"Inspect")
			_craft(b,{})
	elif b.tab==1:Rules.show(b,r)
	else:_summary(b,r)

static func _hold(b,id:int,mark:bool)->void:
	var w=b.w
	if w.orbit.away() or id not in w.net.machines:return
	if mark:
		if id in w.works.sites:w.port.mark_site(b,id)
	elif not w.ops.within_reach(id):
		w.port.mark_site(b,id)
		b.tip("Move within 12 m of Hold %03d"%id)
	else:b.child("station",{"id":id})

static func invoke(b,id:String,aux:bool)->void:
	var w=b.w
	var o=w.orbit
	var s=o.routes
	var uid:int=b.subject()
	var r:Dictionary=s.fleet.get(uid,{})
	var mode:String=b.context.get("mode","port")
	if mode=="voyage":
		VoyageDesk.invoke(b,id,aux)
		return
	if mode=="navigate":
		Nav.invoke(b,id,aux)
		return
	if mode=="resupply":
		StationDesk.Resupply.invoke(b,id,aux)
		return
	if mode=="surface_watch":
		o.surface.invoke(b,id,aux)
		return
	if StationDesk.handles(mode):
		StationDesk.invoke(b,id,aux)
		return
	var key:=id.get_slice("/",1)
	var leaf:=id.get_slice("/",0)
	var err:=""
	match leaf:
		"downlink":
			var reason:String=o.broadcast.begin(o)
			if reason:b.tip(reason)
			return
		"cairn":
			if aux:b.child("orbit",{"id":uid})
			else:Programme.open(b,key)
			return
		"survey":
			err=o.room.survey.begin(o.room)
			if not err:b.close();return
		"airlock":
			err=o.room.airlock()
			if not err:b.close();return
		"suit":
			err=o.room.fill_tank()
		"timer":
			if o.where!="orbit" or not o.room.safe() or o.room.rim.active:err="Use a stationary pressure cabin"
			elif o.station.project:err="Finish assembly first"
			elif o.station.life.shortage():err=o.station.life.shortage()
			else:
				b.close()
				o._advance=120.
				return
		"voyage","escape","station","stock","programme","navigate","construction","utilities","exchange","surface_watch":
			b.child("orbit",{"mode":leaf,"id":uid})
			return
		"evacuate":
			if aux:b.back()
			elif mode=="escape":
				var result:String=o.evacuate()
				if result:b.tip(result)
			return
		"racks":
			if o.away():
				var note:String=o.room.stow()
				b.rebuild()
				b.tip(note)
			return
		"pickup","locker":
			b.tip(o.pickup(key,leaf=="locker",b.quantity()))
			b.rebuild()
			return
		"build":
			if not o.away():b.child("build",{"design":key})
			return
		"install","core":
			if o.away():return
			var material:String=M.SHIP if leaf=="install" else M.CORE
			if aux and r:
				_hold(b,uid if leaf=="install" else r.stand,false)
				return
			if not r or b.current().verb=="Recipe":
				b.child("catalog",{"output":material})
				return
			if leaf=="install":err=s.attach(r,true)
			else:
				b.child("orbit",{"mode":"core","id":uid})
				return
			b.rebuild()
			b.tip(err if err else "Oriole fitted")
			return
		"cancel":
			b.back()
			return
	if not r or uid not in w.port.manifests:
		b.tip("Select a lunar pad first")
		return
	match leaf:
		"select":
			if aux and not o.away():w.port.mark_site(b,uid)
			elif w.port.manifests.size()>1:
				var choices:Array=w.port.manifests.keys()
				b.context.id=choices[(choices.find(uid)+1)%choices.size()]
			elif not o.away():b.child("port",{"id":uid})
			else:b.change_tab(1)
		"once","repeat","seat":
			if aux and leaf=="repeat":b.change_tab(1)
			elif aux and leaf=="seat":
				var note:String=o.stow(uid)
				b.rebuild()
				b.tip(note)
			else:b.child("orbit",{"id":uid,"mode":leaf})
			return
		"commit":
			if aux:
				b.back()
				return
			if mode not in ["core","seat","once","repeat"] or b.current().details.get("intent")!=mode:return
			var board:="up" if o.where=="moon" else "back"
			if mode=="seat" and r.mode=="repeat":err=s.board_next(r,board)
			else:err=s.queue(r,"repeat" if mode=="repeat" else "once",mode=="core",board if mode=="seat" else "")
			if not err:
				b.back()
				b.tip("Departure scheduled   /   Stand by to advance")
				return
		"cancel_seat":err=s.board_next(r,"")
		"stow":err=o.stow(uid)
		"stop":err=s.queue(r,"off")
		"berth":err=o.berth(r)
		"recall":err=s.recall(r)
		"detach":err=s.attach(r,false)
		"sandbox":err=o.prime(r.pad)
		"course":b.change_tab(1-b.tab)
		"hold":
			_hold(b,r.stand,aux)
			return
		"wait_for":
			err=o.wait_for(uid)
			if not err:return
		"tanks":
			if not o.away():b.child("catalog",{"output":S.FUEL[1 if aux else 0]})
			return
		_:
			if b.tab==1 or mode in ["up","back"]:Rules.invoke(b,r,id,aux)
			return
	if b.visible:
		b.rebuild()
		if err:b.tip(err)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var mode:String=b.context.get("mode","port")
	if mode=="voyage":VoyageDesk.draw(b,r,e)
	elif mode=="navigate":Nav.draw(b,r,e)
	elif mode=="resupply":StationDesk.Resupply.draw(b,r,e)
	elif mode=="surface_watch":b.w.orbit.surface.draw(b,r,e)
	elif StationDesk.handles(mode) or mode in ["station","programme"]:StationDesk.draw(b,r,e)
	else:Card.draw(b,r,e)
