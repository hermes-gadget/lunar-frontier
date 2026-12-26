class_name ExpeditionOrders
extends RefCounted
## Orders accept physical deliveries and remember completed work. A remote
## inspection can never load a distant store or sign off a missing component.
const Yard := preload("res://scripts/sim/yard.gd")
const Line := preload("res://scripts/sim/production.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Power := preload("res://scripts/sim/grid.gd")
const STAGES := [
	{"name":"First Light","target":"hearth","goods":{"frame":12},
		"goal":"Establish a powered home. Press quarry feed into twelve new build frames and deliver them at Hearth.",
		"reward":"Thermal survey kit, purifier, furnace, precision cell and crew quarters"},
	{"name":"Beneath the Ice","target":"hearth","goods":{"ice":2,"water":6,"pad":2,"cable":2,"seal_kit":1,"toolkit":1},
		"goal":"Drive to Cold Cut. Return with frozen feed, purify water and prepare the crew wing for Inez.",
		"reward":"Inez, dispatch, field lab, transmission, rock storage, electrolysis and fuel cells"},
	{"name":"The Long Road","target":"crew_wing","goods":{"air_loop":1,"grow_bed":1,"oxygen":4,"water":6,"blanket":2,"railstock":1},
		"goal":"Register a route and run a supply trip by Tern. Staff the lab, cycle air and unpack the nursery.",
		"reward":"Sam, advanced optics, heat management, guidance systems and surface fission"},
	{"name":"Long Shadow","target":"workshop","goods":{"glass":6,"titanium":4,"valves":2,"lenses":2,"tracking_kit":1,"cryoloop":1},
		"goal":"Set up industrial supply from Glass Flats and Far Spur. Demonstrate backup generation with the crew online.",
		"reward":"Noor, cryogenic processing, flight assembly and Departure Terrace"},
	{"name":"Beyond the Moon","target":"launch","goods":{"engine":1,"tank":2,"adapter":1,"guidance":1,"transfer":1,
			"oxygen_liquid":24,"hydrogen_liquid":24},
		"goal":"Assemble the tanker at Departure Terrace. Keep the settlement supplied and release the Mars transfer ship.",
		"reward":"Mars departure and open-ended surface operations"}
]
const TITLES := ["Inez   /   Systems engineer","Sam   /   Biosystems","Noor   /   Flight director"]
const RECOMMENDED := Vector3(17.,0.,-8.)
const RESERVE := 3
signal unlocked(stage: int)
signal requisition
signal announced(title: String, detail: String)
const Pantry:=preload("res://scripts/sim/provisions.gd")
var provisions:Pantry
var yard: Yard
var delivered := {}
var history := []
var visited := {}
var reclaimed := {}
var registered := 0
var consignments := 0
var backup := 0.
var steady := 0.
var residents := 0
var postflight := false
var underway := false
var focused := ""
var hint: Dictionary={}
var last_error := ""
var _calculated:=-1.
var _last_serial:=-1
var _last_goal := ""
var _suggested := ""


func setup(control: Yard) -> void:
	yard=control
	yard.changed.connect(_modified)
	yard.produced.connect(_made)
	if yard.sandbox:
		residents=0


func _modified(_reason: String, _id: int) -> void:
	_calculated=-1.


func _made(_id: int, outputs: Dictionary) -> void:
	_calculated=-1.
	if outputs.has("frame") and not yard.sandbox and yard.phase==1:
		var total: int=yard.printed.frame
		if total==1: announced.emit("First frame pressed","Inspect the press to collect your new building stock.")
		elif total==RESERVE: announced.emit("Rover apron ready","Deliver three frames to Hearth to release Kestrel.")
		elif total==12: announced.emit("Production target reached","Take the remaining order to Hearth.")


func stage() -> Dictionary:
	return STAGES[clampi(yard.phase-1,0,STAGES.size()-1)]


func title() -> String:
	if yard.sandbox: return "OPEN SURVEY"
	if postflight: return "AFTER DEPARTURE"
	return "%02d    /    %s"%[yard.phase,stage().name.to_upper()]


func pending(item: String) -> int:
	return maxi(0,int(stage().goods.get(item,0))-int(delivered.get(item,0)))


func target(id: int) -> bool:
	if yard.sandbox or postflight or not yard.units.has(id): return false
	return yard.units[id].kind==stage().target


func station() -> int:
	return yard.closest(stage().target,Vector3.ZERO)


func pickup_list(id:int) -> Dictionary:
	var list:={}
	if postflight or yard.sandbox or not yard.units.has(id):return list
	var store:Dictionary=yard.units[id]
	if store.has("owner") or store.kind not in ["depot","dispatch"]:return list
	for item:String in stage().goods:
		var units:=pending(item)-int(yard.truck.get(item,0))
		if item=="frame":
			units=mini(units,int(yard.printed.get("frame",0))-int(delivered.get("frame",0))-int(yard.truck.get(item,0)))
		units=mini(units,store.stock.get(item,0))
		if units>0:list[item]=units
	return list


func ready_to_travel() -> bool:
	if yard.sandbox or postflight:return false
	var total:=0
	for item:String in stage().goods:
		var units:=pending(item)
		if units>int(yard.truck.get(item,0))+int(yard.pack.get(item,0)):return false
		total+=units
	return total>0


func load_order(id:int, feet:Vector3, rover:Vector3) -> int:
	last_error=""
	var list:=pickup_list(id)
	if list.is_empty():
		last_error="No outstanding cargo to load here."
		return 0
	if rover.distance_to(yard.units[id].position)>Yard.DOCK_RADIUS:
		last_error="Park Kestrel within 12 m of the depot."
		return 0
	var total:=0
	for item:String in list:
		var sent:=yard.take(id,item,feet,rover,true,list[item])
		if sent>0:total+=sent
		else:last_error=yard.last_error
	return total


func _nearby(id: int, feet: Vector3, rover: Vector3) -> Array:
	var stores: Array=[]
	var p: Vector3=yard.units[id].position
	if p.distance_to(feet)>12.: return stores
	stores.append(yard.pack)
	if p.distance_to(rover)<=yard.DOCK_RADIUS: stores.append(yard.truck)
	for u: Dictionary in yard.units.values():
		if u.kind in ["depot","dispatch"] and p.distance_to(u.position)<yard.DOCK_RADIUS: stores.append(u.stock)
		if u.id==id and u.kind=="launch": stores.append(u.stock)
	return stores


func present(id: int, feet: Vector3, rover: Vector3) -> Dictionary:
	var list:={}
	if not target(id): return list
	var bins:=_nearby(id,feet,rover)
	if bins.is_empty(): return list
	for inventory in bins: Line.add(list,inventory)
	var frames: int=list.get("frame",0)+yard.frames
	if yard.phase==1:
		# The printed total also gates the delivery. Handing back the
		# first crates before the press runs must never strand the player.
		frames=mini(frames,maxi(0,yard.printed.get("frame",0)-delivered.get("frame",0)))
	if frames>0: list.frame=frames
	else: list.erase("frame")
	return list


func deliver(id: int, feet: Vector3, rover: Vector3, only := "") -> int:
	last_error=""
	if not target(id):
		last_error="Deliver at "+Catalog.noun(stage().target)+"."
		return 0
	var bins:=_nearby(id,feet,rover)
	if bins.is_empty():
		last_error="Move to within 12 m of the order terminal."
		return 0
	var stock:=present(id,feet,rover)
	var received:=0
	for item: String in stage().goods:
		if not only.is_empty() and only!=item: continue
		var qty:=mini(pending(item),stock.get(item,0))
		if qty<=0: continue
		var left:=qty
		for source in bins:
			left-=Line.move(source,delivered,item,left)
			if left<=0: break
		if item=="frame" and left>0:
			var n:=mini(left,yard.frames)
			yard.frames-=n
			delivered.frame=delivered.get("frame",0)+n
			left-=n
		received+=qty-left
	if received==0:
		last_error="No requested cargo nearby. Bring a pack, a loaded rover or a stocked depot."
		return 0
	_calculated=-1.
	yard.changed.emit("transfer",id)
	requisition.emit()
	return received


func has_power(kind: String) -> bool:
	for u: Dictionary in yard.units.values():
		if u.kind==kind and u.powered: return true
	return false


func continuous(before_nursery:=false) -> bool:
	if provisions:
		if not provisions.lab or not provisions.operational:return false
		# Landing rations cannot lock out the very order that starts
		# food production. Air and water can already be replenished.
		if not provisions.supplied and not (before_nursery and provisions.stock.water>0 and provisions.stock.oxygen>0):return false
	for kind in ["hearth","crew_wing","workshop","mast"]:
		if not has_power(kind): return false
	return true


func requirements() -> Array:
	var checks:=[]
	match yard.phase:
		1:
			checks=[["Power Hearth",has_power("hearth")],["Connect a survey relay",has_power("mast")],
				["Install a reserve bank",has_power("battery")],["Connect a depot",has_power("depot")],
				["Press twelve new frames",yard.printed.get("frame",0)>=12]]
		2:
			checks=[["Drive Kestrel to Cold Cut",visited.has("Cold Cut")],
				["Power crew quarters",has_power("crew_wing")],["Run the purifier",yard.printed.get("water",0)>0]]
		3:
			checks=[["Survey a supply route",registered>0],["Deliver cargo by Tern",consignments>0],
				["Staff a working field lab",continuous(true)]]
		4:
			checks=[["Extract silica at Glass Flats",yard.printed.get("silica",0)>0],
				["Mine ilmenite at Far Spur",yard.printed.get("ilmenite",0)>0],
				["Use auxiliary power   %d / 60 s"%mini(60,floori(backup)),backup>=60.]]
		5:
			checks=[["Power the launch apron",has_power("launch")],
				["Harvest a nursery crop",provisions!=null and provisions.harvests>0],
				["Sustain all crew   %d / 180 s"%mini(180,floori(steady)),steady>=180. and continuous()]]
	return checks


func qualified() -> bool:
	if yard.sandbox or postflight: return false
	for k: String in stage().goods:
		if pending(k)>0: return false
	for goal in requirements():
		if not goal[1]: return false
	return true


func commission() -> bool:
	if not qualified() or yard.phase>=5: return false
	history.append({"phase":yard.phase,"time":yard.time,"goods":delivered.duplicate()})
	delivered.clear()
	yard.phase+=1
	residents=maxi(0,yard.phase-2)
	focused=""
	_calculated=-1.
	unlocked.emit(yard.phase)
	return true


func monitor(dt: float, position: Vector3, driving: bool, supplied: bool) -> void:
	if driving:
		for label in yard.field.SITES:
			if label not in visited and position.distance_to(yard.field.site(label))<62.:
				visited[label]=yard.time
	if yard.phase>=4 and backup<60. and continuous():
		for net: Dictionary in yard.grid.nets.values():
			if provisions and yard.units[provisions.lab].bus!=net.id:continue
			if net.firm+net.backup>.04 and net.served>.25:
				backup=minf(60.,backup+dt)
				break
	if yard.phase==5:
		if supplied and continuous(): steady=minf(180.,steady+dt)
		else: steady=maxf(0.,steady-dt*.25)
	if not yard.sandbox and not postflight and yard.phase<5 and not delivered.is_empty(): commission()


func _directive(label: String, note: String, at:=Vector3.INF, tool: String="") -> Dictionary:
	var order:={"title":label,"note":note,"tool":tool}
	if at.is_finite(): order.at=at
	return order


func _location(id: int, h:=1.64) -> Vector3:
	return yard.units[id].position+Vector3.UP*h


func _home(id: int) -> Vector3:
	var u: Dictionary=yard.units[id]
	return u.position+Vector3(0,1.9,-8.98).rotated(Vector3.UP,u.yaw)


func _opening(feet: Vector3) -> Dictionary:
	var h:=yard.closest("hearth",feet)
	if not h:
		return _directive("Set up a pressure station","Open Build and select Hearth. Aim at the marker for room to expand.",RECOMMENDED,"hearth")
	var panel:=yard.closest("solar",feet)
	if not panel: return _directive("Catch the sunlight","Build a Sundial array. It will face the Sun and link within 24 m.",_location(h,4.),"solar")
	var bus:=yard.grid.bus_for(h)
	if bus.arrays.is_empty(): return _directive("Close the circuit","Use Power lead. Select the array, then Hearth. A cable can span 185 m.",_location(panel),"wire")
	var bank:=yard.closest("battery",feet)
	if not bank: return _directive("Store surplus power","Build a reserve bank near Hearth or the array. Watch the auto link.",_location(h,3.),"battery")
	if yard.units[bank].bus!=yard.units[h].bus and not has_power("battery"):
		return _directive("Wire the reserve bank","Use Power lead to link the bank to the habitat grid.",_location(bank),"wire")
	var relay:=yard.closest("mast",feet)
	if not relay: return _directive("Raise a survey relay","Build a relay on the open side of the base. Use its elevated view to plan the next line.",_location(h,3.),"mast")
	if not has_power("mast") and yard.units[relay].deploy<=0.:
		return _directive("Power the survey relay","Connect a live circuit. Inspect an array to check sunlight and reserves.",_location(relay),"wire")
	var depot:=yard.closest("depot",feet)
	if not depot: return _directive("Lay out a depot","Connect a Harbor depot near the cabin. You can store any freight here.",_location(h,3.),"depot")
	if yard.units[depot].deploy<=0. and not has_power("depot"):
		return _directive("Connect the depot","Run a lead to the main grid. Check that the Harbor breaker is closed.",_location(depot),"wire")
	if bus.arrays.size()<2 and yard.frames>=8:
		return _directive("Feed the quarry line","Add another array on clear ground. The miner and press need about 4 kW together.",_location(panel),"solar")
	var mine:=yard.closest("digger",feet)
	if not mine:
		return _directive("Reach Kiln Quarry","Go to the seam and place a surface miner. Leave space at the orange output.",yard.field.site("Kiln Quarry")+Vector3.UP*.55,"digger")
	if yard.units[mine].bus!=yard.units[h].bus and not yard.units[mine].powered:
		return _directive("Supply the mine","Use Power lead on the miner, then select a connected machine at the landing site.",_location(mine),"wire")
	var press:=yard.closest("press",feet)
	if not press: return _directive("Place a sintering press","Aim 9 m beyond the orange end of the miner. The press snaps into line.",_location(mine)+Vector3.RIGHT.rotated(Vector3.UP,yard.units[mine].yaw)*9.-Vector3.UP*1.62,"press")
	if not yard.units[press].powered and yard.units[press].deploy<=0.:
		var grid:=yard.grid.bus_for(press)
		return _directive("Restore the press","Add a power lead." if grid.arrays.is_empty() else "Demand exceeds output. Check shade, reserves or reduce competing loads.",_location(press),"wire" if grid.arrays.is_empty() else "")
	var made: int=yard.printed.get("frame",0)
	if yard.lines.is_empty() and made==0 and yard.units[press].stock.get("ore",0)==0:
		return _directive("Send the first load","Select Sled conveyor. Choose the miner first, then the press. You can also carry feed by hand.",_location(mine),"rail")
	if Line.recipe_id(yard.units[press])!="press" and made<12:
		return _directive("Select build frames","Inspect the press and select the build frame process.",_location(press))
	var due: int=delivered.get("frame",0)
	if due>=12:
		for kind:String in ["hearth","mast","battery","depot"]:
			if not has_power(kind):
				var id:=yard.closest(kind,feet)
				return _directive("Power "+Catalog.noun(kind),"Restore the last essential installation to sign off First Light.",_location(id) if id else _location(h),"wire" if id else kind)
		return _directive("Complete First Light","The delivered frames are logged at Hearth.",_home(h))
	var goal:=RESERVE if due<RESERVE else 12
	if made<goal:
		return _directive("Press frames   %d / %d"%[made,goal],"Two quarry loads make a frame. Inspect the press, monitor the grid or advance time at the field desk.",_location(press))
	if mini(made-due,yard.frames)>0:
		var help:="Bring the order to the habitat and select Deliver cargo."
		if due<RESERVE: help+=" Three frames release Kestrel."
		return _directive("Deliver at Hearth",help,_home(h))
	return _directive("Collect build frames","Inspect the press and take the finished frames into the field kit.",_location(press))


func _ice(feet:Vector3) -> Dictionary:
	var cut:=yard.field.site("Cold Cut")
	var rig:=yard.closest("digger",cut,48.)
	var press:=yard.closest("press",Vector3.ZERO)
	var hearth:=yard.closest("hearth",Vector3.ZERO)
	var nearby:=feet.distance_to(cut)<130.
	var collected:=int(yard.truck.get("ice",0))+int(yard.pack.get("ice",0))
	var returned:=int(yard.printed.get("water",0))+int(delivered.get("ice",0))
	var supply:=0
	var work:=0
	for u:Dictionary in yard.units.values():
		if u.kind not in ["depot","dispatch","purifier"] or u.position.distance_to(cut)<148.:continue
		if u.stock.has("ice") or u.batch.has("ice"):
			returned+=u.stock.get("ice",0)+u.batch.get("ice",0)
			supply=u.id
		if yard.jobs.has(u.id) and yard.jobs[u.id].goal.has("water"):
			work=u.id
			returned+=1
	if not visited.has("Cold Cut"):
		if not rig and press and yard.frames<4 and feet.distance_to(yard.units[press].position)<216.:
			return _directive("Pack for Cold Cut","Collect more frames at the press. Four buy a miner and bank. Realign both arrays before a long shift.",_location(press))
		return _directive("Drive to Cold Cut","Take Kestrel beyond the quarry. Brake before the descent and park on the flat ice seam.",cut+Vector3.UP*1.6)
	if not rig and not returned and collected<2:
		return _directive("Drill the ice","Place a surface miner within 12 m of the parked rover. Solar power is scarce on the trench floor.",cut,"digger")
	if rig and not returned and (nearby or collected==0):
		var u:Dictionary=yard.units[rig]
		if collected>=9:
			return _directive("Climb out of Cold Cut","Take the ice to Landing Bench. The service lead retracts as you leave. Park beside your depot.",yard.field.site("Landing Bench")+Vector3.UP*2.)
		if not u.powered and u.deploy<=0. and u.stock.get("ice",0)<9-collected:
			return _directive("Supply the dark mine","Park within 12 m and inspect the miner. Choose Power from Kestrel. Add a bank to keep mining after you leave.",_location(rig))
		if u.stock.get("ice",0)<9-collected:
			return _directive("Fill the hold   %d / 9"%[collected+int(u.stock.get("ice",0))],"Use the shift clock to advance production. Nine loads cover this order. A tenth fits on the deck.",_location(rig))
		return _directive("Load Kestrel","Open Cargo at the miner. Select Use Kestrel and take the frozen feed. Leave the bank connected.",_location(rig))
	if not hearth:return _directive("Restore Hearth","Fit a pressure station to receive the order.",RECOMMENDED,"hearth")
	if collected>=2 and feet.distance_to(yard.units[hearth].position)>148.:
		return _directive("Return the ice","Drive to Landing Bench. Park within 12 m of the depot to unload.",_location(hearth,3.))
	var refinery:=yard.closest("purifier",feet)
	if work and not yard.jobs[work].completed:
		var job:Dictionary=yard.jobs[work]
		if not job.missing.is_empty():
			var item:String=job.missing[0]
			return _directive("Extend the machine row","Link a "+Catalog.noun(item).to_lower()+" to the last output. Check the machine row in Work orders.",_location(job.nodes.back()),item)
		if not job.raw.is_empty():
			var material:String=job.raw.keys()[0]
			return _directive("Feed the workshop","Bring "+Catalog.freight(material,job.raw[material])+" from "+Catalog.SEAMS[material]+". Deposit at the depot or connect a conveyor.",_location(work))
		if job.status.begins_with("Check ") or job.status.begins_with("Free ") or job.status=="Depot offline":
			return _directive("Workshop waiting",job.status+". Review the machine row at the depot.",_location(work))
		var quarters:=yard.closest("crew_wing",feet)
		if quarters and has_power("crew_wing"):
			return _directive("Processing   %d / %d"%[job.turns,job.total],"Monitor production from the depot. The shift clock can wait for finished cargo.",_location(work))
	elif not work and not yard.printed.has("water"):
		var hub:=supply if supply else yard.closest("depot",feet)
		if not hub:
			return _directive("Place a depot","Build next to Kestrel and leave space along the orange output for a row of machines.",_location(hearth),"depot")
		if collected>=2 and not supply:
			return _directive("Unload Kestrel","Park within 12 m of a depot. Open Cargo, choose Use Kestrel and deposit the ice.",_location(hub))
		if yard.units[hub].kind in ["depot","dispatch"]:
			if yard.Work.inspect(yard,hub).edges.is_empty():
				return _directive("Start a workshop","Connect the depot output to a new press with a conveyor. Open Work orders at the depot to plan the rest.",_location(hub),"press")
			return _directive("Order the crew supplies","Select Work orders at the depot. Review Beneath the Ice and start the order.",_location(hub))
	if not refinery:
		var depot:=yard.closest("depot",feet)
		return _directive("Set up ice processing","Keep two frozen loads intact for Hearth. Build an ice purifier with room for a press, furnace and precision cell.",_location(depot) if depot else _home(hearth),"purifier")
	if not yard.printed.has("water"):
		return _directive("Produce clean water","Deposit frozen feed at the purifier or supply it by conveyor. Check power if the cycle stalls.",_location(refinery))
	var room:=yard.closest("crew_wing",feet)
	if not room:
		return _directive("A room for Inez","Snap crew quarters to the rear collar of Hearth. Add generation for the workshop and furnace.",_location(hearth,3.),"crew_wing")
	if not has_power("crew_wing"):
		return _directive("Power the crew quarters","Check the collar breaker and supply an extra 1.45 kW for the room.",_location(room))
	if ready_to_travel():
		return _directive("Deliver at Hearth","Park Kestrel within 12 m of Hearth. Keep the ramp clear and sign for the supplies inside.",_home(hearth))
	if work and yard.jobs[work].completed and not pickup_list(work).is_empty():
		return _directive("Collect the crew supplies","Park within 12 m of the depot. In Cargo choose Use Kestrel, then Load current order.",_location(work))
	return _directive("Supply the crew wing","Plan the remaining goods at the field desk. Deliver finished parts, water and two frozen loads at Hearth.",_home(hearth))


func guidance(feet: Vector3) -> Dictionary:
	if _calculated==yard.time and _last_serial==yard.revision: return hint
	_calculated=yard.time
	_last_serial=yard.revision
	if yard.sandbox or postflight:
		hint=_directive("Open operations","Use Build for installations and the region map to choose a resource site.")
	elif yard.phase==1: hint=_opening(feet)
	elif yard.phase==2: hint=_ice(feet)
	else:
		var marker:=Vector3.INF
		if yard.phase==3 and consignments==0: marker=yard.field.site("Switchback Pass")
		elif yard.phase==4:
			marker=yard.field.site("Glass Flats" if not yard.printed.has("silica") else "Far Spur")
		elif yard.phase==5: marker=yard.field.site("Departure Terrace")
		hint=_directive(stage().name,stage().goal,marker)
	return hint


func snapshot() -> Dictionary:
	return {"delivered":delivered.duplicate(),"history":history.duplicate(true),"visited":visited.duplicate(),
		"routes":registered,"consignments":consignments,"backup":backup,"steady":steady,
		"crew":residents,"post":postflight,"underway":underway,"focused":focused}


func restore(data: Dictionary) -> void:
	delivered=data.delivered.duplicate()
	history=data.history.duplicate(true)
	visited=data.visited.duplicate()
	registered=data.routes
	consignments=data.consignments
	backup=data.backup
	steady=data.steady
	residents=data.crew
	postflight=data.post
	underway=data.underway
	focused=data.focused
	_calculated=-1.
