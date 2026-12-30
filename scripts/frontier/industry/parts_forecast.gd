extends RefCounted
## Forecasts are advisory. Only actual local supply receipts can purchase
## a build. Keep incoming stock and paid work out of that balance.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Budget:=preload("res://scripts/frontier/industry/order_budget.gd")

static func count(w:Node,pos:Vector3)->Dictionary:
	var net=w.net
	var stores:Dictionary=w.works.available(pos)
	var q:={"stores":stores,"buffers":{},"cases":{},"free":{},"inbound":{},"arriving":{},
		"committed":{},"pending":{},"held":{},"future":{},"awaiting":{},"ready":{}}
	var near:={}
	var queued:=false
	var freight:Dictionary=net.freight_bookings()
	for c in w.caches.values():
		if pos.distance_squared_to(c.pos)<81.:Supply.add(q.cases,c.stock)
	for m in net.machines.values():
		if m.jobs:queued=true
		if m.pos.distance_squared_to(pos)>Supply.RADIUS*Supply.RADIUS:continue
		if m.kind=="consumer":
			# Only the return drawer feeds industry. Water and unopened
			# kits support the crew. A queued purifier gets first claim
			# on cases routed to it via Budget.reserve below.
			if m.get("site_kind","")=="hearth":
				var cases:int=net.outbound_stock(m,"spent_kit")
				if cases:
					near[m.id]=true
					Supply.add(q.held,{"spent_kit":cases})
			continue
		near[m.id]=true
		if usable(w,m):
			q.ready[m.kind]=true
			if m.kind=="depot":_linked_drives(w,m.id,q.ready)
		var inbound:Dictionary=net.incoming(m.id)
		Supply.add(inbound,freight.get(m.id,{}))
		Supply.add(q.inbound,inbound)
		var buffer:Dictionary=m.stock.duplicate()
		if m.kind=="depot":buffer.clear()
		if m.jobs:
			var promised:={}
			var needed:Dictionary=net._queue_cost(m,promised)
			for key in needed:
				var paid:int=net.take(buffer,key,needed[key])
				paid+=net.take(inbound,key,needed[key]-paid)
				if paid:q.committed[key]=int(q.committed.get(key,0))+paid
				if paid<needed[key]:q.awaiting[key]=int(q.awaiting.get(key,0))+needed[key]-paid
			# Report the queued result, but don't offset a production goal
			# with unsupported work waiting for its ingredients.
			Supply.add(q.future,promised)
			if not net.queue_missing(m.id):Supply.add(q.pending,promised)
		Supply.add(q.held,buffer)
		Supply.add(q.arriving,inbound)
	# Reserve the routed share of each local outlet, depot and incoming
	# parcel before making any of those units available for a second job.
	q.free=stores.duplicate()
	if queued:Budget.reserve(net,near,freight,q)
	q.immediate=q.free.duplicate()
	Supply.add(q.free,q.held)
	Supply.add(q.free,q.cases)
	q.buffers=q.held.duplicate()
	Supply.add(q.buffers,q.arriving)
	q.total=q.free.duplicate()
	Supply.add(q.total,q.arriving)
	var forge:Dictionary=w.ops.forge
	if forge:
		Supply.add(q.pending,net.recipes[forge.key].outputs,int(forge.remaining))
		Supply.add(q.future,net.recipes[forge.key].outputs,int(forge.remaining))
	q.forecast=q.total.duplicate()
	Supply.add(q.forecast,q.pending)
	return q

# A press and a cell can stand on opposite sides of the same depot.
# Keep their methods in the estimate when crossing the workshop. Only
# direct belt/lift neighbours count, never their stock or promised goods.
static func _linked_drives(w:Node,depot:int,ready:Dictionary)->void:
	var net=w.net
	for ports in [net._senders,net._receivers]:
		for line:Dictionary in ports.get(depot,[]):
			if not line.enabled or line.kind not in ["belt","lift"]:continue
			var m:Dictionary=net.machines[line.b if line.a==depot else line.a]
			if m.kind in ready or m.kind in ["consumer","junction","depot"]:continue
			if usable(w,m):ready[m.kind]=true

static func usable(w:Node,m:Dictionary)->bool:
	return m.get("commissioned",true) and m.enabled and m.powered and not m.tripped and not w.net.held.has(m.id) and w.works.power(m.id)

static func unlocked(w:Node,rule:Dictionary)->bool:
	return rule.era<=w.era() and (not rule.alternate or w.sandbox or w.net.learned.get(rule.id,false))

static func choices(w:Node,item:String)->Array:
	var result:=[]
	for r in w.net.recipes.values():
		if not r.inputs.is_empty() and item in r.outputs and unlocked(w,r):result.append(r.id)
	return result

static func methods(w:Node,local:Dictionary,order:Dictionary)->Dictionary:
	# Compare methods must name the same automatic route as the full bill.
	return _quote(w,local,order,w.works.target_items(order)).methods

static func plan(w:Node,local:Dictionary,order:Dictionary,goals:Dictionary)->Dictionary:
	return _quote(w,local,order,goals).plan

static func _return_input(item:String,rule:Dictionary,sources:Dictionary,raw:Dictionary)->String:
	# Spent kits and hot returns have no recipe. Bottling a fluid to
	# unpack it again would first need the very fluid (or drum) we want.
	for part in rule.inputs:
		if part not in raw and (part not in sources or item in sources[part].inputs):return part
	return ""

# Walk only unpaid branches of the actual bill. A powered press can roll
# wire from bars in stock, but it cannot supply bars for the first furnace.
# Try another local process, then the suit. An explicit method always wins.
static func _needs_plant(recipes:Dictionary,node:Dictionary,ready:Dictionary,suit:Dictionary,fixed:Dictionary,skip:Dictionary)->bool:
	if not node.recipe:return false
	var rule:Dictionary=recipes[node.recipe]
	var missing:bool=rule.maker!="field" and rule.maker not in ready
	for child:Dictionary in node.children:
		if _needs_plant(recipes,child,ready,suit,fixed,skip):missing=true
	if missing and node.item in suit and node.item not in fixed and rule.maker!="field":
		skip.get_or_add(node.item,{})[rule.id]=true
		# Reprice this ingredient before replacing its parent process.
		return false
	return missing

static func _quote(w:Node,local:Dictionary,order:Dictionary,goals:Dictionary)->Dictionary:
	var explicit:Dictionary=order.get("preferred",{}) if order.get("preferred") is Dictionary else {}
	var fixed:={}
	var sources:={}
	var factory:={}
	var suit:={}
	for r in w.net.recipes.values():
		if not unlocked(w,r):continue
		for item in r.outputs:
			if item not in sources or r.id==item:sources[item]=r
			if explicit.get(item)==r.id:fixed[item]=r.id
			if r.maker=="field" and item not in suit:suit[item]=r
			elif r.maker in local.ready:factory.get_or_add(item,[]).append(r)
	for item in suit:
		if order.get("portable",false) and item not in fixed:fixed[item]=suit[item].id
		else:factory.get_or_add(item,[]).append(suit[item])

	var stock:Dictionary=local.forecast.duplicate()
	for item in goals:w.net.take(stock,item,goals[item])
	var skip:={}
	var rejected:={}
	var deferred:={}
	var selected:={}
	var bill:={}
	while true:
		selected=fixed.duplicate()
		var returns:={}
		for item in factory:
			if item in fixed:continue
			for rule in factory[item]:
				if rule.id in rejected or rule.id in deferred:continue
				if item in skip and rule.id in skip[item]:continue
				var part:=_return_input(item,rule,sources,w.net.book.RAW)
				if part:
					if stock.get(part,0)<rule.inputs[part]:continue
					returns[rule.id]=part
				selected[item]=rule.id
				break
		bill=w.net.plan_bundle(goals,w.era(),local.forecast,selected,w.sandbox,order.get("portable",false))
		var blocked:={}
		for maker in bill.seconds:
			if maker=="field" or maker in local.ready:continue
			for node:Dictionary in bill.tree.values():
				_needs_plant(w.net.recipes,node,local.ready,suit,fixed,blocked)
			break
		var changed:=false
		for item in blocked:
			var exclusions:Dictionary=skip.get_or_add(item,{})
			var before:=exclusions.size()
			exclusions.merge(blocked[item])
			if exclusions.size()>before:changed=true
		if changed:
			# Reprice only when a candidate was actually excluded. A
			# default recipe may reappear when no alternatives remain.
			# A different route can release a shared return parcel.
			rejected.clear()
			deferred.clear()
			continue
		if not bill.unavailable or not returns:break
		# A full batch may need more than the first branch. When two
		# methods compete for the same return, defer just one. Reconsider
		# it if the other route cannot supply the revised order by itself.
		var shared:={}
		var retry:=false
		for id in bill.runs:
			if id not in returns:continue
			var part:String=returns[id]
			if stock[part]<w.net.recipes[id].inputs[part]*bill.runs[id]:
				rejected[id]=true
				retry=true
			elif part in bill.missing:shared[part]=id
		if retry:deferred.clear()
		elif shared:
			for id in shared.values():deferred[id]=true
		else:break
	return {"methods":selected,"plan":bill}

static func outputs(plan_data:Dictionary,method:String)->Array:
	# A co-product can be the reason this process appears in the plan.
	var found:=[]
	var pending:Array=plan_data.tree.values()
	while pending:
		var node:Dictionary=pending.pop_back()
		if node.recipe==method and node.item not in found:found.append(node.item)
		pending.append_array(node.children)
	return found

static func configure(order:Dictionary,item:String,method:String)->Dictionary:
	var copy:=order.duplicate(true)
	var preferred:Dictionary=copy.get("preferred",{}) if copy.get("preferred") is Dictionary else {}
	if method:preferred[item]=method
	else:preferred.erase(item)
	if preferred:copy.preferred=preferred
	else:copy.erase("preferred")
	return copy

static func rates(w:Node,method:String,item:String)->Dictionary:
	# Keep planned output, configured capacity and metered output distinct.
	# Ring samples are physical primary units. Do not infer measurements for
	# co-products, suit recipes, or equipment without a recording yet.
	var r:Dictionary=w.net.recipes[method]
	var per:int=r.outputs[item]
	var q:={"nominal":60.*per/r.seconds,"installed":0,"ready":0,"configured":0,
		"rated":0.,"actual":0.,"meters":0,"seconds":60.,"feed":{},"need":{},"short":""}
	if r.maker=="field":
		q.installed=1
		q.ready=1
		q.rated=q.nominal*w.ops.craft_rate() if w.ops.w else q.nominal
		return q
	for m in w.net.machines.values():
		if m.kind!=r.maker or m.pos.distance_squared_to(w.actor.position)>Supply.RADIUS*Supply.RADIUS:continue
		q.installed+=1
		if usable(w,m):q.ready+=1
		if m.recipe!=method:continue
		q.configured+=1
		var runs:float=60./w.net.cycle_seconds(m)
		q.rated+=runs*per
		for input in r.inputs:q.need[input]=q.need.get(input,0.)+runs*r.inputs[input]
		for arrival in m.arrivals:
			if arrival[0]<=w.net.clock-w.net.WINDOW:continue
			var key:String=arrival[1]
			q.feed[key]=q.feed.get(key,0.)+60./w.net.WINDOW
		var record:Dictionary=w.net.meter_reading(m.id)
		if record.get("product")!=item or record.seconds<=0.:continue
		q.seconds=minf(q.seconds,record.seconds)
		q.actual+=record.rate
		q.meters+=1
	var min_share:=1.
	for key in q.need:
		var share:float=q.feed.get(key,0.)/q.need[key]
		if share<min_share:
			q.short=key
			min_share=share
	return q
