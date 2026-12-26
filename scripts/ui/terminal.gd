class_name InstallationConsole
extends "res://scripts/ui/instrument.gd"
## One live panel per operator. Transfers are always committed at the local
## endpoint by the simulation, including when opened from a survey mast.
const Meridian:=preload("res://scripts/sim/meridian.gd")
const RelayScope:=preload("res://scripts/structures/relay_scope.gd")
var _scope:RelayScope
const TAB_MAIN:=0
const TAB_STOCK:=1
const TAB_GRID:=2
const TAB_CONNECTIONS:=3
const PRIORITY:=["Essential","High","Normal","Flexible"]
const Reel:=preload("res://scripts/sim/shore.gd")
const Feed:=preload("res://scripts/sim/feed.gd")
const LIMIT_STEPS:=[1,6,12,24]
var intake_open:=false
var _limit_step:=0
var unit_id:=0
var unit: Dictionary={}
var info: Dictionary={}
var cache:=false
var truck:=false
var remote:=false
var confirm:=""
var _until:=0.
var _last_choice:=""
var _last_slot:=-1
var _guard_until:=0.
var pick_filter:=0


func _process(dt:float) -> void:
	super._process(dt)
	if visible and tab==TAB_MAIN and not cache and unit.get("kind","")=="receiver" and unit.get("link",0)==Meridian.LINK:
		if not _scope:
			_scope=RelayScope.new()
			add_child(_scope)
			_scope.initialise()
		_scope.track(unit.position,yard.time+yard._accum)
	elif _scope and _scope.visible_link:_scope.standby()


func open(id: int, at:=0) -> void:
	intake_open=false
	unit_id=id
	unit=yard.units.get(id,yard.caches.get(id,{}))
	if unit.is_empty(): return
	cache=yard.caches.has(id)
	info={"name":"Returned stock","code":"HOLD","capacity":0} if cache else Catalog.CARDS[unit.kind]
	tabs=["Salvage","Cargo"] if cache else ["Station","Cargo","Power","Links"]
	truck=false
	confirm=""
	pick_filter=0
	_guard_until=0.
	heading=info.name
	begin(TAB_STOCK if cache else at)


func choose(i:int) -> void:
	if i!=selected:_guard_until=0.
	if (intake_open or confirm=="depart") and i!=selected:confirm=""
	super.choose(i)


func jump(index: int) -> void:
	intake_open=false
	_guard_until=0.
	if game.shift.until_pass:game.shift.stop("Returned to normal speed.")
	if cache: return
	confirm=""
	pick_filter=0
	super.jump(index)


func populate() -> void:
	if not yard.units.has(unit_id) and not yard.caches.has(unit_id):
		back()
		return
	var d: float=game.actor.position.distance_to(Catalog.panel(unit))
	remote=d>10. and game.camp.cabin!=unit_id
	kicker="%s   /   %02d     ·     %s"%[info.code,unit_id,("REMOTE PANEL   " if remote else "PANEL   ")+distance_text(d)]
	if clock>_until: confirm=""
	if intake_open:
		_intake()
		return
	if pick_filter:
		_filters()
		return
	match tab:
		TAB_MAIN: _operations()
		TAB_STOCK: _cargo()
		TAB_GRID: _power()
		TAB_CONNECTIONS: _links()


func change_tab(by: int) -> void:
	_guard_until=0.
	if cache: return
	pick_filter=0
	confirm=""
	super.change_tab(by)


func shift(by: int) -> void:
	if intake_open:
		_adjust_limit(by)
	elif tab==TAB_STOCK:
		count=posmod(count+by,PILE.size())
		effect()
	else: change_tab(by)


func secondary() -> void:
	_guard_until=0.
	if intake_open:
		_adjust_limit(0)
	elif tab==TAB_STOCK:
		truck=not truck
		clear_page()
		refill()
		effect("select")
	elif tab==TAB_MAIN and not cache:
		jump(TAB_STOCK)
	elif tab==TAB_CONNECTIONS:
		if selected<rows.size():
			var key: String=rows[selected].id
			var id:=key.get_slice(":",1).to_int()
			if yard.leads.has(id) or yard.lines.has(id): _remove(id)
			else: say("Select a connected lead or conveyor first.")


func back() -> void:
	if game.shift.until_pass:
		game.shift.stop("Returned to normal speed.")
		return
	if pick_filter:
		pick_filter=0
		clear_page()
		refill()
		return
	if confirm!="":
		confirm=""
		return
	if intake_open:
		jump(TAB_MAIN)
		for i in rows.size():
			if rows[i].id=="intake":choose(i)
		return
	super.back()


func _operations() -> void:
	if cache: return
	var k: String=unit.kind
	var rule:=Line.recipe(unit)
	help=info.note
	action_word="Cargo"
	if yard.condition.target==unit_id:
		var notice:=yard.condition.read(unit)
		if notice.get("can_service",false):
			var onsite:bool=not remote and not game.pilot.driving
			if onsite:
				entry("maintain",notice.action,"Service here",WARN,"Perform the check by hand. The machine will keep any material already loaded.")
			elif notice.status!="test" and (notice.status!="hold" or notice.seconds>Yard.Condition.REMOTE):
				entry("maintain","Run service cycle","15 s",WARN,"Use the remote test. The tool parks briefly and retains its current batch.")
	if k in ["launch","gallery"] and not (yard.sandbox or orders.postflight):
		_launch_actions()
	if orders.target(unit_id):
		var amount:=0
		var local:=orders.present(unit_id,game.actor.position,game.pilot.rover.position)
		var need:=0
		for item in orders.stage().goods:
			amount+=mini(local.get(item,0),orders.pending(item))
			need+=orders.pending(item)
		if need>0:
			var note:="Submit the requested goods in your pack and nearby rover or depot. View the complete order at the field desk."
			if yard.phase==1:
				note="Send up to %s to Hearth now. Deliver 3 to release Kestrel and 12 in total to complete First Light."%Catalog.counted(amount,"frame") if amount else \
					"Bring newly pressed frames here. The first 3 release Kestrel. First Light needs 12 frames in total."
			if not amount:
				var pickup:=orders.pickup_hint(unit_id,"",game.pilot.rover.position)
				if not pickup.is_empty():note=pickup
			entry("deliver","Deliver cargo","Ready nearby   %d / %d"%[amount,need],COPPER if amount else SUB,note)
		entry("order","View order",orders.stage().name,OKAY)
	if game.provisions.crew_room(unit_id) and game.provisions.enrolled:
		entry("crew","Life support",game.provisions.status(),OKAY if game.provisions.supplied else WARN,
			"View staff assignments, store provisions, link a supply depot and manage the nursery power load.")
	if game.provisions.in_reach(unit_id) and game.provisions.enrolled:
		entry("supplier","Supply crew" if not game.provisions.stores.has(unit_id) else "Stop supplying crew",
			"Automatic" if game.provisions.stores.has(unit_id) else "Available",TEXT,
			"Top up the nearby quarters with water, oxygen and nutrient solution. Active workshop orders are protected.")
	if k in ["depot","dispatch"] and (yard.phase>=2 or yard.sandbox):
		var task:Dictionary=yard.jobs.get(unit_id,{})
		entry("work","Work orders",task.get("status","Set up workshop"),COPPER,
			"Connect a row of machines by conveyor. The depot sends out each input and brings finished material back.")
	if k=="dispatch" or yard.fleet.berths.has(unit_id):
		var serial:int=yard.fleet.berths.get(unit_id,0)
		entry("dispatch","Road freight","Tern %02d"%serial if serial else "Survey",OKAY,
			"Use Kestrel wheel tracks to set a route. Assign a Tern to shuttle up to nine pallets each way.")
	if k=="depot":
		var budget:=Feed.intake(yard,unit_id)
		if not budget.is_empty():
			entry("intake","Intake limits",Catalog.counted(budget.limits.reserve,"slot")+" reserved" if budget.free else "Imports on hold",OKAY if budget.free else WARN,
				"Keep space for Kestrel and workshop returns. Control how many pallets conveyors and Terns can send.")
	if unit.has("owner"):
		entry("work","View work order","Depot %02d"%unit.owner,COPPER,
			"Return to the depot to manage this machine. Its current inputs are reserved.")
	if not unit.has("owner") and not unit.stock.is_empty() and k not in ["junction","overpass"]:
		for item in unit.stock:
			if Line.delivers(unit,item) or k in Yard.HABITABLE:
				entry("take:"+item,"Collect "+Catalog.noun(item).to_lower(),str(unit.stock[item]),OKAY,
					"Take what fits in your field pack. Use Cargo for precise transfers or the rover.")
				break
	if not unit.has("owner") and not rule.is_empty() and k!="digger":
		entry("recipe","Choose process",process_name(rule),OKAY,"Change the output of this machine. Unfinished feed returns to its original bins.")
	if k=="electrolyser":_stack()
	if k=="mast":
		entry("mast","Survey from above","86 m radius",OKAY,"Use movement to pan, look to orbit and the wheel or Jump to change height.")
	if k=="solar":_alignment_row()
	if k in Grid.CELLS:
		entry("protect","Reserve bank","Fill first   /   use last" if unit.get("protected",false) else "Normal",OKAY,
			"Charge reserve banks before ordinary ones. They discharge last, or assist when faster loads need both. Banks with equal priority use installation order.")
	if k=="iris":
		entry("heat","Sunlight priority","Heat first" if unit.heat_first else "Power first",COPPER,
			"Power first sends up to 16 kW to the grid and saves unused heat. Heat first reserves up to 9.5 kW before charging batteries. Live loads still take priority.")
	if k=="pylon":_trunks()
	if k=="receiver":
		if game.shift.until_pass:
			entry("stop","Return to normal speed","Stop",COPPER,"Back also exits accelerated time.")
			return
		var pass_data:=Meridian.window(unit.position,yard.time)
		if unit.enabled and unit.link!=Meridian.LINK:
			entry("pass","Wait for link",("In %d s"%ceili(pass_data.until)) if not pass_data.open else "Searching",OKAY,
				"Allow ordinary production to go offline while waiting for power. Stops for essential loads, suit and crew warnings.")
		entry("beam","Request power", "Priority   ×2" if unit.priority_beam else "Equal share",COPPER,
			"All sites share one 28 kW transmitter. Give this receiver twice the share of a normal site, up to 16 kW.")
	if game.services.in_range(unit_id):_inverter()
	if info.get("rail",false):
		entry("rail","Start conveyor","From this socket",TEXT,"Send products from here to an intake. Orange points out, blue points in.")
	entry("wire","Add power lead","From this socket",TEXT,"Select another installation to connect both grids.")
	var state:String=Line.STATUS.get(unit.duty,"")
	if yard.condition.target==unit_id and yard.condition.read(unit).status=="test":state="Testing"
	entry("switch","Switch off" if unit.enabled else "Switch on",state,WARN if unit.enabled else OKAY)
	if k in Yard.HABITABLE:
		entry("service","Refill and repair suit","%.0f%% air"%(unit.pressure*100.),OKAY)
	if k in ["solar","battery","thermal","fission","dispatch","depot","overpass"] or not rule.is_empty():
		var price: String="Max" if unit.level>=3 else "%d frames"%(unit.level+1)
		if k=="fission": price="Fitted" if unit.get("loop",false) else "Cryocooler + panel"
		entry("boost","Upgrade installation" if k!="fission" else "Improve cooling",price,OKAY if yard.phase>=2 or yard.sandbox else SUB,
			"Upgrade speed and capacity in place. Faster tools draw more power while working." if k!="fission" else "Fit a separate cooling loop to raise sustained generation.")
	entry("reclaim","Dismantle" if confirm!="reclaim" else "Confirm dismantling","Full refund",WARN,
		"Recover the frames of this installation and its links. Stored cargo remains in cases at this position.")


static func process_name(rule: Dictionary) -> String:
	return rule.name if rule.name else Catalog.noun(rule.output.keys()[0])


func _cargo_lift(cold:bool) -> void:
	var quote:=orders.lift(unit_id,truck,cold)
	if not quote.available:return
	var label:="Load current order"
	if yard.phase==5:label="Load propellants" if cold else "Load flight hardware"
	var container:="Kestrel" if truck else "your pack"
	var split:bool=quote.count<quote.available
	var kg:=Line.mass(quote.load)
	var quantity:="%.0f kg"%kg if truck or not quote.load.has("frame") else Catalog.counted(quote.load.frame,"frame")
	var suggestion:="Load the remaining order here into %s. Leave spare stock in place."%container
	if split:
		quantity="%d / %d fit"%[quote.count,quote.available]
		suggestion="Load %.0f kg into %s. Deliver this batch, then return for the rest."%[kg,container]
	if yard.phase==5 and not cold:suggestion+=" Bring build frames separately."
	if not quote.count:
		quantity="No room"
		suggestion="Unload Kestrel first." if truck else "Unload your pack or switch to Kestrel for heavier cargo."
	entry("manifest:cold" if cold else "manifest",label,quantity,COPPER if quote.count else WARN,suggestion)


func _cargo() -> void:
	footer="Quantity"
	action_word="Use field pack" if truck else "Use Kestrel"
	help="Left and right set the quantity. Take removes stock from the station. Deposit sends it back."
	if unit.has("owner"):
		empty="Depot %02d has reserved these inputs. Use the depot to supply or collect materials."%unit.owner
		return
	if not cache and unit.kind=="overpass":
		empty="Pallets stay on the rack. Use a receiving depot to collect the load or clear the outgoing conveyor."
		return
	if not cache and unit.kind=="junction":
		empty="The turntable locks its load during transfer. Collect it at the next station."
		return
	if not cache and unit.kind in ["depot","dispatch"] and (not truck or game.pilot.unlocked):
		_cargo_lift(false)
		if yard.phase==5:_cargo_lift(true)
		if not yard.sandbox and orders.residents>=2 and Line.has_all(unit.stock,Yard.WATCH_PACK):
			entry("watch_pack","Load watch supplies" if truck else "Take watch supplies","%.0f kg"%Line.mass(Yard.WATCH_PACK),OKAY,
				"Collect two water pallets, oxygen and a nutrient kit. At any occupied room select Life support, then Supplies.")
		for kind:String in Catalog.CARDS:
			var card:Dictionary=Catalog.CARDS[kind]
			if not card.has("parts") or (not yard.sandbox and yard.phase<card.unlock):continue
			if not Line.has_all(unit.stock,card.parts):continue
			var verb:="Load" if truck else "Take"
			var target:=" Kestrel within 12 m of the site to build." if truck else " these parts to the build site."
			entry("pickkit:"+kind,verb+"   ·   "+card.code+" installation kit","%.0f kg"%Line.mass(card.parts),COPPER,
				card.name+". The kit takes all required hardware. Bring %s separately. "%Catalog.counted(card.cost,"frame")+("Park" if truck else "Carry")+target)
	var hold: Dictionary=(yard.truck if truck else yard.pack).duplicate()
	if not truck and yard.frames>0: hold.frame=yard.frames
	var crowded:=false
	if not cache:
		for item: String in hold:
			if hold[item]>0 and Line.accepts(unit,item):
				var room:=Line.room(unit,item)
				var shortfall:bool=room<mini(hold[item],PILE[count])
				crowded=crowded or shortfall
				var amount:String="%d of %d fit"%[room,hold[item]] if shortfall else "%d carried"%hold[item]
				var prompt:="Free storage or reduce the transfer quantity." if shortfall else ""
				if shortfall and unit.kind in ["depot","dispatch"] and unit.level<3 and (yard.phase>=2 or yard.sandbox):
					prompt="Free storage or expand the depot below. Excess cargo will stay on board."
				entry("put:"+item,"Deposit   ·   "+Catalog.noun(item),amount,WARN if shortfall else COPPER,prompt)
	if crowded and unit.kind in ["depot","dispatch"] and unit.level<3 and (yard.phase>=2 or yard.sandbox):
		entry("boost","Expand storage to %d"%[info.capacity*(unit.level+1)],"%d frames"%(unit.level+1),OKAY,
			"Expand the pallet racks at the depot. Existing cargo and workshop reservations stay in place.")
	var space:float=(Yard.TRUCK_LIMIT if truck else Yard.PACK_LIMIT)-Line.mass(yard.truck if truck else yard.pack)
	for item: String in unit.stock:
		var n:int=unit.stock[item]
		var kg:float=Catalog.CARGO[item].kg
		var can:int=n if item=="frame" and not truck else mini(n,floori(space/kg))
		var partial:bool=can<mini(n,PILE[count])
		var value:="%d in stock"%n
		var note:="%.0f kg per load. %.0f kg free."%[kg,space]
		if item=="frame" and not truck:note="Collect into your portable frame kit. Takes no freight space."
		if partial:
			value=("%d of %d fit"%[can,n]) if can else ("%.0f kg short"%(kg-space))
			note+=" Leave excess stock here or make room first."
		if not cache and unit.kind=="digger" and orders.next_order_loads(item)>0:
			note="%.0f kg per load. %.0f kg free. The next order estimate assumes empty stores and standard recipes."%[kg,space]
			if yard.phase==4:note+=" Includes both site kits."
		entry("take:"+item,"Take   ·   "+Catalog.noun(item),value,WARN if partial else OKAY,note)
	if rows.is_empty():
		empty="No stock to transfer. This station will list eligible items from your pack or the parked rover."
		if not cache and unit.kind=="digger":empty="Miner output empty. New loads will appear here as the cutter runs."
		if not cache and not Line.recipe(unit).is_empty() and not Line.recipe(unit).input.is_empty():
			empty+="\n\nCurrent intake needs "+quantities(Line.recipe(unit).input)+"."


func _inverter() -> void:
	var reel:Reel=yard.grid.service
	if not game.services.in_range(unit_id):
		if game.pilot.unlocked:
			entry("rover:1","Kestrel power lead","Park within 12 m",SUB,"Connect a parked rover to supply this grid or recharge from surplus.")
		return
	if reel.station!=0 and reel.station!=unit_id:
		entry("view:"+str(reel.station),"Kestrel connected","View "+game.fabricator.tag(reel.station),OKAY,
			"Retract the existing connection before moving the reel.")
		return
	# Replace the connected action in its own slot. Keeping both rows fixed
	# prevents a second activation at the same spot from reversing power.
	for mode in [Reel.SOURCE,Reel.SINK]:
		if reel.mode==mode:
			var direction:="To grid" if mode==Reel.SOURCE else "To rover"
			var status:="Supplying the grid. Drive away to disconnect." if mode==Reel.SOURCE else "Charging from surplus. Drive away to disconnect."
			if absf(reel.flow)<.005:
				if mode==Reel.SINK:
					status="Battery full." if snappedf(reel.charge,.01)>=Reel.CAPACITY else "Waiting for surplus after local loads and banks."
				else:
					status="Drive reserve protected." if reel.charge<=Reel.PROTECTED else "Waiting for grid demand."
			entry("rover:0","Retract Kestrel lead","%s   %.2f kW"%[direction,absf(reel.flow)],COPPER,
				"Kestrel holds %.2f kWh. %s"%[reel.charge,status])
		elif mode==Reel.SOURCE:
			entry("rover:1","Power from Kestrel","3.2 kW   /   %.1f kWh"%reel.charge,OKAY,
				"Use traction power to run equipment and fill reserve banks. Kestrel keeps six kWh for the drive home.")
		else:
			entry("rover:2","Charge Kestrel","%.1f / 44 kWh"%reel.charge,TEXT,
				"Take up to 7.2 kW of surplus generation after local loads and banks. Drive away to disconnect.")


func _alignment_row() -> void:
	var options:=yard.alignment(yard.grid.bus_for(unit_id))
	var panel:Dictionary=options.panels.get(unit_id,{})
	var value:="No gain"
	var note:="This bearing already collects the available sunlight. Keep clear while the array turns."
	if panel.is_empty():
		value="Standby"
		note="Enable the array and wait for it to unfold to check the new bearing."
	elif panel.note!="":
		value="Obstructed"
		note=panel.note+"  Turning now would not improve output."
	elif absf(panel.gain)>.01:
		value="%+.2f kW net"%panel.gain
		note="Estimated change after cable losses. Each turn takes the array offline for 1.5 seconds."
	entry("align","Face the Sun",value,OKAY if panel.get("gain",0.)>.01 else SUB,note)


func _stack() -> void:
	entry("surplus","Reaction power","Surplus only" if unit.get("surplus",false) else "Full rate",COPPER,
		"Surplus only uses spare power after charging, from 10% of rated output. Controls and conveyors still draw power. Full rate can use reserves.")


func _power() -> void:
	if cache: return
	var bus:=yard.grid.bus_for(unit_id)
	help="Essential loads run first. Breakers can isolate a branch without removing its cable. Forecast uses the current demand."
	var k: String=unit.kind
	entry("switch","Disconnect installation" if unit.enabled else "Enable installation","%+.2f kW"%unit.flow,OKAY if unit.powered else WARN)
	if k=="solar":_alignment_row()
	if k not in ["battery","solar","thermal","fission","cell","receiver","helios","iris"]:
		entry("priority","Change priority",PRIORITY[unit.priority],OKAY)
	if k=="electrolyser":_stack()
	entry("wire","Add power lead","185 m  /  1.4 km",TEXT)
	_inverter()
	for edge_id: int in yard.adjacent(unit_id,yard.leads):
		var edge: Dictionary=yard.leads[edge_id]
		var peer: int=edge.a if edge.a!=unit_id else edge.b
		var live:=yard.grid.conducts(edge)
		var state:="Closed" if live else ("Isolated" if edge.closed else "Open")
		entry("toggle:"+str(edge_id),"Breaker   ·   "+game.fabricator.tag(peer),state,OKAY if live else WARN,
			"Both pylons must be deployed and switched on. Opening this breaker separates the grids." if edge.mode=="trunk" else "")
	if k!="solar" and bus.absent>.04 and not bus.arrays.is_empty():
		var aim:=yard.alignment(bus)
		if aim.gain>=Grid.ALIGN_THRESHOLD:
			entry("view:"+str(aim.id),"Check "+game.fabricator.tag(aim.id),"+%.1f kW est."%aim.gain,COPPER,
				"Use Face the Sun on each suggested array. The estimated gain is for the whole grid.")
	for id: int in bus.shed:
		if id!=unit_id: entry("view:"+str(id),"Load shed   ·   "+game.fabricator.tag(id),"%.2f kW"%yard.units[id].draw,WARN)


func _trunks() -> void:
	for other:Dictionary in yard.units.values():
		if other.kind!="pylon" or unit_id==other.id:continue
		if yard.link_check(unit_id,other.id)!="":continue
		var m:float=unit.position.distance_to(other.position)
		entry("trunk:"+str(other.id),"Lay trunk to "+game.fabricator.tag(other.id),distance_text(m),OKAY,
			"Use the power reel to join two pylons. Estimated extra loss %.1f%%. Open either switch to isolate the line."%(m*.0028))


func _links() -> void:
	if cache: return
	help="Switch a line or choose its filter. Disconnecting a conveyor returns its frame. Freight stays at the last known pallet position."
	action_word="Remove link"
	if info.get("rail",false): entry("rail","Start conveyor","OUT",COPPER)
	entry("wire","Add power lead","DC",OKAY)
	if unit.kind=="pylon":_trunks()
	for id: int in yard.adjacent(unit_id,yard.lines):
		var edge: Dictionary=yard.lines[id]
		var out: bool=edge.a==unit_id
		var direction: String="To " if out else "From "
		var tag: String=game.fabricator.tag(edge.b if out else edge.a)
		var action:="Confirm removal" if confirm=="edge:"+str(id) else direction+tag
		var note:="Toggle this conveyor. It carries %s over %.1f m."%[Catalog.counted(edge.cars.size(),"pallet"),edge.path.length]
		if edge.duty in ["target","reserve","full"] and Feed.holding(yard,id)!="":
			note=Feed.holding(yard,id)+". Check Intake limits at the receiving depot."
		entry("toggle:"+str(id),action,"%s   ·   %d sent"%[Line.STATUS.get(edge.duty,edge.duty),edge.delivered],OKAY if edge.running else WARN,note)
		if out and not edge.has("owner"):
			entry("filter:"+str(id),"Product filter    /    "+edge.outlet,Catalog.noun(edge.filter) if edge.filter!="" else "Any",SUB)
	for id: int in yard.adjacent(unit_id,yard.leads):
		var edge: Dictionary=yard.leads[id]
		var peer: int=edge.a if edge.a!=unit_id else edge.b
		var label: String={"trunk":"High voltage","internal":"Collar","lead":"Power lead","auto":"Short lead"}[edge.mode]
		if confirm=="edge:"+str(id): label="Confirm removal"
		var live:=yard.grid.conducts(edge)
		entry("toggle:"+str(id),label+"   ·   "+game.fabricator.tag(peer),"Live link" if live else "Isolated",OKAY if live else WARN)


func _intake() -> void:
	var budget:=Feed.intake(yard,unit_id)
	if budget.is_empty():return
	var limits:Dictionary=budget.limits
	var custom:Dictionary=unit.get("intake",{})
	help="Press A or Enter to change the step size. Set a target of zero to stop deliveries of this material."
	entry("limit:reserve","Keep free",Catalog.counted(limits.reserve,"slot"),COPPER,
		"Leave space for manual deposits and returning work. Press A or Enter to change the step size.")
	for item:String in Catalog.SEAMS:
		var incoming:int=budget.travelling.get(item,0)
		var text:="%d here"%unit.stock.get(item,0)
		if incoming:text+="   + %d due"%incoming
		var target:int=limits.targets[item]
		var mode:="Limit" if custom.has(item) else "Auto"
		if not custom.has(item) and unit.get("requisition",{}).get(item,0)>0:mode="Order"
		text+="     /     "+("%s %d"%[mode,target] if target else "Closed")
		entry("limit:"+item,Catalog.noun(item),text,OKAY if budget.left[item] else WARN)
	entry("preset:auto","Restore defaults","Automatic",TEXT,"Adjust with storage upgrades and work orders. Dedicated mine exports can fill their depot.")
	entry("preset:fill","Confirm full intake" if confirm=="preset:fill" else "Fill completely","No reserve",WARN,
		"Let imports fill every slot and replace all custom limits. Work orders still request only the supplies they need.")
	if selected<rows.size() and rows[selected].id.begins_with("limit:"):
		footer="Adjust"
		action_word="Reset row"


func _adjust_limit(by:int) -> void:
	if selected>=rows.size() or not rows[selected].id.begins_with("limit:"):return
	if not game.can_reach(unit_id):
		say("Move closer or restore the relay link.")
		return
	var budget:=Feed.intake(yard,unit_id)
	if budget.is_empty():return
	var custom:Dictionary=unit.get("intake",{}).duplicate()
	var key:String=rows[selected].id.get_slice(":",1)
	if by==0:custom.erase(key)
	else:
		var value:int=budget.limits.reserve if key=="reserve" else budget.limits.targets[key]
		custom[key]=clampi(value+by*LIMIT_STEPS[_limit_step],0,Line.capacity(unit))
	if Feed.configure(yard,unit_id,custom):
		confirm=""
		message=""
		effect("select")
		refill()


func _intake_card(r:Rect2,code:String) -> void:
	var budget:=Feed.intake(yard,unit_id)
	if budget.is_empty():return
	var p:=r.position
	var w:=r.size.x
	var room:=Line.room(unit,"ice")
	var slots:=Line.capacity(unit)
	var used:=Line.count(unit.stock)
	var travelling:=Line.count(budget.travelling)
	var limits:Dictionary=budget.limits
	header(p,w,code+"   /   INTAKE LIMITS","Automatic deliveries")
	strip(p+Vector2(0,145),w,"Stock on hand","%d / %d"%[used,slots])
	bar(p+Vector2(0,175),w,Line.fill(unit))
	strip(p+Vector2(0,216),w,"Conveyors and Tern","%d due"%travelling)
	strip(p+Vector2(0,257),w,"Workshop returns","%d due"%budget.returning)
	var held:int=budget.trip.get("held",0)
	var free:=maxi(0,budget.free-held)
	var available:=Catalog.counted(free,"slot") if free else "On hold"
	if held:available+="   /   %d for Tern"%held
	strip(p+Vector2(0,298),w,"New imports",available,OKAY if free else WARN)
	strip(p+Vector2(0,339),w,"Manual deposits","%d free now"%room,OKAY if room else WARN)
	var note:="New loads wait at their source once a target is met. Cargo already moving will finish its trip."
	if room==0:note="This depot is full. Collect stock in Cargo to free space. Changing limits never discards goods."
	elif held:note="Space is set aside for the Tern’s minimum load. If the truck is waiting, lower the trip minimum in Road freight or raise its intake limit."
	elif not budget.free:note="Imports wait at their source. Use the reserved space for manual deposits or collect stock to resume deliveries."
	elif limits.bulk!="" and unit.get("intake",{}).is_empty():
		note="This mine supplies a one-way Tern route. It can store a full depot of "+Catalog.noun(limits.bulk).to_lower()+"."
	elif unit.has("requisition"):note="Work orders can raise automatic targets. Custom limits still apply. The workshop can always return finished parts to free slots."
	paragraph(p+Vector2(0,398),note,22,w-6.,TEXT)
	if not footer.is_empty():options(r,"Step   /   %d pallet%s"%[LIMIT_STEPS[_limit_step],"" if _limit_step==0 else "s"])


func _filters() -> void:
	if not yard.lines.has(pick_filter): return
	var edge: Dictionary=yard.lines[pick_filter]
	var src: Dictionary=yard.units[edge.a]
	var dest: Dictionary=yard.units[edge.b]
	entry("select:","Any accepted product","No filter",OKAY)
	help="Filtered routes have priority at a turnout. Incoming pallets already on the conveyor will finish their journeys."
	for item: String in Catalog.CARGO:
		if not Line.accepts(dest,item) or not Line.delivers(src,item): continue
		if not yard.sandbox:
			var available:=false
			for key in Book.sources(item):
				if Book.RULES[key][1]<=yard.phase: available=true
			if not available: continue
		entry("select:"+item,Catalog.noun(item),"Selected" if edge.filter==item else "Allow",Catalog.CARGO[item].tone)


func _remove(id: int) -> void:
	var key:="edge:"+str(id)
	if confirm!=key:
		confirm=key
		_until=clock+4.
		say("Use Remove link again to confirm.")
		return
	if game.fabricator.recover(id): say("Link removed.")
	else: say(yard.last_error)
	confirm=""


func _exchange(take: bool, item: String, all:=false) -> void:
	var by_truck:=truck and not all
	var actor_pos: Vector3=game.actor.position
	var rover_pos: Vector3=game.pilot.rover.position
	var qty: int=PILE[-1] if all else PILE[count]
	var available:int=unit.stock.get(item,0) if take else (yard.truck if by_truck else yard.pack).get(item,0)
	if not take and not by_truck and item=="frame":available=yard.frames
	var n:=yard.take(unit_id,item,actor_pos,rover_pos,by_truck,qty) if take else yard.put(unit_id,item,actor_pos,rover_pos,by_truck,qty)
	if n<0:
		say(yard.last_error)
		return
	var feedback:=("Collected  " if take else "Deposited  ")+Catalog.freight(item,n)
	if n<mini(qty,available):
		feedback+="   ·   %s full, %d remain"%["Payload" if take else "Storage",available-n]
	effect("submit")
	tip(feedback)
	if not yard.caches.has(unit_id) and cache:
		game.report("Stock recovered",feedback)
		back()


func activate(key: String) -> void:
	var verb:=key.get_slice(":",0)
	var arg:=key.get_slice(":",1)
	var peer:=arg.to_int()
	# A transfer can empty an entire row. A second tap at that exact
	# location must not confirm the next transaction that slides into it.
	if clock<_guard_until and selected==_last_slot and key!=_last_choice:return
	if verb in ["maintain","take","put","manifest","pickkit","watch_pack","boost","rover"]:
		_last_slot=selected
		_last_choice=key
		_guard_until=clock+.35
	if verb=="stop":
		game.shift.stop("Returned to normal speed.")
		return
	if remote and not cache and not game.can_reach(unit_id):
		say("Relay contact lost. Restore the link or approach the installation.")
		return
	match verb:
		"intake":
			if cache or unit.kind!="depot":return
			intake_open=true
			_limit_step=0
			_reset()
			refill()
		"limit":
			_limit_step=posmod(_limit_step+1,LIMIT_STEPS.size())
			effect()
		"preset":
			if arg=="fill" and confirm!=key:
				confirm=key
				_until=clock+4.
				say("Use again to allow automatic deliveries into every slot.")
				return
			confirm=""
			if Feed.configure(yard,unit_id,{"fill":true} if arg=="fill" else {}):
				say("All slots available for imports." if arg=="fill" else "Automatic intake defaults restored.")
		"crew":game.household.open(unit_id)
		"supplier":
			if not game.provisions.in_reach(unit_id):say("No occupied rooms in range.")
			elif game.provisions.toggle_store(unit_id):tip("Restocking the quarters from this depot.")
			else:tip("Automatic restocking disabled.")
		"dispatch":game.dispatch.open(unit_id)
		"work":
			var control:int=unit.get("owner",unit_id)
			if game.can_reach(control):game.workshop.open(control)
			else:say("No relay link. Approach depot %02d."%control)
		"trunk":
			if not yard.units.has(peer) or not yard.high_voltage(unit_id,peer):say("Select two existing pylons.")
			elif yard.wire(unit_id,peer)<0:say(yard.last_error)
			else:tip("Trunk laid to "+game.fabricator.tag(peer))
		"rover":
			var message_text:String=game.services.plug(unit_id,peer)
			if message_text!="":say(message_text)
			# Show the live flow note immediately, even when generation is zero.
			else:tip("Service lead retracted." if peer==Reel.OPEN else "")
		"protect":
			if yard.protect_bank(unit_id):tip("Fill first, use last." if unit.protected else "Normal charging order.")
		"heat":
			if yard.store_heat(unit_id):
				tip("Charging the heat store first." if unit.heat_first else "Serving the grid first.")
		"surplus":
			if yard.surplus_only(unit_id):
				tip("Reaction follows spare power." if unit.surplus else "Full rate requested.")
		"pass":game.shift.wait_for_pass(unit_id)
		"beam":
			if yard.assign_beam(unit_id):
				tip("Priority share requested." if unit.priority_beam else "Equal share requested.")
		"switch": yard.toggle(unit_id)
		"toggle":
			if confirm=="edge:"+arg:
				_remove(peer)
				return
			yard.toggle(peer)
		"priority":
			unit.priority=(unit.priority+1)%4
			yard.rebuild()
		"wire","rail": game.equip(verb,unit_id)
		"watch_pack":
			if yard.take_provisions(unit_id,game.actor.position,truck)<0:say(yard.last_error)
			else:
				effect("submit")
				tip("Watch supplies loaded into %s."%("Kestrel" if truck else "your pack"))
		"pickkit":
			var n:=yard.take_kit(unit_id,arg,game.actor.position,truck)
			if n<0:say(yard.last_error)
			else:
				effect("submit")
				tip("%s kit loaded into %s. %s."%[Catalog.CARDS[arg].code,"Kestrel" if truck else "field pack",Catalog.counted(n,"part")])
		"manifest":
			if truck and (not game.pilot.unlocked or game.pilot.rover.speed_mps>.5):
				say("Park Kestrel at this depot first.")
				return
			var n:=orders.load_order(unit_id,game.actor.position,game.pilot.rover.position,arg=="cold",truck)
			if n==0:say(orders.last_error)
			else:
				effect("submit")
				var dest:="Kestrel" if truck else "your pack"
				var more:bool=orders.lift(unit_id,truck,arg=="cold").available>0
				tip("Loaded %d into %s."%[n,dest]+(" More at the depot." if more else ""))
		"take","put": _exchange(verb=="take",arg,tab!=TAB_STOCK)
		"filter":
			pick_filter=peer
			clear_page()
		"select":
			if yard.lines.has(pick_filter): yard.lines[pick_filter].filter=arg
			pick_filter=0
			clear_page()
		"mast":
			if not unit.powered:
				say("Restore power to the relay.")
				return
			game.close_panel()
			game.fabricator.use_mast(unit_id)
		"view":
			if game.can_reach(peer): open(peer,TAB_GRID)
			else: say("No relay contact.")
		"boost":
			if remote: say("Approach the machine to install an upgrade.")
			elif yard.improve(unit_id)<0: say(yard.last_error)
			else: tip("Upgrade installed.")
		"align":
			if not yard.align_panel(unit_id,game.fabricator._avoid()): say(yard.last_error)
			else: tip("Array aligned with the Sun.")
		"reclaim":
			if confirm!="reclaim":
				confirm="reclaim"
				_until=clock+4.
				tip("Repeat to confirm removal.")
				return
			if game.fabricator.recover(unit_id): back()
			else: say(yard.last_error)
		"maintain":
			var distance:float=Catalog.panel(unit).distance_to(game.actor.position)
			var use_link:bool=distance>10. or game.pilot.driving
			if use_link and not game.can_reach(unit_id):
				say("Relay contact lost. Approach the machine to service it.")
				return
			var note:=yard.service_station(unit_id,use_link)
			if note.ok:
				effect("submit")
				tip("Check started. Batch retained." if note.status=="test" else note.detail,4.5)
			else:say(note.detail)
			return
		"service":
			if remote or unit.pressure<.8: say("Move closer to a pressurised module.")
			else:
				game.suit_condition=1.
				game.oxygen=1.
				game.energy=1.
				effect("submit")
				tip("Suit serviced.")
		"condition","depart":
			_launch_command(key)
			return
		"deliver":
			var n:=orders.deliver(unit_id,game.actor.position,game.pilot.rover.position)
			if n<1: say(orders.last_error)
			else:
				game.report("Delivery accepted","%s logged at %s."%[Catalog.counted(n,"unit"),info.name])
				game.close_panel()
		"order": game.open_screen("log")
		"recipe": game.open_recipe(unit_id)
	effect()


func transfer_distance() -> float:
	var here:Vector3=game.pilot.rover.position if truck else game.actor.position
	return here.distance_to(unit.position)


func describe(r: Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var h:=r.size.y
	var code: String=info.code+"   /   %02d"%unit_id
	if intake_open:
		_intake_card(r,code)
		return
	if tab==TAB_STOCK:
		var stores: Dictionary=yard.truck if truck else yard.pack
		var kg:=Line.mass(stores)
		var limit:=Yard.TRUCK_LIMIT if truck else Yard.PACK_LIMIT
		var reach:float=Yard.DOCK_RADIUS if truck else Yard.PACK_RADIUS
		var gap:=transfer_distance()
		var ready:=gap<=reach
		var state:="Ready" if ready else "Move closer"
		var range_text:="%s   %.1f / %d m"%[state,ceilf(gap*10.)*.1,int(reach)]
		header(p,w,code,"Kestrel hold" if truck else "Field pack")
		strip(p+Vector2(0,147),w,"Payload","%.0f  /  %.0f kg"%[kg,limit])
		bar(p+Vector2(0,177),w,kg/limit)
		strip(p+Vector2(0,216),w,"Transfer range",range_text,OKAY if ready else WARN,20)
		if not truck: strip(p+Vector2(0,257),w,"Portable build frames",str(yard.frames))
		var top:=310.
		if not cache and unit.kind in ["depot","dispatch"]:
			var space:=Line.room(unit,"ice")
			var booked:int=unit.get("road_reserved",0)
			var label:="Depot space" if booked==0 else "After %d reserved"%booked
			strip(p+Vector2(0,257 if truck else 298),w,label,"%d / %d free"%[space,Line.capacity(unit)],OKAY if space else WARN)
			if not truck:top+=41.
		if not cache and unit.kind=="digger":
			var forecast:int=orders.next_order_loads(unit.mineral)
			if forecast>0:
				var estimate:="%d   %s"%[forecast,Catalog.noun(unit.mineral)]
				strip(p+Vector2(0,257 if truck else 298),w,"Order %02d estimate"%(yard.phase+1),estimate,COPPER,21)
				if not truck:top+=41.
		if stores.is_empty():
			var empty_hold:="No other cargo" if not truck and yard.frames>0 else "No cargo carried"
			copy(p+Vector2(0,top+11),empty_hold,22,SUB)
		else:
			var i:=0
			for item in stores:
				if i>=floori((h-top-80.)/33.):
					copy(p+Vector2(0,top+i*33),"+"+Catalog.counted(stores.size()-i,"more line")+" in field desk",20,SUB)
					break
				strip(p+Vector2(0,top+i*33),w,Catalog.noun(item),str(stores[item]),Catalog.CARGO[item].tone,21)
				i+=1
		options(r,"Transfer    /    "+quantity())
		return
	if cache: return
	var bus:=yard.grid.bus_for(unit_id)
	if tab==TAB_GRID:
		header(p,w,code+"   /   GRID %02d"%bus.id,"Supply and demand")
		strip(p+Vector2(0,148),w,"Generation","%.2f kW"%bus.generation,OKAY)
		if bus.electrolysis>.001:
			strip(p+Vector2(0,190),w,"Demand   /   P06 share","%.2f   /   %.2f kW"%[bus.request,bus.electrolysis],COPPER,21)
		else:strip(p+Vector2(0,190),w,"Demand","%.2f kW"%bus.request,COPPER)
		strip(p+Vector2(0,232),w,"Unserved","%.2f kW"%bus.absent,WARN if bus.absent>.01 else PAPER)
		strip(p+Vector2(0,274),w,"Storage","%.2f / %.2f kWh"%[bus.charge,bus.capacity])
		strip(p+Vector2(0,316),w,"Cable losses","%.1f%%"%(bus.loss*100.))
		if bus.dishes.is_empty():
			strip(p+Vector2(0,358),w,"Fuel cell reserve","%.2f kWh"%(bus.reserve_kj/3600.))
		else:
			strip(p+Vector2(0,358),w,"Gas   /   Iris reserve","%.2f   /   %.2f kWh"%[bus.reserve_kj/3600.,bus.hot_kwh])
		graph(Rect2(p+Vector2(0,400),Vector2(w,h-408)),bus)
		return
	if tab==TAB_CONNECTIONS:
		header(p,w,code,"Product filter" if pick_filter else "Connected equipment")
		strip(p+Vector2(0,150),w,"DC links",str(yard.adjacent(unit_id,yard.leads).size()))
		strip(p+Vector2(0,192),w,"Conveyors",str(yard.adjacent(unit_id,yard.lines).size()))
		strip(p+Vector2(0,234),w,"Network extent","%.0f m"%bus.length)
		strip(p+Vector2(0,276),w,"Connected units",str(bus.members.size()))
		if info.get("rail",false):
			var axis:=Catalog.axis(unit,"B",false)
			var bearing:=posmod(roundi(rad_to_deg(atan2(axis.x,-axis.z))),360)
			strip(p+Vector2(0,337),w,"Outgoing heading","%03d°"%bearing)
			paragraph(p+Vector2(0,400),"Route from orange to blue. A turnout can divide or combine freight. A product filter takes priority over an unrestricted exit.",22,w-8.,TEXT)
			if unit.kind=="junction":
				strip(p+Vector2(0,h-38),w,"Branch direction","Merge" if unit.merge else "Split",OKAY)
		return
	if unit.kind in ["launch","gallery"] and not yard.sandbox:
		_launch_desk(r,code)
		return
	var status: String=Line.STATUS.get(unit.duty,unit.duty)
	var notice:Dictionary=yard.condition.read(unit) if yard.condition.target==unit_id else {}
	if notice:
		status={"warning":"Inspection due","hold":"Protected stop","test":"Service cycle"}[notice.status]
	header(p,w,code+"   /   LEVEL %d"%unit.level,status,OKAY if unit.powered and not notice else WARN)
	strip(p+Vector2(0,145),w,"Power flow","%+.2f kW"%unit.flow,OKAY if unit.flow>0. else PAPER)
	strip(p+Vector2(0,186),w,"Grid margin","%+.2f kW"%bus.balance,WARN if bus.balance<0. else OKAY)
	if unit.deploy>0.:
		strip(p+Vector2(0,246),w,"Ready in","%.1f s"%unit.deploy)
		bar(p+Vector2(0,277),w,1.-unit.deploy/Yard.ERECT.get(unit.kind,2.55))
		return
	if notice:
		var tint:=WARN if notice.status=="warning" else OKAY
		strip(p+Vector2(0,235),w,notice.title,"%d s"%notice.seconds,tint)
		bar(p+Vector2(0,267),w,notice.progress,tint)
		paragraph(p+Vector2(0,309),notice.detail,23,w-6.,PAPER)
		strip(p+Vector2(0,466),w,"Current batch","%.0f%%"%[100.*unit.phase])
		bar(p+Vector2(0,496),w,unit.phase)
		return
	if unit.kind=="overpass":
		_crossing(p,w)
		return
	if unit.kind in Yard.HABITABLE:
		strip(p+Vector2(0,227),w,"Cabin pressure","%d%%"%roundi(unit.pressure*100.))
		if not unit.powered:
			strip(p+Vector2(0,268),w,"Shearwater reserve","%.0f s"%unit.lock.backup,WARN)
		if orders.target(unit_id):
			copy(p+Vector2(0,328),"DELIVERED     /     "+orders.stage().name.to_upper(),20,COPPER,SMALL)
			var y:=374.
			for item in orders.stage().goods:
				var n: int=orders.delivered.get(item,0)
				strip(p+Vector2(0,y),w,Catalog.noun(item),"%d / %d"%[n,orders.stage().goods[item]],OKAY if orders.pending(item)==0 else PAPER)
				y+=38.
		else: paragraph(p+Vector2(0,336),info.note,23,w)
	elif unit.kind in Grid.CELLS or unit.kind=="solar":
		if unit.kind=="solar":
			strip(p+Vector2(0,234),w,"Illumination",unit.light_note if unit.light_note else "In sunlight",WARN if unit.light_note else OKAY)
		else:
			strip(p+Vector2(0,234),w,"Stored","%.2f / %.2f kWh"%[unit.energy,Grid.charge_limit(unit)])
			bar(p+Vector2(0,269),w,Line.fill(unit))
		if unit.kind in Grid.CELLS and unit.powered:
			strip(p+Vector2(0,313),w,"Charge order   /   draw order","%d    /    %d"%[
				Grid.queue_at(bus,unit_id),Grid.queue_at(bus,unit_id,true)])
			strip(p+Vector2(0,352),w,"Conversion efficiency","%.1f%%"%(Grid.CELLS[unit.kind].efficiency*100.))
			graph(Rect2(p+Vector2(0,391),Vector2(w,h-405)),bus)
		else:graph(Rect2(p+Vector2(0,308),Vector2(w,h-325)),bus)
	elif unit.kind=="iris":
		strip(p+Vector2(0,268),w,"Mirrors in light","%.0f%%"%(unit.aperture*100.),OKAY if unit.aperture>.8 else WARN)
		strip(p+Vector2(0,299),w,"Heat remaining","%.2f   /   %.2f kWh"%[unit.hot_kwh,Grid.Iris.CAPACITY])
		bar(p+Vector2(0,332),w,unit.hot_kwh/Grid.Iris.CAPACITY,COPPER)
		strip(p+Vector2(0,353),w,"From stored heat","%.2f kW"%unit.draw_kw,OKAY)
		strip(p+Vector2(0,384),w,"Into heat store","%.2f kW"%unit.capture_kw,COPPER)
		var full:=floori(unit.hot_kwh*3600./(Grid.Iris.RATING+Grid.Iris.LEAK))
		strip(p+Vector2(0,415),w,"Reserve at 16 kW","%d min %02d s"%[full/60,full%60])
		if unit.light_note!="":paragraph(p+Vector2(0,467),unit.light_note,21,w,WARN)
	elif unit.kind=="helios":
		strip(p+Vector2(0,268),w,"Radioisotope","%.0f W"%(unit.flow*1000.),OKAY if unit.powered else WARN)
		strip(p+Vector2(0,297),w,"Local relay + depot","320 W",TEXT)
		strip(p+Vector2(0,326),w,"Available reserves","Unlimited" if yard.sandbox else str(yard.field_spares()),OKAY)
	elif unit.kind=="receiver":
		_downlink(r)
	elif unit.kind=="pylon":
		var live:=0
		var held:=0
		for i:int in yard.adjacent(unit_id,yard.leads):
			var edge:Dictionary=yard.leads[i]
			if edge.mode=="trunk":
				held+=1
				if yard.grid.conducts(edge):live+=1
		strip(p+Vector2(0,246),w,"High voltage links","%d / %d closed"%[live,held])
		strip(p+Vector2(0,288),w,"Grid trunk length","%.2f km"%(bus.trunk*.001))
		strip(p+Vector2(0,330),w,"Grid loss","%.1f%%"%(100.*bus.loss))
		paragraph(p+Vector2(0,390),"Switching off this pylon isolates all its high voltage connections. Local equipment on short leads remains connected.",22,w,SUB)
	elif unit.kind=="fission":
		strip(p+Vector2(0,240),w,"Current limit","%.1f kW"%unit.limit)
		strip(p+Vector2(0,283),w,"Heat rejection","%.1f kW"%unit.cooling)
		var thermal:=ERROR if unit.heat>.67 else OKAY
		strip(p+Vector2(0,326),w,"Heat load","%.0f%%"%(unit.heat*100.),thermal)
		var gauge:=p+Vector2(0,354)
		bar(gauge,w,unit.heat,thermal)
		line(gauge+Vector2(.67*w,-6),gauge+Vector2(.67*w,14),WARN,3.)
		paragraph(p+Vector2(0,411),"The governor reduces power above 67% heat. Lower demand or fit a cryocooler and another radiator.",22,w,SUB)
	elif unit.kind=="cell":
		for i in 3:
			var k: String=["hydrogen","oxygen","water"][i]
			strip(p+Vector2(0,244+i*43),w,Catalog.noun(k),str(unit.stock.get(k,0)),Catalog.CARGO[k].tone)
		strip(p+Vector2(0,411),w,"Remaining in reaction","%.1f kJ"%unit.work_kj)
		paragraph(p+Vector2(0,475),info.note,22,w,SUB)
	elif not Line.recipe(unit).is_empty():
		_process_readout(r)
	else:
		if info.has("capacity"):
			strip(p+Vector2(0,239),w,"Storage","%d / %d"%[Line.count(unit.stock),Line.capacity(unit)])
			bar(p+Vector2(0,270),w,Line.fill(unit))
		paragraph(p+Vector2(0,315),info.note,22,w,SUB)


func _crossing(at:Vector2,w:float) -> void:
	var lead:String=unit.cars[0].item if not unit.cars.is_empty() else ""
	strip(at+Vector2(0,242),w,"Crossing load","%d / 6 pallets"%unit.cars.size())
	strip(at+Vector2(0,284),w,"Rack speed","%.2f m/s"%(Yard.Crossing.speed(unit) if unit.running else 0.))
	var from:Dictionary={}
	var dest:Dictionary={}
	for id:int in yard.adjacent(unit_id,yard.lines):
		var link:Dictionary=yard.lines[id]
		if link.a==unit_id:dest=link
		else:from=link
	var reason:="The rack accepts the same products as its exit. Collect freight at the next depot."
	if not unit.enabled:reason="The cabinet is isolated. Switch it on to release the brake and resume transfers."
	elif not unit.powered:reason="The holding brake is on. Check the supply at the cabinet beside the inlet."
	elif dest.is_empty():reason="Connect the orange outlet to a receiving station. The rack holds until it has a destination."
	elif not dest.enabled:reason="The exit is switched off. Check conveyor %02d in Links."%dest.id
	elif not yard.units[dest.b].powered:reason="Restore power to "+game.fabricator.tag(dest.b)+" to clear the exit."
	elif lead!="" and dest.filter not in ["",lead]:
		reason="The exit filter blocks "+Catalog.noun(lead).to_lower()+". Allow it through in Links."
	elif dest.duty=="full":reason="The next station cannot accept more cargo. Clear the receiver."
	elif from.is_empty():reason="Connect the blue inlet at the base of the ramp to a sled conveyor."
	elif from.filter!="" and dest.filter not in ["",from.filter]:
		reason="The inlet and outlet filters disagree. Check both conveyors in Links."
	strip(at+Vector2(0,326),w,"Next pallet",Catalog.noun(lead) if lead else "No cargo")
	if lead:
		var metres:float=unit.cars[0].s
		bar(at+Vector2(0,362),w,metres/Yard.Crossing.EXIT)
	paragraph(at+Vector2(0,397),reason,22,w,SUB)


func _downlink(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var now:=yard.time
	var link:=Meridian.from_head(unit.position,now)
	var window:=Meridian.window(unit.position,now)
	var az:=posmod(roundi(rad_to_deg(atan2(link.x,-link.z))),360)
	var el:=rad_to_deg(asin(link.normalized().y))
	var timer:=ceili(window.remaining if window.open else window.until)
	strip(p+Vector2(0,230),w,"Contact left" if window.open else "Next contact","%02d min   %02d s"%[timer/60,timer%60],OKAY)
	strip(p+Vector2(0,267),w,"Relay bearing   /   elevation","%03d°    /    %+.1f°"%[az,el])
	strip(p+Vector2(0,304),w,"Slant range","%.0f km"%(link.length()*.001))
	var detail:="Clear above 15°"
	if unit.get("blind","")!="":detail=unit.blind
	elif unit.link==Meridian.LINK:detail="%d online   /   %.1f kW peak"%[unit.channels,Meridian.LINK_KW]
	elif unit.acquire>.0 and unit.enabled:detail="Acquiring   %.1f s"%unit.acquire
	strip(p+Vector2(0,341),w,"District link",detail,WARN if unit.get("blind","")!="" else TEXT)
	if game.shift.until_pass:
		bar(p+Vector2(0,366),w,1.-game.shift.remaining/game.shift.period)
	var scope:=Rect2(p+Vector2(0.,388.),Vector2(w,r.size.y-404.))
	draw_rect(scope,Color("03080c"))
	if _scope and _scope.visible_link and _scope.ready_frame:
		var size_scope:=Vector2(w,w*.375)
		if size_scope.y>scope.size.y:size_scope*=scope.size.y/size_scope.y
		draw_texture_rect(_scope.get_texture(),Rect2(scope.get_center()-size_scope*.5,size_scope),false)
		copy(scope.position+Vector2(15.,27.),"OPTICAL    /    LIVE",17,OKAY,SMALL)
		for i in [-1.,1.]:
			var mark:=Vector2(0.,i*scope.size.y*.32)
			line(scope.get_center()+mark,scope.get_center()+mark*.72,Color(OKAY,.58),2.)
		copy(scope.end-Vector2(15.,14.),"O11   •   GUIDE CAMERA",16,SUB,SMALL,1.)
	else:_pass_plot(scope,window,now)
	draw_rect(scope,Color(BORDER,.56),false,1.)


func _pass_plot(r:Rect2,window:Dictionary,now:float) -> void:
	var site:Vector3=unit.position
	var p:=r.position
	var w:=r.size.x
	var h:=r.size.y
	var left_edge:=p.x+61.
	var width:=w-84.
	var base:=r.end.y-39.
	var step:=(h-86.)/90.
	copy(p+Vector2(15.,28.),"ELEVATION    /    MERIDIAN",17,OKAY,SMALL)
	copy(p+Vector2(w-15.,28.),"%d S PASS"%roundi(window.duration),17,PAPER,SMALL,1.)
	for degrees:float in [15.,45.,75.]:
		var y:=base-step*degrees
		var tint:=COPPER if degrees==15. else FAINT
		line(Vector2(left_edge,y),Vector2(left_edge+width,y),Color(tint,.37))
		copy(Vector2(left_edge-9.,y+6.),"%d°"%degrees,16,tint,SMALL,1.)
	var path:=PackedVector2Array()
	var begin:float=window.peak-60.
	for i in 121:
		var el:=rad_to_deg(Meridian.elevation(site,begin+i))
		var x:=left_edge+width*i/120.
		var y:=base-maxf(0.,el)*step
		if el>=15.:line(Vector2(x,base-step*15.),Vector2(x,y),Color(OKAY,.1),width/120.+.1)
		path.append(Vector2(x,y))
	draw_polyline(path,OKAY,2.25,true)
	if now>begin and now<begin+120.:
		var x:=left_edge+width*(now-begin)/120.
		line(Vector2(x,base),Vector2(x,p.y+45.),PAPER,1.)
		pip(Vector2(x,base-maxf(0.,rad_to_deg(Meridian.elevation(site,now)))*step),5.,PAPER,true)
	for i in 3:
		var time:int=roundi(begin+60.*i)
		copy(Vector2(left_edge+width*i*.5,base+24.),"%02d:%02d"%[posmod(time/60,60),posmod(time,60)],17,SUB,SMALL,i*.5)



func _process_readout(r: Rect2) -> void:
	var rule:=Line.recipe(unit)
	var p:=r.position
	var w:=r.size.x
	var seconds: float=rule.time/unit.multiplier
	if unit.get("surplus",false):
		var rate:float=unit.get("stack_rate",0.)
		strip(p+Vector2(0,228),w,"Surplus only","%.0f%%    ·    %.2f / min"%[100.*rate,60.*rate/seconds],OKAY if rate else WARN)
	else:strip(p+Vector2(0,228),w,"Cycle","%.1f s    ·    %.1f / min"%[seconds,60./seconds])
	bar(p+Vector2(0,265),w,unit.phase,OKAY if unit.running else WARN)
	var y:=306.
	if not rule.input.is_empty():
		copy(p+Vector2(0,y),"FEED    /    PER BATCH",18,SUB,SMALL)
		y+=35.
		for item: String in rule.input:
			var n: int=unit.stock.get(item,0)+unit.batch.get(item,0)
			strip(p+Vector2(0,y),w,Catalog.noun(item),"%d  /  %d"%[n,rule.input[item]],OKAY if n>=rule.input[item] else WARN,21)
			y+=33.
	else:
		strip(p+Vector2(0,y),w,"Seam",Catalog.outcrop_name(yard.field,unit.mineral,unit.position) if unit.mineral in Catalog.SEAMS else "")
		y+=40.
	y+=15.
	copy(p+Vector2(0,y),"OUTPUT    /    STORED",18,SUB,SMALL)
	for item: String in rule.output:
		y+=35.
		strip(p+Vector2(0,y),w,Catalog.freight(item,rule.output[item]),"%d  /  %d"%[unit.stock.get(item,0),info.capacity],Catalog.CARGO[item].tone,21)


func _inside_gallery() -> bool:
	return unit.kind=="gallery" and game.camp.zone=="gallery" and game.camp.cabin==unit_id and not game.pilot.driving


func _launch_actions() -> void:
	if not orders.signed():return
	var id:=orders.station()
	if not id:return
	var apron:Dictionary=yard.units[id]
	var testing:bool=apron.get("conditioning",false)
	if unit.kind=="gallery":
		var message_now:=orders.block_reason()
		if not _inside_gallery():message_now="Enter the pressurised gallery to start the flight."
		if not testing:
			entry("condition","Start tank conditioning","19.6 kW",COPPER,
				"Run the pumps at L01 for 30 continuous seconds. A power cut restarts the test. The propellants stay on board.")
		var blocked:=not message_now.is_empty()
		var armed:=confirm=="depart" and not blocked
		entry("depart","Confirm departure" if armed else "Launch Harrier","Hold" if blocked else ("Ready" if not armed else "Commit"),
			WARN if blocked else (COPPER if armed else OKAY),message_now if blocked else
			("Use again to begin. You can hold the sequence until ignition." if armed else
			"Begin the transfer to Halcyon. Review the safety panel and select again to start."))
	if testing:
		entry("condition","Stop conditioning","Release 16 kW",TEXT,"Stand down the pumps and reset the timer. All cargo remains aboard.")
	elif unit.kind=="launch":
		entry("condition","Start tank conditioning","19.6 kW",COPPER,
			"Keep 19.6 kW available at L01. You can also start this test from G01 once the rover is clear.")


func _launch_command(key:String) -> void:
	var pad:=orders.station()
	if not pad or not orders.signed() or unit.kind not in ["launch","gallery"]:return
	if key=="condition":
		confirm=""
		var start:bool=not yard.units[pad].get("conditioning",false)
		if orders.set_conditioning(start):
			tip("L01 pumps requested. Check the supply." if start else "Pumps stopped. Cargo secure.")
			effect("submit")
		else:say(orders.last_error)
		return
	var warning:=orders.block_reason()
	if not _inside_gallery():warning="Enter G01 to use the launch control."
	if warning!="":
		confirm=""
		say(warning)
		return
	if confirm!="depart":
		confirm="depart"
		_until=clock+7.
		_last_slot=selected
		_last_choice="safety"
		_guard_until=clock+.45
		tip("Ready to transfer. Confirm again within seven seconds.")
		effect("select")
		return
	confirm=""
	effect("submit")
	game.depart()


func _launch_desk(r:Rect2,code:String) -> void:
	var p:=r.position
	var w:=r.size.x
	var done:=orders.postflight
	var pad:=orders.station()
	var apron:Dictionary=yard.units.get(pad,{})
	var testing:bool=apron.get("conditioning",false)
	var ready:=orders.qualified()
	var status:="Flight complete" if done else ("Ready to fly" if ready else ("Conditioning" if testing else "On the ground"))
	header(p,w,code+"   /   HARRIER  01",status,OKAY if ready or done else PAPER)
	var units:=0
	for k:String in orders.stage().goods:
		if not k.ends_with("_liquid"):units+=int(orders.delivered.get(k,0))
	var amounts:=[units,orders.delivered.get("oxygen_liquid",0),orders.delivered.get("hydrogen_liquid",0)]
	var y:=140.
	for i in 3:
		var amount:int=amounts[i]
		var total:=6 if i==0 else 24
		var label:String=["Flight hardware","Liquid oxygen","Liquid hydrogen"][i]
		var tone:Color=[COPPER,Color("72ddc4"),Color("baaeff")][i]
		strip(p+Vector2(0,y),w,label,"%02d  /  %02d"%[amount,total],tone)
		var cell:=w/total
		for j in total:
			draw_rect(Rect2(p+Vector2(j*cell,y+22.),Vector2(cell-2.6,6.)),tone if j<amount else Color(BORDER,.58))
		y+=60.
	y+=5.
	strip(p+Vector2(0,y),w,"Apron power","%.1f / %.1f kW"%[-float(apron.get("flow",0.)),19.6 if testing else 3.6],OKAY if apron.get("powered",false) else WARN)
	strip(p+Vector2(0,y+38.),w,"Gallery pressure","%d%%"%roundi(unit.pressure*100.) if unit.kind=="gallery" else ("Online" if orders.has_power("gallery") else "Offline"))
	if done:
		strip(p+Vector2(0,y+80.),w,"Accepted by Halcyon","864 kg",OKAY)
		paragraph(p+Vector2(0,y+136.),"Mars transfer under way. Check engineering commissions in the field desk.",22,w,TEXT)
		return
	strip(p+Vector2(0,y+76.),w,"Crew watch","%d / 180 s"%floori(orders.steady))
	strip(p+Vector2(0,y+114.),w,"Conditioning","%d / 30 s"%floori(orders.checkout()))
	bar(p+Vector2(0,y+137.),w,orders.checkout()/30.,OKAY if ready else COPPER)
	var message_now:=orders.block_reason()
	if message_now=="":message_now="All checks complete. Supervise departure from inside G01."
	paragraph(p+Vector2(0,y+180.),message_now,21,w-2.,OKAY if ready else TEXT)
