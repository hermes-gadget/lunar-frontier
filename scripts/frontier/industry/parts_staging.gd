extends RefCounted
## A single, conservative pass over this parts plan. Each idle local tool
## gets at most one recipe. No dispatch, reservation or simulated output.
const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func estimate(w:Node,local:Dictionary,plan:Dictionary)->Dictionary:
	# The caller supplies matching Forecast.count and plan at actor.position.
	# count already applies order_budget. Do not add pending or arriving here.
	var pool:Dictionary=local.free.duplicate()
	for goal:Dictionary in plan.tree.values():
		w.net.take(pool,goal.item,goal.used)
	var result:={"planned":0,"workshop":0,"staged":0,"rows":[],"used":{}}
	var slots:={}
	var nearby:={}
	var distant:={}
	var freight:Dictionary=w.net.freight_bookings()
	for m:Dictionary in w.net.machines.values():
		if m.pos.distance_squared_to(w.actor.position)<=Supply.RADIUS*Supply.RADIUS:
			nearby.get_or_add(m.kind,[]).append(m)
		else:
			distant.get_or_add(m.kind,[]).append(m)
	for key:String in plan.runs:
		var rule:Dictionary=w.net.recipes[key]
		var row:={"recipe":key,"maker":rule.maker,"site":0,"planned":plan.runs[key],
			"runs":0,"inputs":{},"transfer":{},"reason":"","item":"","missing":0,"shared":false}
		row.reason=_choose(w,row,rule,nearby.get(rule.maker,[]),slots,pool,result.used,freight)
		if row.reason=="no_maker":
			# This is only a direction. Do not allocate a remote machine or its stock.
			row.nearest=_nearest(w.actor.position,distant.get(rule.maker,[]),rule)
		if row.runs>0:
			slots[row.site]=true
			Supply.add(row.inputs,rule.inputs,row.runs)
			Supply.add(result.used,row.inputs)
			Supply.add(pool,row.inputs,-1)
		result.planned+=row.planned
		if rule.maker!="field":result.workshop+=row.planned
		result.staged+=row.runs
		result.rows.append(row)
	return result

static func _nearest(origin:Vector3,sites:Array,rule:Dictionary)->Dictionary:
	var id:=0
	var closest:=INF
	for m:Dictionary in sites:
		if m.kind in ["digger","bore"] and m.ore not in rule.outputs:continue
		var distance:float=m.pos.distance_squared_to(origin)
		if distance<closest or (distance==closest and m.id<id):
			id=m.id
			closest=distance
	return {"id":id,"metres":ceili(sqrt(closest))} if id else {}


static func _choose(w:Node,row:Dictionary,rule:Dictionary,sites:Array,slots:Dictionary,
		pool:Dictionary,used:Dictionary,freight:Dictionary)->String:
	if rule.maker=="field":return "field"
	if not Forecast.unlocked(w,rule):return "locked"
	for key:String in rule.inputs:
		if w.net.items[key].fluid:
			row.item=key
			return "pipe"
	var limit:=mini(row.planned,9999)
	for key:String in rule.inputs:
		limit=mini(limit,floori(float(pool.get(key,0))/rule.inputs[key]))
	var held:=false
	var busy:=false
	var assigned:=false
	var idle:=false
	var fewest:=2147483647
	for m:Dictionary in sites:
		if m.kind in ["digger","bore"] and m.ore not in rule.outputs:continue
		if not Forecast.usable(w,m) or w.net.refuge_recipes.has(m.id):
			held=true
			continue
		if m.jobs or m.batch or m.progress>0. or m.running or m.reserved or m.has("program"):
			busy=true
			continue
		if slots.has(m.id):
			assigned=true
			continue
		idle=true
		if limit==0:continue
		var space:int=w.net.manual_buffer(m.id).free-w.net.total(freight.get(m.id,{}))
		var n:=_fit(w.net,m,rule,limit,space)
		if not n or n<row.runs:continue
		var cost:={}
		Supply.add(cost,rule.inputs,n)
		var transfer:=Supply.shortfall(cost,m.stock)
		var units:int=w.net.total(transfer)
		if n==row.runs and (units>fewest or (units==fewest and m.id>row.site)):continue
		fewest=units
		row.runs=n
		row.transfer=transfer
		row.site=m.id
	if not idle:
		if assigned:return "slot"
		if busy:return "busy"
		return "held" if held else "no_maker"
	if row.runs==row.planned:return ""
	if row.runs<limit:return "capacity"
	if limit==9999:return "limit"
	# Show the shortage for the next single run, before this row is debited.
	for key:String in rule.inputs:
		var missing:int=rule.inputs[key]*(limit+1)-pool.get(key,0)
		if missing>0:
			row.item=key
			row.missing=missing
			row.available=pool.get(key,0)
			row.shared=used.get(key,0)>0
			return "stock"
	return "limit"

static func _fit(net,m:Dictionary,rule:Dictionary,limit:int,space:int)->int:
	# Stage all missing inputs and retain every product. A shrinking recipe
	# needs most room at the start, an expanding one at the end.
	var growth:=maxi(0,net.total(rule.outputs)-net.total(rule.inputs))
	var low:=0
	var high:=limit
	while low<high:
		var n:=(low+high+1)>>1
		var need:=n*growth
		for key:String in rule.inputs:
			need+=maxi(0,n*rule.inputs[key]-m.stock.get(key,0))
		if need<=space:low=n
		else:high=n-1
	return low
