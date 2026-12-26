class_name ExpeditionOrders
extends RefCounted
## Orders accept physical deliveries and remember completed work. A remote
## inspection can never load a distant store or sign off a missing component.
const RangeSite:=preload("res://scripts/sim/flight_range.gd")
const Yard := preload("res://scripts/sim/yard.gd")
const Line := preload("res://scripts/sim/production.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Power := preload("res://scripts/sim/grid.gd")
const Bill:=preload("res://scripts/sim/bill.gd")
const STAGES := [
	{"name":"First Light","target":"hearth","goods":{"frame":12},
		"goal":"Establish a powered home. Press quarry feed into twelve new build frames and deliver them at Hearth.",
		"reward":"Thermal survey kit, purifier, furnace, precision cell and crew quarters"},
	{"name":"Beneath the Ice","target":"hearth","goods":{"ice":2,"water":6,"pad":2,"cable":2,"seal_kit":1,"toolkit":1},
		"goal":"Drive to an ice deposit. Return with frozen feed, purify water and prepare the crew wing for Inez.",
		"reward":"Inez, dispatch, field lab, transmission, rock storage, electrolysis and fuel cells"},
	{"name":"The Long Road","target":"crew_wing","goods":{"air_loop":1,"grow_bed":1,"oxygen":4,"water":6,"blanket":2,"railstock":1},
		"goal":"Register a route and run a supply trip by Tern. Staff the lab, cycle air and unpack the nursery.",
		"reward":"Sam, advanced optics, guidance, surface fission and orbital power"},
	{"name":"Long Shadow","target":"workshop","goods":{"glass":6,"titanium":4,"valves":2,"lenses":2,"tracking_kit":1,"cryoloop":1},
		"goal":"Establish silica and ilmenite production. Demonstrate backup generation with the crew online.",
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
var _seams:={}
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
var _target_site:=""
var _forecast_phase:=0
var _forecast_ore:={}
var _after_launch:=false
var _free_build:=false
var _last_goal := ""
var _suggested := ""


func setup(control: Yard) -> void:
	yard=control
	_seams.clear()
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
		elif total==RESERVE: announced.emit("Rover apron ready","Deliver at Hearth. Frame 3 releases Kestrel and frame 12 completes First Light.")
		elif total==12: announced.emit("Production target reached","Take the remaining order to Hearth.")


func stage() -> Dictionary:
	return STAGES[clampi(yard.phase-1,0,STAGES.size()-1)]


func title() -> String:
	if yard.sandbox: return "OPEN SURVEY"
	if postflight: return "AFTER DEPARTURE"
	return "%02d    /    %s"%[yard.phase,stage().name.to_upper()]


func pending(item: String) -> int:
	return maxi(0,int(stage().goods.get(item,0))-int(delivered.get(item,0)))


## The compact visor describes the current milestone, never a direction
## or a tool choice. Only a receipt uses the delivered-goods denominator.
func field_status() -> String:
	if yard.sandbox or postflight:return ""
	var site:=""
	match yard.phase:
		1:
			if not has_power("hearth"):return "Power Hearth"
			var pressed:int=yard.printed.get("frame",0)
			if pressed<12:return "Frames pressed    %d/12"%pressed
			site="Hearth frames"
		2:
			if not _drove_to_ice():return "Drive to an ice deposit"
			site="Hearth cargo"
		3:
			if registered==0:return "Open a freight route"
			if consignments==0:return "First Tern delivery"
			site="Crew wing cargo"
		4:
			var ores:=int(yard.printed.get("silica",0)>0)+int(yard.printed.get("ilmenite",0)>0)
			if ores<2:return "Silica and ilmenite    %d/2"%ores
			if backup<60.:return "Auxiliary power    %d/60 s"%floori(backup)
			site="Workshop cargo"
		5:
			site="Tanker cargo"
	var required:=0
	var remaining:=0
	for item:String in stage().goods:
		required+=stage().goods[item]
		remaining+=pending(item)
	if remaining:return "%s    %d/%d"%[site,required-remaining,required]
	for goal in requirements():
		if not goal[1]:return goal[0]
	return "Launch window open" if yard.phase==5 else "Order complete"


## A gross bill for the next order, using its default processes and no
## starting stock. Looking ahead never reserves a batch or unlocks a machine.
func next_order_loads(mineral:String) -> int:
	if yard.sandbox or postflight or yard.phase<1 or yard.phase>=STAGES.size():return 0
	if _forecast_phase!=yard.phase:
		var want:Dictionary=STAGES[yard.phase].goods.duplicate()
		if yard.phase==4:Line.add(want,range_parts(false))
		var plan:=Bill.new()
		plan.calculate(want,{},yard.phase+1)
		_forecast_ore=plan.raw.duplicate() if plan.missing.is_empty() else {}
		_forecast_phase=yard.phase
	return _forecast_ore.get(mineral,0)


func target(id: int) -> bool:
	if yard.sandbox or postflight or not yard.units.has(id): return false
	return yard.units[id].kind==stage().target


func station() -> int:
	return yard.closest(stage().target,Vector3.ZERO)


func pickup_list(id:int,cold:=false) -> Dictionary:
	var list:={}
	if postflight or yard.sandbox or not yard.units.has(id):return list
	var store:Dictionary=yard.units[id]
	if store.has("owner") or store.kind not in ["depot","dispatch"]:return list
	if yard.phase==5:
		var need:=flight_load(cold)
		for k:String in need:
			var n:=mini(need[k],store.stock.get(k,0))
			if n>0:list[k]=n
		return list
	for item:String in stage().goods:
		var units:=pending(item)-int(yard.truck.get(item,0))-int(yard.pack.get(item,0))
		if item=="frame":
			units=mini(units,int(yard.printed.get("frame",0))-int(delivered.get("frame",0))-int(yard.truck.get(item,0)))-yard.frames
		units=mini(units,store.stock.get(item,0))
		if units>0:list[item]=units
	return list


func range_parts(outstanding:=true) -> Dictionary:
	var kit:={}
	for kind:String in ["launch","gallery"]:
		if outstanding and yard.closest(kind,Vector3.ZERO):continue
		var parts:Dictionary=Catalog.CARDS[kind].parts
		Line.add(kit,parts)
	if outstanding:
		# The EVA pack and vehicle can each hold part of one kit.
		for k:String in kit.keys():
			kit[k]-=int(yard.pack.get(k,0))+int(yard.truck.get(k,0))
			if kit[k]<=0:kit.erase(k)
	return kit


func flight_load(cold:bool) -> Dictionary:
	# Keep the two cargoes independent. A kit and a vehicle may need the
	# same intermediate part so plan them together before any tool runs.
	var shipment:={} if cold else range_parts()
	for k:String in STAGES[4].goods:
		if k.ends_with("_liquid")!=cold:continue
		var amount:=pending(k)-int(yard.truck.get(k,0))-int(yard.pack.get(k,0))
		if amount>0:shipment[k]=amount
	return shipment


func ready_to_travel() -> bool:
	if yard.sandbox or postflight:return false
	var total:=0
	for item:String in stage().goods:
		var units:=pending(item)
		if units>int(yard.truck.get(item,0))+int(yard.pack.get(item,0)):return false
		total+=units
	return total>0


# Quote a single lift in manifest order. Leave overweight cases in place
# and keep looking for smaller items that fit the remaining payload.
func lift(id:int,by_truck:=true,cold:=false) -> Dictionary:
	var list:=pickup_list(id,cold)
	var capacity:=Yard.TRUCK_LIMIT if by_truck else Yard.PACK_LIMIT
	var free:=capacity-Line.mass(yard.truck if by_truck else yard.pack)
	var loadout:={}
	for item:String in list:
		if item=="frame" and not by_truck:
			loadout.frame=list.frame
			continue
		var kg:float=Catalog.CARGO[item].kg
		var n:=mini(list[item],floori(free/kg))
		if n>0:
			loadout[item]=n
			free-=kg*n
	return {"load":loadout,"available":Line.count(list),"count":Line.count(loadout)}


func load_order(id:int, feet:Vector3, rover:Vector3,cold:=false,by_truck:=true) -> int:
	last_error=""
	var ticket:=lift(id,by_truck,cold)
	if not ticket.available:
		last_error="No outstanding cargo to load here."
		return 0
	var here:=rover if by_truck else feet
	if here.distance_to(yard.units[id].position)>(Yard.DOCK_RADIUS if by_truck else Yard.PACK_RADIUS):
		last_error="Park Kestrel within 12 m of the depot." if by_truck else "Move within 10 m to load your pack."
		return 0
	if not ticket.count:
		last_error="Unload Kestrel first." if by_truck else "Unload your pack or switch to Kestrel."
		return 0
	var total:=0
	for item:String in ticket.load:
		var sent:=yard.take(id,item,feet,rover,by_truck,ticket.load[item])
		if sent>0:total+=sent
		else:last_error=yard.last_error
	return total


static func dock_distance(metres:float) -> float:
	# Never display 12.0 for a point just outside the 12 m limit.
	var rounded:=snappedf(metres,.1)
	return rounded if metres<=Yard.DOCK_RADIUS else maxf(rounded,Yard.DOCK_RADIUS+.1)


func dock_preview(plan:Dictionary) -> Dictionary:
	# Draw the range at either end of a possible order connection, even if
	# the engineer builds the depot first. The apron uses its feed point.
	if plan.is_empty() or yard.sandbox or postflight:return {}
	var target_kind:String=stage().target
	var placing_store:bool=plan.kind in ["depot","dispatch"]
	if not placing_store and plan.kind!=target_kind:return {}
	var nearest:={}
	var best:=55.
	for unit:Dictionary in yard.units.values():
		if placing_store:
			if unit.kind!=target_kind:continue
		elif unit.kind not in ["depot","dispatch"]:continue
		var receiver:Dictionary=unit if placing_store else plan
		var store:Dictionary=plan if placing_store else unit
		var at:=Catalog.receiving(receiver.kind,receiver.position,receiver.yaw)
		var gap:=at.distance_to(store.position)
		if gap>=best:continue
		best=gap
		nearest={"id":unit.id,"at":at if placing_store else store.position,"gap":gap,
			"metres":dock_distance(gap),"direct":gap<=Yard.DOCK_RADIUS,"code":Catalog.CARDS[unit.kind].code}
	return nearest


func pickup_hint(id:int,only:="",parked:=Vector3.INF) -> String:
	if not target(id):return ""
	var receiver:Dictionary=yard.units[id]
	var at:=Catalog.receiving(receiver.kind,receiver.position,receiver.get("yaw",0.))
	if parked.is_finite() and at.distance_to(parked)>Yard.DOCK_RADIUS:
		for item:String in stage().goods:
			if only!="" and only!=item:continue
			if pending(item)>0 and yard.truck.get(item,0)>0:
				return "Kestrel holds requested cargo. Park within 12 m of the receiving point."
	var best:=INF
	var near:Dictionary
	for u:Dictionary in yard.units.values():
		if u.kind not in ["depot","dispatch"] or u.has("owner"):continue
		var gap:=at.distance_to(u.position)
		if gap<=Yard.DOCK_RADIUS or gap>=best:continue
		for item:String in stage().goods:
			if only!="" and only!=item:continue
			if pending(item)>0 and u.stock.get(item,0)>0:
				if item=="frame" and yard.printed.get("frame",0)<=delivered.get("frame",0):continue
				best=gap
				near=u
				break
	if near.is_empty():return ""
	var label:="%.1f m"%dock_distance(best) if best<1000. else "%.2f km"%(best*.001)
	return "%s %02d is %s away. Collection range is 12 m. Load the order in Cargo."%[Catalog.CARDS[near.kind].code,near.id,label]


func _nearby(id: int, feet: Vector3, rover: Vector3) -> Array:
	var stores: Array=[]
	var site:Dictionary=yard.units[id]
	var p:=Catalog.receiving(site.kind,site.position,site.get("yaw",0.))
	if p.distance_to(feet)>Yard.DOCK_RADIUS: return stores
	stores.append(yard.pack)
	if p.distance_to(rover)<=yard.DOCK_RADIUS: stores.append(yard.truck)
	for u: Dictionary in yard.units.values():
		if u.kind in ["depot","dispatch"] and not u.has("owner") and p.distance_to(u.position)<=yard.DOCK_RADIUS: stores.append(u.stock)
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
		last_error=pickup_hint(id,only,rover)
		if last_error.is_empty():last_error="Bring the requested goods in your pack or park Kestrel within 12 m."
		return 0
	_calculated=-1.
	yard.changed.emit("transfer",id)
	requisition.emit()
	return received


func has_power(kind: String) -> bool:
	for u: Dictionary in yard.units.values():
		if u.kind==kind and u.powered: return true
	return false


func reserve_online() -> bool:
	var hub:=yard.closest("hearth",Vector3.ZERO)
	if not hub:return false
	for bank:Dictionary in yard.grid.bus_for(hub).banks:
		if bank.kind=="battery" and bank.powered:return true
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
				["Connect a bank to Hearth",reserve_online()],["Connect a depot",has_power("depot")],
				["Press twelve new frames",yard.printed.get("frame",0)>=12]]
		2:
			checks=[["Drive Kestrel to an ice deposit",_drove_to_ice()],
				["Power crew quarters",has_power("crew_wing")],["Run the purifier",yard.printed.get("water",0)>0]]
		3:
			checks=[["Survey a supply route",registered>0],["Deliver cargo by Tern",consignments>0],
				["Staff a working field lab",continuous(true)]]
		4:
			checks=[["Extract silica from a deposit",yard.printed.get("silica",0)>0],
				["Mine ilmenite",yard.printed.get("ilmenite",0)>0],
				["Use auxiliary power   %d / 60 s"%mini(60,floori(backup)),backup>=60.]]
		5:
			var apron:=station()
			var room:=yard.closest("gallery",Vector3.ZERO)
			var sec:=checkout()
			checks=[["Power the launch apron",has_power("launch")],
				["Pressurise G01",room>0 and yard.units[room].powered and yard.units[room].pressure>=Yard.Pressure.SAFE],
				["Condition tanks   %d / 30 s"%floori(sec),apron>0 and RangeSite.ready(yard.units[apron])],
				["Clear the 155 m safety zone",apron>0 and RangeSite.exclusion(yard,apron).is_empty()],
				["Harvest a nursery crop",provisions!=null and provisions.harvests>0],
				["Sustain all crew   %d / 180 s"%mini(180,floori(steady)),steady>=180. and continuous()]]
	return checks


func signed() -> bool:
	return yard.phase==5 and not yard.sandbox and not postflight and Line.has_all(delivered,STAGES[4].goods)


func checkout() -> float:
	var id:=station() if yard.phase==5 else 0
	return yard.units[id].get("chilled",0.) if id else 0.


func set_conditioning(on:bool) -> bool:
	last_error=""
	var id:=station()
	if not id or yard.phase!=5 or yard.sandbox or postflight or underway:
		last_error="No available tanker."
		return false
	var u:Dictionary=yard.units[id]
	if on and not signed():
		last_error="Deliver all flight hardware and propellant at L01 first."
		return false
	if on and (u.deploy>0. or not u.enabled or u.fault):
		last_error="Enable L01 after installation."
		return false
	if on==u.get("conditioning",false):return true
	u.conditioning=on
	u.chilled=0.
	yard.rebuild()
	yard.changed.emit("conditioning",id)
	return true


func block_reason() -> String:
	if not signed():
		var dry:=0
		for k:String in stage().goods:
			if not k.ends_with("_liquid"):dry+=pending(k)
		var fuel:=pending("hydrogen_liquid")+pending("oxygen_liquid")
		if not dry:return "Deliver the remaining %s at L01."%Catalog.counted(fuel,"propellant load")
		return "Still needed at L01   /   %s and %s."%[Catalog.counted(dry,"dry part"),Catalog.counted(fuel,"propellant load")]
	var apron:=station()
	if not apron:return "Reinstall the departure apron."
	var u:Dictionary=yard.units[apron]
	if not u.get("conditioning",false):return "Start tank conditioning at L01 or G01."
	if not u.powered:return "L01 needs 19.6 kW. Pause industry, add a parallel bank or upgrade F40 cooling."
	if not RangeSite.ready(u):return "Hold power at L01 for %s."%Catalog.counted(ceili(RangeSite.CHECKOUT-checkout()),"more second")
	var zone:=RangeSite.exclusion(yard,apron)
	if zone!="":return zone
	if not has_power("gallery"):return "Power the observation gallery."
	if yard.units[yard.closest("gallery",Vector3.ZERO)].pressure<Yard.Pressure.SAFE:return "Wait for gallery pressure."
	if not provisions or provisions.harvests<1:return "Harvest a crop at the nursery."
	if not continuous():return _crew_watch().note
	if steady<180.:return "Hold the watch for %s."%Catalog.counted(ceili(180.-steady),"more second")
	return ""


func disconnect_ground() -> void:
	# Only the ignition interlock can release this load while the controls
	# are reserved. Subsequent power loss cannot recall a flying vehicle.
	if not underway or not signed():return
	var id:=station()
	if not id:return
	yard.units[id].conditioning=false
	yard.units[id].chilled=0.
	yard.rebuild()
	yard.changed.emit("conditioning",id)


func complete_flight() -> bool:
	# The orbital controller signs once at separation. The ground
	# shipment remains auditable in history after surface play resumes.
	if not underway or not signed():return false
	underway=false
	set_conditioning(false)
	history.append({"phase":5,"time":yard.time,"goods":delivered.duplicate()})
	postflight=true
	focused=""
	_calculated=-1.
	yard.changed.emit("departure",station())
	return true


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


func _sites(item:String) -> Dictionary:
	if not _seams.has(item):
		var sites:={}
		for point:Vector3 in Catalog.deposits(yard.field,item):
			sites[Catalog.outcrop_name(yard.field,item,point)]=point
		_seams[item]=sites
	return _seams[item]


func _drove_to_ice() -> bool:
	for label:String in _sites("ice"):
		if label in visited:return true
	return false


## Prefer the player's pin, then the deposit underfoot, then an active
## extraction site. Keep the original landmark as the default suggestion.
func _deposit(item:String,feet:Vector3) -> String:
	var sites:=_sites(item)
	if sites.has(_target_site):return _target_site
	for label:String in sites:
		if feet.distance_to(sites[label])<130.:return label
	for label:String in sites:
		if yard.closest("digger",sites[label],48.):return label
	for label:String in sites:
		if label in visited:return label
	return Catalog.SEAMS[item]


func monitor(dt: float, position: Vector3, driving: bool, supplied: bool) -> void:
	if driving:
		for label in yard.field.SITES:
			if label not in visited and position.distance_to(yard.field.site(label))<62.:
				visited[label]=yard.time
		var ice:=_sites("ice")
		for label:String in ice:
			if label not in visited and position.distance_to(ice[label])<62.:
				visited[label]=yard.time
	if yard.phase>=4 and backup<60. and continuous():
		for net: Dictionary in yard.grid.nets.values():
			if provisions and yard.units[provisions.lab].bus!=net.id:continue
			if net.firm+net.backup+net.orbital+net.bridge>.04 and net.served>.25:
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
	if not yard.units.has(id):return RECOMMENDED
	return yard.units[id].position+Vector3.UP*h


func _solar_recovery(id:int) -> Dictionary:
	var bus:=yard.grid.bus_for(id)
	if bus.is_empty() or not bus.shed.has(id) or bus.arrays.is_empty():return {}
	var options:=yard.alignment(bus)
	if options.gain<Power.ALIGN_THRESHOLD:return {}
	var sites:="one array" if options.count==1 else "%d arrays"%options.count
	return _directive("Realign S01 / %02d"%options.id,
		"Use Face the Sun at this array or via Field desk. Grid %02d could gain %.1f kW from %s."%[bus.id,options.gain,sites],
		_location(options.id))


func _home(id: int) -> Vector3:
	if not yard.units.has(id):return RECOMMENDED
	var u: Dictionary=yard.units[id]
	for i in 3:
		var parent:int=u.get("parent",0)
		if not parent or not yard.units.has(parent):break
		u=yard.units[parent]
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
	if not reserve_online():
		for b:Dictionary in bus.banks:
			if b.kind!="battery":continue
			if b.deploy>0.:return _directive("Reserve bank unfolding","Let the bank come online. Check the storage total under Power.",_location(b.id))
			return _directive("Enable the reserve bank","Use the station switch on the bank connected to Hearth.",_location(b.id))
		return _directive("Wire the reserve bank","Use Power lead to link the bank to the habitat grid.",_location(bank),"wire")
	var relay:=yard.closest("mast",feet)
	if not relay: return _directive("Raise a survey relay","Leave a clear view across the base. Once powered, choose Survey mast on the tool wheel.",_location(h,3.),"mast")
	if not has_power("mast") and yard.units[relay].deploy<=0.:
		return _directive("Power the survey relay","Connect a live circuit. Inspect an array to check sunlight and reserves.",_location(relay),"wire")
	var depot:=yard.closest("depot",feet)
	if not depot: return _directive("Lay out a depot","Build a Harbor near the cabin. Change view while placing it to use the relay.",_location(h,3.),"depot")
	if yard.units[depot].deploy<=0. and not has_power("depot"):
		return _directive("Connect the depot","Run a lead to the main grid. Check that the Harbor breaker is closed.",_location(depot),"wire")
	if bus.arrays.size()<2 and yard.frames>=8:
		return _directive("Feed the quarry line","Add another array on clear ground. The miner and press need about 4 kW together.",_location(panel),"solar")
	var mine:=yard.closest("digger",feet)
	if not mine:
		var site:=_deposit("ore",feet)
		return _directive("Reach "+site,"Go to the seam and place a surface miner. Leave space at the orange output.",_sites("ore")[site]+Vector3.UP*.55,"digger")
	if yard.units[mine].bus!=yard.units[h].bus and not yard.units[mine].powered:
		return _directive("Supply the mine","Use Power lead on the miner, then select a connected machine at the landing site.",_location(mine),"wire")
	var press:=yard.closest("press",feet)
	if not press: return _directive("Place a sintering press","Aim 9 m beyond the orange end of the miner. The press snaps into line.",_location(mine)+Vector3.RIGHT.rotated(Vector3.UP,yard.units[mine].yaw)*9.-Vector3.UP*1.62,"press")
	if not yard.units[press].powered and yard.units[press].deploy<=0.:
		var grid:=yard.grid.bus_for(press)
		var recovery:=_solar_recovery(press)
		if not recovery.is_empty():return recovery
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
		var action:="The first 3 delivered unlock Kestrel." if due<RESERVE else "You can now drive Kestrel."
		return _directive("Press frames   %d / 12"%made,action+" Two quarry loads make a frame. Wait at the field desk.",_location(press))
	if mini(made-due,yard.frames)>0:
		var help:="Choose Deliver cargo. The first 3 frames release Kestrel. Deliver 12 in total for First Light."
		if due>=RESERVE:help="Kestrel is ready. Choose Deliver cargo to finish the order of 12 frames."
		return _directive("Deliver at Hearth",help,_home(h))
	return _directive("Collect build frames","Inspect the press and take the finished frames into the field kit.",_location(press))


func _ice(feet:Vector3) -> Dictionary:
	var label:=_deposit("ice",feet)
	var cut:Vector3=_sites("ice")[label]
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
	if not _drove_to_ice():
		if not rig and press and yard.frames<4 and feet.distance_to(yard.units[press].position)<216.:
			return _directive("Pack for the ice run","Collect more frames at the press. Four buy a miner and bank. Realign both arrays before a long shift.",_location(press))
		return _directive("Drive to "+label,"Take Kestrel to an ice deposit. Use the scanner to choose another route. Park on the flat seam.",cut+Vector3.UP*1.6)
	if not rig and not returned and collected<2:
		return _directive("Drill the ice","Place a surface miner within 12 m of the parked rover. Check local sunlight before relying on solar power.",cut,"digger")
	if rig and not returned and (nearby or collected==0):
		var u:Dictionary=yard.units[rig]
		if collected>=9:
			return _directive("Return with the ice","Take the ice to Landing Bench. The service lead retracts as you leave. Park beside your depot.",yard.field.site("Landing Bench")+Vector3.UP*2.)
		if not u.powered and u.deploy<=0. and u.stock.get("ice",0)<9-collected:
			return _directive("Supply the ice mine","Park within 12 m and inspect the miner. Choose Power from Kestrel. Add a bank to keep mining after you leave.",_location(rig))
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
	var cargo:=_deliveries(feet,work)
	if not cargo.is_empty():return cargo
	return _directive("Supply the crew wing","Plan the remaining goods at the field desk. Deliver finished parts, water and two frozen loads at Hearth.",_home(hearth))


func _frame_source(feet:Vector3) -> int:
	var ready:=0
	var radius:=INF
	for u:Dictionary in yard.units.values():
		if u.kind not in ["press","depot","dispatch"] or u.has("owner"):continue
		if u.stock.get("frame",0)<1:continue
		var d:float=u.position.distance_to(feet)
		if d<radius:
			radius=d
			ready=u.id
	return ready


func _workshop_at(feet:Vector3) -> int:
	var hub:=0
	var tools:=0
	for u:Dictionary in yard.units.values():
		if u.kind not in ["depot","dispatch"]:continue
		var count:int=yard.Work.inspect(yard,u.id).edges.size()
		if count>tools:
			tools=count
			hub=u.id
	return hub if hub else yard.closest("depot",feet)


func _freight_entrance(feet:Vector3,goal:int) -> Dictionary:
	var unit:Dictionary=yard.units[goal]
	var destination:="Hearth" if unit.kind=="hearth" else Catalog.noun(unit.kind)
	var heading:="Deliver at "+destination
	var deck:=false
	for item:String in stage().goods:
		if pending(item)>yard.pack.get(item,0) and yard.truck.has(item):
			deck=true
			break
	if deck and not yard.in_reach(unit.position):
		return _directive(heading,"Park within 12 m of "+Catalog.CARDS[unit.kind].code+". Leave the entrance ramp clear. You can transfer directly from the deck.",_location(goal))
	# The lab and crew wing are two separate freight destinations, but
	# all three rooms share the same entrance on the forward end of H01.
	var room:=unit
	for i in 3:
		if Yard.Foundation.inside(feet,Yard.Foundation.collision_area(room),-.36):
			return _directive(heading,"Use Deliver cargo at the "+destination.to_lower()+" console. The transfer includes loads on the parked rover.",_location(goal))
		if not room.get("parent",0):break
		room=yard.units[room.parent]
	var approach:="Kestrel is in range. " if deck else ""
	approach+="Enter Hearth and sign for the shipment."
	if unit.kind!="hearth":approach+=" Go through to "+Catalog.CARDS[unit.kind].code+"."
	return _directive(heading,approach,_home(goal))


func _deliveries(feet:Vector3,hub:int) -> Dictionary:
	var goal:=station()
	if not goal:return {}
	if ready_to_travel():
		return _freight_entrance(feet,goal)
	# Releasing a finished row removes the job ticket, not its pallets.
	# Count free goods at every depot. Never suggest raiding a running
	# process for an intermediate which happens to be on the manifest.
	var target_unit:Dictionary=yard.units[goal]
	var at:=Catalog.receiving(target_unit.kind,target_unit.position,target_unit.get("yaw",0.))
	var room:=Catalog.noun(target_unit.kind).to_lower()
	var billed:={}
	var hand:=0
	var deck:=0
	for item:String in stage().goods:
		var due:=pending(item)
		if due<=0:continue
		billed[item]=due
		hand+=mini(due,yard.pack.get(item,0))
		deck+=mini(maxi(0,due-yard.pack.get(item,0)),yard.truck.get(item,0))
	if billed.is_empty():return {}
	var in_range:=feet.distance_to(at)<=Yard.DOCK_RADIUS
	if in_range and (hand or (deck and yard.in_reach(at))):
		return _directive("Present cargo","Use Deliver cargo at the "+room+" console. Partial loads count.",_location(goal))
	var ready:=yard.pack.duplicate()
	Line.add(ready,yard.truck)
	var landed:=yard.pack.duplicate()
	if yard.in_reach(at):Line.add(landed,yard.truck)
	var nearest:=0
	var dist:=INF
	var direct:=0
	var finished:=false
	for u:Dictionary in yard.units.values():
		if u.kind not in ["depot","dispatch"] or u.has("owner"):continue
		var ticket:Dictionary=yard.jobs.get(u.id,{})
		if not ticket.is_empty() and not ticket.completed:continue
		Line.add(ready,u.stock)
		if u.position.distance_to(at)<=Yard.DOCK_RADIUS:
			Line.add(landed,u.stock)
			if not pickup_list(u.id).is_empty():direct=u.id
			continue
		var d:float=feet.distance_squared_to(u.position)
		if pickup_list(u.id).is_empty():continue
		if u.id==hub and not ticket.is_empty():finished=true
		if d<dist:
			nearest=u.id
			dist=d
	if direct and Line.has_all(landed,billed):
		return _directive("Sign for the order","The stores are within 12 m. Use Deliver cargo at the "+room+" console.",_location(goal))
	if not finished and not Line.has_all(ready,billed):return {}
	if direct and in_range:
		return _directive("Present cargo","A nearby depot can supply part of the order. Use Deliver cargo at the "+room+" console.",_location(goal))
	if hand or deck:return _freight_entrance(feet,goal)
	if not nearest:return {}
	var via:="In Cargo, choose Load current order. Use the pack for short trips or park Kestrel within 12 m."
	if lift(nearest,false).count==0:
		via="Park within 12 m. In Cargo, choose Use Kestrel and Load current order. Unload spare cargo if the deck is full."
	return _directive("Collect from "+Catalog.CARDS[yard.units[nearest].kind].code+" %02d"%nearest,via,_location(nearest))


func _manufacture(feet:Vector3,hub:int) -> Dictionary:
	var site:Dictionary=yard.units[hub]
	var job:Dictionary=yard.jobs.get(hub,{})
	if job.is_empty():
		return _directive("Prepare "+stage().name,"Use Work orders at the head of the machine row. Review the ingredients, then start the order.",_location(hub))
	if job.completed:return _directive("Check the delivery","Collect the products and release the row in Work orders to start a new batch.",_location(hub))
	if not job.missing.is_empty():
		var kind:String=job.missing[0]
		return _directive("Extend the machine row","Use a conveyor to connect the "+Catalog.noun(kind).to_lower()+" to the last tool. Keep each station powered.",_location(job.nodes.back()),kind)
	if job.get("stall","") in ["line","power"]:
		if job.status.begins_with("Free "):
			return _directive("Make space for finished parts",job.status+". Collect surplus stock or upgrade the depot. Work resumes automatically.",_location(hub))
		if job.status.begins_with("Conveyor "):
			return _directive("Restart the conveyor",job.status+". Open Links to restore the line.",_location(hub))
		if job.stall=="power":
			for id:int in job.nodes:
				var machine:Dictionary=yard.units[id]
				if machine.duty=="surplus":
					return _directive("P06 %02d needs surplus power"%id,"Set Reaction power to Full rate at the electrolyser, or wait for spare power after charging.",_location(id))
		var affected:=hub
		for id:int in job.nodes:
			if not yard.units[id].powered:
				affected=id
				break
		var blocked:Dictionary=yard.units[affected]
		if not blocked.enabled:
			return _directive("Enable "+Catalog.CARDS[blocked.kind].code+" / %02d"%affected,
				"The workshop row needs this station. Close its switch locally or through a relay.",_location(affected))
		if blocked.fault:
			return _directive("Service the workshop",job.status+". Inspect the station or request a remote service cycle.",_location(affected))
		var recovery:=_solar_recovery(affected)
		if not recovery.is_empty():return recovery
		var grid:=yard.grid.bus_for(affected)
		var note:String=job.status+". Check the grid or use the Kestrel lead."
		if not grid.arrays.is_empty() and grid.solar<.01 and grid.firm<.01:
			note=job.status+". Check array shadows. Wait for sunlight in Shift clock or plug in Kestrel."
		elif provisions and provisions.lamps and provisions.harvests and provisions.stock.nutrient==0 and not provisions.growing and provisions.lab in grid.members:
			note=job.status+". The idle nursery uses %.2f kW. Switch off grow lights in Life support."%provisions.lamp_kw()
		return _directive("Restore workshop power",note,_location(affected))
	# Keep a player's chosen haul foremost when several ingredients are
	# missing. A manifest ready to unload takes priority over a new detour.
	var needed:Array=job.raw.keys()
	var preferred:=""
	for item:String in needed:
		if not Catalog.SEAMS.has(item):continue
		var label:=_deposit(item,feet)
		if yard.truck.get(item,0)+yard.pack.get(item,0)>0:
			preferred=item
			break
		if label==_target_site or feet.distance_to(_sites(item)[label])<110.:preferred=item
	if preferred:
		needed.erase(preferred)
		needed.push_front(preferred)
	for item:String in needed:
		if not Catalog.SEAMS.has(item):continue
		var site_name:=_deposit(item,feet)
		var source:Vector3=_sites(item)[site_name]
		var held:int=yard.truck.get(item,0)+yard.pack.get(item,0)
		if held:
			return _directive("Supply the workshop","Unload "+Catalog.noun(item).to_lower()+" at the depot. Park Kestrel within 12 m to transfer directly.",_location(hub))
		var miner:=yard.closest("digger",source,60.)
		if miner:
			var drill:Dictionary=yard.units[miner]
			if not drill.enabled and not drill.stock.get(item,0):
				return _directive("Restart extraction","The miner at "+site_name+" is switched off. Restore it at the local console or a powered relay.",_location(miner))
			var served:=false
			for link:Dictionary in yard.lines.values():
				if link.a==miner and link.b==hub and link.enabled and drill.powered:served=true
			if served:continue
		for u:Dictionary in yard.units.values():
			if u.id!=hub and u.kind in ["depot","dispatch"] and u.stock.has(item) and not yard.jobs.has(u.id):
				return _directive("Transfer "+Catalog.noun(item).to_lower(),"Collect the waiting load at "+Catalog.noun(u.kind)+". Deliver it to the workshop depot by hand, rover or conveyor.",_location(u.id))
		if miner and feet.distance_to(source)<110.:
			var pick:Dictionary=yard.units[miner]
			if not pick.powered and not pick.stock.has(item):
				return _directive("Power the mine","Connect a local supply or park Kestrel within 12 m and select its service lead at the miner.",_location(miner))
			return _directive("Collect "+Catalog.noun(item).to_lower(),"Load at the miner or its depot. Allow "+str(job.raw[item])+" pallets for this order.",_location(miner))
		return _directive("Supply from "+site_name,"The workshop needs "+Catalog.freight(item,job.raw[item])+". Use a local mine and haul the loads to the depot.",source+Vector3.UP*1.5,"digger")
	if not site.powered or not job.get("stall","").is_empty() and job.stall!="idle":
		return _directive("Workshop waiting",job.status+". Check power, supplies and the last machine in the row.",_location(hub))
	return _directive("Processing   %d / %d"%[job.turns,job.total],"Inspect the depot to advance to the next interruption, or work on the rest of your network.",_location(hub))


func _road(feet:Vector3) -> Dictionary:
	var room:=station()
	if not room:return _directive("Restore the crew quarters","Extend the rear collar of Hearth. Keep the pressurised connection to the lab.",_location(yard.closest("hearth",feet)),"crew_wing")
	var lab:=yard.collar(room)
	var hub:=_workshop_at(feet)
	var field:Vector3=_sites("ice")[_deposit("ice",feet)]
	var dock:=yard.closest("depot",field,100.)
	var rig:=yard.closest("digger",field,60.)
	var source:=_frame_source(feet)
	var task:Dictionary=yard.jobs.get(hub,{})
	var plant:=yard.closest("dispatch",Vector3.ZERO)
	if not hub:
		return _directive("Establish a workshop","Build a depot and connect a press, purifier, furnace and precision cell by conveyor.",_home(room),"depot")
	if not lab and feet.distance_to(field)>145.:
		if source and yard.available_frames(yard.units[room].position)<10:
			return _directive("Collect frames for the lab","Ten structural frames buy a W03. Start work on the road exchange while the frame line runs.",_location(source))
		return _directive("A workshop for Inez","Extend the free rear collar of C02 with a field lab. Allow 2.64 kW for its equipment.",_location(room,3.),"workshop")
	if not consignments:
		if not yard.fleet.lines.is_empty():
			var service:Dictionary=yard.fleet.lines.values()[0]
			var station_id:=yard.fleet.where(service)
			if not service.enabled or service.warned:
				return _directive("Check Tern %02d"%service.id,service.status+". Open Road freight at either stop. Check the charger and the handling equipment.",_location(station_id))
			if service.status.begins_with("Waiting for"):
				return _directive("Supply Tern %02d"%service.id,service.status+". Feed the bay by conveyor or deposit cargo. Check the minimum load in Manifest.",_location(station_id))
			return _directive("Tern %02d   /   %s"%[service.id,service.status],"Use Service to wait for a delivery. The crew needs the first loaded run to reach its other stop.",yard.fleet.pose(service).origin+Vector3.UP*4.)
		if feet.distance_to(field)<110.:
			if not rig:
				return _directive("Open the ice seam","Place a miner and power it before building the return depot.",field,"digger")
			if not dock:
				var u:Dictionary=yard.units[rig]
				return _directive("A loading stop at the ice mine","Build a Harbor depot 9 m beyond the mine outlet. Keep 10 m clear along its marked front for the truck.",u.position+Vector3.RIGHT.rotated(Vector3.UP,u.yaw)*9.,"depot")
			if not yard.units[dock].powered:
				return _directive("Power the loading stop","Connect the depot to a bank or use two T12 pylons to reach a working supply up to 1.4 km away.",_location(dock),"wire")
			var connected:=false
			for link:Dictionary in yard.lines.values():
				if link.a==rig:connected=true
			if not connected:
				return _directive("Load the return bay","Connect the miner to Harbor. Keep some ice in Kestrel if the workshop needs it for the drive kit.",_location(rig),"rail")
		if not plant:
			if not task.is_empty() and task.goal.has("hauler") and not task.completed:
				return _manufacture(feet,hub)
			if yard.missing(Catalog.CARDS.dispatch.parts,yard.units[hub].position)!="":
				return _directive("Build the road set","At your workshop depot choose Work orders, Installation parts, then Road exchange and Tern. Keep 9 frames for the gantry.",_location(hub))
			if yard.frames<9 and source:return _directive("Prepare nine frames","Collect frames at the press. The drive kit and installation parts can stay at a depot within 22 m of the site.",_location(source))
			return _directive("Raise the road exchange","Build A04 within 22 m of the parts depot and near your earlier drive. Aim its open lane along the approach.",_location(hub),"dispatch")
		if not yard.fleet.kit(plant):
			return _directive("Supply the Tern drive kit","Order a drive kit in Installation parts. Store it within 22 m of A04 or carry it to the control panel.",_location(hub))
		if not dock:
			return _directive("Prepare an ice shuttle","Set up a depot on the ice route or choose any other freight stop. Pass within 30 m of both stops in Kestrel.",field+Vector3.UP*1.5)
		return _directive("Commission a Tern","Inspect Road freight at A04. Select the mine depot, check the survey and set the return load before signing.",_location(plant))
	if not continuous(true):
		if lab and provisions and (provisions.stock.water==0 or provisions.stock.oxygen==0):
			return _directive("Replenish the crew","Use Life support to stock water and oxygen. Keep the quarters and lab pressurised.",_home(room))
		return _directive("Staff the field lab","Keep Hearth, quarters, the lab and relay powered. Wait for Inez to reach the lab and check air pressure.",_location(lab if lab else room))
	var cargo:=_deliveries(feet,hub)
	if not cargo.is_empty():return cargo
	return _manufacture(feet,hub)


func _crew_watch() -> Dictionary:
	if provisions and provisions.aboard<provisions.enrolled:
		return _directive("Welcome the new watch","Keep the airlock clear and the pumps powered while the radio check finishes.",_home(provisions.hub))
	if provisions and not provisions.supplied:
		if not provisions.stock.meals:
			return _directive("Restart food production","Keep water and nutrient solution in Life support. Switch on the 1.86 kW nursery lights for a harvest.",_location(provisions.lab))
		return _directive("Replenish the crew","Supply water and oxygen from a nearby depot or carry them to Life support in the crew wing.",_location(provisions.wing))
	for kind in ["hearth","crew_wing","workshop","mast"]:
		if has_power(kind):continue
		var stake:=yard.closest(kind,Vector3.ZERO)
		if not stake:return _directive("Replace "+Catalog.noun(kind).to_lower(),"The watch depends on connected rooms and a working relay.",_home(station()),kind)
		var u:Dictionary=yard.units[stake]
		if not u.enabled:return _directive("Restore "+Catalog.noun(kind).to_lower(),"Switch it on at the console or through a powered survey relay.",_location(stake))
		var recovery:=_solar_recovery(stake)
		if not recovery.is_empty():return recovery
		return _directive("Restore the watch","Check power at "+Catalog.noun(kind)+". Isolate industrial loads or plug in Kestrel to keep the pumps online.",_location(stake),"wire")
	return _directive("Repressurise the crew wing","Wait for the pumps to recover and inspect the airlock. Life support shows the current watch.",_home(station()))


func _backup_supply(feet:Vector3,hub:int) -> Dictionary:
	# The same physical dispatch used by monitor determines which, if any,
	# generation is reaching the inhabited string.
	var room:=station()
	if not room:return _crew_watch()
	var crew_grid:Dictionary=yard.grid.bus_for(room)
	var nearest:=0
	for kind in ["fission","receiver","cell","iris"]:
		for u:Dictionary in yard.units.values():
			if u.kind!=kind:continue
			if u.bus==crew_grid.id and u.enabled and not u.fault and u.deploy<=0.:
				if not continuous():return _crew_watch()
				if crew_grid.firm+crew_grid.backup+crew_grid.orbital+crew_grid.bridge>.04:
					return _directive("Auxiliary supply   %d / 60 s"%floori(backup),"Keep generators connected to the crew circuit under load. Progress holds between passes.",_location(u.id))
				if u.kind=="cell":
					if u.duty=="water_full":return _directive("Drain the fuel cell","Move the water pallets to storage so the cell can deliver power.",_location(u.id))
					if Yard.Generator.reserve_kj(u)<=0.:
						return _directive("Charge the fuel cell","Load two oxygen and two hydrogen for 60 s. Leave some generation online. The cell starts after reserve banks.",_location(u.id))
				if u.kind=="iris":
					return _directive("Bridge a shadow","Collect heat in sunlight, then power the crew from the reserve during shade. Direct light alone does not count.",_location(u.id))
				if u.kind=="receiver":
					return _directive("Acquire Meridian","Inspect the receiver’s pass forecast. Check the sky for obstructions, then wait for contact.",_location(u.id))
				return _directive("Put auxiliary power to work","The grid already covers its loads. Run industry or wait for shade. Keep the crew wing on the same grid.",_location(u.id))
			if not nearest or feet.distance_to(u.position)<feet.distance_to(_location(nearest)):nearest=u.id
	if nearest:
		var remote:Dictionary=yard.units[nearest]
		if remote.deploy>0.:return _directive("Power plant deploying","Check the local reserve before connecting the crew circuit.",_location(nearest))
		if not remote.enabled or remote.fault:return _directive("Restore auxiliary power","Inspect "+Catalog.noun(remote.kind).to_lower()+" and enable its breaker.",_location(nearest))
		if remote.position.distance_to(_location(room))>185.:
			return _directive("Transmit power to Hearth","Connect T12 towers at both ends. Choose Lay trunk on either tower to span up to 1.4 km. A relay carries commands.",_location(nearest),"pylon")
		return _directive("Connect the crew grid","The generator is on a separate circuit. Use a power lead to the grid serving the field lab.",_location(nearest),"wire")
	var kit:Dictionary=yard.pack.duplicate()
	Line.add(kit,yard.truck)
	if Line.has_all(kit,Catalog.CARDS.fission.parts):
		var destination:=yard.field.site("Switchback Pass")
		if Yard.Foundation.xz(feet).length()>1000.:destination=feet
		return _directive("Site the F40 lander","Stay 1 km from habitation. Bring 18 frames and park within 12 m of the pad. Allow three more frames per T12.",destination,"fission")
	if Line.has_all(kit,Catalog.CARDS.iris.parts):
		return _directive("Place the Iris dish","Choose a high spot with a clear solar arc. Connect it to the inhabited grid and save heat for the next shadow.",_location(room),"iris")
	if Line.has_all(kit,Catalog.CARDS.receiver.parts):
		return _directive("Raise a Meridian receiver","Keep a clear arc above the array. Connect the receiver and storage to the inhabited grid.",_location(room),"receiver")
	if hub and yard.jobs.has(hub):
		var job:Dictionary=yard.jobs[hub]
		for kind in ["fission","receiver","iris"]:
			if not Line.has_all(job.goal,Catalog.CARDS[kind].parts):continue
			if not job.completed:return _manufacture(feet,hub)
			return _directive("Collect the "+Catalog.CARDS[kind].code+" kit","Choose Cargo at the workshop depot. Load the complete installation kit or take it in your pack.",_location(hub))
	return {}


func _shadow(feet:Vector3) -> Dictionary:
	var hub:=_workshop_at(feet)
	var shipment:=_deliveries(feet,hub)
	if not shipment.is_empty():return shipment
	if hub and yard.jobs.has(hub) and not yard.jobs[hub].completed:
		for item:String in yard.jobs[hub].raw:
			if not Catalog.SEAMS.has(item):continue
			if yard.pack.get(item,0)+yard.truck.get(item,0)>0 or _sites(item).has(_target_site):
				return _manufacture(feet,hub)
	if backup<60.:
		var supply:=_backup_supply(feet,hub)
		if not supply.is_empty():return supply
	if not hub:
		return _directive("Rebuild the workshop","Use a depot and a conveyor row to request hardware and process new minerals.",_home(station()),"depot")
	if yard.jobs.has(hub) and not yard.jobs[hub].completed:
		return _manufacture(feet,hub)
	for item in ["silica","ilmenite"]:
		if yard.printed.get(item,0)>0:continue
		var site_name:=_deposit(item,feet)
		var point:Vector3=_sites(item)[site_name]
		var mine:=yard.closest("digger",point,60.)
		if mine:
			var u:Dictionary=yard.units[mine]
			if not u.powered:
				return _directive("Power the "+site_name+" mine","Plug in Kestrel or build a local circuit. The mine can work while you are away.",_location(mine),"wire")
			return _directive("Run the first batch","Check the miner for output. Bring loads to the workshop by rover or commission a Tern route.",_location(mine))
		if feet.distance_to(point)<120.:
			return _directive("Extract "+Catalog.noun(item).to_lower(),"Place M01 on the seam. Connect a local supply or park Kestrel within 12 m and feed the grid.",point,"digger")
		return _directive("Survey "+site_name,"Load frames for a mine and power. Drive a supply path or transport "+Catalog.noun(item).to_lower()+" in Kestrel. Review Long Shadow at the depot.",point,"digger")
	if backup<60.:
		return _directive("Prove auxiliary power","Supply the crew grid with a P08, F40, O11 or stored heat from C16. Find the kits in Work orders.",_location(hub))
	return _manufacture(feet,hub)


func _site_bearing(feet:Vector3,pad:int,room:int) -> Dictionary:
	if not room:
		var places:=RangeSite.hints(yard,pad)
		var label:="a clear bench"
		var point:=_location(pad)
		var shortest:=INF
		for v:Dictionary in places:
			var m:=feet.distance_to(v.position)
			if v.behind:m+=800.
			if v.label==_target_site:m=-1.
			if m<shortest:
				label=v.label
				point=v.position
				shortest=m
		var guide:=_directive("Site the observation gallery","Choose "+label+" or another clear view 180–420 m from L01. G01 needs seven frames and 2.4 kW.",point,"gallery")
		if not places.is_empty():guide.shelf=label
		return guide
	var g:Dictionary=yard.units[room]
	var entry:Vector3=g.position+Vector3(0,1.5,-7.2).rotated(Vector3.UP,g.yaw)
	if g.deploy>0.:return _directive("Deploying the gallery","Give the pressure shell time to settle before entering the airlock.",entry)
	if not g.enabled or not g.powered:
		return _directive("Power the gallery","Connect 2.4 kW for the airlock and instruments. Run a lead up to 185 m or extend a T12 trunk.",_location(room),"wire")
	if g.pressure<Yard.Pressure.SAFE:
		return _directive("Pressurising   %d%%"%floori(g.pressure*100.),"Keep the pumps powered. Step into the lock once pressure stabilises.",entry)
	var inside:=Yard.Foundation.inside(feet,Yard.Foundation.collision_area(g),-.25)
	return _directive("Go for departure" if qualified() else "Open flight control",
		"Inspect G01 by the telescope. Review the status board and start the departure sequence." if inside else
		"Enter G01 through the rear airlock. Operate the flight console from inside the pressure shell.",
		Catalog.panel(g) if inside else entry)


func _range_watch(feet:Vector3,pad:int,room:int) -> Dictionary:
	var u:Dictionary=yard.units[pad]
	if not continuous():return _crew_watch()
	if not provisions or not provisions.harvests:
		return _directive("Bring in a crop","Supply water and nutrients in Life support. Run the grow lights through one harvest.",_location(yard.closest("workshop",feet)))
	if not room:return _site_bearing(feet,pad,room)
	if not yard.units[room].powered:return _site_bearing(feet,pad,room)
	var warning:=RangeSite.exclusion(yard,pad)
	if warning!="":
		var point:=yard.fleet.rover if warning.begins_with("Park") else _location(pad)
		return _directive("Clear the apron",warning+" Leave the ramp clear and move toward G01.",point)
	if not u.get("conditioning",false):return _site_bearing(feet,pad,room)
	if not u.powered:
		return _directive("Restore cooling power","L01 needs 19.6 kW. Pause industry, check the trunk, upgrade F40 cooling or add a parallel bank.",_location(pad),"wire")
	if checkout()<RangeSite.CHECKOUT:
		return _directive("Conditioning   %d / 30 s"%floori(checkout()),"Keep L01 supplied with 19.6 kW. Use G01 to monitor power and hold the launch.",_location(room))
	if steady<180.:
		return _directive("Sustain the watch   %d / 180 s"%floori(steady),"Keep all three crew supplied and power the occupied rooms and relay.",_location(room))
	return _site_bearing(feet,pad,room)


func _departure(feet:Vector3) -> Dictionary:
	var pad:=station()
	var room:=yard.closest("gallery",feet)
	var stock:=yard.truck.duplicate()
	Line.add(stock,yard.pack)
	var terrace:=yard.field.site(RangeSite.SITE)
	if not pad and Line.has_all(stock,Catalog.CARDS.launch.parts):
		if feet.distance_to(terrace)>82.:
			return _directive("Drive to Departure Terrace","Bring 29 frames for L01 and G01. Budget three more per T12 and link pylons within 1.4 km as you go.",terrace)
		return _directive("Build the departure apron","Place L01 within 55 m. Park Kestrel outside the slab and within 12 m of the inspection platform.",terrace,"launch")
	if pad:
		var u:Dictionary=yard.units[pad]
		var stand:=Catalog.receiving("launch",u.position,u.yaw)
		for k:String in stage().goods:
			if pending(k)>0 and stock.get(k,0)>0:
				if feet.distance_to(stand)>12. or yard.truck.has(k) and not yard.in_reach(stand):
					return _directive("Haul cargo to L01","Use the Freight map to mark the apron. Park within 12 m of the stand by the short ramp.",stand)
				return _directive("Deliver to Harrier","Walk up the ramp. Inspect the panel and choose Deliver cargo to sign for the parts or propellants.",Catalog.panel(u))
		if not room and Line.has_all(stock,Catalog.CARDS.gallery.parts):
			return _site_bearing(feet,pad,room)
		if signed() and room:return _range_watch(feet,pad,room)
	var hub:=_workshop_at(feet)
	if not hub:
		return _directive("Set up the flight workshop","Feed a conveyor row from a powered depot. Add electrolysis and cryogenic processing for the second run.",_location(yard.closest("workshop",feet)),"depot")
	var job:Dictionary=yard.jobs.get(hub,{})
	if not job.is_empty() and not job.completed:return _manufacture(feet,hub)
	var cold:=flight_load(false).is_empty()
	var need:=flight_load(cold)
	if Line.has_all(yard.units[hub].stock,need) and not need.is_empty():
		return _directive("Load propellants" if cold else "Load flight hardware",
			"Choose Cargo, Use Kestrel and Load propellants. Take the dewars to L01." if cold else
			"Choose Cargo, Use Kestrel and Load flight hardware. The first run includes both site kits. Take 29 frames separately.",_location(hub))
	if not job.is_empty():return _manufacture(feet,hub)
	if cold:
		return _directive("Prepare the propellant run","Select Propellant run in Work orders. Add an electrolyser and P09 to the row. Allow 13 kW for P09 alone.",_location(hub))
	return _directive("Make the first consignment","Select Flight hardware in Work orders. Make the dry parts and both site kits together. Check the storage estimate.",_location(hub))


func guidance(feet: Vector3,marker:="") -> Dictionary:
	if (_calculated==yard.time and _last_serial==yard.revision and marker==_target_site and
			_after_launch==postflight and _free_build==yard.sandbox):return hint
	_after_launch=postflight
	_free_build=yard.sandbox
	_target_site=marker
	_calculated=yard.time
	_last_serial=yard.revision
	if postflight and not yard.sandbox:
		hint=_directive("Mars transfer under way","Keep building or take on engineering commissions with Inez, Sam and Noor in the field desk.")
	elif yard.sandbox:
		hint=_directive("Open operations","Use Build for installations and the region map to choose a resource site.")
	elif yard.phase==1: hint=_opening(feet)
	elif yard.phase==2: hint=_ice(feet)
	elif yard.phase==3: hint=_road(feet)
	elif yard.phase==4:hint=_shadow(feet)
	else:hint=_departure(feet)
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
