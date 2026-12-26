extends RefCounted
## Each signed schedule owns one reversible electric Tern, two dedicated
## loading berths and a single cargo manifest. No remote inventory moves:
## each load travels at its surveyed speed and can sit on an unpowered dock.
const Road:=preload("res://scripts/routes/road.gd")
const Survey:=preload("res://scripts/routes/survey.gd")
const Traffic:=preload("res://scripts/routes/traffic.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Feed:=preload("res://scripts/sim/feed.gd")
const Art:=preload("res://scripts/vehicles/hauler_art.gd")
const Handler:=preload("res://scripts/structures/handler.gd")
const CAPACITY:=9
const BATTERY:=4.8
const RESERVE:=.12
const CHARGERS:=[1.35,4.8,9.6]
const HANDLING:={"dispatch":6.5,"depot":Handler.SECONDS}
const LIFT_KW:={"dispatch":1.95,"depot":.68}
const KIT:={"hauler":1}
const ANY:="*"
const MAX_TRUCKS:=32
signal signed(id:int)
signal unloaded(id:int,to:int,loads:Dictionary)
signal alert(id:int,note:String)
var planner:=Road.new()
var history:=Survey.new()
var traffic:=Traffic.new()
var lines:={}
var berths:={}
var rover:=Vector3.INF
var boots:=Vector3.INF
var error:=""
var _owner:WeakRef
var yard:
	get:return _owner.get_ref()


func setup(data,geology) -> void:
	_owner=weakref(data)
	history.setup(data.field,geology)
	planner.setup(data,history)


func _reject(message:String) -> int:
	error=message
	return -1


func can_assign(a:int,b:int) -> String:
	if not yard.sandbox and yard.phase<3:return "Complete Beneath the Ice to unlock freight."
	if lines.size()>=MAX_TRUCKS:return "All 32 vehicle addresses are assigned."
	if berths.has(a) or berths.has(b):return "Choose two stops with free loading bays."
	var problem:=planner.berths(a,b)
	if not problem.is_empty():return problem.message
	if yard.units[a].kind!="dispatch":return "Use the exchange as the home of this Tern."
	for id in [a,b]:
		var u:Dictionary=yard.units[id]
		if u.deploy>0.:return "Wait for station %02d to deploy."%id
	return ""


func planned(a:int,b:int,correct:=true) -> Dictionary:
	var message:=can_assign(a,b)
	if message!="":return Road.issue(message)
	return planner.plan(a,b,correct)


static func valid_item(item:String) -> bool:
	return item in ["",ANY] or Catalog.CARGO.has(item)


func _near_home(a:int) -> bool:
	var p:Vector3=yard.units[a].position
	return boots.is_finite() and boots.distance_to(p)<12.


func kit(a:int,spend:=false) -> int:
	# A module in the backpack is only available locally. A distant
	# receiver can use modules stored within its own building range.
	if yard.unlimited:return 1
	var at:Vector3=yard.units[a].position
	for stock:Dictionary in yard.parts_stock(at):
		if is_same(stock,yard.pack) and not _near_home(a):continue
		if stock.get("hauler",0)>0:
			if spend:Line.move(stock,{},"hauler",1)
			return 1
	return 0


func _occupied(road:Dictionary) -> String:
	var pose:Transform3D=history.pose(road,0.)
	if obstructed(pose,boots,.53) or obstructed(pose,rover,2.50):
		return "Move the engineer and Kestrel out of the home loading lane."
	# A passing Tern can wait at a signal. A parked one occupies its
	# full berth until both loading and charging are complete.
	for other:Dictionary in lines.values():
		if not other.road.ok:continue
		for check in [[road,other.road],[other.road,road]]:
			var lane:PackedVector3Array=check[0].points
			var points:PackedVector3Array=check[1].points
			for end in [points[0],points[-1]]:
				for p in lane:
					if p.distance_squared_to(end)<8.25*8.25:
						return "Move this route clear of the loading lane for Tern %02d."%other.id
	return ""


func sign_route(a:int,b:int,survey:Dictionary,from_a:String,from_b:String,minimum:=1) -> int:
	error=""
	var issue:=can_assign(a,b)
	if issue!="":return _reject(issue)
	if not valid_item(from_a) or not valid_item(from_b) or (from_a=="" and from_b==""):
		return _reject("Select at least one cargo for this service.")
	if minimum<1 or minimum>CAPACITY:return _reject("Select one to nine pallets.")
	if not survey.get("ok",false):return _reject("Check the survey before committing.")
	var proof:=history.pack_route(survey)
	var road:=planner.restore(a,b,proof)
	if not road.ok:return _reject(road.message)
	var rated:=Road.limits(road)
	if rated.kwh.x+rated.kwh.y+RESERVE>BATTERY:return _reject("Split this route. Allow an intermediate charging stop.")
	issue=_occupied(road)
	if issue!="":return _reject(issue)
	if yard.units[b].kind=="depot" and _conflict(yard.units[b]):
		return _reject("Clear the depot roof and loading side before fitting the crane.")
	if not kit(a,true):return _reject("Build a Tern drive kit. Bring it to the exchange or store it within 22 m.")
	var id:int=yard.new_id()
	var task:={"id":id,"a":a,"b":b,"proof":proof,"road":road,"limits":rated,
		"paid":not yard.unlimited,"cargo":{},"loads":[],"departures":0,"journeys":0,"pallets":0,"km":0.,
		"energy":BATTERY,"charging":false,"rate":1,"draw":0.,"stage":"stop","reverse":false,
		"unloading":false,"enabled":true,"status":"Inspecting drive","at":0.,"timer":0.,"slot":-1,
		"sending":[from_a,from_b],"minimum":minimum,"parcel":"","receipt":{},"queue_at":-1.,
		"leg_kwh":0.,"gate":"","gate_age":0.,
		"warned":false,"since":yard.time,"advancing":false,"brake":1.}
	_insert(task)
	history.erase_drafts_at(a)
	history.erase_drafts_at(b)
	traffic.rebuild(lines)
	yard._balance(0.)
	yard.changed.emit("schedule",id)
	signed.emit(id)
	return id


func _insert(task:Dictionary) -> void:
	lines[task.id]=task
	berths[task.a]=task.id
	berths[task.b]=task.id
	_reserve(task)


func _reserve(task:Dictionary) -> void:
	for id in [task.a,task.b]:
		var site:Dictionary=yard.units[id]
		site.erase("road_reserved")
		site.erase("road_lift")
	if task.stage!="transfer":return
	var station:Dictionary=yard.units[where(task)]
	station.road_lift=true
	if task.unloading:station.road_reserved=1


func retire(id:int) -> bool:
	if not lines.has(id):return false
	var task:Dictionary=lines[id]
	var cargo:Dictionary=task.cargo.duplicate()
	if task.parcel!="":cargo[task.parcel]=cargo.get(task.parcel,0)+1
	if task.paid:Line.add(cargo,KIT)
	var at:Vector3=pose(task).origin
	# Secure interrupted loads in place. Recall can never deliver cargo
	# from a stalled vehicle to a distant depot.
	for key in [task.a,task.b]:
		berths.erase(key)
		yard.units[key].erase("road_reserved")
		yard.units[key].erase("road_lift")
	if not cargo.is_empty():yard._store_at(at,cargo)
	lines.erase(id)
	traffic.rebuild(lines)
	yard._balance(0.)
	yard.changed.emit("retire",id)
	return true


func set_filter(id:int,leg:int,item:String) -> bool:
	if not lines.has(id) or leg not in [0,1] or not valid_item(item):return false
	var line:Dictionary=lines[id]
	if item=="" and line.sending[1-leg]=="":return false
	line.sending[leg]=item
	line.queue_at=-1.
	return true


func pause(id:int) -> bool:
	if not lines.has(id):return false
	var line:Dictionary=lines[id]
	line.enabled=not line.enabled
	line.queue_at=-1.
	return line.enabled


static func where(task:Dictionary) -> int:
	return task.b if task.reverse else task.a


static func destination(task:Dictionary) -> int:
	return task.a if task.reverse else task.b


func inbound(depot:int) -> Dictionary:
	if not berths.has(depot):return {}
	var task:Dictionary=lines[berths[depot]]
	var receiver:=where(task) if task.unloading else destination(task)
	if receiver!=depot:return {}
	# The loader owns one physical pallet outside the truck manifest
	# during both halves of a lift. A receipt records completed drops.
	var pending:Dictionary=task.cargo.duplicate()
	if task.parcel!="":pending[task.parcel]=pending.get(task.parcel,0)+1
	return pending


func loading_minimum(depot:int,pending:Dictionary) -> Dictionary:
	if pending.is_empty():return {}
	var task:Dictionary=lines[berths[depot]]
	if task.unloading or task.stage=="moving" or not task.enabled:return {}
	var item:String=task.sending[int(task.reverse)]
	var held:int=task.minimum-Line.count(pending)
	if item=="" or held<=0:return {}
	return {"item":item,"held":held}


static func obstructed(heading:Transform3D,location:Vector3,margin:float) -> bool:
	if not location.is_finite():return false
	var p:=heading.inverse()*location
	return absf(p.z)<3.87+margin and absf(p.x)<2.22+margin and p.y>-1.1-margin and p.y<4.18+margin


func pose(task:Dictionary,extra:=0.) -> Transform3D:
	if not task.road.ok:return task.get("fallback",Transform3D.IDENTITY)
	return history.pose(task.road,sample_time(task,extra),task.reverse)


static func sample_time(task:Dictionary,extra:float) -> float:
	if task.stage!="moving":return 0.
	return task.at+(extra*task.brake if task.advancing else 0.)


func _operator_near(task:Dictionary) -> bool:
	var direction:=pose(task)
	var fwd:=direction.basis.z*(1. if task.reverse else -1.)
	for person in [[boots,.50],[rover,2.36]]:
		var p:Vector3=person[0]
		if not p.is_finite() or p.distance_squared_to(direction.origin)>30.*30.:continue
		var delta:=p-direction.origin
		var reach:float=person[1]
		var ahead:=delta.dot(fwd)
		if ahead< -1. or ahead>9.2+reach:continue
		if absf(delta.dot(direction.basis.x))<2.45+reach and absf(delta.dot(direction.basis.y))<4.18+reach:
			return true
	return false


func _hold(task:Dictionary,reason:String,dt:float) -> void:
	task.status=reason
	task.advancing=false
	if reason!=task.gate:
		task.gate_age=0.
		task.gate=reason
		task.warned=false
	task.gate_age+=dt
	if task.gate_age>=4. and not task.warned:
		task.warned=true
		alert.emit(task.id,reason)


func _go(task:Dictionary,note:String) -> void:
	task.status=note
	task.gate=""
	task.gate_age=0.
	task.warned=false
	task.advancing=true


func _move(task:Dictionary,dt:float) -> void:
	if _operator_near(task):
		task.brake=0.
		_hold(task,"Clear the road",dt)
		return
	task.brake=minf(1.,task.brake+dt*.49)
	_go(task,"Returning" if task.reverse else "Outbound")
	var leg:float=task.road.seconds
	var dt_move:=minf(leg-task.at,dt*task.brake)
	var before:=pose(task)
	task.at+=dt_move
	var after:=pose(task)
	task.km+=before.origin.distance_to(after.origin)*.001
	task.energy=maxf(0.,task.energy-task.leg_kwh*dt_move/leg)
	if task.at<leg-.0001:return
	task.reverse=not task.reverse
	task.at=0.
	task.unloading=not task.cargo.is_empty()
	task.stage="stop"
	task.timer=0.
	task.since=yard.time
	task.advancing=false
	task.status="Arriving"


func _available(site:Dictionary,item:String) -> int:
	var n:int=site.stock.get(item,0)
	if not yard.jobs.has(site.id):return n
	var job:Dictionary=yard.jobs[site.id]
	# The product can feed an assigned freight service. Never take
	# unfinished intermediate stock away from a commissioned workshop.
	if job.completed or job.goal.has(item):return n
	return 0


func _choose(task:Dictionary,site:Dictionary,item:String,count:int) -> String:
	var budget:=Feed.intake(yard,destination(task))
	var needed:=maxi(1,task.minimum-count)
	var reason:=""
	for key:String in site.stock:
		if item not in [ANY,key] or _available(site,key)<1:continue
		# Do not borrow a partial minimum from a single-material source
		# if we already know the destination cannot accept that trip.
		var space:=needed if item!=ANY or budget.get("free",needed)<needed else 1
		reason=Line.intake_hold(budget,key,space,true)
		if reason=="":return key
	if count<task.minimum:
		task.status="Waiting for cargo" if item==ANY else "Waiting for "+Catalog.noun(item).to_lower()
		if reason!="":
			task.queue_at=-1.
			task.status=reason
	return ""


func _required(task:Dictionary) -> float:
	# A home exchange has to supply enough for the complete return trip.
	# Harbor can service a vehicle, but cannot recharge it.
	var budget:Vector2=task.limits.kwh
	return RESERVE+(budget.y if task.reverse else budget.x+budget.y)


func _charge(task:Dictionary) -> float:
	if task.stage=="moving" or not task.enabled or not task.road.ok:return 0.
	if yard.units[where(task)].kind!="dispatch":return 0.
	var target:=minf(BATTERY,_required(task)+.35)
	if task.energy>=target:return 0.
	return minf(CHARGERS[task.rate],(target-task.energy)*3600./.92/.25)


func demand() -> void:
	for task:Dictionary in lines.values():
		task.draw=0.
		task.charging=false
		if not task.enabled or task.stage=="moving" or not task.road.ok:continue
		var site:Dictionary=yard.units[where(task)]
		if site.duty in ["deploy","fault","off"]:continue
		task.draw=_charge(task)
		if task.stage=="transfer":task.draw+=LIFT_KW[site.kind]
		site.draw+=task.draw


func _conflict(site:Dictionary) -> bool:
	# The operator works on the outside of the lane. Stop the tray if
	# someone steps onto the loading table, including a parked Kestrel.
	var axis:=Basis(Vector3.UP,site.yaw).inverse()
	for person in [[boots,.53],[rover,2.32]]:
		if not person[0].is_finite():continue
		var local:Vector3=axis*(person[0]-site.position)
		var m:float=person[1]
		if site.kind=="depot":
			if Handler.intersects(local,m,2. if m<1. else 3.):return true
			continue
		if local.x>-.18-m and local.x<4.+m and local.z> -5.45-m and local.z<3.57+m and local.y<5.+m:
			return true
	return false


func _lift(task:Dictionary,site:Dictionary,dt:float) -> void:
	if _conflict(site):
		_hold(task,"Clear the loading table",dt)
		return
	_go(task,"Unloading" if task.unloading else "Loading")
	task.timer=yard.commissions.lift_clock(task.timer,dt,HANDLING[site.kind],task.unloading)
	if task.timer<HANDLING[site.kind]:return
	var key:String=task.parcel
	if task.unloading:
		assert(Line.count(site.stock)<Line.capacity(site))
		site.stock[key]=site.stock.get(key,0)+1
		task.receipt[key]=task.receipt.get(key,0)+1
		task.pallets+=1
	else:
		task.cargo[key]=task.cargo.get(key,0)+1
		task.loads.append(key)
	if yard.jobs.has(site.id):yard.jobs[site.id].dirty=true
	task.timer=0.
	task.stage="stop"
	task.advancing=false
	task.parcel=""
	task.slot=-1
	_reserve(task)
	if task.unloading and task.cargo.is_empty():
		task.unloading=false
		task.journeys+=1
		task.status="Delivered"
		unloaded.emit(task.id,site.id,task.receipt.duplicate())
		task.receipt.clear()
	yard.changed.emit("delivery",site.id)


func _borrow(task:Dictionary,site:Dictionary,item:String) -> void:
	var source:Dictionary=task.cargo if task.unloading else site.stock
	var index:=Line.count(task.cargo)-1 if task.unloading else Line.count(task.cargo)
	task.slot=Art.ORDER[index]
	if task.unloading:task.loads.pop_back()
	task.parcel=item
	Line.move(source,{},item,1)
	task.stage="transfer"
	task.timer=0.
	task.advancing=false
	_reserve(task)
	task.queue_at=-1.
	if yard.jobs.has(site.id):yard.jobs[site.id].dirty=true


func _leave(task:Dictionary) -> void:
	if task.energy+.00001<_required(task):
		task.queue_at=-1.
		task.status="Charging for the return trip"
		return
	if task.queue_at<0.:task.queue_at=yard.time
	if not traffic.clear_to_leave(task,lines):
		task.status="At signal"
		return
	task.queue_at=-1.
	task.stage="moving"
	task.departures+=1
	task.leg_kwh=task.limits.kwh[int(task.reverse)]*(.73+.27*Line.count(task.cargo)/CAPACITY)
	task.at=0.
	task.brake=1.
	task.timer=0.
	_go(task,"Departing")


func _step_task(task:Dictionary,dt:float) -> void:
	if not task.road.ok:
		task.status="Recover vehicle"
		task.advancing=false
		return
	# A stop request lets a moving truck reach the next safe siding.
	if task.stage=="moving":
		_move(task,dt)
		return
	if not task.enabled:
		task.status="Paused"
		task.advancing=false
		return
	var site:Dictionary=yard.units[where(task)]
	if not site.powered:
		task.queue_at=-1.
		_hold(task,"No power at stop %02d"%site.id,dt)
		return
	var kw:=_charge(task)
	task.energy=minf(BATTERY,task.energy+kw*dt*.92/3600.)
	task.charging=kw>.0
	if task.stage=="transfer":
		_lift(task,site,dt)
		return
	if _conflict(site):
		_hold(task,"Clear the loading table",dt)
		return
	if task.unloading:
		var key:String=task.loads[-1]
		if Line.room(site,key)<=0:
			_hold(task,"Destination full",dt)
			return
		_borrow(task,site,key)
		return
	task.gate=""
	var filter:String=task.sending[int(task.reverse)]
	var count:=Line.count(task.cargo)
	if count<CAPACITY and filter!="":
		var item:=_choose(task,site,filter,count)
		if item!="":
			_borrow(task,site,item)
			return
		if count<task.minimum:return
	_leave(task)


func step(dt:float) -> void:
	for task:Dictionary in lines.values():_step_task(task,dt)


func snapshot() -> Array:
	var records:=[]
	for task:Dictionary in lines.values():
		var state:=task.duplicate()
		state.erase("road")
		state.erase("limits")
		state.fallback=pose(task)
		records.append(state.duplicate(true))
	return records


func clear() -> void:
	lines.clear()
	berths.clear()
	traffic.rebuild(lines)


func restore(records:Array) -> void:
	clear()
	for state:Dictionary in records:
		var task:=state.duplicate(true)
		task.road=planner.restore(task.a,task.b,task.proof)
		if not task.road.ok:
			# A later terrain edit can invalidate an old road. The payload
			# remains recoverable at its last position.
			task.status="Recover vehicle"
			task.enabled=false
			task.advancing=false
		else:
			task.at=clampf(task.at,0.,task.road.seconds)
			task.limits=Road.limits(task.road)
		_insert(task)
	traffic.rebuild(lines)


static func valid(data:Dictionary) -> bool:
	var records=data.get("fleet",[])
	if not records is Array or records.size()>MAX_TRUCKS:return false
	var claimed:={}
	for task in records:
		if not task is Dictionary:return false
		if not task.get("id") is int or task.id<1 or task.id>=data.counts or claimed.has(task.id):return false
		if data.units.has(task.id) or data.leads.has(task.id) or data.lines.has(task.id) or data.caches.has(task.id):return false
		claimed[task.id]=true
		for key in ["a","b"]:
			var id=task.get(key)
			if not id is int or claimed.has(id) or not data.units.has(id):return false
			claimed[id]=true
			if data.units[id].kind not in Road.KINDS:return false
		if data.units[task.a].kind!="dispatch":return false
		for key in ["paid","enabled","reverse","unloading","advancing","warned","charging"]:
			if not task.get(key) is bool:return false
		for key in ["km","timer","energy","draw","at","leg_kwh","brake","gate_age","since","queue_at"]:
			if not task.get(key) is float or not is_finite(task[key]) or task[key]<(-1. if key=="queue_at" else 0.):return false
		for key in ["minimum","rate","slot","pallets","journeys","departures"]:
			if not task.get(key) is int or task[key]<(-1 if key=="slot" else 0):return false
		if task.minimum not in range(1,10) or task.slot>8 or task.rate>=CHARGERS.size():return false
		if task.energy>BATTERY+.001 or task.brake>1. or task.timer>HANDLING[data.units[where(task)].kind]:return false
		if not task.get("status") is String or not task.get("gate") is String:return false
		if task.get("stage") not in ["stop","moving","transfer"]:return false
		if not task.get("proof") is Dictionary or not task.proof.get("corrected") is bool:return false
		for set_name in ["proof","handles"]:
			if not task.proof.get(set_name) is Array:return false
			var points:=Survey.Tracks.unpack(task.proof[set_name])
			if points.size()<2:return false
			for point in points:
				if maxf(absf(point.x),absf(point.y))>3200.:return false
		if not task.get("fallback") is Transform3D or not task.fallback.is_finite():return false
		if not task.get("loads") is Array or task.loads.size()>CAPACITY:return false
		var freight:={}
		for cargo in task.loads:
			if not cargo is String or not Catalog.CARGO.has(cargo):return false
			freight[cargo]=freight.get(cargo,0)+1
		if freight!=task.get("cargo") or not task.get("receipt") is Dictionary:return false
		for item in task.receipt:
			if not Catalog.CARGO.has(item) or not task.receipt[item] is int or task.receipt[item] not in range(1,10):return false
		if not task.get("sending") is Array or task.sending.size()!=2:return false
		for item in task.sending:
			if not item is String or not valid_item(item):return false
		if task.sending==["",""]:return false
		if not task.get("parcel") is String:return false
		if task.stage=="transfer":
			if not Catalog.CARGO.has(task.parcel) or task.loads.size()>=CAPACITY:return false
			if task.slot!=Art.ORDER[task.loads.size()]:return false
		elif task.parcel!="" or task.slot!=-1 or task.timer>0.:return false
		if task.unloading and task.parcel=="" and task.loads.is_empty():return false
	return true
