extends RefCounted
## Trace a depot's intake back through its merging turnouts. There is
## only one way out of a merge. A pallet on its deck or any approach is
## therefore already committed, even when another input has a shorter run.
## Build the allowances once per step. They never go into a save file.


const Work:=preload("res://scripts/sim/work_orders.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Bill:=preload("res://scripts/sim/bill.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")


static func _reserve(need:Dictionary,travelling:Dictionary,item:String) -> void:
	if need.has(item):need[item]-=1
	travelling[item]=travelling.get(item,0)+1


static func intake(yard,id:int) -> Dictionary:
	return yard._gates.get("intake",{}).get(id,{})


static func holding(yard,edge:int) -> String:
	return yard._gates.get(edge,{}).get("hold","")


static func configure(yard,id:int,limits:Dictionary) -> bool:
	if not yard.units.has(id):return false
	var hub:Dictionary=yard.units[id]
	if not Work.valid_limits(hub,limits):return false
	if limits.is_empty():hub.erase("intake")
	else:hub.intake=limits.duplicate()
	yard._balance(0.)
	yard.changed.emit("intake",id)
	return true


static func _budget(hub:Dictionary,stock:Dictionary,travelling:Dictionary,bulk:String) -> Dictionary:
	var limits:=Line.intake_limits(hub,stock,bulk)
	var left:={}
	for item:String in limits.targets:
		left[item]=maxi(0,limits.targets[item]-stock.get(item,0)-travelling.get(item,0))
	# A Tern's active lift is already in travelling. The physical room
	# check counts road_reserved separately at the instant of unloading.
	var free:=Line.capacity(hub)-Line.count(stock)-Line.count(travelling)-int(limits.reserve)
	return {"id":hub.id,"free":maxi(0,free),"limits":limits,"left":left,
		"returning":Line.count(stock)-Line.count(hub.stock),"travelling":travelling}


static func _bulk(yard,hub:Dictionary,incoming:Array,outputs:Dictionary) -> String:
	# A mine dedicated to filling a one-way Tern can use the entire
	# magazine. Mixed depots, workshops and receiving stops keep a buffer.
	if hub.has("requisition") or outputs.has(hub.id) or incoming.size()!=1:return ""
	var truck:Dictionary=yard.fleet.lines.get(yard.fleet.berths.get(hub.id,0),{})
	if truck.is_empty() or truck.b!=hub.id or truck.sending[0]!="":return ""
	var source:Dictionary=yard.units[incoming[0].a]
	if source.kind!="digger" or truck.sending[1] not in ["*",source.mineral]:return ""
	return source.mineral


static func collect(yard) -> Dictionary:
	var jobs:Dictionary=yard.jobs
	var lines:Dictionary=yard.lines
	var units:Dictionary=yard.units
	var gates:={}
	if jobs.is_empty() and not yard._was_built.has("overpass") and not yard._was_built.has("depot"):return gates
	var incoming:={}
	var crossings:={}
	var outputs:={}
	for edge:Dictionary in lines.values():
		if edge.has("owner"):continue
		if not incoming.has(edge.b):incoming[edge.b]=[]
		incoming[edge.b].append(edge)
		outputs[edge.a]=outputs.get(edge.a,0)+1
		if units[edge.a].kind=="overpass":crossings[edge.a]=edge
	var budgets:={}
	gates.intake=budgets
	for depot:int in units:
		var hub:Dictionary=units[depot]
		var workshop:=jobs.has(depot)
		if hub.kind!="depot" and not (workshop and incoming.has(depot)):continue
		var need:Dictionary=hub.get("requisition",{}).duplicate()
		var travelling:={}
		var offered:={}
		var budget:={}
		var local:Dictionary=Work._forecast(yard,jobs[depot]) if workshop else hub.stock
		if hub.kind=="depot":
			travelling=yard.fleet.inbound(depot)
			# Protect a partially loaded truck's minimum against faster
			# sleds, without adding unshipped cargo to the forecast.
			budget.trip=yard.fleet.loading_minimum(depot,travelling)
			for key:String in travelling:
				if need.has(key):need[key]-=travelling[key]
		var queue:Array=[[depot,""]]
		var seen:={}
		while not queue.is_empty():
			var next:Array=queue.pop_back()
			if seen.has(next[0]):continue
			seen[next[0]]=true
			for edge:Dictionary in incoming.get(next[0],[]):
				for car:Dictionary in edge.cars:_reserve(need,travelling,car.item)
				var previous:Dictionary=units[edge.a]
				if previous.kind in ["junction","overpass"] and outputs[edge.a]==1:
					# Do not strand a reserved pallet if the operator also
					# deposits that product or changes the order en route.
					gates[edge.id]={"committed":true}
					if previous.kind=="overpass":
						for car:Dictionary in previous.cars:_reserve(need,travelling,car.item)
					elif not previous.deck.is_empty():_reserve(need,travelling,previous.deck.item)
					var filter:String=next[1]
					if edge.filter!="":
						filter=edge.filter if filter in ["",edge.filter] else "closed"
					queue.append([previous.id,filter])
				else:
					var gate:={"committed":false,"filter":next[1]}
					gates[edge.id]=gate
					if hub.kind=="depot":gate.budget=budget
					if workshop:gate.remaining=need
					if previous.kind=="junction" and previous.deck.get("out",0)==edge.id:
						# The splitter already accepted a specific exit.
						_reserve(need,travelling,previous.deck.item)
						gate.committed=true
					if not workshop:continue
					if not edge.enabled or not previous.enabled:continue
					for item:String in previous.stock:
						if not need.has(item) or item in Catalog.SEAMS:continue
						if edge.filter not in ["",item] or next[1] not in ["",item]:continue
						if not Line.delivers(previous,item):continue
						offered[item]=offered.get(item,0)+previous.stock[item]
		if hub.kind=="depot":
			var bulk:=_bulk(yard,hub,incoming.get(depot,[]),outputs)
			budget.merge(_budget(hub,local,travelling,bulk))
			budgets[depot]=budget
		if not workshop:continue
		# An upstream intermediate replaces its own ingredients. Derive
		# the pull from another read-only bill with that stock available.
		if not offered.is_empty() or travelling.keys().any(func(k):return not Catalog.SEAMS.has(k)):
			var task:Dictionary=jobs[depot]
			Line.add(local,travelling)
			var supply:=local.duplicate()
			Line.add(supply,offered)
			var bill:=Bill.new()
			bill.calculate(task.goal,supply,5 if yard.sandbox else yard.phase,task.choices)
			for item:String in need:
				var picks:int=bill.raw.get(item,0)+maxi(0,bill.takes.get(item,0)-local.get(item,0))
				need[item]=mini(need[item],picks)
	for station:int in incoming:
		if units[station].kind!="overpass":continue
		# A rack has no destination selector. Check every fixed outlet
		# before committing a new load to the ramp, even without a job.
		var end:Dictionary=units[station]
		var route:={}
		var allowed:=""
		while end.kind=="overpass":
			if route.has(end.id) or not crossings.has(end.id):
				allowed="closed"
				break
			route[end.id]=true
			var belt:Dictionary=crossings[end.id]
			if belt.filter!="":
				allowed=belt.filter if allowed in ["",belt.filter] else "closed"
			end=units[belt.b]
		for edge:Dictionary in incoming[station]:
			var gate:Dictionary=gates.get(edge.id,{"committed":true})
			gate.pass_to=end
			gate.pass_filter=allowed
			gates[edge.id]=gate
	return gates
