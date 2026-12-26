extends RefCounted
## Trace a workshop's intake back through its merging turnouts. There is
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


static func collect(yard) -> Dictionary:
	var jobs:Dictionary=yard.jobs
	var lines:Dictionary=yard.lines
	var units:Dictionary=yard.units
	var gates:={}
	if jobs.is_empty():return gates
	var incoming:={}
	var outputs:={}
	for edge:Dictionary in lines.values():
		if edge.has("owner"):continue
		if not incoming.has(edge.b):incoming[edge.b]=[]
		incoming[edge.b].append(edge)
		outputs[edge.a]=outputs.get(edge.a,0)+1
	for depot:int in jobs:
		if not incoming.has(depot):continue
		var need:Dictionary=units[depot].requisition.duplicate()
		var travelling:={}
		var offered:={}
		var queue:Array=[[depot,""]]
		var seen:={}
		while not queue.is_empty():
			var next:Array=queue.pop_back()
			if seen.has(next[0]):continue
			seen[next[0]]=true
			for edge:Dictionary in incoming.get(next[0],[]):
				for car:Dictionary in edge.cars:_reserve(need,travelling,car.item)
				var previous:Dictionary=units[edge.a]
				if previous.kind=="junction" and outputs[edge.a]==1:
					# Do not strand a reserved pallet if the operator also
					# deposits that product or changes the order en route.
					gates[edge.id]={"committed":true}
					if not previous.deck.is_empty():_reserve(need,travelling,previous.deck.item)
					var filter:String=next[1]
					if edge.filter!="":
						filter=edge.filter if filter in ["",edge.filter] else "closed"
					queue.append([previous.id,filter])
				else:
					gates[edge.id]={"committed":false,"remaining":need,"filter":next[1]}
					if not edge.enabled or not previous.enabled:continue
					for item:String in previous.stock:
						if not need.has(item) or item in Catalog.SEAMS:continue
						if edge.filter not in ["",item] or next[1] not in ["",item]:continue
						if not Line.delivers(previous,item):continue
						offered[item]=offered.get(item,0)+previous.stock[item]
		# An upstream intermediate replaces its own ingredients. Derive
		# the pull from another read-only bill with that stock available.
		if not offered.is_empty() or travelling.keys().any(func(k):return not Catalog.SEAMS.has(k)):
			var task:Dictionary=jobs[depot]
			var local:=Work._forecast(yard,task)
			Line.add(local,travelling)
			var supply:=local.duplicate()
			Line.add(supply,offered)
			var bill:=Bill.new()
			bill.calculate(task.goal,supply,5 if yard.sandbox else yard.phase,task.choices)
			for item:String in need:
				var picks:int=bill.raw.get(item,0)+maxi(0,bill.takes.get(item,0)-local.get(item,0))
				need[item]=mini(need[item],picks)
	return gates
