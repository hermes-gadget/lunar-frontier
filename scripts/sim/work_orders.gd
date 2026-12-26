class_name WorkshopOrders
extends RefCounted
## A depot can book the single track through a row of processing stations.
## The exchange owns one queue at each machine. A tray is in exactly one
## queue, on a sled, in the intake or being processed. Forecast products are
## never added to inventory. Ordinary upstream deliveries stay independent.
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Bill:=preload("res://scripts/sim/bill.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Way:=preload("res://scripts/sim/guideway.gd")
const TOOLS:=["press","purifier","smelter","assembler","electrolyser","cold"]
const CONTROLS:=["depot","dispatch"]
const MAX_TOOLS:=16
const TRANSFER:=.68
const PLATFORM_LIMIT:=300
const DEPOT_FEE:=.18


static func follows(a:Dictionary,b:Dictionary) -> bool:
	return (a.kind in CONTROLS or a.kind in TOOLS) and b.kind in TOOLS


static func inspect(yard,id:int) -> Dictionary:
	var layout:={"nodes":[id],"edges":[],"machines":{},"error":""}
	if id not in yard.units or yard.units[id].kind not in CONTROLS:
		layout.error="Select a depot to control the machines."
		return layout
	var dispatch:={}
	for edge:Dictionary in yard.lines.values():dispatch[edge.a]=edge
	var next:=id
	for i in MAX_TOOLS:
		if not dispatch.has(next):break
		var edge:Dictionary=dispatch[next]
		var u:Dictionary=yard.units[edge.b]
		if u.kind not in TOOLS:break
		if edge.b in layout.nodes:
			layout.error="Use a single unbranched row of machines."
			break
		if u.get("owner",0) not in [0,id]:
			layout.error="One of these machines already belongs to another depot."
			break
		layout.nodes.append(edge.b)
		layout.edges.append(edge.id)
		layout.machines[u.kind]=layout.machines.get(u.kind,0)+1
		next=edge.b
	if layout.edges.is_empty() and layout.error=="":
		layout.error="Connect the depot output to a processing machine with a conveyor."
	return layout


static func returning(yard,layout:Dictionary) -> Dictionary:
	# Booking the row empties every idle tool and reverses any ordinary
	# outfeed. Match _book without mutating its conveyors or their cargo.
	var stock:={}
	for i in layout.edges.size():
		var u:Dictionary=yard.units[layout.nodes[i+1]]
		if u.has("owner"):continue
		Line.add(stock,u.stock)
		Line.add(stock,u.batch)
		for car:Dictionary in yard.lines[layout.edges[i]].cars:
			stock[car.item]=stock.get(car.item,0)+1
	return stock


static func _send(queue:Array,stock:Dictionary,to:int,amounts:Dictionary) -> void:
	# Withdraw each real input before counting an assigned batch. Keep a
	# separate stack of pallets on the loading dock until a track is free.
	for item:String in amounts.keys():
		var qty:int=amounts[item]
		var n:=Line.move(stock,{},item,qty)
		for i in n:queue.append({"to":to,"item":item,"delay":0.})


static func _book(yard,task:Dictionary,site:int,edge:int) -> void:
	var u:Dictionary=yard.units[site]
	var queue:Array=[]
	task.nodes.append(site)
	task.edges.append(edge)
	task.platforms.append(queue)
	u.owner=task.id
	u.working=false
	u.previous=Line.recipe_id(u)
	Line.add(u.stock,u.batch)
	u.batch.clear()
	u.in_process=false
	u.phase=0.
	_send(queue,u.stock,0,u.stock)
	var link:Dictionary=yard.lines[edge]
	link.owner=task.id
	link.cooldown=0.
	# Reverse a previously dispatched load in place to clear the line.
	for c:Dictionary in link.cars:c.to=0
	link.cars.reverse()
	task.dirty=true


static func extend(yard,edge:Dictionary) -> void:
	var id:int=yard.units[edge.a].get("owner",0)
	if not yard.jobs.has(id):return
	var task:Dictionary=yard.jobs[id]
	if task.nodes.back()!=edge.a or task.completed:return
	var layout:=inspect(yard,id)
	for i in range(task.nodes.size(),layout.nodes.size()):
		_book(yard,task,layout.nodes[i],layout.edges[i-1])


static func start(yard,id:int,products:Dictionary,label:String,choices:Dictionary={},repeat:=false) -> bool:
	yard.last_error=""
	if not yard.sandbox and yard.phase<2:
		yard.reject("Complete First Light to unlock workshop orders.")
		return false
	var layout:=inspect(yard,id)
	if layout.error!="":
		yard.reject(layout.error)
		return false
	if yard.jobs.has(id) and not yard.jobs[id].completed:
		yard.reject("Finish or cancel the current work order.")
		return false
	var quantity:=0
	for k in products:
		if not Catalog.CARGO.has(k) or not products[k] is int or products[k]<=0 or (not yard.sandbox and Bill.source_for(k,yard.phase)==""):
			yard.reject("Choose an unlocked product.")
			return false
		quantity+=int(products[k])
	for k in choices:
		if not Catalog.CARGO.has(k) or choices[k] not in Bill.alternatives(k) or (
			not yard.sandbox and Line.RECIPES[choices[k]].phase>yard.phase):
			yard.reject("Check the selected process.")
			return false
		var source:String=yard.research_lock(choices[k])
		if not source.is_empty():
			yard.reject("Recover the recorder on "+source+" first.")
			return false
	if quantity<1:
		yard.reject("The order is already complete.")
		return false
	if quantity>Line.capacity(yard.units[id]):
		yard.reject("Upgrade storage or request fewer finished loads.")
		return false
	if yard.jobs.has(id):cancel(yard,id)
	var state:={"id":id,"label":label,"goal":products.duplicate(),"choices":choices.duplicate(),
		"nodes":[id],"edges":[],"repeat":repeat,"completed":false,
		"platforms":[[]],"turns":0,"runs":0,"transfers":0,"time":0.,"start":yard.time,
		"status":"Starting","raw":{},"missing":[],"waiting":"","pending":0,"total":0,
		"stamp":0,"dirty":true,"cycle_count":0}
	for i in range(1,layout.nodes.size()):
		_book(yard,state,layout.nodes[i],layout.edges[i-1])
	yard.units[id].requisition={}
	yard.jobs[id]=state
	yard.rebuild()
	yard.changed.emit("work",id)
	return true


static func cancel(yard,id:int) -> void:
	if not yard.jobs.has(id):return
	var task:Dictionary=yard.jobs[id]
	# Recover staged loads at their actual station. In-flight loads are
	# secured where they stopped, under the same rule as a dismantled rail.
	for i in task.nodes.size():
		var u:Dictionary=yard.units[task.nodes[i]]
		var cargo:Dictionary={}
		for tote:Dictionary in task.platforms[i]:
			cargo[tote.item]=cargo.get(tote.item,0)+1
		if i==0:
			u.erase("requisition")
			for item:String in cargo.keys():Line.move(cargo,u.stock,item,Line.room(u,item))
			if not cargo.is_empty():yard._store_at(u.position,cargo)
			continue
		Line.add(u.stock,u.batch)
		u.batch.clear()
		u.phase=0.
		u.in_process=false
		u.recipe=u.previous
		u.erase("owner")
		u.erase("working")
		u.erase("previous")
		for item:String in cargo.keys():
			Line.move(cargo,u.stock,item,Line.capacity(u)-int(u.stock.get(item,0)))
		if not cargo.is_empty():yard._store_at(u.position,cargo)
		var link:Dictionary=yard.lines[task.edges[i-1]]
		for car:Dictionary in link.cars:yard._store_at(Way.sample(link.path,car.s).origin,{car.item:1})
		link.cars.clear()
		link.erase("owner")
		link.running=false
		link.cooldown=0.
		link.duty="idle"
	yard.jobs.erase(id)
	yard.rebuild()
	yard.changed.emit("release",id)


static func finish(yard,u:Dictionary,output:Dictionary) -> void:
	var task:Dictionary=yard.jobs[u.owner]
	var index:int=task.nodes.find(u.id)
	_send(task.platforms[index],u.stock,0,output)
	u.working=false
	u.phase=0.
	task.turns+=1
	task.dirty=true


static func demand(yard,task:Dictionary) -> void:
	var depot:Dictionary=yard.units[task.id]
	if not task.completed and depot.enabled:depot.draw+=DEPOT_FEE
	for i in task.edges.size():
		var e:Dictionary=yard.lines[task.edges[i]]
		if not e.enabled:continue
		if e.cars.is_empty() and task.platforms[i].is_empty() and task.platforms[i+1].is_empty():continue
		yard.units[e.a].draw+=Line.SHUTTLE_KW*.5
		yard.units[e.b].draw+=Line.SHUTTLE_KW*.5


static func _forecast(yard,task:Dictionary) -> Dictionary:
	var ledger:Dictionary=yard.units[task.id].stock.duplicate()
	for i in task.nodes.size():
		var u:Dictionary=yard.units[task.nodes[i]]
		# A busy tool has a full complement of real inputs, either staged
		# or already inside it. Only count the output it is committed to.
		if i>0 and u.working:Line.add(ledger,Line.recipe(u).output)
		for tote:Dictionary in task.platforms[i]:
			if tote.to==0:ledger[tote.item]=ledger.get(tote.item,0)+1
	for edge:int in task.edges:
		for car:Dictionary in yard.lines[edge].cars:
			if car.to==0:ledger[car.item]=ledger.get(car.item,0)+1
	return ledger


static func _assign(yard,task:Dictionary) -> void:
	var hub:Dictionary=yard.units[task.id]
	var stamp:=hash(hub.stock)
	if not task.dirty and stamp==task.stamp:return
	task.dirty=false
	task.stamp=stamp
	var plan:=Bill.new()
	var forecast:=_forecast(yard,task)
	plan.calculate(task.goal,forecast,5 if yard.sandbox else yard.phase,task.choices)
	# Limit the ordinary feed conveyor to actual requirements. A free-running
	# miner must not fill the whole depot while the player brings back ice.
	var demand_list:Dictionary=task.goal.duplicate()
	for route:String in plan.batches:
		var recipe:Dictionary=Line.RECIPES[route]
		for part:String in recipe.input:
			demand_list[part]=demand_list.get(part,0)+recipe.input[part]*plan.batches[route]
	for part:String in forecast:Line.move(demand_list,{},part,forecast[part])
	hub.requisition=demand_list
	task.missing.clear()
	task.raw=plan.raw
	task.waiting=""
	var available:={}
	for n in range(1,task.nodes.size()):
		var tool:Dictionary=yard.units[task.nodes[n]]
		available[tool.kind]=true
	var backlog:=0
	for route:String in plan.batches:
		var recipe:Dictionary=Line.RECIPES[route]
		if recipe.machine=="digger":continue
		if not available.has(recipe.machine) and not recipe.machine in task.missing:task.missing.append(recipe.machine)
		backlog+=int(plan.batches[route])
	task.total=maxi(task.total,backlog+task.turns+busy(yard,task))
	for i in range(1,task.nodes.size()):
		var u:Dictionary=yard.units[task.nodes[i]]
		if u.working or not u.enabled:continue
		for key:String in plan.batches:
			var recipe:Dictionary=Line.RECIPES[key]
			if recipe.machine!=u.kind or plan.batches[key]<=0:continue
			if not Line.has_all(hub.stock,recipe.input):
				if task.waiting=="":task.waiting=key
				continue
			u.recipe=key
			u.working=true
			u.phase=0.
			_send(task.platforms[0],hub.stock,i,recipe.input)
			plan.batches[key]-=1
			task.dirty=true
			backlog-=1
			task.runs+=1
			break
	task.pending=backlog


static func busy(yard,task:Dictionary) -> int:
	var running:=0
	for i in range(1,task.nodes.size()):
		if yard.units[task.nodes[i]].working:running+=1
	return running


static func _ready(queue:Array,at:int,outward:bool) -> int:
	for i in queue.size():
		var ticket:Dictionary=queue[i]
		if ticket.delay<=0. and (ticket.to>at if outward else ticket.to<at):return i
	return -1


static func _arrive(yard,task:Dictionary,car:Dictionary,station:int) -> void:
	var item:String=car.item
	if station==car.to:
		var dest:Dictionary=yard.units[task.nodes[station]]
		dest.stock[item]=dest.stock.get(item,0)+1
		task.dirty=true
	else:
		task.platforms[station].append({"item":item,"to":car.to,"delay":TRANSFER})
	task.transfers+=1
	yard.shipped[item]=yard.shipped.get(item,0)+1


static func _travel(yard,task:Dictionary,i:int,dt:float) -> void:
	var e:Dictionary=yard.lines[task.edges[i]]
	e.running=false
	if yard.units[e.a].get("road_lift",false):
		e.duty="waiting"
		return
	if not e.enabled:
		e.duty="off"
		return
	if not yard.units[e.a].powered or not yard.units[e.b].powered:
		e.duty="no_power"
		return
	var n:float=e.path.length
	e.cooldown=maxf(0.,e.cooldown-dt)
	if not e.cars.is_empty():
		var head:Dictionary=e.cars[0]
		var out:bool=head.to>i
		var limit:=n if out else 0.
		var station:=i+1 if out else i
		for car:Dictionary in e.cars:
			car.s=move_toward(car.s,limit,Line.SLED_SPEED*dt)
			limit=car.s+(-Line.SLED_GAP if out else Line.SLED_GAP)
		if (head.s>=n if out else head.s<=0.):
			var full:bool=(station==0 and Line.room(yard.units[e.a],head.item)<1)
			if full or task.platforms[station].size()>=PLATFORM_LIMIT:
				e.duty="full"
				return
			_arrive(yard,task,head,station)
			e.delivered+=1
			e.cars.pop_front()
			e.cooldown=.25
			yard.sent.emit(e.a if out else e.b,e.b if out else e.a,head.item)
		e.running=not e.cars.is_empty()
		e.duty="making" if e.running else "idle"
		return
	e.duty="waiting"
	if e.cooldown>0.:return
	# One reversible track through each pair of ports. Alternate loaded
	# runs when both directions are waiting. A train cannot pass itself.
	var forward:=_ready(task.platforms[i],i,true)
	var back:=_ready(task.platforms[i+1],i+1,false)
	if forward<0 and back<0:return
	var out:bool=forward>=0 and (back<0 or not e.get("last_out",false))
	var tote:Dictionary=task.platforms[i if out else i+1].pop_at(forward if out else back)
	e.cars.append({"item":tote.item,"s":0. if out else n,"id":e.next_car,"to":tote.to})
	e.next_car+=1
	e.last_out=out
	e.running=true
	e.duty="making"


static func step(yard,task:Dictionary,dt:float) -> void:
	if task.completed:return
	var hub:Dictionary=yard.units[task.id]
	if not hub.powered:
		task.status="Depot offline"
		task.stall="power"
		for edge:int in task.edges:
			yard.lines[edge].running=false
			yard.lines[edge].duty="no_power"
		return
	task.time+=dt
	var moving:=false
	var delay:=""
	for q:Array in task.platforms:
		for load:Dictionary in q:
			load.delay=maxf(0.,load.delay-dt)
		if not q.is_empty():moving=true
	for i in task.edges.size():
		_travel(yard,task,i,dt)
		var e:Dictionary=yard.lines[task.edges[i]]
		if not e.cars.is_empty():moving=true
		if delay.is_empty():
			match e.duty:
				"off":delay="Conveyor %02d is paused"%e.id
				"no_power":
					var affected:int=e.b if not yard.units[e.b].powered else e.a
					delay="Check power at %s %02d"%[Catalog.noun(yard.units[affected].kind),affected]
				"full":delay="Free storage at depot %02d"%task.id
	_assign(yard,task)
	var n:=busy(yard,task)
	task.stall=""
	if delay!="":
		task.status=delay
		task.stall="line"
	elif n:
		task.status="%d tool%s assigned"%[n,"s" if n>1 else ""]
		if not moving:
			var waiting:=0
			var station:=0
			for id:int in task.nodes:
				var u:Dictionary=yard.units[id]
				if u.duty=="surplus" and u.get("working",false):
					waiting+=1
					if not station:station=id
			if waiting==n:
				task.stall="power"
				task.status="P06 %02d needs surplus power"%station
	elif moving:task.status="Returning pallets"
	elif Line.has_all(hub.stock,task.goal):
		task.status="Maintaining stock" if task.repeat else "Ready to collect"
		if task.get("ready",false):return
		task.ready=true
		task.completed=not task.repeat
		task.cycle_count+=1
		yard.work_ready.emit(task.id,task.label)
	else:
		task.ready=false
		task.stall="idle"
		if not task.missing.is_empty():task.status="Add "+Catalog.noun(task.missing[0]).to_lower()
		elif not task.raw.is_empty():task.status="Supply "+Catalog.noun(task.raw.keys()[0]).to_lower()
		elif task.waiting:task.status="Check tools and loaded inputs"
		else:task.status="Waiting for machines"
	if n or moving:task.ready=false


static func valid_limits(hub:Dictionary,limits:Variant) -> bool:
	if hub.get("kind")!="depot" or not limits is Dictionary:return false
	for key in limits:
		if key=="fill":
			if not limits[key] is bool:return false
			continue
		if key!="reserve" and key not in Catalog.SEAMS:return false
		if not limits[key] is int or limits[key]<0 or limits[key]>Line.capacity(hub):return false
	return true


static func valid(data:Dictionary) -> bool:
	var jobs=data.get("jobs",{})
	if not jobs is Dictionary:return false
	var claimed:={}
	for id in jobs:
		var task=jobs[id]
		if not id is int or id not in data.units or data.units[id].kind not in CONTROLS:return false
		if not task is Dictionary or task.get("id")!=id:return false
		if not task.has_all(["label","goal","choices","nodes","edges","platforms","completed","repeat","turns","runs",
				"transfers","time","start","status","raw","missing","waiting","pending","total","stamp","dirty","cycle_count"]):return false
		if not task.nodes is Array or not task.edges is Array or not task.platforms is Array:return false
		if not task.goal is Dictionary or task.goal.is_empty() or not task.choices is Dictionary:return false
		if not task.raw is Dictionary or not task.missing is Array or not task.label is String:return false
		if not task.waiting is String or not task.status is String or not task.stamp is int or not task.dirty is bool:return false
		if task.get("stall","") not in ["","line","idle","power"]:return false
		if task.waiting!="" and not Line.RECIPES.has(task.waiting):return false
		for k in task.missing:
			if k not in TOOLS:return false
		for k in task.raw:
			if not Catalog.SEAMS.has(k) or not task.raw[k] is int or task.raw[k]<1:return false
		var order=data.units[id].get("requisition")
		if not order is Dictionary:return false
		for k in order:
			if not Catalog.CARGO.has(k) or not order[k] is int or order[k]<1:return false
		if not task.completed is bool or not task.repeat is bool or not task.get("ready",false) is bool:return false
		for name in ["turns","runs","transfers","pending","total","cycle_count"]:
			if not task[name] is int or task[name]<0:return false
		for name in ["time","start"]:
			if not task[name] is float or not is_finite(task[name]) or task[name]<0.:return false
		if task.nodes.size()<2 or task.nodes.size()>MAX_TOOLS+1 or task.nodes[0]!=id:return false
		if task.edges.size()+1!=task.nodes.size() or task.platforms.size()!=task.nodes.size():return false
		for item in task.goal:
			if not Catalog.CARGO.has(item) or not task.goal[item] is int or task.goal[item]<1 or task.goal[item]>1000:return false
		for key in task.choices:
			if not Catalog.CARGO.has(key) or task.choices[key] not in Bill.alternatives(key):return false
		for i in task.nodes.size():
			var site=task.nodes[i]
			if not site is int or site not in data.units or claimed.has(site):return false
			claimed[site]=id
			if not task.platforms[i] is Array:return false
			for packet in task.platforms[i]:
				if not packet is Dictionary or not Catalog.CARGO.has(packet.get("item")):return false
				if not packet.get("to") is int or packet.to<0 or packet.to>=task.nodes.size() or packet.to==i:return false
				if not packet.get("delay") is float or not is_finite(packet.delay):return false
			if i==0:continue
			var u:Dictionary=data.units[site]
			if u.kind not in TOOLS or u.get("owner")!=id or not u.get("working") is bool:return false
			if not Line.RECIPES.has(u.get("previous")) or Line.RECIPES[u.previous].machine!=u.kind:return false
			if not u.working and (not u.stock.is_empty() or not u.batch.is_empty() or u.in_process):return false
			if u.working and Line.recipe(u).is_empty():return false
			var link=task.edges[i-1]
			if not link is int or link not in data.lines:return false
			var e:Dictionary=data.lines[link]
			if e.a!=task.nodes[i-1] or e.b!=site or e.get("owner")!=id:return false
			claimed[link]=id
			var direction:=0
			for car in e.cars:
				if not car.get("to") is int or car.to<0 or car.to>=task.nodes.size():return false
				if car.s<-.0001 or car.s>e.path.length+.0001:return false
				if car.to>0 and car.to<i:return false
				var sign_travel:=1 if car.to>0 else -1
				if direction!=0 and direction!=sign_travel:return false
				direction=sign_travel
		# Every busy tool must have exactly one batch committed. Include
		# pallets on the reversible track and at all intermediate stations.
		var cargo:={}
		for i in range(1,task.nodes.size()):
			var u:Dictionary=data.units[task.nodes[i]]
			var hold:Dictionary=u.stock.duplicate()
			Line.add(hold,u.batch)
			cargo[i]=hold
		for platform:Array in task.platforms:
			for parcel:Dictionary in platform:
				if parcel.to>0:cargo[parcel.to][parcel.item]=cargo[parcel.to].get(parcel.item,0)+1
		for edge:int in task.edges:
			for car:Dictionary in data.lines[edge].cars:
				if car.to>0:cargo[car.to][car.item]=cargo[car.to].get(car.item,0)+1
		for i:int in cargo:
			var u:Dictionary=data.units[task.nodes[i]]
			if cargo[i]!=(Line.recipe(u).input if u.working else {}):return false
	for category in ["units","lines"]:
		for u:Dictionary in data[category].values():
			if u.has("intake") and (category!="units" or not valid_limits(u,u.intake)):return false
			if u.has("owner") and claimed.get(u.id)!=u.owner:return false
			if u.has("requisition") and not jobs.has(u.id):return false
	return true
