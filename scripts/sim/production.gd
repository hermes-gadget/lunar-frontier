class_name ProductionLine
extends RefCounted
## Stock is always in one place. A batch withdraws feed on the first powered
## tick and owns it until it finishes. Deconstruction returns partial feed.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Grid := preload("res://scripts/sim/grid.gd")
const Generators := preload("res://scripts/sim/generators.gd")
const Book := preload("res://scripts/sim/process_book.gd")
const Crossing:=preload("res://scripts/sim/crossing.gd")
const Turnout := preload("res://scripts/sim/turnout.gd")
static var RECIPES: Dictionary = Book.compile()
const STATUS := {"off":"Isolated","deploy":"Deploying","ready":"Online","making":"In production",
	"idle":"Waiting for feed","full":"Output full","no_power":"No power","blackout":"Load shed",
	"fault":"Service needed","empty":"Empty","shadow":"In shade","charging":"Charging",
	"draining":"Supplying grid","charged":"At capacity","waiting":"On standby","broken":"Line blocked",
	"surplus":"Waiting for surplus","heat_out":"Using stored heat","heat_in":"Storing heat",
	"generating":"Supplying grid","standby":"On standby","reacting":"Consuming gases",
	"hot":"Heat limited","water_full":"Drain water","fuel":"Supply hydrogen and oxygen",
	"moving":"Transferring","blocked":"Awaiting outlet","seeking":"Acquiring",
	"reserve":"Reserved space","target":"Intake target met",
	"obstructed":"View blocked","standby_pass":"Between passes","receiving":"Receiving"}
const BULK := ["depot","junction","dispatch","overpass"]
const MIN_IDLE := .047
const SLED_INTERVAL := 3.25
const SLED_GAP := 2.25
const SLED_SPEED := 3.45
const SHUTTLE_KW := .18


static func count(hold: Dictionary) -> int:
	var n := 0
	for k: String in hold: n+=int(hold[k])
	return n


static func mass(hold: Dictionary) -> float:
	var result := 0.
	for k: String in hold:
		result+=Catalog.CARGO[k].kg*hold[k]
	return result


static func move(source: Dictionary, destination: Dictionary, kind: String, amount: int) -> int:
	if amount<=0 or is_same(source,destination): return 0
	var sent := mini(source.get(kind,0),amount)
	if sent<=0: return 0
	source[kind]-=sent
	if source[kind]==0: source.erase(kind)
	destination[kind]=destination.get(kind,0)+sent
	return sent


static func add(hold: Dictionary, items: Dictionary) -> void:
	for k: String in items: hold[k]=hold.get(k,0)+items[k]


static func recipe_id(unit: Dictionary) -> String:
	if unit.kind=="digger": return unit.mineral
	return unit.get("recipe",unit.kind)


static func recipe(unit: Dictionary) -> Dictionary:
	return RECIPES.get(recipe_id(unit),{})


static func accepts(u: Dictionary, item: String) -> bool:
	if u.kind in BULK: return true
	if u.kind=="cell": return item in Generators.GASES
	var rule := recipe(u)
	if rule.is_empty(): return false
	return rule.input.has(item)


static func delivers(u: Dictionary, item: String) -> bool:
	if u.kind in BULK: return true
	if u.kind=="cell": return item=="water"
	var rule := recipe(u)
	return not rule.is_empty() and rule.output.has(item)


static func room(u: Dictionary, item: String) -> int:
	if not accepts(u,item): return 0
	var cap:=capacity(u)
	if u.kind in BULK: return maxi(0,cap-count(u.stock)-int(u.get("road_reserved",0)))
	# Keep distinct input and output bins so excess feed cannot prevent
	# a finished batch from clearing the tool.
	return maxi(0,cap-int(u.stock.get(item,0)))


static func capacity(u:Dictionary) -> int:
	var total:int=Catalog.CARDS[u.kind].get("capacity",0)
	if u.kind in ["depot","dispatch"]:total*=clampi(u.get("level",1),1,3)
	return total


## A policy governs new automatic departures only. Physical room remains
## available to the operator, returning workshop tools and committed loads.
static func intake_limits(hub:Dictionary,stock:Dictionary,bulk:="") -> Dictionary:
	var custom:Dictionary=hub.get("intake",{})
	var index:=clampi(hub.get("level",1)-1,0,2)
	var full:bool=custom.get("fill",false)
	var defaults:int=[24,36,48][index]
	var reserve:int=0 if full or bulk!="" else [18,24,36][index]
	var targets:={}
	for key:String in Catalog.SEAMS:
		var target:=capacity(hub) if full or key==bulk else defaults
		# A deliberately set limit is a hard stop, including on a live
		# order. The ordinary buffer can expand for requested feed.
		var requested_feed:int=hub.get("requisition",{}).get(key,0)
		if requested_feed>0:target=clampi(stock.get(key,0)+requested_feed,target,capacity(hub))
		targets[key]=custom.get(key,target)
	return {"reserve":custom.get("reserve",reserve),"targets":targets,"bulk":bulk}


static func intake_hold(budget:Dictionary,item:String,amount:=1,road:=false) -> String:
	if budget.is_empty():return ""
	if budget.free<amount:
		if budget.limits.reserve==0:return "Depot %02d • no space for %d"%[budget.id,amount]
		return "Depot %02d • %s reserved"%[budget.id,Catalog.counted(budget.limits.reserve,"slot")]
	if budget.left.get(item,amount)<amount:
		return "Depot %02d • %s target %d"%[budget.id,Catalog.noun(item).to_lower(),budget.limits.targets[item]]
	if not road and not budget.trip.is_empty():
		var trip:Dictionary=budget.trip
		if budget.free-trip.held<amount or (item==trip.item and budget.left.has(item) and budget.left[item]-trip.held<amount):
			return "Depot %02d • %s for Tern"%[budget.id,Catalog.counted(trip.held,"slot")]
	return ""


static func has_all(hold: Dictionary, need: Dictionary) -> bool:
	for k: String in need:
		if hold.get(k,0)<need[k]: return false
	return true


static func can_finish(u: Dictionary, rule: Dictionary) -> bool:
	var cap: int = Catalog.CARDS[u.kind].capacity
	for k: String in rule.output:
		if u.stock.get(k,0)+rule.output[k]>cap: return false
	return true


static func want(u: Dictionary) -> void:
	var card: Dictionary = Catalog.CARDS[u.kind]
	u.draw=card.kw+float(u.get("crew_kw",0.))
	u.duty="ready"
	u.running=false
	if u.kind=="electrolyser":
		u.stack_kw=0.
		u.stack_rate=0.
	if not Grid.available(u):
		u.draw=0.
		if u.deploy>0.: u.duty="deploy"
		elif u.fault: u.duty="fault"
		else: u.duty="off"
		return
	if u.kind=="overpass":
		u.draw=Crossing.demand(u)
		return
	if u.has("owner") and not u.working:
		u.draw=MIN_IDLE
		u.duty="waiting"
		return
	var rule := recipe(u)
	if not rule.is_empty():
		if not can_finish(u,rule): u.duty="full"
		elif not u.in_process and not has_all(u.stock,rule.input): u.duty="idle"
		else: u.duty="making"
		u.draw=card.kw*(1.+.58*(u.multiplier-1.)) if u.duty=="making" else MIN_IDLE
		if u.kind=="electrolyser" and u.duty=="making" and u.get("surplus",false):
			# Only the reaction is flexible. The controller and any moving
			# cargo stay on the ordinary bus, exactly as in standby.
			u.stack_kw=u.draw-MIN_IDLE
			u.draw=MIN_IDLE
	elif u.kind in BULK:
		if count(u.stock)>=capacity(u): u.duty="full"
		elif u.stock.is_empty(): u.duty="empty"


static func step(u: Dictionary, dt: float, net: Dictionary) -> bool:
	if not Grid.available(u): return false
	if not u.powered:
		u.duty="blackout" if net.generation>0. or net.charge>0. else "no_power"
		return false
	if u.kind in ["fission","cell"]:
		u.duty=Generators.condition(u)
	elif u.kind=="iris":u.duty=Grid.Iris.condition(u)
	elif u.kind=="receiver":
		if u.link==Grid.Meridian.LINK:u.duty="receiving"
		elif u.blind!="":u.duty="obstructed"
		elif u.link==Grid.Meridian.SEEK:u.duty="seeking"
		else:u.duty="standby_pass"
	elif u.kind=="solar":
		if u.sun_kw<.001: u.duty="shadow"
	elif u.kind in Grid.CELLS:
		if u.flow>.001: u.duty="draining"
		elif u.flow<-.001: u.duty="charging"
		elif u.energy>Grid.charge_limit(u)*.995: u.duty="charged"
		else: u.duty="waiting"
	elif u.kind=="mast":
		u.shaft+=dt
	elif u.duty=="making":
		var effort:float=dt*u.multiplier
		if u.kind=="electrolyser" and u.get("surplus",false):
			effort*=u.stack_rate
			if effort<=0.:return false
		var rule := recipe(u)
		if not u.in_process:
			if not has_all(u.stock,rule.input) or not can_finish(u,rule): return false
			u.in_process=true
			for k: String in rule.input: move(u.stock,u.batch,k,rule.input[k])
		u.running=true
		u.shaft+=effort
		u.phase+=effort/rule.time
		if u.phase>=.9999999:
			u.phase=maxf(0.,u.phase-1.)
			u.in_process=false
			u.batch.clear()
			add(u.stock,rule.output)
			u.batches+=1
			return true
	return false


static func light(u: Dictionary) -> String:
	match u.duty:
		"fault": return "fault"
		"deploy","off": return "off"
		"no_power","blackout","shadow","fuel","hot": return "starved"
		"full","water_full": return "full"
		"empty","idle","waiting","standby","surplus": return "idle"
	return "live"


static func fill(u: Dictionary, other := false) -> float:
	if u.kind in Grid.CELLS: return u.energy/Grid.charge_limit(u)
	if u.kind=="fission": return u.heat if other else u.flow/Generators.LANDER_KW
	if u.kind=="cell": return float(u.stock.get("hydrogen" if other else "oxygen",0))/Catalog.CARDS.cell.capacity
	var cap:=capacity(u)
	if cap==0: return 0.
	if u.kind in BULK: return float(count(u.stock))/cap
	if u.kind=="electrolyser": return float(u.stock.get("hydrogen" if other else "oxygen",0))/cap
	var rule := recipe(u)
	if rule.is_empty(): return 0.
	return float(u.stock.get(rule.output.keys()[0],0))/cap


static func requested(line:Dictionary,dest:Dictionary,item:String,gate:Dictionary={}) -> bool:
	if not gate.is_empty():
		if gate.has("pass_to"):
			if gate.pass_filter not in ["",item] or not accepts(gate.pass_to,item):return false
		if gate.committed:return true
		if gate.filter not in ["",item] or (gate.has("remaining") and gate.remaining.get(item,0)<=0):return false
		if gate.has("budget"):
			var reason:=intake_hold(gate.budget,item)
			if reason!="":
				gate.hold=reason
				return false
		return true
	if not dest.has("requisition"):return true
	var need:int=dest.requisition.get(item,0)
	for car:Dictionary in line.cars:
		if car.item==item:need-=1
	return need>0


static func choose_item(line: Dictionary, source: Dictionary, dest: Dictionary, gate:Dictionary={}) -> String:
	if source.has("owner") or dest.has("owner"):return ""
	if source.kind=="junction" and not Turnout.is_ready(source,line): return ""
	var mask: String = line.filter
	if source.kind=="overpass":
		if source.cars.is_empty():return ""
		var head:String=source.cars[0].item
		if mask not in ["",head] or not Crossing.ready(source,head):return ""
		if not accepts(dest,head) or not requested(line,dest,head,gate):return ""
		return head
	if not mask.is_empty():
		if source.stock.get(mask,0)>0 and delivers(source,mask) and accepts(dest,mask) and requested(line,dest,mask,gate): return mask
		return ""
	for k: String in source.stock:
		if delivers(source,k) and accepts(dest,k) and source.stock[k]>0 and requested(line,dest,k,gate): return k
	return ""


static func can_connect(source: Dictionary, dest: Dictionary) -> bool:
	for item: String in Catalog.CARGO:
		if delivers(source,item) and accepts(dest,item): return true
	return false


static func demand_line(line: Dictionary, a: Dictionary, b: Dictionary, gate:Dictionary={}) -> void:
	if a.kind=="overpass":Crossing.outlet(a,line)
	line.candidate=choose_item(line,a,b,gate)
	if line.enabled and (not line.candidate.is_empty() or not line.cars.is_empty()):
		a.draw+=SHUTTLE_KW*.5
		b.draw+=SHUTTLE_KW*.5


static func move_line(line: Dictionary, a: Dictionary, b: Dictionary, dt: float, gate:Dictionary={}) -> String:
	line.running=false
	if a.get("road_lift",false) or b.get("road_lift",false):
		line.duty="waiting"
		return ""
	if not line.enabled:
		line.duty="off"
		return ""
	if not a.powered or not b.powered:
		line.duty="no_power"
		return ""
	line.cooldown=maxf(0.,line.cooldown-dt)
	var cars: Array = line.cars
	var limit: float = line.path.length
	if b.kind=="overpass":limit=Crossing.inlet_limit(b,limit)
	var speed := SLED_SPEED*dt
	var arrived := ""
	if not cars.is_empty():
		var front: Dictionary = cars[0]
		front.s=minf(front.s+speed,limit)
		if front.s>=limit:
			if front.s>=line.path.length and room(b,front.item)>0 and (b.kind not in ["junction","overpass"] or b.accepting):
				arrived=front.item
				b.stock[arrived]=int(b.stock.get(arrived,0))+1
				if b.kind=="junction": Turnout.admit(b,line,arrived)
				elif b.kind=="overpass":Crossing.admit(b,arrived)
				cars.pop_front()
				line.delivered+=1
			else: line.duty="full"
		for i in range(1 if arrived.is_empty() else 0,cars.size()):
			var ceiling: float = cars[i-1].s-SLED_GAP if i>0 else limit
			cars[i].s=minf(cars[i].s+speed,ceiling)
	# A full receiver stops the string of pallets. No cargo is discarded.
	var blocked: bool = not cars.is_empty() and cars[0].s>=limit
	if not blocked and line.cooldown<=0. and (cars.is_empty() or cars[-1].s>=SLED_GAP):
		var item := choose_item(line,a,b,gate)
		if not item.is_empty():
			if not gate.is_empty() and not gate.committed:
				if gate.has("remaining"):gate.remaining[item]-=1
				if gate.has("budget"):
					gate.budget.free-=1
					if gate.budget.left.has(item):gate.budget.left[item]-=1
			a.stock[item]-=1
			if a.stock[item]==0: a.stock.erase(item)
			if a.kind=="junction": Turnout.release(a)
			elif a.kind=="overpass":Crossing.release(a)
			cars.append({"item":item,"s":0.,"id":line.next_car})
			line.next_car+=1
			line.cooldown=SLED_INTERVAL
	line.duty="full" if blocked else ("idle" if cars.is_empty() else "making")
	if line.duty=="idle" and gate.has("hold"):
		line.duty="target" if gate.budget.free>0 else ("reserve" if gate.budget.limits.reserve else "full")
		if not gate.budget.trip.is_empty():line.duty="reserve"
	line.running=not blocked and not cars.is_empty()
	return arrived
