class_name FieldYard
extends RefCounted
## This is the authoritative simulation. Scene nodes mirror it, never own cargo.
## All transactions check their endpoints again at commit time.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Region := preload("res://scripts/world/region.gd")
const Foundation := preload("res://scripts/sim/foundation.gd")
const RangeSite:=preload("res://scripts/sim/flight_range.gd")
const Power := preload("res://scripts/sim/grid.gd")
const Generator := preload("res://scripts/sim/generators.gd")
const Pressure := preload("res://scripts/sim/pressure.gd")
const Way := preload("res://scripts/sim/guideway.gd")
const Line := preload("res://scripts/sim/production.gd")
const Crossing:=preload("res://scripts/sim/crossing.gd")
const Turnout := preload("res://scripts/sim/turnout.gd")
const ArchiveLog:=preload("res://scripts/sim/polar_archive.gd")
const Commissions:=preload("res://scripts/sim/commissions.gd")
const Condition:=preload("res://scripts/sim/condition.gd")
const Work:=preload("res://scripts/sim/work_orders.gd")
const Fleet:=preload("res://scripts/routes/fleet.gd")
const STEP := .25
const PACK_LIMIT := 135.
# A complete crew resupply fits in an empty field pack. One water pallet
# can go straight into the grow bed. The rest is for the shared pantry.
const WATCH_PACK:={"water":2,"oxygen":1,"nutrient":1}
const TRUCK_LIMIT := 1100.
const BELT_PRICE := 1
const MAX_REACH := 29.
const DOCK_RADIUS := 12.
const PACK_RADIUS := 10.
const TAILGATE_RADIUS := 8.
const FRAME_RADIUS := 22.
const ERECT := {"hearth":5.2,"solar":3.65,"mast":3.4,"press":3.2,"digger":3.2,
	"crew_wing":6.5,"workshop":6.5,"pylon":4.6,"overpass":6.85,"iris":10.2,"receiver":6.8,"fission":12.,
	"launch":12.,"gallery":7.}
const HABITABLE := ["hearth","crew_wing","workshop","gallery"]
signal changed(reason: String, id: int)
signal produced(unit: int, output: Dictionary)
signal sent(sender: int, receiver: int, kind: String)
signal power_gap(bus: int)
signal work_ready(depot:int,product:String)
signal event(text: String, detail: String)
signal inspection(notice:Dictionary)

var field: Region
var rocks:Node
var survey := Foundation.new()
var grid := Power.new()
var units := {}
var leads := {}
var condition:=Condition.new()
var archives:=ArchiveLog.new()
var commissions:=Commissions.new()
var jobs:={}
const Feed:=preload("res://scripts/sim/feed.gd")
var _gates:={}
var fleet:=Fleet.new()
var lines := {}
var caches := {}
var pack := {}
var truck := {}
# Updated by the pilot. A moving rover must never be a building supply.
var parked:=Vector3.INF
var printed := {}
var shipped := {}
var phase := 1
var frames := 0
var unlimited := false
var sandbox := false
var time := 0.
var count := 1
var revision := 0
var last_error := ""
var _accum := 0.
var _obstacles := []
var _active_gaps := {}
var _was_built := {}


func setup(region: Region, geology, creative := false, waive := false) -> void:
	field=region
	rocks=geology
	survey.setup(region,geology)
	fleet.setup(self,geology)
	grid.field=region
	grid.commissions=commissions
	sandbox=creative
	unlimited=creative and waive
	frames=62 if creative else 0
	rebuild()


func new_id() -> int:
	var i := count
	count+=1
	return i


func reject(reason: String) -> int:
	last_error=reason
	return -1


func rebuild(grade := false) -> void:
	revision+=1
	condition.reconcile(units)
	_obstacles=survey.obstacles(units,lines)
	for u: Dictionary in units.values():
		if u.kind=="junction": u.merge=false
	for r: Dictionary in lines.values():
		if r.get("inlet","A")=="C": units[r.b].merge=true
	if grade:
		field.grade(Foundation.beds(units))
		fleet.planner.regrade()
		for r: Dictionary in lines.values():
			var path := Way.plan(units[r.a],units[r.b],field,r.get("outlet","B"),r.get("inlet","A"))
			if not path.ok: continue
			var ratio: float = path.length/r.path.length
			for load: Dictionary in r.cars:
				load.s=clampf(load.s*ratio,0.,path.length)
			r.path=path
	grid.rebuild(units,leads)
	_balance(0.)


func obstacles() -> Array:
	return _obstacles.duplicate()


func unlocked(kind: String) -> bool:
	return Catalog.CARDS.has(kind) and (sandbox or phase>=Catalog.CARDS[kind].unlock)


func field_spares() -> int:
	var n:=archives.count()
	for u:Dictionary in units.values():
		if u.kind=="helios":n-=1
	return maxi(0,n)


func closest(kind: String, position: Vector3, distance := INF, powered_only := false) -> int:
	var result := 0
	for u: Dictionary in units.values():
		if u.kind!=kind or (powered_only and not u.powered): continue
		var d: float = position.distance_to(u.position)
		if d<distance:
			distance=d
			result=u.id
	return result


func in_reach(at:Vector3) -> bool:
	return parked.is_finite() and at.distance_to(parked)<=DOCK_RADIUS


func available_frames(at: Vector3) -> int:
	var amount := frames
	if in_reach(at):amount+=int(truck.get("frame",0))
	for u: Dictionary in units.values():
		if u.has("owner"):continue
		if u.kind in ["depot","press","dispatch"] and at.distance_to(u.position)<=FRAME_RADIUS:
			amount+=int(u.stock.get("frame",0))
	return amount


func parts_stock(at: Vector3) -> Array:
	var stores := []
	for unit: Dictionary in units.values():
		if unit.has("owner"):continue
		if unit.kind in ["depot","assembler","dispatch"] and at.distance_to(unit.position)<=FRAME_RADIUS:
			stores.append(unit.stock)
	stores.append(pack)
	if in_reach(at) and not truck.is_empty():stores.append(truck)
	return stores


# Warn in the placement preview before drawing from the cargo bay. Keep
# loaded deliveries intact whenever local and portable supply will do.
func from_rover(kind:String,at:Vector3,yaw:=0.) -> Dictionary:
	at=Catalog.receiving(kind,at,yaw)
	var load_items:={}
	if unlimited or truck.is_empty() or not in_reach(at):return load_items
	var card:Dictionary=Catalog.CARDS[kind]
	var count_needed:=int(card.cost)-available_frames(at)+int(truck.get("frame",0))
	if count_needed>0:load_items.frame=count_needed
	if not card.has("parts"):return load_items
	var local_supply:={}
	for store:Dictionary in parts_stock(at):
		if not is_same(store,truck):Line.add(local_supply,store)
	for k:String in card.parts:
		var n:=int(card.parts[k])-int(local_supply.get(k,0))
		if n>0:load_items[k]=n
	return load_items


func missing(need: Dictionary, at: Vector3, preview_parked:=false) -> String:
	if unlimited or need.is_empty(): return ""
	var supply := {}
	for inventory in parts_stock(at): Line.add(supply,inventory)
	if preview_parked and parked.is_finite() and not in_reach(at):Line.add(supply,truck)
	var list := PackedStringArray()
	for k: String in need:
		var short := int(need[k])-int(supply.get(k,0))
		if short>0: list.append(Catalog.freight(k,short))
	return ", ".join(list)


func consume(need: Dictionary, at: Vector3) -> Dictionary:
	if need.is_empty() or unlimited: return {}
	if not missing(need,at).is_empty(): return {}
	var spent := {}
	var aboard:=0
	for store:Dictionary in parts_stock(at):
		for k: String in need:
			var moved:=Line.move(store,spent,k,need[k]-int(spent.get(k,0)))
			if is_same(store,truck):aboard+=moved
	if aboard:changed.emit("transfer",0)
	return spent


func collar(id: int) -> int:
	for u: Dictionary in units.values():
		if u.get("parent",0)==id: return u.id
	return 0


func socket_for(kind: String, target: Vector3, radius := 13.) -> Dictionary:
	var parent_kind: String = Catalog.CARDS[kind].get("collar","")
	var dock := {}
	for u: Dictionary in units.values():
		if u.kind!=parent_kind or collar(u.id)>0: continue
		var p: Vector3 = u.position+Vector3.BACK.rotated(Vector3.UP,u.yaw)*10.
		var distance := Foundation.xz(target-p).length()
		if distance<radius:
			radius=distance
			dock={"position":p,"yaw":u.yaw,"id":u.id}
	return dock


func keep_clear(kind: String, at: Vector3) -> String:
	if kind=="helios" and not sandbox and field_spares()==0:
		return "Recover a survey recorder or dismantle an R04."
	if kind=="fission":
		if Foundation.xz(at).length()<Generator.SEPARATION:
			return "Keep at least 1 km from Shearwater."
		if not sandbox and closest("fission",at)>0:
			return "One sealed power lander is assigned to this mission."
		for u: Dictionary in units.values():
			if u.kind in HABITABLE and Foundation.xz(u.position-at).length()<Generator.SEPARATION:
				return "Keep at least 1 km from inhabited modules."
	elif kind in HABITABLE:
		for u: Dictionary in units.values():
			if u.kind=="fission" and Foundation.xz(u.position-at).length()<Generator.SEPARATION:
				return "Keep habitation 1 km from the power lander."
	return ""


func spend(quantity: int, at: Vector3) -> int:
	if unlimited: return 0
	if quantity>available_frames(at): return reject("Need %s. Salvage equipment or collect frames from a press."%Catalog.counted(quantity,"build frame"))
	# Consume local pallets first to leave the portable kit for remote work.
	var left := quantity
	var spent := {}
	for unit: Dictionary in units.values():
		if left<=0: break
		if unit.has("owner"):continue
		if unit.kind not in ["depot","press","dispatch"] or at.distance_to(unit.position)>FRAME_RADIUS: continue
		left-=Line.move(unit.stock,spent,"frame",left)
	var portable:=mini(frames,left)
	frames-=portable
	if portable<left:
		Line.move(truck,spent,"frame",left-portable)
		changed.emit("transfer",0)
	return quantity


func _under_span(site:Dictionary) -> int:
	# The protective work area covers the entire width of a truck and its
	# overhang. Leave a running service in place between installations.
	for task:Dictionary in fleet.lines.values():
		if Foundation.inside(fleet.pose(task).origin,site,5.1):return task.id
	return 0


func preview(kind: String, point: Vector3, yaw: float, avoid: Array = [], check_price := true) -> Dictionary:
	if not Catalog.CARDS.has(kind): return {"ok":false,"message":"Unknown installation."}
	var spec: Dictionary = Catalog.CARDS[kind]
	var obs := _obstacles+avoid
	var dock := {}
	var apron:=closest("launch",point) if _was_built.has("launch") else 0
	var gallery:=closest("gallery",point) if _was_built.has("gallery") else 0
	if kind=="gallery" and apron:yaw=RangeSite.bearing(point,units[apron].position)
	if spec.has("collar"):
		dock=socket_for(kind,point)
		if not dock.is_empty():
			point=dock.position
			yaw=dock.yaw
			for i in obs.size():
				if obs[i].id==dock.id:
					obs.remove_at(i)
					break
	var info := survey.plan(kind,point,yaw,obs,not dock.is_empty())
	info.parent=dock.get("id",0)
	info.receiving=Catalog.receiving(kind,info.position,info.yaw)
	if kind in ["launch","gallery"] or (apron and gallery):
		var reason:=RangeSite.placement(field,units,info,apron,gallery)
		if reason!="":
			info.ok=false
			info.message=reason
			return info
	if spec.has("collar") and dock.is_empty():
		info.ok=false
		info.message="Aim at a free rear collar on "+Catalog.noun(spec.collar)+"."
		return info
	if not info.ok: return info
	var road:=fleet.traffic.occupied(info.center,info.yaw,info.size,kind)
	if road>0:
		info.ok=false
		info.message="Leave room for Tern %02d. Move the site off its route."%road
		return info
	if kind=="overpass":
		var waiting:=_under_span(info)
		if waiting:
			info.ok=false
			info.message="Wait for Tern %02d to clear the work area."%waiting
			return info
	var separation := keep_clear(kind,info.position)
	var needed := missing(spec.get("parts",{}),info.receiving)
	if not unlocked(kind):
		info.message="Requires phase %d." % Catalog.CARDS[kind].unlock
		info.ok=false
	elif kind=="digger" and not sandbox and ({"ore":1,"ice":2,"basalt":3,"ilmenite":3,"silica":3}.get(info.mineral,6)>phase):
		info.message="This seam needs a later survey kit."
		info.ok=false
	elif not separation.is_empty():
		info.message=separation
		info.ok=false
	elif check_price and not needed.is_empty():
		# Distinguish a complete but distant load from a shopping list.
		info.message="Bring "+needed+"."
		if not truck.is_empty() and missing(spec.parts,info.receiving,true).is_empty():
			info.message=_parking_hint(kind)
		info.ok=false
	elif check_price and not unlimited and available_frames(info.receiving)<spec.cost:
		info.message="Not enough build frames within reach."
		if parked.is_finite() and not in_reach(info.receiving) and available_frames(info.receiving)+int(truck.get("frame",0))>=spec.cost:
			info.message=_parking_hint(kind)
		info.ok=false
	return info


func _parking_hint(kind:String) -> String:
	if kind=="launch":return "Rotate the stand toward Kestrel or park closer."
	return "Park Kestrel within 12 m to use the cargo aboard."


func construct(kind: String, p: Vector3, yaw: float, avoid: Array = [], link_nearby := false) -> int:
	last_error=""
	var plan := preview(kind,p,yaw,avoid)
	if not plan.ok: return reject(plan.message)
	var spec: Dictionary = Catalog.CARDS[kind]
	var cost := spend(spec.cost,plan.receiving)
	if cost<0: return -1
	var id := new_id()
	var u := {"id":id,"kind":kind,"position":plan.position,"yaw":plan.yaw,"mineral":plan.mineral,
		"cost":cost,"level":1,"multiplier":1.,"enabled":true,"fault":false,"powered":false,
		"priority":spec.priority,"draw":spec.kw,"deploy":ERECT.get(kind,2.55),"duty":"deploy",
		"flow":0.,"energy":0.,"sun_kw":0.,"light_note":"","bus":id,"running":false,
		"stock":{},"batch":{},"in_process":false,"phase":0.,"shaft":0.,"batches":0,
		"pressure":0.,"age":0.,"home":false,"parent":plan.parent,
		"parts":consume(spec.get("parts",{}),plan.receiving)}
	if kind=="cell": u.work_kj=0.
	if kind=="electrolyser":u.surplus=false
	if kind=="cold": u.recipe="oxygen_liquid"
	if kind=="fission": u.heat=0.
	if kind=="iris":Power.Iris.commission(u)
	if kind=="receiver":
		u.acquire=Power.Meridian.MIN_FIX
		u.priority_beam=false
	if kind in HABITABLE: Pressure.prime(u)
	if kind=="junction": Turnout.initialise(u)
	if kind=="overpass":Crossing.initialise(u)
	units[id]=u
	_was_built[kind]=true
	if plan.parent>0: _add_wire(plan.parent,id,"internal")
	elif link_nearby:
		var best := 24.
		var target := 0
		for other: Dictionary in units.values():
			if id==other.id: continue
			var d:=Catalog.span(u,other)
			if d<best:
				best=d
				target=other.id
		if target!=0: _add_wire(id,target,"auto")
	rebuild(true)
	changed.emit("install",id)
	return id


func _add_wire(a: int,b: int, mode := "lead") -> int:
	var id := new_id()
	leads[id]={"id":id,"a":a,"b":b,"closed":true,"mode":mode}
	return id


func high_voltage(a: int,b: int) -> bool:
	return units[a].kind=="pylon" and units[b].kind=="pylon"


func link_check(a: int,b: int) -> String:
	if a==b or not units.has(a) or not units.has(b): return "Choose another machine."
	var span:=Catalog.span(units[a],units[b])
	if high_voltage(a,b):
		if span>Generator.TRUNK: return "Transmission reel ends at 1.4 km. Add a pylon."
	elif span>Power.WIRE_LIMIT:
		return "Cable reel ends at 185 m. Add a relay or another connection."
	for link: Dictionary in leads.values():
		if (link.a==a and link.b==b) or (link.a==b and link.b==a): return "Already connected."
	return ""


func wire(a: int,b: int) -> int:
	last_error=link_check(a,b)
	if last_error!="": return -1
	var id := _add_wire(a,b,"trunk" if high_voltage(a,b) else "lead")
	rebuild()
	changed.emit("wire",id)
	return id


func adjacent(id: int, list: Dictionary) -> Array[int]:
	var result: Array[int] = []
	for edge: Dictionary in list.values():
		if edge.a==id or edge.b==id: result.append(edge.id)
	return result


func rail_check(a: int,b: int) -> Dictionary:
	if a==b or not units.has(a) or not units.has(b):
		return {"ok":false,"message":"Choose another installation."}
	return between(units[a],units[b])


func between(src:Dictionary,dst:Dictionary) -> Dictionary:
	var workshop:=Work.follows(src,dst) and (phase>=2 or sandbox)
	if not workshop and not Line.can_connect(src,dst):
		return {"ok":false,"message":"The receiver needs a different product."}
	var from:=Turnout.sockets(src,lines,false)
	var to:=Turnout.sockets(dst,lines,true)
	if from.is_empty(): return {"ok":false,"message":"Output already in use."}
	if to.is_empty(): return {"ok":false,"message":"Intake already in use."}
	var rest: Array = []
	for check: Dictionary in _obstacles:
		if check.id!=src.id and check.id!=dst.id: rest.append(check)
	var best:={"ok":false,"message":"No clear route."}
	for output in from:
		for input in to:
			var path:=Way.plan(src,dst,field,output,input)
			if path.ok:
				var clear:=survey.track_clear(path,rest)
				if clear.ok:clear=fleet.traffic.track(path)
				if not clear.ok:
					clear.points=path.points
					path=clear
			if not path.ok:
				if not best.ok: best=path
				continue
			if not best.ok or path.length<best.length:
				best=path
				best.outlet=output
				best.inlet=input
	if best.ok and workshop and not Line.can_connect(src,dst):
		best.message="Workshop link. Set a work order at the depot."
	return best


func rail(a: int,b: int) -> int:
	last_error=""
	var path := rail_check(a,b)
	if not path.ok: return reject(path.message)
	var cost := spend(BELT_PRICE,units[b].position)
	if cost<0: return -1
	var id := new_id()
	lines[id]={"id":id,"a":a,"b":b,"cost":cost,"path":path,"filter":"","enabled":true,
		"running":false,"cars":[],"delivered":0,"cooldown":0.,"next_car":1,"duty":"idle","candidate":"",
		"outlet":path.outlet,"inlet":path.inlet,"deck_start":units[a].kind in ["junction","overpass"]}
	Work.extend(self,lines[id])
	rebuild()
	changed.emit("rail",id)
	return id


func toggle(id: int) -> bool:
	var reason := ""
	if units.has(id):
		var u: Dictionary = units[id]
		u.enabled=not u.enabled
		if u.kind=="receiver":u.acquire=Power.Meridian.MIN_FIX
		if u.has("owner"):jobs[u.owner].dirty=true
		reason="switch"
	elif leads.has(id):
		leads[id].closed=not leads[id].closed
		reason="breaker"
	elif lines.has(id):
		lines[id].enabled=not lines[id].enabled
		reason="line_switch"
	else: return false
	rebuild()
	changed.emit(reason,id)
	return true


func _store_at(p: Vector3, stock: Dictionary) -> void:
	if stock.is_empty(): return
	for cache: Dictionary in caches.values():
		if p.distance_to(cache.position)<2.:
			Line.add(cache.stock,stock)
			return
	var id := new_id()
	caches[id]={"id":id,"position":field.ground(Foundation.xz(p)),"stock":stock.duplicate()}


func _remove_line(id: int) -> void:
	var line: Dictionary = lines[id]
	for car: Dictionary in line.cars:
		var at := Way.sample(line.path,car.s).origin
		_store_at(at,{car.item:1})
	frames+=line.cost
	lines.erase(id)


func dismantle(id: int, suit := Vector3.INF, rover := Vector3.INF) -> int:
	last_error=""
	var original := frames
	var ground_changed := false
	if units.has(id):
		var u: Dictionary = units[id]
		if fleet.berths.has(id):return reject("Recover Tern %02d before removing its stop."%fleet.berths[id])
		if collar(id)>0: return reject("Remove the attached pressure wing first.")
		if u.kind=="launch" and closest("gallery",u.position):return reject("Recover the observation gallery first.")
		var check := Foundation.collision_area(u)
		if u.kind=="overpass" and _under_span(check):
			return reject("Wait for the truck to clear the crossing.")
		if Foundation.inside(suit,check,.2) or Foundation.inside(rover,check,1.9):
			return reject("Clear the work site before reclaiming it.")
		if jobs.has(id):Work.cancel(self,id)
		elif u.has("owner"):Work.cancel(self,u.owner)
		for w: int in adjacent(id,leads): leads.erase(w)
		for e: int in adjacent(id,lines): _remove_line(e)
		var loose: Dictionary = u.stock.duplicate()
		Line.add(loose,u.batch)
		Line.add(loose,u.get("parts",{}))
		if u.get("work_kj",0.)>0.: Line.add(loose,{"water":1})
		# Keep the salvage case out of the driving lane.
		_store_at(Catalog.panel(u),loose)
		frames+=u.cost
		units.erase(id)
		fleet.history.erase_drafts_at(id)
		ground_changed=true
	elif leads.has(id):
		if leads[id].mode=="internal": return reject("The feed is part of the pressure collar. Use its breaker.")
		leads.erase(id)
	elif lines.has(id):
		if lines[id].has("owner"):Work.cancel(self,lines[id].owner)
		_remove_line(id)
	else: return reject("Nothing to reclaim here.")
	rebuild(ground_changed)
	changed.emit("remove",id)
	return frames-original


func research_lock(key:String) -> String:
	if sandbox:return ""
	for id:String in ArchiveLog.SITES:
		var find:Dictionary=ArchiveLog.SITES[id]
		if find.route==key and not archives.ready(id):return find.code+" "+find.name
	return ""


func choose_recipe(id: int, key: String) -> bool:
	last_error=""
	if not units.has(id) or not Line.RECIPES.has(key):
		reject("No such process.")
		return false
	var u: Dictionary=units[id]
	var process: Dictionary=Line.RECIPES[key]
	if u.has("owner"):
		reject("Release the work order at depot %02d first."%u.owner)
		return false
	if u.kind=="digger" or u.kind!=process.machine:
		reject("Choose the correct machine for this process.")
		return false
	if not sandbox and phase<process.phase:
		reject("Process opens in phase %d." % process.phase)
		return false
	var source:=research_lock(key)
	if not source.is_empty():
		reject("Recover the recorder on "+source+" first.")
		return false
	if Line.recipe_id(u)==key: return true
	# Never return duplicate inputs. The next batch can use the previous
	# stock or the operator can take it along to a different line.
	Line.add(u.stock,u.batch)
	u.batch.clear()
	u.phase=0.
	u.in_process=false
	u.recipe=key
	rebuild()
	changed.emit("recipe",id)
	return true


func _panel_plan(id:int, angle:float, avoid:Array=[]) -> Dictionary:
	var obs:=avoid.duplicate()
	for thing: Dictionary in _obstacles:
		if thing.id!=id: obs.append(thing)
	return survey.plan("solar",units[id].position,angle,obs,true)


func alignment(bus:Dictionary) -> Dictionary:
	return grid.alignment(bus,time,_panel_plan)


func align_panel(id: int, avoid: Array=[]) -> bool:
	last_error=""
	if not units.has(id) or units[id].kind!="solar": return false
	var u: Dictionary=units[id]
	var angle:=Power.face_sun(time)
	# Recheck with the live operator, vehicles and the latest bearing.
	var plan:=_panel_plan(id,angle,avoid)
	if not plan.ok:
		reject(plan.message)
		return false
	u.yaw=angle
	u.deploy=1.5
	rebuild(true)
	changed.emit("turn",id)
	return true


func protect_bank(id:int) -> bool:
	if not units.has(id) or units[id].kind not in Power.CELLS:return false
	var u:Dictionary=units[id]
	u.protected=not u.get("protected",false)
	rebuild()
	changed.emit("reserve",id)
	return true


func store_heat(id:int) -> bool:
	if not units.has(id) or units[id].kind!="iris":return false
	var u:Dictionary=units[id]
	u.heat_first=not u.heat_first
	grid.invalidate_forecast()
	_balance(0.)
	changed.emit("heat",id)
	return true


func surplus_only(id:int) -> bool:
	if not units.has(id) or units[id].kind!="electrolyser":return false
	var u:Dictionary=units[id]
	u.surplus=not u.get("surplus",false)
	grid.invalidate_forecast()
	_balance(0.)
	changed.emit("surplus",id)
	return true


func assign_beam(id:int) -> bool:
	if not units.has(id) or units[id].kind!="receiver":return false
	var receiver:Dictionary=units[id]
	receiver.priority_beam=not receiver.get("priority_beam",false)
	grid.invalidate_forecast()
	_balance(0.)
	changed.emit("beam",id)
	return true


func improve(id: int) -> int:
	last_error=""
	if not units.has(id): return reject("No installation selected.")
	var u: Dictionary = units[id]
	if phase<2 and not sandbox: return reject("Unlock service tools in the next phase.")
	if u.kind=="fission":
		if u.get("loop",false): return reject("Secondary radiator circuit already fitted.")
		var need := {"cryoloop":1,"radiator":1}
		var short := missing(need,u.position)
		if short!="": return reject("Bring "+short+".")
		Line.add(u.parts,consume(need,u.position))
		u.loop=true
		u.level=2
		rebuild()
		changed.emit("improve",id)
		return u.level
	if u.level>=3: return reject("Already at full specification.")
	if u.kind not in ["solar","battery","thermal","depot","dispatch","overpass"] and Line.recipe(u).is_empty():
		return reject("This installation has no upgrades.")
	var spent := spend(u.level+1,Catalog.panel(u))
	if spent<0: return -1
	u.cost+=spent
	u.level+=1
	u.multiplier=1.+.40*(u.level-1)
	u.deploy=1.87
	rebuild()
	changed.emit("improve",id)
	return u.level


func _balance(dt: float) -> void:
	_gates=Feed.collect(self)
	for u: Dictionary in units.values():
		Line.want(u)
		if u.kind=="launch" and u.get("conditioning",false) and Power.available(u):
			u.draw+=RangeSite.CHILL_KW
	for line: Dictionary in lines.values():
		if not line.has("owner"):Line.demand_line(line,units[line.a],units[line.b],_gates.get(line.id,{}))
	for task:Dictionary in jobs.values():Work.demand(self,task)
	fleet.demand()
	grid.dispatch(time,dt)
	if _was_built.has("launch"):
		for u:Dictionary in units.values():
			if u.kind=="launch":RangeSite.service(u,dt)
	if dt<=0.:
		for u: Dictionary in units.values():
			if not Power.available(u): continue
			if not u.powered: u.duty="no_power"
			elif u.kind=="overpass":Crossing.advance(u,0.)
			elif u.kind=="junction" and not u.deck.is_empty():
				u.running=u.deck.state not in ["center","handoff"]
				u.duty="moving" if u.running else "blocked"
			elif u.duty=="making": u.running=u.in_process


func tick(dt: float) -> void:
	_accum+=dt
	while _accum+.00000001>=STEP:
		_accum-=STEP
		_step(STEP)


func _step(dt: float) -> void:
	time+=dt
	var connect:=false
	for unit: Dictionary in units.values():
		if unit.kind=="pylon" and unit.deploy>0. and unit.deploy<=dt:connect=true
		unit.deploy=maxf(0.,unit.deploy-dt)
		unit.age+=dt
	if connect:grid.rebuild(units,leads)
	_balance(dt)
	for u: Dictionary in units.values():
		if u.kind in HABITABLE:
			Pressure.step_room(u,dt)
			if u.kind=="workshop" and u.powered: u.shaft+=dt
		if Line.step(u,dt,grid.nets[u.bus]):
			var product: Dictionary = Line.recipe(u).output
			Line.add(printed,product)
			if u.has("owner"):Work.finish(self,u,product)
			produced.emit(u.id,product)
		if u.kind=="junction": _turn(u,dt)
		elif u.kind=="overpass":Crossing.advance(u,dt)
	var delayed:=[]
	for line: Dictionary in lines.values():
		if line.has("owner"):continue
		var gate: Dictionary=units[line.b]
		if gate.kind=="junction" and gate.merge and gate.get("last_entry",0)==line.id:
			delayed.append(line)
			continue
		_advance_line(line,dt)
	for line: Dictionary in delayed: _advance_line(line,dt)
	for task:Dictionary in jobs.values():Work.step(self,task,dt)
	fleet.step(dt)
	if not sandbox:
		for notice:Dictionary in condition.advance(units,phase,dt,grid.nets):_apply_service(notice)
	for bus: Dictionary in grid.nets.values():
		if bus.absent>.04:
			if not _active_gaps.has(bus.id):
				_active_gaps[bus.id]=time
				power_gap.emit(bus.id)
		else: _active_gaps.erase(bus.id)


func _apply_service(notice:Dictionary) -> void:
	if not notice.ok:return
	if notice.changed:
		var station:Dictionary=units[notice.id]
		if jobs.has(station.get("owner",0)):jobs[station.owner].dirty=true
		_balance(0.)
	event.emit(notice.title,notice.detail)
	inspection.emit(notice)


func service_station(id:int,remote:bool) -> Dictionary:
	var receipt:=condition.service(units.get(id,{}),remote)
	_apply_service(receipt)
	return receipt


func _advance_line(line: Dictionary, dt: float) -> void:
	var item := Line.move_line(line,units[line.a],units[line.b],dt,_gates.get(line.id,{}))
	if item!="":
		shipped[item]=shipped.get(item,0)+1
		sent.emit(line.a,line.b,item)


func _turn(u: Dictionary, dt: float) -> void:
	if not u.deck.is_empty():
		var options:=[]
		var priority:=[]
		var filtered:=false
		var item: String=u.deck.item
		for line: Dictionary in lines.values():
			if line.a!=u.id: continue
			if line.filter!="" and line.filter!=item: continue
			var b: Dictionary=units[line.b]
			if line.filter==item: filtered=true
			if not b.powered or Line.room(b,item)<1 or not Line.requested(line,b,item,_gates.get(line.id,{})) or not Turnout.has_clearance(line): continue
			if line.filter==item: priority.append(line)
			else: options.append(line)
		if u.deck.out and lines.has(u.deck.out):
			var edge: Dictionary=lines[u.deck.out]
			if not Line.accepts(units[edge.b],item) or edge.filter not in ["",item]:
				u.deck.out=-1
		Turnout.reserve(u,priority if filtered else options,lines)
	Turnout.advance(u,dt)


## Number of ordinary cargo units left by the mass limit. Portable frames
## on the suit use the external rack and bypass this limit at the caller.
func payload_room(item:String,by_truck:bool) -> int:
	var free:float=(TRUCK_LIMIT if by_truck else PACK_LIMIT)-Line.mass(truck if by_truck else pack)
	return maxi(0,floori(free/Catalog.CARGO[item].kg))


func tailgate(item: String, p: Vector3, truck_at: Vector3, to_truck: bool, n:=999) -> int:
	last_error=""
	if p.distance_to(truck_at)>TAILGATE_RADIUS:return reject("Move to within 8 m of Kestrel.")
	if not Catalog.CARGO.has(item) or n<=0:return reject("Choose a cargo quantity.")
	var source:=pack if to_truck else truck
	var target:=truck if to_truck else pack
	var printed:=item=="frame"
	var supply:int=frames if printed and to_truck else source.get(item,0)
	if supply<1:return reject("No matching cargo.")
	var count_to_move:=mini(n,supply)
	if printed and not to_truck:
		frames+=count_to_move
		truck.frame-=count_to_move
		if truck.frame==0:truck.erase("frame")
	else:
		count_to_move=mini(count_to_move,payload_room(item,to_truck))
		if count_to_move<=0:return reject("Payload limit. Unload first.")
		if printed:
			frames-=count_to_move
			truck.frame=truck.get("frame",0)+count_to_move
		else:Line.move(source,target,item,count_to_move)
	changed.emit("transfer",0)
	return count_to_move


# Pull one full hardware set. Lock destination and check all costs before
# moving a single part. Frames are tracked separately from the kit.
func take_kit(id:int,kind:String,feet:Vector3,by_truck:bool) -> int:
	last_error=""
	var site:Dictionary=units.get(id,{})
	var spec:Dictionary=Catalog.CARDS.get(kind,{})
	if not spec.has("parts") or (not sandbox and phase<spec.unlock):
		return reject("Kit unavailable.")
	return _collect_set(site,spec.parts,feet,by_truck)


func take_provisions(id:int,feet:Vector3,by_truck:bool) -> int:
	last_error=""
	if sandbox or phase<4:return reject("The nursery is not staffed.")
	return _collect_set(units.get(id,{}),WATCH_PACK,feet,by_truck)


func _collect_set(site:Dictionary,need:Dictionary,feet:Vector3,by_truck:bool) -> int:
	if site.is_empty() or site.kind not in ["depot","dispatch"] or site.has("owner"):
		return reject("Use an available depot.")
	if by_truck and not in_reach(site.position):
		return reject("Park Kestrel within 12 m of the depot.")
	if not by_truck and feet.distance_to(site.position)>10.:
		return reject("Move closer to the loading point.")
	if not Line.has_all(site.stock,need):
		return reject("Keep a complete set of supplies here." if need==WATCH_PACK else "A complete installation kit is required.")
	var hold:=truck if by_truck else pack
	if Line.mass(hold)+Line.mass(need)>(TRUCK_LIMIT if by_truck else PACK_LIMIT):
		return reject("The complete kit needs %.0f kg free."%Line.mass(need))
	for part:String in need:
		Line.move(site.stock,hold,part,need[part])
	changed.emit("transfer",site.id)
	return Line.count(need)


func take(id: int, item: String, p: Vector3, truck_at: Vector3, by_truck := false, n := 999) -> int:
	last_error=""
	var source: Dictionary = units.get(id,caches.get(id,{}))
	if source.is_empty(): return reject("Stock unavailable.")
	if source.has("owner"):return reject("Inputs reserved by depot %02d."%source.owner)
	if source.get("kind","") in ["junction","overpass"]: return reject("Wait for the pallet at its destination.")
	var cargo: Dictionary = source.stock
	var range_limit := DOCK_RADIUS if by_truck else PACK_RADIUS
	var position := truck_at if by_truck else p
	if position.distance_to(source.position)>range_limit:
		return reject("Move closer to the loading point.")
	if int(cargo.get(item,0))<=0: return reject("No stock available.")
	if item=="frame" and not by_truck:
		var amount := mini(n,cargo[item])
		frames+=amount
		cargo[item]-=amount
		if cargo[item]==0: cargo.erase(item)
		if cargo.is_empty() and caches.has(id): caches.erase(id)
		changed.emit("transfer",id)
		return amount
	var cargo_bay := truck if by_truck else pack
	var can:=payload_room(item,by_truck)
	if can<1: return reject("Payload limit. Unload first.")
	var moved := Line.move(cargo,cargo_bay,item,mini(n,can))
	if cargo.is_empty() and caches.has(id): caches.erase(id)
	changed.emit("transfer",id)
	return moved


func put(id: int, item: String, p: Vector3, truck_at: Vector3, by_truck := false, n := 999) -> int:
	last_error=""
	if not units.has(id): return reject("No receiver here.")
	var target: Dictionary = units[id]
	if target.has("owner"):return reject("Deliver materials at depot %02d."%target.owner)
	if target.kind in ["junction","overpass"]: return reject("Use a connected sled conveyor.")
	if (truck_at if by_truck else p).distance_to(target.position)>(DOCK_RADIUS if by_truck else PACK_RADIUS):
		return reject("Move closer to the receiving station.")
	if not Line.accepts(target,item): return reject("Receiver has no inlet for this material.")
	var can := mini(n,Line.room(target,item))
	if can<1: return reject("Storage full.")
	var moved := 0
	if item=="frame" and not by_truck:
		moved=mini(can,frames)
		frames-=moved
		target.stock[item]=target.stock.get(item,0)+moved
	else: moved=Line.move(truck if by_truck else pack,target.stock,item,can)
	if moved<1: return reject("No matching cargo.")
	changed.emit("transfer",id)
	return moved


func snapshot() -> Dictionary:
	return {"units":units.duplicate(true),"leads":leads.duplicate(true),"lines":lines.duplicate(true),
		"archives":archives.logbook.duplicate(),
		"commissions":commissions.snapshot(),"condition":condition.snapshot(),
		"jobs":jobs.duplicate(true),"fleet":fleet.snapshot(),"cuts":rocks.cuts.keys() if rocks else [],
		"printed":printed.duplicate(),"shipped":shipped.duplicate(),"pack":pack.duplicate(),"truck":truck.duplicate(),
		"counts":count,"phase":phase,"clock":time,"remainder":_accum,"frames":frames,
		"known":_was_built.duplicate(),"caches":caches.duplicate(true)}


func restore(state: Dictionary) -> void:
	fleet.clear()
	if rocks:rocks.restore_cuts(state.get("cuts",[]))
	units=state.units.duplicate(true)
	leads=state.leads.duplicate(true)
	lines=state.lines.duplicate(true)
	condition.restore(state.get("condition",{}))
	archives.logbook=state.get("archives",{}).duplicate()
	commissions.restore(state.get("commissions",{}))
	jobs=state.get("jobs",{}).duplicate(true)
	for task:Dictionary in jobs.values():task.dirty=true
	pack=state.pack.duplicate()
	truck=state.truck.duplicate()
	parked=Vector3.INF
	caches=state.caches.duplicate(true)
	printed=state.printed.duplicate()
	shipped=state.shipped.duplicate()
	count=state.counts
	phase=state.phase
	time=state.clock
	_accum=state.remainder
	frames=state.frames
	_was_built=state.known.duplicate()
	_active_gaps.clear()
	rebuild(true)
	fleet.restore(state.get("fleet",[]))
	_balance(0.)
	changed.emit("restore",0)
