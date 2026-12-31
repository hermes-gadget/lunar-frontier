extends "res://scripts/frontier/industry/logistics.gd"
## Authoritative industrial simulation. No camera, scene or player references.
const TradeService:=preload("res://scripts/frontier/orbit/trade_service.gd")
const Grid=preload("res://scripts/frontier/industry/grid.gd")
const Life=preload("res://scripts/frontier/industry/life_support.gd")
const Meters=preload("res://scripts/frontier/industry/meters.gd")
const Sequence=preload("res://scripts/frontier/industry/sequencer.gd")
const Signals=preload("res://scripts/frontier/industry/interlock.gd")
const Rules=preload("res://scripts/frontier/industry/load_rules.gd")
const Course=preload("res://scripts/frontier/dig/course.gd")
# Ephemeral work assignments. Only the staffed district ledger is saved.
var compressors:={}
var serviced_radiators:={}
const SPEEDS:=[100,90,75,50,25]
const INDUSTRIAL_KW:=75.
const INDUSTRIAL_HOLD:=60.
const BOIL_INTERVAL:=90.
const INSULATED_RATE:=.02
var terrain_blocked:=Callable()
var roadheader:=Callable()
var grid:=Grid.new()
var life:=Life.new()
const Faults:=preload("res://scripts/frontier/industry/faults.gd")
var faults:=Faults.new()
var sun_direction:=Vector3.ZERO
var solar_position:=Callable()
var reclaimed:=false
var reinforced:=false
var learned:={}
var produced:={}
var _pending:=0.


func extractor_for(key:String)->String:
	if key not in Catalog.RAW:return ""
	return "bore" if Catalog.RAW[key]==3 else "digger"

func hand_mineable(key:String)->bool:
	return Catalog.RAW.get(key,-1)==0

func extraction_era(key:String)->int:
	var kind:=extractor_for(key)
	if kind=="" or key not in recipes:return 99
	return maxi(cards[kind].era,recipes[key].era)

func extraction(key:String,pace:=100,grade:=100)->Dictionary:
	# The survey and the installed machine use the same cycle ticks, drive
	# overhead and recipe gate. An early return is not a production unlock.
	var machine:=extractor_for(key)
	if machine=="" or key not in recipes:return {}
	var setup:={"boost":0,"recovery":0,"recipe":key,"pace":pace,"grade":grade}
	var seconds:=cycle_seconds(setup)
	var batch:int=recipes[key].outputs[key]
	return {"key":key,"machine":machine,"name":cards[machine].name,"hand":hand_mineable(key),
		"era":extraction_era(key),"scan":Catalog.PULSE_ERA[key],"pace":pace,"seconds":seconds,
		"kw":process_kw(setup),"batch":batch,"rate":60.*batch/seconds}


func _station(id:int,kind:String,pos:Vector3,yaw:float,ore:String,card:Dictionary)->Dictionary:
	return {"id":id,"kind":kind,"pos":pos,"yaw":yaw,"ore":ore,"size":card.size,
		"stock":{},"capacity":card.capacity,"limits":{},"recipe":"","progress":0.,"batch":{},"reserved":0,
		"limited":false,"jobs":[],"run_next":0,"dispatch":{},"completed":0,"serial":0,
		"priority":1 if kind in ["radiator","mast","pump","pylon"] else 2,
		"status":"Ready","enabled":true,"powered":false,"heat":20.,"tripped":false,"bus":0,
		"commissioned":true,"kw":card.kw,"demand":card.kw,"generation":0.,"charge":0.,"fuel":0.,
		"send_index":0,"receive_index":0,"item_index":0,"arrivals":[],"delivered":{},"shaft":0.,
		"made":{},"pace":100,"boost":0,"recovery":0,"recovered_share":0.,"residue":{},"cooling":0.,"boil":0.,"running":false}


func add(id:int,kind:String,pos:Vector3,yaw:float,ore:String="")->bool:
	if id<=0 or id in machines or id in links or kind not in cards:return false
	if kind=="oxy_station" and ore!="frost":return false
	if kind in ["digger","bore"] and (ore not in Catalog.RAW or (kind=="digger" and extractor_for(ore)!="digger")):return false
	var m:=_station(id,kind,pos,yaw,ore,cards[kind])
	if kind=="cradle":m.box_id=id
	if kind=="oxy_station":
		m.priority=0
		Life.mount(m)
	if kind=="roadheader":
		m.demand=Course.IDLE
		m.kw=m.demand
	machines[id]=m
	var choices:=options(id)
	if not choices.is_empty():m.recipe=choices[0]
	revision+=1
	return true


func consumer(id:int,pos:Vector3,kw:float,priority:int=0,size:Vector3=Vector3.ONE,site:Dictionary={})->void:
	if id<=0 or id in links:return
	if id not in machines:
		machines[id]=_station(id,"consumer",pos,0.,"",{"capacity":0,"size":size,"kw":kw})
		revision+=1
	var m:Dictionary=machines[id]
	if m.kind!="consumer":return
	m.priority=priority
	m.demand=maxf(0.,kw)
	var changed:bool=not site.is_empty() and (m.get("site_kind")!=site.kind or m.yaw!=site.get("yaw",0)*PI*.5)
	if m.pos!=pos or m.size!=size or changed:
		m.pos=pos
		m.size=size
		if not site.is_empty():_mount(m,site)
		for line:Dictionary in links.values():
			if line.a==id or line.b==id:_profile(line)
		revision+=1


static func _mount(m:Dictionary,site:Dictionary)->void:
	m.site_kind=site.kind
	if site.kind=="pad":m.capacity=Holds.SLOTS.cargo_bay*Holds.MAX_STACK
	m.yaw=site.get("yaw",0)*PI*.5
	Life.mount(m)


func life_request(id:int,safe:bool,suit_missing:=0.)->void:
	if machines.get(id,{}).has("life"):life.request(id,safe,suit_missing)


func life_take(id:int)->float:
	return life.collect(id)


func life_take_breath(id:int,requested_oxygen_seconds:float)->float:
	return Life.breathe(machines.get(id,{}),requested_oxygen_seconds)


func life_reading(id:int)->Dictionary:
	return life.reading(self,id)


func life_draw_water(id:int,amount:float)->bool:
	return Life.draw_water(self,id,amount)


func set_jacket(id:int,enabled:bool,era:int)->bool:
	if held.has(id):return false
	var m:Dictionary=machines.get(id,{})
	if era<3 or m.get("kind") not in Heat.SOURCES or m.recipe=="":return false
	Heat.jacket(m,enabled)
	revision+=1
	return true


func set_sieve(id:int,enabled:bool,era:int)->bool:
	if held.has(id):return false
	var m:Dictionary=machines.get(id,{})
	if era<3 or m.get("kind") not in Heat.TRAYS or m.recipe=="":return false
	m.sieve=enabled
	revision+=1
	return true


func wire(id:int,kind:String,a:int,b:int,filter:String="",tier:int=1,via:Array=[])->String:
	var error:=super.wire(id,kind,a,b,filter,tier,via)
	if error=="":faults.connection(self,links[id])
	return error


func remove(id:int)->Dictionary:
	var stock:={}
	if id not in machines:return stock
	for uid:int in links.keys():
		if links[uid].a==id or links[uid].b==id:merge(stock,unwire(uid))
	merge(stock,machines[id].stock)
	merge(stock,machines[id].batch)
	faults.forget(id)
	life.forget(id)
	if machines[id].kind=="rectenna":
		for other:Dictionary in machines.values():
			if other.kind=="beam_dish" and other.get("target",0)==id:other.erase("target")
	machines.erase(id)
	revision+=1
	return stock


func options(id:int,era:int=8,sandbox:bool=false)->Array[String]:
	if id not in machines:return []
	var m:Dictionary=machines[id]
	return processes_for(m.kind,m.ore,era,sandbox)


func processes_for(kind:String,ore:String,era:int,sandbox:bool)->Array[String]:
	var result:Array[String]=[]
	for key:String in recipes:
		var rule:Dictionary=recipes[key]
		if rule.maker!=kind or rule.era>era:continue
		if rule.alternate and not sandbox and not learned.get(key,false):continue
		if kind in ["digger","bore"] and not rule.outputs.has(ore):continue
		result.append(key)
	return result


func configure(id:int,recipe:String)->String:
	# A stopped district may still tool its relief assembler and water
	# source. Only the district controller can release the power hold.
	if id not in machines or recipe not in options(id,8,true):return "Wrong recipe for this station"
	var m:Dictionary=machines[id]
	if recipe==m.recipe and not m.limited and not m.has("program"):return ""
	if total(m.stock)+total(m.batch)>m.capacity:return "Clear output space before changing tools"
	Sequence.disable(m)
	m.limited=false
	m.jobs.clear()
	m.run_next=0
	if recipe==m.recipe:
		m.status="Ready"
		revision+=1
		return ""
	merge(m.stock,m.batch)
	Heat.cancel(m)
	m.batch={}
	m.reserved=0
	m.progress=0.
	m.recovered_share=0.
	m.recipe=recipe
	m.running=false
	m.status="Ready"
	revision+=1
	return ""


func meter_reading(id:int)->Dictionary:
	return Meters.read(self,machines.get(id,{}))


func start_trial(id:int,target:=0)->String:
	if held.has(id):return "District in refuge · restore supplies"
	return Meters.arm(self,machines.get(id,{}),target)


func set_program(id:int,rows:Array,era:int,sandbox:=false)->String:
	if held.has(id):return "District in refuge · restore supplies"
	if not machines.has(id) or machines[id].recipe=="":return "Select a process first"
	return Sequence.install(self,machines[id],rows,era,sandbox)


func enqueue(id:int,recipe:String,cycles:int,era:int,sandbox:=false)->String:
	return enqueue_list(id,{recipe:cycles},era,sandbox)


func enqueue_list(id:int,requests:Dictionary,era:int,sandbox:=false)->String:
	# Replanning a queue is allowed while stopped. Dispatch is interlocked
	# separately and the relief permit names just one active recipe.
	# Validate the entire request before changing a running machine. Orders
	# use the operator's displayed dependency order, not catalogue order.
	if id not in machines or requests.is_empty():return "No processes selected"
	var allowed:=options(id,era,sandbox)
	for key in requests:
		if key not in allowed:return "Unavailable process"
		if not requests[key] is int or requests[key]<1 or requests[key]>9999:return "Choose a positive batch count up to 9999"
	var m:Dictionary=machines[id]
	var finish:bool=not m.limited and m.progress>0. and requests.keys()[0]!=m.recipe
	if m.jobs.size()+requests.size()+int(finish)>64:return "Queue full · finish a few orders first"
	# Finish an already-started run before switching the tool. If it's the
	# requested product, count the work in progress as the first run.
	if finish:
		m.serial+=1
		m.jobs.append({"recipe":m.recipe,"remaining":1,"total":1,"id":m.serial})
	m.limited=true
	if m.jobs.is_empty():
		m.recipe=requests.keys()[0]
		m.status="Ready"
	for recipe in requests:
		var cycles:int=requests[recipe]
		m.serial+=1
		m.jobs.append({"recipe":recipe,"remaining":cycles,"total":cycles,"id":m.serial})
	revision+=1
	return ""


func order_index(id:int,order:int)->int:
	if id not in machines:return -1
	var jobs:Array=machines[id].jobs
	for i in jobs.size():
		if jobs[i].id==order:return i
	return -1


func move_order(id:int,order:int,after:int=0)->String:
	# Both references are permanent station-local IDs. A menu left open
	# during production must never accidentally move a different order.
	var source:=order_index(id,order)
	if source<0:return "Order already finished"
	if source==0:return "Already first in the queue"
	if order==after:return "Choose another order"
	var m:Dictionary=machines[id]
	var dest:=order_index(id,after)+1
	if after!=0 and dest==0:return "Destination order already finished"
	if dest>source:dest-=1
	var active:bool=m.progress>0. or not m.batch.is_empty()
	var interrupt:=after==0 and active
	if interrupt:dest=1
	m.jobs.insert(dest,m.jobs.pop_at(source))
	if dest==1 or source==1 or dest==0:m.run_next=0
	if interrupt and m.jobs[0].remaining>1:
		# Keep the paid batch attached to its original order. Once the
		# cycle completes, the chosen order precedes the remaining runs.
		m.run_next=order
	if dest==0:
		m.recipe=m.jobs[0].recipe
		m.status="Ready"
		m.running=false
	revision+=1
	return ""


func cancel_order(id:int,index:int)->String:
	if id not in machines:return "Unknown station"
	var m:Dictionary=machines[id]
	if index<0 or index>=m.jobs.size():return "Order already finished"
	if index==0:
		if total(m.stock)+total(m.batch)>m.capacity:return "Free buffer space for the ingredients first"
		merge(m.stock,m.batch)
		Heat.cancel(m)
		m.batch={}
		m.reserved=0
		m.progress=0.
		m.recovered_share=0.
		m.running=false
	if index<=1:m.run_next=0
	m.jobs.remove_at(index)
	if index==0:
		if not m.jobs.is_empty():m.recipe=m.jobs[0].recipe
		m.status="Order complete" if m.jobs.is_empty() else "Ready"
	revision+=1
	return ""


func _finish_cycle(m:Dictionary)->void:
	if not m.limited:return
	var current:Dictionary=m.jobs.front()
	current.remaining-=1
	if m.run_next:
		m.run_next=0
		m.jobs.push_front(m.jobs.pop_at(1))
		m.recipe=m.jobs.front().recipe
		m.status="Ready"
		revision+=1
		return
	if current.remaining>0:return
	m.completed+=1
	m.jobs.pop_front()
	if m.jobs.is_empty():
		m.status="Order complete"
		# The finite order is over: dispatch falls to idle draw on the same
		# tick that removed the job, so no frame shows a running draw.
		m.kw=minf(.04,m.demand)
		m.running=false
	else:
		m.recipe=m.jobs.front().recipe
		m.status="Ready"
	revision+=1


func event_in()->float:
	return Grid.event_in(clock)


func forecast(id:int,seconds:float=180.,solar:Variant=1.)->Dictionary:
	return grid.forecast(self,id,seconds,solar)


# A shift can start anywhere in the current cycle, including on reload.
func until_dispatch()->float:
	return maxf(.0000001,TICK-_pending)


func step(dt:float,sunlight:Variant=1.)->void:
	grid.backup_kj.clear()
	grid.shore_kwh=0.
	if not is_finite(dt) or dt<=0.:return
	_pending+=dt
	while _pending+.0000001>=TICK:
		_pending=maxf(0.,_pending-TICK)
		clock+=TICK
		grid.held=held
		grid.reserve_tests.clear()
		grid.dock_kw.clear()
		# All rules inspect the same pre-dispatch manifests. Movement
		# rebuilds its own claims after the power and arrival phases.
		var readings:={}
		for m:Dictionary in machines.values():
			if m.has("interlock"):Signals.sample(self,m)
		for m:Dictionary in machines.values():_prepare(m,readings)
		grid.evaluate(self,TICK,sunlight)
		for m:Dictionary in machines.values():
			var recipe:String=m.recipe
			var retained:float=m.residue.get(recipe,0.) if recipe!="" else 0.
			_operate(m)
			if recipe!="":Meters.sample(self,m,recipe,retained)
			faults.dispatched(self,m)
		_move()


func _prepare(m:Dictionary,readings:Dictionary={})->void:
	if refuge_recipes.has(m.id) and refuge_recipes[m.id]!=m.recipe:
		held[m.id]=true
	if held.has(m.id):
		m.kw=0.
		# Power the output tray, not the held recipe. A tier-one belt
		# cannot unload every sterile parcel on the completion tick.
		if _relief_output(m):
			if is_same(grid.held,held):grid.held=held.duplicate()
			grid.held.erase(m.id)
			m.kw=minf(.04,m.demand)
		return
	m.kw=m.demand
	if m.has("life"):life.prepare(self,m)
	if not m.enabled or not m.commissioned or m.tripped or m.recipe=="":return
	if m.has("signal_hold"):
		m.kw=minf(m.demand,.04)
		return
	if m.has("program") and not refuge_recipes.has(m.id):
		Sequence.choose(self,m,readings)
		if m.has("stock_hold"):
			m.kw=m.demand if m.kind=="radiator" else minf(.04,m.demand)
			return
	elif refuge_recipes.has(m.id):m.erase("stock_hold")
	if m.limited and m.jobs.is_empty():
		m.kw=minf(.04,m.demand)
		return
	var r:Dictionary=recipes[m.recipe]
	m.kw=process_kw(m)
	if m.has("jacket"):m.jacket.flow=Heat._flow(self,m,r,nominal_kw(m))
	if not m.batch.is_empty() or m.progress>0.:return
	var first:=""
	var missing:=0
	for key:String in r.inputs:
		var amount:int=r.inputs[key]-m.stock.get(key,0)
		if amount>0:
			missing+=amount
			if first=="":first=key
	# The tray must fit every missing input, then the product after the
	# inputs are spent. Asking for ore is misleading if a full tray rejects it.
	var growth:=maxi(0,total(r.outputs)-total(r.inputs))
	if total(m.stock)+missing+growth>m.capacity:m.status="Output blocked"
	elif missing:m.status="Needs "+items[first].name
	else:
		m.status="Ready"
		return
	m.kw=m.demand if m.kind=="radiator" else minf(m.demand,.04)


static func _steady_heat(power:float,shared:float)->float:
	return 20.+minf(power,4.)*3.+maxf(0.,power-4.)*10.*(1.-shared)

static func boil_time(m:Dictionary)->float:
	return maxf(0.,BOIL_INTERVAL-m.boil)/(INSULATED_RATE if m.powered else 1.)

static func advance_heat(m:Dictionary,group:Dictionary,dt:=TICK)->void:
	# The outlook also uses this transfer function, over a longer dispatch
	# interval. Preserve the half-second response for a constant heat load.
	var power:float=m.kw if m.powered else 0.
	if m.has("jacket") and m.powered:power=maxf(0.,power-m.jacket.flow)
	if m.kind in ["fission","reactor_hall"]:power=m.generation*.4
	var heat_load:=maxf(0.,power-4.)
	var shared:=clampf(group.cooling/maxf(.001,group.dissipation),0.,1.)
	if m.cooling>0.:m.cooling=maxf(0.,m.cooling-dt)
	elif heat_load>0. and m.heat>48. and m.stock.get("coolant",0)>0 and m.kind!="chemical" and (not m.has("jacket") or m.jacket.flow==0.):
		take(m.stock,"coolant",1)
		m.stock.spent_coolant=int(m.stock.get("spent_coolant",0))+1
		m.cooling=36.-(dt-TICK)
	if m.cooling>0.:shared=1.
	var target:=_steady_heat(power,shared)
	m.heat=lerpf(m.heat,target,TICK/65. if dt==TICK else 1.-pow(1.-TICK/65.,dt/TICK))
	if m.heat>=90.:m.tripped=true
	elif m.heat<45.:m.tripped=false

func _thermal(m:Dictionary)->void:
	if m.has("jacket") or m.has("water_kj"):Heat.tick(self,m,TICK)
	advance_heat(m,grid.networks[m.bus])
	if not m.stock.has("oxygen_liquid") and not m.stock.has("hydrogen_liquid"):return
	m.boil+=TICK*(INSULATED_RATE if m.powered else 1.)
	if m.boil<BOIL_INTERVAL:return
	m.boil-=BOIL_INTERVAL
	for key:String in VAPOUR:
		if take(m.stock,key,1):
			m.stock[VAPOUR[key]]=int(m.stock.get(VAPOUR[key],0))+1
			break


func _operate(m:Dictionary)->void:
	# Preparation reads the previous completed tick at every site. A
	# purifier between consecutive batches still supplied the last one.
	m.running=false
	if held.has(m.id):
		m.status="Unloading relief supplies" if m.powered and m.kw>0. else "District in refuge · restore supplies"
		_thermal(m)
		if m.kind=="cold" and m.get("firm_seconds",0.)<INDUSTRIAL_HOLD:m.firm_seconds=0.
		return
	# A berthing vehicle can draw only energy actually served on this
	# grid tick. The transport clock may subdivide or group these ticks.
	if m.powered and m.kind=="consumer" and m.get("charger_kw",0.)>0.:
		m.charger_kj=float(m.get("charger_kj",0.))+minf(m.kw,m.charger_kw)*TICK
	_thermal(m)
	if m.id==grid.withheld:m.status="Town continuity test"
	elif not m.enabled:m.status="Isolated"
	elif not m.commissioned:m.status="Awaiting commissioning"
	elif m.tripped:m.status="Thermal trip • automatic reset below 45 °C"
	elif m.get("hold_reason","")!="":m.status=Rules.status(m)
	elif Holds.owns(m) and (m.powered or m.kind=="field_crate"):
		m.status=Holds.status(items,m)
		m.running=m.powered and Holds.has_box(m)
	elif m.kind in Grid.Plant.KINDS and m.kind!="district_heat":
		m.status=Grid.Plant.status(m)
		m.running=m.powered
	elif not m.powered:
		if m.kind in ["solar","tracking","iris"]:m.status="In terrain shadow"
		elif m.kind=="receiver":m.status="Awaiting orbital pass"
		elif m.kind=="fuel_cell":m.status="Supply hydrogen and oxygen"
		elif m.kind in Grid.STORAGE:m.status="Bank depleted"
		else:m.status="Power deficit • check circuit"
	elif m.limited and m.jobs.is_empty():
		m.status="Order complete"
	elif m.has("signal_hold"):m.status=m.signal_hold
	elif m.has("stock_hold"):m.status=m.stock_hold
	elif m.recipe=="":
		m.status="Generating" if m.generation>0. else "Online"
		m.running=true
	elif m.status.begins_with("Needs ") or m.status=="Output blocked":
		if m.progress>0.:_run(m)
	else:_run(m)
	# Terrain advances only on ticks actually served by this circuit.
	if m.has("life"):life.operate(self,m,TICK)
	if m.kind=="roadheader" and roadheader.is_valid():roadheader.call(m,TICK)
	if m.running:m.shaft+=TICK
	if m.kind=="cold":_qualify(m)
	# A residual heat warning must not hide the actual reason a drive
	# stopped. Its temperature is still visible on the machine and meter.
	if m.running and m.heat>=75. and not m.get("heat_watch",false):
		m.status="Hot • add radiator or coolant"


func _qualify(m:Dictionary)->void:
	# Test every dispatch interval, including those inside a long shift.
	# A single powered plant has to hold the same run. A new start needs
	# a real cryogen batch. Its normal downtime between cycles is fine.
	var held:float=m.get("firm_seconds",0.)
	if held>=INDUSTRIAL_HOLD:return
	var bus:Dictionary=grid.networks[m.bus]
	if m.tripped or not m.powered or bus.generation<INDUSTRIAL_KW or not bus.shed.is_empty():
		m.firm_seconds=0.
	elif (m.running and m.recipe!="") or held>0.:
		m.firm_seconds=minf(INDUSTRIAL_HOLD,held+TICK)


func _trial_supply(bus:Dictionary,reading:Dictionary)->String:
	# Only the connected, commissioned generators count. Their best
	# output is an upper bound. The trial still uses measured generation.
	var installed:=0.
	var relay_peak:=0.
	var shadow:=false
	for id in bus.sources:
		var source:Dictionary=machines[id]
		var peak:=Grid._raw(source,0.,1.,Vector3.ZERO)
		if peak==0.:continue
		if source.kind=="receiver":
			relay_peak+=peak
			continue
		installed+=peak
		if source.generation<=0.:shadow=true
	reading.peak=installed+relay_peak
	if installed<INDUSTRIAL_KW:
		if relay_peak>0.:return "Wait for relay pass" if event_in()>0. else "Solar event"
		return "Add at least %.1f kW"%(INDUSTRIAL_KW-installed)
	if event_in()==0.:return "Solar event"
	if shadow:return "Ridge shadow"
	return "Check panel angles"

func cold_reading(m:Dictionary)->Dictionary:
	var bus:Dictionary=grid.networks.get(m.bus,{})
	var held:float=m.get("firm_seconds",0.)
	var kw:float=bus.get("generation",0.)
	var reading:={"id":m.id,"grid":m.bus,"seconds":held,"kw":kw}
	var reason:=""
	if held>=INDUSTRIAL_HOLD:reason="Qualified"
	elif bus.is_empty():reason="Measuring supply"
	elif not m.enabled:reason="Enable plant"
	elif m.tripped:reason="Cool the plant"
	elif not m.powered:reason="Plant offline"
	elif not bus.shed.is_empty():reason="Loads shed"
	elif kw<INDUSTRIAL_KW:reason=_trial_supply(bus,reading)
	elif held==0.:reason="Start a batch"
	else:reason="On test"
	reading.reason=reason
	reading.note="%.1f kW    %d / 60 s   ·   %s"%[kw,floori(held),reason]
	return reading


func set_pace(id:int,percent:int)->bool:
	if id not in machines or machines[id].recipe=="" or percent not in SPEEDS:return false
	if percent<machines[id].pace:faults.lower_drive(self,machines[id])
	machines[id].pace=percent
	return true


func process_kw(m:Dictionary,percent:=0,recipe:="")->float:
	var draw:=nominal_kw(m,percent,recipe)
	if recipe=="":recipe=m.recipe
	if recipe!="" and (m.has("jacket") or m.has("sieve") or recipe=="counterflow"):
		return Heat.price(self,m,recipes[recipe],draw,TICK)
	return draw


func nominal_kw(m:Dictionary,percent:=0,recipe:="")->float:
	if recipe=="":recipe=m.recipe
	if recipe=="":return m.demand
	# Control electronics, bearings and fluid circulation take a fixed
	# share. A slower drive reduces peak demand but costs more per part.
	var pace:int=m.get("pace",100) if percent==0 else percent
	var r:Dictionary=recipes[recipe]
	# Running spent material through a separator adds drive power and
	# consequently heat. A process with no waste bypasses the separator.
	var load:=1.+(.15*clampi(m.recovery,0,3) if r.waste_kg>0. else 0.)
	load*=TradeService.draw(m)
	return r.kw*[1.,1.45,2.,3.5][clampi(m.boost,0,3)]*(.1+.9*pace*.01)*load


static func _interval(m:Dictionary,r:Dictionary,percent:=0)->float:
	var pace:int=m.get("pace",100) if percent==0 else percent
	var seconds:float=r.seconds/[1.,1.25,1.5,2.][clampi(m.boost,0,3)]*(100./pace)
	seconds*=TradeService.duration(m)
	return seconds*100./m.grade if m.has("grade") else seconds


func cycle_seconds(m:Dictionary,recipe:="",percent:=0)->float:
	# Finished batches start the following cycle on a whole grid tick.
	if recipe=="":recipe=m.recipe
	if recipe=="":return 0.
	return TICK*ceilf(_interval(m,recipes[recipe],percent)*.9999999/TICK)

func drive_estimate(m:Dictionary,recipe:="",percent:=0)->Dictionary:
	# Assume sustained operation with the current radiator field. Replace
	# this load in the heat balance. A coolant dose is temporary.
	var bus:Dictionary=grid.networks.get(m.bus,{})
	var kw:=process_kw(m,percent,recipe)
	var heat_kw:=kw
	if m.has("jacket"):
		var recipe_id:String=m.recipe if recipe=="" else recipe
		if recipe_id in recipes:heat_kw-=Heat._flow(self,m,recipes[recipe_id],nominal_kw(m,percent,recipe))
	var demand:float=bus.get("dissipation",0.)
	if m.powered:demand-=maxf(0.,m.get("served_last",0.)-4.-m.get("jacket",{}).get("flow",0.))
	demand=maxf(0.,demand)+maxf(0.,heat_kw-4.)
	var share:=clampf(bus.get("cooling",0.)/maxf(.001,demand),0.,1.)
	var seconds:=cycle_seconds(m,recipe,percent)
	var heat:=_steady_heat(heat_kw,share)
	return {"kw":kw,"seconds":seconds,"kwh":seconds*kw/3600.,"heat":heat,"trip":heat>90.}


func _run(m:Dictionary)->void:
	# Reserve inputs only once electricity is allocated. Keep the full batch
	# recoverable during an outage, a tool change, or a dismantle.
	var r:Dictionary=recipes[m.recipe]
	if m.progress<=0. and m.batch.is_empty():
		for key:String in r.inputs:
			if m.stock.get(key,0)<r.inputs[key]:return
		m.batch=r.inputs.duplicate()
		Heat.start(m)
		for key:String in m.batch:withdraw(m.id,key,m.batch[key])
		m.reserved=total(r.outputs)
		m.recovered_share=0.
	m.running=true
	m.status="Running"
	var worked:=TICK/_interval(m,r)
	if m.has("sieve") or m.has("batch_kj"):Heat.work(m,r,nominal_kw(m),minf(1.-m.progress,worked),TICK)
	# Count only the fraction processed while an inclusion was installed.
	# This stays with the batch through outages and save/reload.
	if m.recovery and r.waste_kg>0.:
		m.recovered_share+=minf(1.-m.progress,worked)*.25*m.recovery
	m.progress+=worked
	if m.progress<.9999999:return
	var out:Dictionary=r.outputs.duplicate()
	# An inclusion recovers part of the otherwise discarded *mass*, never a
	# fraction of free output. Keep credits isolated by process.
	if m.recovered_share>0.:
		var key:String=out.keys()[0]
		var credit:float=m.residue.get(m.recipe,0.)+r.waste_kg*m.recovered_share
		if credit+.0000001>=items[key].kg and total(m.stock)+m.reserved<m.capacity:
			credit=maxf(0.,credit-items[key].kg)
			out[key]+=1
		m.residue[m.recipe]=minf(credit,items[key].kg)
	if m.has("sieve") or m.has("batch_kj"):Heat.finish(m,out,m.capacity-total(m.stock)-total(out))
	m._meter_output=out
	merge(m.stock,out)
	merge(m.dispatch,out)
	merge(m.made,out)
	merge(produced,out)
	# Timestamped outputs by recipe: the machine's own production window.
	if not m.has("outs"):m.outs=[]
	for part in out:
		var qty:int=int(out[part])
		if qty>0:m.outs.append([clock,str(part),qty])
	while m.outs.size()>96:m.outs.pop_front()
	m.reserved=0
	m.batch={}
	m.progress=0.
	m.recovered_share=0.
	_finish_cycle(m)


func inspect(id:int)->Dictionary:
	if id not in machines:return {}
	var m:Dictionary=machines[id]
	var demand:={}
	var arrivals:={}
	var output:={}
	if m.recipe!="":
		var r:Dictionary=recipes[m.recipe]
		var factor:float=60./cycle_seconds(m)
		for key:String in r.inputs:demand[key]=factor*r.inputs[key]
		for key:String in r.outputs:output[key]=factor*r.outputs[key]
	for entry:Array in m.arrivals:
		if entry[0]>clock-WINDOW:arrivals[entry[1]]=arrivals.get(entry[1],0)+1
	return {"status":m.status,"demand":demand,"delivered":arrivals,"output":output,
		"heat":m.heat,"stock":m.stock.duplicate(),"power":m.kw,"generated":m.generation,
		"forecast":forecast(id),"progress":m.progress,"capacity":m.capacity,"used":total(m.stock)}


func plan(item:String,count:int,era:int=8,available:Dictionary={},preferred:Dictionary={})->Dictionary:
	return plan_bundle({item:count},era,available,preferred)


func plan_bundle(goals:Dictionary,era:int=8,available:Dictionary={},preferred:Dictionary={},sandbox:=false,portable:=false)->Dictionary:
	var result:={"tree":{},"missing":{},"runs":{},"seconds":{},"machines":{},"kw_seconds":0.,
		"remaining":available.duplicate(),"unavailable":[],"used":{},"stock":available.duplicate(),
		"required":{},"sandbox":sandbox,"portable":portable}
	# Reserve finished components before recursively pricing their inputs.
	# Motors used in a chassis cannot also be counted as fitted hub motors.
	for key:String in goals:
		var available_now:=take(result.remaining,key,goals[key])
		if available_now>0:
			take(result.stock,key,available_now)
			result.used[key]=available_now
		if available_now<goals[key]:result.required[key]=goals[key]-available_now
	var supply:Dictionary=result.remaining.duplicate()
	for key:String in goals:
		var node:={"item":key,"n":int(goals[key]),"required":int(result.required.get(key,0)),"used":int(result.used.get(key,0)),"recipe":"","runs":0,"children":[]}
		result.tree[key]=node
		if key in result.required:_plan(key,result.required[key],era,preferred,result,{},node)
	merge(supply,result.missing)
	result.runs=_process_order(result.runs,supply)
	return result


func _process_order(runs:Dictionary,supply:Dictionary)->Dictionary:
	# Each station receives just its own rows and can start independently.
	# If two consumers share the last billet, put its replacement ahead
	# of both. Otherwise a press can take the billet and strand the furnace
	# behind its own superalloy order.
	var demand:={}
	for key:String in runs:
		var inputs:Dictionary=recipes[key].inputs
		for part:String in inputs:
			demand[part]=int(demand.get(part,0))+inputs[part]*runs[key]
	var ordered:={}
	var pending:=runs.keys()
	while not pending.is_empty():
		var next:=""
		for key:String in pending:
			var inputs:Dictionary=recipes[key].inputs
			var ready:=true
			var shared:=false
			for part:String in inputs:
				var held:int=supply.get(part,0)
				if held<inputs[part]*runs[key]:
					ready=false
					break
				if held<demand[part]:shared=true
			if not ready:continue
			# A return loop may need its first affordable batch to
			# release a co-product before the whole bill is covered.
			if next=="" or not shared:next=key
			if not shared:break
		if next=="":
			# Retain the full quote for an unavailable circular substitution.
			for key in pending:ordered[key]=runs[key]
			break
		pending.erase(next)
		var rule:Dictionary=recipes[next]
		var count:int=runs[next]
		for part:String in rule.inputs:
			var spent:int=rule.inputs[part]*count
			take(supply,part,spent)
			demand[part]-=spent
		for part:String in rule.outputs:
			supply[part]=int(supply.get(part,0))+rule.outputs[part]*count
		ordered[next]=count
	return ordered


func _plan(key:String,n:int,era:int,preferred:Dictionary,result:Dictionary,stack:Dictionary,node:Dictionary)->void:
	var supplied:=take(result.remaining,key,n)
	var local:=take(result.stock,key,supplied)
	if local:result.used[key]=int(result.used.get(key,0))+local
	n-=supplied
	node.used+=supplied
	node.required=n
	if n<=0:return
	var choice:Dictionary={}
	for rule:Dictionary in recipes.values():
		if not rule.outputs.has(key) or rule.era>era or rule.alternate and not result.sandbox and not learned.get(rule.id,false):continue
		if rule.id==preferred.get(key,""):
			choice=rule
			break
		if result.portable and rule.maker=="field":
			choice=rule
			if not preferred.has(key):break
			continue
		if choice.is_empty() or (choice.maker=="field" and rule.maker!="field") or (rule.id==key and choice.id!=key):
			choice=rule
	if key in stack or choice.is_empty() or choice.inputs.is_empty():
		result.missing[key]=int(result.missing.get(key,0))+n
		if key in stack or choice.is_empty() and key not in Catalog.RAW:result.unavailable.append(key)
		return
	var batches:=ceili(float(n)/choice.outputs[key])
	stack[key]=true
	node.recipe=choice.id
	node.runs=batches
	for part:String in choice.inputs:
		var child:={"item":part,"n":int(choice.inputs[part]*batches),"required":0,"used":0,"recipe":"","runs":0,"children":[]}
		node.children.append(child)
		_plan(part,child.n,era,preferred,result,stack,child)
	stack.erase(key)
	for part:String in choice.outputs:
		var excess:int=choice.outputs[part]*batches-(n if part==key else 0)
		if excess>0:result.remaining[part]=int(result.remaining.get(part,0))+excess
	result.runs[choice.id]=int(result.runs.get(choice.id,0))+batches
	result.seconds[choice.maker]=float(result.seconds.get(choice.maker,0.))+choice.seconds*batches
	result.machines[choice.maker]=ceili(result.seconds[choice.maker]/60.)
	result.kw_seconds+=choice.seconds*batches*choice.kw


func snapshot()->Dictionary:
	var saved:=machines.duplicate(true)
	# A hand-off between a machine and the end-of-tick meter sample is
	# transient. A restored batch must never publish the same output twice.
	for m:Dictionary in saved.values():m.erase("_meter_output")
	return {"version":2,"machines":saved,"links":links.duplicate(true),
		"clock":clock,"pending":_pending,"learned":learned.duplicate(),"produced":produced.duplicate()}


static func valid_recovery(m:Dictionary)->bool:
	if not TradeService.valid(m):return false
	if not Rules.valid(m) or not Life.valid(m) or not Heat.valid(m):return false
	if m.has("firm_seconds"):
		var t:Variant=m.firm_seconds
		if m.get("kind")!="cold" or not t is float or not is_finite(t) or t<0. or t>INDUSTRIAL_HOLD or fmod(t,TICK)!=0.:return false
	var progress:Variant=m.get("progress")
	var share:Variant=m.get("recovered_share",0.)
	if not progress is float or not is_finite(progress) or progress<0. or progress>=1.:return false
	if not share is float or not is_finite(share) or share<0. or share>progress*.75+.000001:return false
	return share==0. or (m.get("batch") is Dictionary and not m.batch.is_empty())

func restore(data:Dictionary,sites:Dictionary={})->bool:
	if data.get("version",0)!=2 or not data.get("machines") is Dictionary or not data.get("links") is Dictionary:return false
	var boxes:={}
	for m:Dictionary in data.machines.values():
		if Holds.owns(m):
			if not Holds.valid(items,m):return false
			if m.get("box_id",0):
				if boxes.has(m.box_id):return false
				boxes[m.box_id]=true
		if m.kind!="consumer" and m.kind not in cards:return false
		if not Grid.Plant.valid(m,data.machines):return false
		if m.has("grade") and (m.kind not in ["digger","bore"] or not m.grade is int or m.grade<75 or m.grade>165):return false
		if not m.get("pace",100) is int or m.get("pace",100) not in SPEEDS:return false
		if m.kind=="roadheader" and not Course.valid_job(m):return false
		if not valid_recovery(m):return false
		if not Signals.check(m,items):return false
		if not Meters.valid(m,items,recipes) or not Sequence.valid(m,recipes):return false
		if m.recipe!="" and m.recipe not in recipes:return false
	for line:Dictionary in data.links.values():
		if line.a not in data.machines or line.b not in data.machines or line.kind not in LINKS:return false
		for packet:Dictionary in line.packets:
			if packet.has("heat_kj") and (line.kind!="pipe" or packet.get("item")!=Heat.WATER or not Heat._bounded(packet.heat_kj,Heat.MAX_KJ)):return false
		if line.has("water_share") or line.has("water_credit"):
			if line.kind!="pipe" or not line.get("water_share") is int or not line.get("water_credit") is int:return false
			if line.water_share<0 or line.water_share>100 or abs(line.water_credit)>10000:return false
	faults=Faults.new()
	life=Life.new()
	held={}
	refuge_recipes={}
	relief_routes={}
	grid.reserve_tests.clear()
	grid.reserve_served.clear()
	grid.dock_kw.clear()
	grid.paused_docks.clear()
	machines=data.machines.duplicate(true)
	for m:Dictionary in machines.values():
		m.erase("signal_hold")
		if not m.has("recovered_share"):m.recovered_share=0.
		if m.kind=="roadheader":
			m.demand=Course.LOAD if m.has("drive") and m.drive.phase=="cutting" else Course.IDLE
			m.kw=m.demand
		if m.kind=="consumer" and m.id in sites:_mount(m,sites[m.id])
		if m.get("site_kind","")=="hearth":Life.mount(m)
		m.merge({"jobs":[],"run_next":0,"limited":false,"dispatch":{},"completed":0,"serial":0,"limits":{},"pace":100})
		if not m.limits is Dictionary or (m.kind!="depot" and not Holds.owns(m) and not m.limits.is_empty()):return false
		for key in m.limits:
			var count:Variant=m.limits[key]
			if not key is String or not accepts(m,key) or not count is int or count<0 or count>m.capacity:return false
		if not m.jobs is Array or not m.dispatch is Dictionary or not m.limited is bool:return false
		if not m.serial is int or m.serial<0 or not m.completed is int or m.completed<0:return false
		if m.jobs.size()>64 or (not m.limited and not m.jobs.is_empty()):return false
		var seen:={}
		for job in m.jobs:
			if not job is Dictionary or not recipes.has(job.get("recipe")):return false
			if recipes[job.recipe].maker!=m.kind or not job.get("remaining") is int:return false
			if not job.get("total") is int or job.remaining<1 or job.remaining>job.total or job.total>9999:return false
			if not job.get("id") is int or job.id<=0 or job.id>m.serial or seen.has(job.id):return false
			seen[job.id]=true
		if not m.jobs.is_empty() and m.jobs[0].recipe!=m.recipe:return false
		if not m.run_next is int:return false
		if m.run_next:
			if m.jobs.size()<2 or m.run_next!=m.jobs[1].id or m.jobs[0].remaining<2:return false
			if not m.progress is float or not is_finite(m.progress) or m.progress<=0. or m.progress>=1.:return false
			if m.batch!=recipes[m.recipe].inputs or m.reserved!=total(recipes[m.recipe].outputs):return false
	links=data.links.duplicate(true)
	# Retain paid costs and traffic. Re-anchor older low cable runs at
	# the current sockets, preserving the engineer's intermediate points.
	for line:Dictionary in links.values():
		if line.kind=="power":_profile(line)
	learned=data.learned.duplicate()
	produced=data.produced.duplicate()
	clock=data.clock
	_pending=data.pending
	_index()
	return true
