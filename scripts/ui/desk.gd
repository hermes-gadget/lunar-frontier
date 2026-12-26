class_name FieldDesk
extends "res://scripts/ui/instrument.gd"
## The expedition log lives on the suit. It can inspect stations in relay
## range. Deliveries still have to be carried to the order terminal.
const Bill:=preload("res://scripts/sim/bill.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
const ORDER:=0
const SITES:=1
const STORES:=2
const SUPPLY:=3
const SHIFT:=4
const PARTIES:=["Field pack","Kestrel S6","All stores"]
const FILTERS:=["All units","Power","Industry","Habitation","Freight","Off line"]
var where:=0
var filter:=0
var grid_index:=0
var chosen_bus:Dictionary={}
var showing:Dictionary={}
var transferring:=false
var confirm:=""
var expires:=0.
var return_terminal:=false
var _goals: Array=[]
var _guidance: Dictionary={}
var _local_order: Dictionary={}


func open(at:=ORDER) -> void:
	tabs=["Order","Installations","Inventory","Power","Shift clock"]
	heading="Field desk"
	transferring=false
	confirm=""
	return_terminal=game.panel==game.terminal
	begin(at)


func jump(index:int) -> void:
	if game.shift.remaining>0.: game.shift.stop("Returned to normal speed.")
	transferring=false
	confirm=""
	super.jump(index)


func shift(by:int) -> void:
	match tab:
		SITES: filter=posmod(filter+by,FILTERS.size())
		STORES:
			if transferring:
				count=posmod(count+by,PILE.size())
				effect()
				return
			where=posmod(where+by,PARTIES.size())
		SUPPLY:
			if yard.grid.nets.is_empty(): return
			grid_index=posmod(grid_index+by,yard.grid.nets.size())
		_:
			change_tab(by)
			return
	first=0
	clear_page()
	effect()
	refill()


func intercept(event:InputEvent) -> bool:
	# The default desk shortcut is also the general tab traversal key.
	# Keep Q/E and the shoulders for pages. Protect remapped menu controls.
	if event is InputEventKey and not event.shift_pressed and inputs.pressed(event,"log",true):
		var code:Key=event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		if code==KEY_TAB:
			if not event.echo:back()
			return true
	if close_shortcut(event,"log"):
		back()
		return true
	return false


func back() -> void:
	if transferring:
		transferring=false
		refill()
		return
	if game.shift.remaining>0.:
		game.shift.stop("Returned to normal speed.")
		return
	if confirm!="":
		confirm=""
		return
	if return_terminal and yard.units.has(game.terminal.unit_id):
		game.show_panel(game.terminal)
		game.terminal.show()
		game.terminal.refill()
		effect("back")
		return
	super.back()


func secondary() -> void:
	if tab==ORDER: game.open_recipe(0,orders.focused)
	elif tab==SITES: game.open_screen("build")
	elif tab==SUPPLY: jump(SHIFT)
	elif tab==STORES:
		if transferring or (where<2 and _tailgate()):
			transferring=not transferring
			first=0
			clear_page()
			refill()
			effect("select")
		else:game.open_recipe()
	elif tab==SHIFT: jump(SUPPLY)


func populate() -> void:
	kicker=game.sector().to_upper()+"     /     "+Archive.duration(yard.time)
	if clock>expires: confirm=""
	game.network.refresh(game.actor.position)
	grid_index=clampi(grid_index,0,maxi(0,yard.grid.nets.size()-1))
	chosen_bus=yard.grid.nets.values()[grid_index] if not yard.grid.nets.is_empty() else {}
	match tab:
		ORDER: _order()
		SITES: _sites()
		STORES: _stores()
		SUPPLY: _power()
		SHIFT: _shift()


func _order() -> void:
	action_word="Process index"
	var open_world:bool=yard.sandbox or orders.postflight
	var target:int=yard.condition.target
	if target and yard.units.has(target):
		var notice:=yard.condition.read(yard.units[target])
		if game.can_reach(target):
			entry("view:"+str(target),notice.title,"Check   ·   %d s"%notice.seconds,WARN,notice.detail)
		else:
			entry("locate:"+str(target),notice.title,"Mark on map",WARN,
				"Relay contact lost. Mark the site for a service visit or let the station recover automatically.")
	_goals=orders.requirements() if not open_world else []
	_guidance=orders.guidance(game.actor.position,game.chart.waypoint) if game.arrival.deployed() else game.arrival.guidance()
	if not game.arrival.deployed():
		entry("close","Return to the landing site","Shearwater",OKAY,"Use the hatch and crane, then unpack both field crates.")
	elif not open_world:
		var dest:=orders.station()
		_local_order=orders.present(dest,game.actor.position,game.pilot.rover.position)
		var ready:=0
		for k:String in orders.stage().goods:
			ready+=mini(_local_order.get(k,0),orders.pending(k))
		if dest and ready>0:
			entry("deliver","Deliver cargo","%d here"%ready,COPPER,
				"Submit requested material from the field pack or the nearby vehicle and stores.")
		entry("need","Plan outstanding cargo","Materials",OKAY,"Follow the complete production chain for all undelivered items.")
		for k:String in orders.stage().goods:
			var due:int=orders.stage().goods[k]
			var done:int=orders.delivered.get(k,0)
			var n:int=_local_order.get(k,0)
			entry("how:"+k,Catalog.noun(k),"%d / %d"%[done,due],OKAY if done>=due else (COPPER if n else TEXT),
				"%d near the order terminal. Choose to inspect the recipe and its ingredients."%n)
	if orders.postflight and not yard.sandbox:
		entry("commissions","Engineering commissions","%d / 3"%yard.commissions.count(),COPPER,
			"Take on optional projects for Inez, Sam and Noor. Choose which upgrades to keep in service.")
	if orders.focused and Line.RECIPES.has(orders.focused):
		var process: Dictionary=Line.RECIPES[orders.focused]
		entry("pin","Pinned process",Catalog.noun(process.output.keys()[0]),COPPER)
	if game.arrival.deployed():
		if game.provisions.enrolled:
			entry("crew","Life support",game.provisions.status(),OKAY if game.provisions.supplied else WARN,
				"Check the watch, food reserve, air and water. Use the supplies tab for local deliveries and depot control.")
		if yard.sandbox or yard.phase>=2:
			for u:Dictionary in yard.units.values():
				if u.kind not in ["depot","dispatch"]:continue
				if not game.can_reach(u.id):continue
				entry("work:"+str(u.id),"Work orders   /   "+game.fabricator.tag(u.id),
					yard.jobs.get(u.id,{}).get("status","Set up workshop"),COPPER,
					"Operate the machines on this depot’s conveyor. Supply incoming freight at the depot.")
				if u.kind=="dispatch" or yard.fleet.berths.has(u.id):
					var serial:int=yard.fleet.berths.get(u.id,0)
					entry("dispatch:"+str(u.id),"Road freight   /   "+game.fabricator.tag(u.id),
						"Tern %02d"%serial if serial else "Survey",OKAY,
						"Commission and manage a freight vehicle on a road you drove in Kestrel.")
		entry("wait","Advance time","24×",OKAY,"Review upcoming demand or wait until the next production target.")
		entry("build","Construction","Catalogue",TEXT)
	if yard.sandbox:
		entry("infinite","Unlimited materials","On" if yard.unlimited else "Off",OKAY,
			"Waive construction cost. All production and power requirements stay active.")


func _sites() -> void:
	action_word="Build"
	footer="Filter"
	help="Inspect nearby equipment or use a powered relay to reach a remote grid. A broken link can be restored from the near side."
	empty="No matching installations. Build a relay to inspect equipment on connected grids."
	for u:Dictionary in yard.units.values():
		var k:String=u.kind
		var power:bool=k in ["battery","solar","thermal","cell","pylon","fission","receiver","helios","iris"]
		if filter==1 and not power: continue
		if filter==2 and Line.recipe(u).is_empty(): continue
		if filter==3 and k not in Yard.HABITABLE: continue
		if filter==4 and k not in ["dispatch","depot","junction","overpass"]: continue
		if filter==5 and u.powered: continue
		var link:bool=game.can_reach(u.id)
		var text:String=Line.STATUS.get(u.duty,u.duty) if link else "No signal"
		var style:=OKAY if u.powered else WARN
		if link and yard.condition.target==u.id:
			var notice:=yard.condition.read(u)
			text="Service   ·   %d s"%notice.seconds
			style=WARN
		entry("view:"+str(u.id),game.fabricator.tag(u.id)+"     "+Catalog.noun(k),text,style if link else SUB)


func _tailgate() -> bool:
	return (game.pilot.unlocked and game.pilot.rover.speed_mps<=.5 and
		game.pilot.rover.position.distance_to(game.actor.position)<=Yard.TAILGATE_RADIUS)


func _stores() -> void:
	footer="Hold"
	action_word="Process index"
	help="Open a material to trace its inputs. Approach within 8 m of parked Kestrel to exchange cargo."
	empty="Nothing in this hold. Choose another inventory or inspect a station in person."
	showing.clear()
	if transferring:
		footer="Quantity"
		action_word="Inventory"
		help="Select a load to move it between the field pack and Kestrel. Left and right set the amount."
		empty="Both holds are empty."
		if not _tailgate():
			empty="Move to within 8 m of parked Kestrel to transfer cargo."
			return
		Line.add(showing,yard.pack)
		if yard.frames>0:showing.frame=yard.frames
		for item:String in showing:
			entry("load:"+item,"Load   ·   "+Catalog.noun(item),"%d in pack"%showing[item],COPPER)
		for item:String in yard.truck:
			entry("carry:"+item,"Take   ·   "+Catalog.noun(item),"%d in rover"%yard.truck[item],OKAY)
		return
	if where<2 and _tailgate():
		action_word="Transfer cargo"
		help="Open an item to see its recipe or use Transfer cargo to load and unload Kestrel."
	if where==0:
		Line.add(showing,yard.pack)
		if yard.frames>0: showing.frame=yard.frames
	elif where==1:
		Line.add(showing,yard.truck)
	else:
		for u:Dictionary in yard.units.values(): Line.add(showing,u.stock)
		for box:Dictionary in yard.caches.values(): Line.add(showing,box.stock)
	for k:String in showing:
		entry("how:"+k,Catalog.noun(k),"× %d    ·    %.0f kg"%[showing[k],Catalog.CARGO[k].kg*showing[k]],Catalog.CARGO[k].tone)


func _power() -> void:
	action_word="Shift clock"
	footer="Grid"
	help="Copper marks current demand. The forecast holds it steady and models terrain shadows, passes, storage and heat limits."
	empty="Build a power source to begin a forecast."
	if chosen_bus.is_empty(): return
	var aim:=yard.alignment(chosen_bus)
	var suggest:bool=aim.gain>=Grid.ALIGN_THRESHOLD
	if suggest and chosen_bus.absent>.04:
		var scale:="one array" if aim.count==1 else "%d arrays"%aim.count
		help="Open %s and choose Face the Sun. Estimated grid gain %.1f kW from %s."%[game.fabricator.tag(aim.id),aim.gain,scale]
	for id:int in chosen_bus.members:
		var u:Dictionary=yard.units[id]
		var text:=("%+.2f kW"%u.flow) if u.powered else str(Line.STATUS.get(u.duty,u.duty))
		var caption:String=game.fabricator.tag(id)+"     "+Catalog.noun(u.kind)
		if suggest and id==aim.id:
			entry("power:"+str(id),game.fabricator.tag(id)+"     Face the Sun",text,COPPER,
				"Estimated gain %.2f kW here, %.2f kW across the grid. Open the panel to turn this array."%[aim.panels[id].gain,aim.gain])
		else:
			entry("power:"+str(id),caption,text,OKAY if u.powered else WARN)


func _shift() -> void:
	action_word="Power"
	if game.shift.remaining>0.:
		entry("stop","Return to normal speed","Stop",COPPER,
			"Production, daylight and suit resources advance together. Back will resume normal time.")
		return
	help="Waits stop for a new power outage, a low suit reserve or a completed order. Resume normal time at any point."
	if not yard.sandbox and yard.phase==1 and yard.printed.get("frame",0)<12:
		var made:int=yard.printed.get("frame",0)
		if made<Orders.RESERVE:
			entry("until:3","Wait for Kestrel frames","%d / 3"%made,OKAY,
				"Collect the first 3 frames and deliver them at Hearth to unlock the rover. They count toward the 12 for First Light.")
		entry("until:12","Wait for First Light frames","%d / 12"%made,OKAY,
			"Wait until 12 frames have been pressed. You can deliver all 12 at once. Stops after five minutes or a power failure.")
	var panel:int=game.shift.sunrise_site()
	if panel:
		var bus:=yard.grid.bus_for(panel)
		var out:int=game.shift._essential_out().size()
		var detail:="Wait up to 15 min for %.1f kW of steady sunlight at the collectors. Stops on a new essential outage."%game.shift.solar_target(bus)
		if out:
			var lost:="One essential load is" if out==1 else "%d essential loads are"%out
			detail=lost+" offline. Wait through the current outage. A new outage or low suit reserves will interrupt."
		entry("sun","Wait for sunlight","Grid %02d"%bus.id,WARN if out else OKAY,detail)
	for n in [30,60,180,300,600]:
		entry("time:"+str(n),"Advance shift",("%d min"%(n/60)) if n>=60 else "30 s",TEXT)
	if game.pilot.unlocked:
		entry("auto_lamps","Automatic headlights","On" if game.pilot.automatic_lighting else "Off",TEXT,
			"Use terrain shade to operate Kestrel’s headlights. The headlight switch returns control to the driver.")
		entry("jacks","Right Kestrel","Recovery jacks",TEXT,"Stop the rover before raising it. The lifting system keeps the load secured.")
	entry("rescue","Confirm return" if confirm=="rescue" else "Recover to lander","Keep inventory",WARN,
		"Return the engineer to Shearwater with the field pack. The rover stays where it is.")


func activate(key:String) -> void:
	var op:=key.get_slice(":",0)
	var arg:=key.get_slice(":",1)
	var id:=arg.to_int()
	match op:
		"commissions": game.projects.open()
		"crew": game.household.open()
		"need": game.open_recipe(0,"",true)
		"pin": game.open_recipe(0,orders.focused)
		"how": game.open_recipe(0,Bill.source_for(arg))
		"load","carry":
			if not _tailgate():return
			var moved:=yard.tailgate(arg,game.actor.position,game.pilot.rover.position,op=="load",PILE[count])
			if moved<1:say(yard.last_error)
			else:
				effect("submit")
				tip(("Loaded  " if op=="load" else "Collected  ")+Catalog.freight(arg,moved))
		"deliver":
			if orders.deliver(orders.station(),game.actor.position,game.pilot.rover.position)>0:
				game.close_panel()
				game.report("Cargo accepted","The order manifest has been updated.")
			else: say(orders.last_error)
		"close": game.close_panel()
		"wait": jump(SHIFT)
		"build": game.open_screen("build")
		"infinite":
			if yard.sandbox:
				yard.unlimited=not yard.unlimited
				game.unlimited=yard.unlimited
				effect("select")
		"locate":
			if not yard.units.has(id):
				say("The machine has been dismantled.")
				return
			game.chart.set_marker(game.fabricator.tag(id),yard.units[id].position,id)
			game.close_panel()
		"view","power":
			if not game.can_reach(id): say("No signal. Approach the site or link both grids to survey relays.")
			else: game.terminal.open(id,2 if op=="power" else 0)
		"work": game.workshop.open(id)
		"dispatch": game.dispatch.open(id)
		"until": game.shift.start(300.,"frame",id)
		"sun":game.shift.wait_for_sun()
		"time": game.shift.start(id)
		"stop": game.shift.stop("Returned to normal speed.")
		"auto_lamps":
			game.pilot.automatic_lighting=not game.pilot.automatic_lighting
			effect("select")
		"jacks":
			if game.pilot.recover(): say("Kestrel upright. Cargo secured.")
			else: say("Unable to deploy jacks here. Check speed and clear space.")
		"rescue":
			if confirm!="rescue":
				confirm="rescue"
				expires=clock+4.
				say("Select again to return to Shearwater.")
				return
			game.recover("Field rescue")


func describe(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var h:=r.size.y
	match tab:
		ORDER:
			var label:String=orders.stage().name
			if yard.sandbox or orders.postflight: label="Surface operations"
			header(p,w,orders.title(),label)
			var caption:String=_guidance.get("note","Inspect the landing kit to begin.")
			var preface:String=_guidance.get("title","Set up your base")
			if yard.phase>1 and yard.phase<5 and not (yard.sandbox or orders.postflight):
				preface="Deliver at "+Catalog.noun(orders.stage().target)
				caption=orders.stage().goal
			clipped(p+Vector2(0,147),preface,24,w,COPPER,strong)
			paragraph(p+Vector2(0,188),caption,22,w-2.,TEXT)
			var y:=maxf(285.,187.+wrap_text(caption,22,w-2.).size()*29.+31.)
			for task:Array in _goals:
				var colour:=OKAY if task[1] else SUB
				pip(p+Vector2(7,y),6.,colour,task[1])
				clipped(p+Vector2(31,y),task[0],22,w-34,colour)
				y+=37.
			if not (yard.sandbox or orders.postflight):
				line(p+Vector2(0,h-98),p+Vector2(w,h-98),Color(BORDER,.6))
				copy(p+Vector2(0,h-74),"ON COMPLETION",18,OKAY,SMALL)
				paragraph(p+Vector2(0,h-43),orders.stage().reward,21,w,TEXT)
			else:
				strip(p+Vector2(0,348),w,"Installations",str(yard.units.size()))
				strip(p+Vector2(0,392),w,"Powered grids",str(yard.grid.nets.size()))
		SITES:
			header(p,w,"Survey network","Field installations")
			strip(p+Vector2(0,149),w,"Relays in contact",str(game.network.linked.size()),OKAY)
			strip(p+Vector2(0,191),w,"On line",str(game.network.reachable.size()))
			strip(p+Vector2(0,233),w,"Handset range","370 m")
			strip(p+Vector2(0,275),w,"Mast link","2.2 km")
			if selected<rows.size():
				var id:int=rows[selected].id.get_slice(":",1).to_int()
				var u:Dictionary=yard.units[id]
				var offset:Vector3=u.position-game.actor.position
				strip(p+Vector2(0,348),w,"Distance",distance_text(offset.length()))
				strip(p+Vector2(0,390),w,"Bearing","%03d°"%posmod(roundi(rad_to_deg(atan2(offset.x,-offset.z))),360))
				strip(p+Vector2(0,430),w,"Circuit","%02d"%u.bus,OKAY)
				if game.can_reach(id): strip(p+Vector2(0,470),w,"Stored loads",str(Line.count(u.stock)))
			options(r,FILTERS[filter])
		STORES:
			if transferring:
				header(p,w,"Transfer cargo","Kestrel S6")
				var y:=150.
				for hold:int in 2:
					var weight:=Line.mass(yard.pack if hold==0 else yard.truck)
					var cap:=Yard.PACK_LIMIT if hold==0 else Yard.TRUCK_LIMIT
					strip(p+Vector2(0,y),w,PARTIES[hold],"%.0f / %.0f kg"%[weight,cap])
					bar(p+Vector2(0,y+36.),w,weight/cap)
					y+=92.
				strip(p+Vector2(0,y),w,"Build frame kit",str(yard.frames),OKAY)
				options(r,"Quantity    /    "+quantity())
				return
			header(p,w,"Cargo manifest",PARTIES[where])
			var kg:float=Line.mass(yard.pack if where==0 else showing)
			if where<2:
				var limit:=Yard.PACK_LIMIT if where==0 else Yard.TRUCK_LIMIT
				strip(p+Vector2(0,155),w,"Freight","%.0f / %.0f kg"%[kg,limit])
				bar(p+Vector2(0,190),w,kg/limit)
				if where==0:
					strip(p+Vector2(0,242),w,"Build frame kit",str(yard.frames),OKAY)
					paragraph(p+Vector2(0,298),"The field kit records structural frame credits separately from your carried freight.",22,w)
				else:
					strip(p+Vector2(0,242),w,"Location",distance_text(game.pilot.rover.position.distance_to(game.actor.position)))
					strip(p+Vector2(0,284),w,"Battery","%.1f kWh"%game.pilot.charge,OKAY)
			else:
				strip(p+Vector2(0,153),w,"Total mass","%.0f kg"%kg)
				paragraph(p+Vector2(0,210),"Station bins and salvage on the surface. Excludes loads in transit, carried freight and material already in a machine cycle.",22,w)
			options(r,PARTIES[where])
		SUPPLY:
			header(p,w,"Power system","Grid %02d"%chosen_bus.id if not chosen_bus.is_empty() else "No circuit")
			if chosen_bus.is_empty(): return
			var b:=chosen_bus
			if b.fields.is_empty():strip(p+Vector2(0,143),w,"Solar","%.2f kW"%b.solar,OKAY)
			else:strip(p+Vector2(0,143),w,"Solar   /   Helios","%.2f   /   %.2f kW"%[b.solar,b.isotope],OKAY)
			strip(p+Vector2(0,175),w,"Fission   /   fuel cells","%.2f   /   %.2f kW"%[b.firm,b.backup],OKAY)
			strip(p+Vector2(0,207),w,"Meridian   /   Kestrel","%.2f   /   %+.2f kW"%[b.orbital,b.rover],OKAY)
			strip(p+Vector2(0,239),w,"Demand","%.2f kW"%b.request,COPPER)
			strip(p+Vector2(0,271),w,"Storage","%.2f / %.2f kWh"%[b.charge,b.capacity])
			strip(p+Vector2(0,303),w,"Unserved","%.2f kW"%b.absent,WARN if b.absent>.01 else PAPER)
			var extra:=0.
			if not b.dishes.is_empty():
				extra=32.
				strip(p+Vector2(0,335),w,"Iris    light  /  heat","%.2f   /   %.2f kW"%[b.dynamic,b.bridge],OKAY)
			graph(Rect2(p+Vector2(0,339+extra),Vector2(w,h-423-extra)),b)
			options(r,"Grid    %d / %d"%[grid_index+1,yard.grid.nets.size()])
		SHIFT:
			var speed:bool=game.shift.remaining>0.
			header(p,w,"24×   /   Shift advance" if speed else "Expedition time",Archive.duration(yard.time))
			var sun:=Grid.sun(yard.time)
			strip(p+Vector2(0,147),w,"Solar altitude","%.2f°"%rad_to_deg(asin(sun.y)))
			strip(p+Vector2(0,188),w,"Solar bearing","%03d°"%posmod(roundi(rad_to_deg(atan2(sun.x,-sun.z))),360))
			strip(p+Vector2(0,228),w,"Suit oxygen","%.0f%%"%(100.*game.oxygen))
			strip(p+Vector2(0,268),w,"Suit battery","%.0f%%"%(100.*game.energy))
			if speed:
				strip(p+Vector2(0,325),w,"Wait remaining","%d s at 24×"%ceili(game.shift.remaining/game.shift.SPEED),OKAY)
				bar(p+Vector2(0,357),w,1.-game.shift.remaining/game.shift.period)
				if game.shift.until_sun:
					var b:=yard.grid.bus_for(game.shift.until_sun)
					if not b.is_empty():
						var goal:float=game.shift.solar_target(b)
						var sunlight:float=game.shift.light_available(b)
						var tint:=WARN if sunlight<goal else OKAY
						strip(p+Vector2(0,400),w,"Light   /   target","%.1f / %.1f kW"%[sunlight,goal],tint)
						strip(p+Vector2(0,438),w,"Storage","%.2f kWh"%b.charge)
						strip(p+Vector2(0,476),w,"Loads on hold",str(b.shed.size()),WARN if b.shed.size()>0 else PAPER)
						var eta:float=game.shift.sun_eta-yard.time
						strip(p+Vector2(0,514),w,"Grid %02d"%b.id,game.shift.light_status(b),tint)
						if eta>0.:
							strip(p+Vector2(0,552),w,"Next light estimate","~%d s at 24×"%ceili(eta/game.shift.SPEED),TEXT)
				else:strip(p+Vector2(0,424),w,"Build frames pressed",str(yard.printed.get("frame",0)))
			else:
				var note:String=game.shift.unsafe()
				paragraph(p+Vector2(0,338),note if note!="" else "The low Sun closes a circuit around the site every 36 minutes of colony time. Check each grid forecast before waiting through a long shadow.",22,w,WARN if note!="" else TEXT)
