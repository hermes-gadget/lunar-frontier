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
	var depots:={}
	var queued:=false
	for c in w.caches.values():
		if pos.distance_squared_to(c.pos)<81.:Supply.add(q.cases,c.stock)
	for m in net.machines.values():
		if m.jobs:queued=true
		if m.kind=="consumer" or m.pos.distance_squared_to(pos)>Supply.RADIUS*Supply.RADIUS:continue
		if m.get("commissioned",true) and m.enabled and m.powered and not m.tripped and w.works.power(m.id):q.ready[m.kind]=true
		var inbound:Dictionary=net.incoming(m.id)
		Supply.add(q.inbound,inbound)
		var buffer:Dictionary=m.stock.duplicate()
		if m.kind=="depot":
			for key in m.stock:depots.get_or_add(key,{})[m.id]=m.stock[key]
			buffer.clear()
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
	# The same downstream job may be reachable through multiple depot
	# paths. Quote withdrawing all those depots together, once per item.
	q.free=stores.duplicate()
	if queued:
		for key in depots:
			var sinks:={}
			for id in depots[key]:sinks.merge(Budget._orders(net,id,key))
			if not sinks:continue
			var reserved:=Budget._uncovered(net,key,sinks,depots[key])
			reserved=net.take(q.free,key,reserved)
			if reserved:q.committed[key]=int(q.committed.get(key,0))+reserved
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

static func methods(w:Node,local:Dictionary,order:Dictionary)->Dictionary:
	var result:Dictionary=order.get("preferred",{}).duplicate()
	var factory:={}
	var suit:={}
	for r in w.net.recipes.values():
		if r.era>w.era() or (r.alternate and not w.sandbox and not w.net.learned.get(r.id,false)):continue
		for item in r.outputs:
			if r.maker=="field" and item not in suit:suit[item]=r.id
			elif r.maker in local.ready and item not in factory:factory[item]=r.id
	for item in suit:
		if item not in result and (order.get("portable",false) or item not in factory):result[item]=suit[item]
	for item in factory:
		if item not in result:result[item]=factory[item]
	return result

static func plan(w:Node,local:Dictionary,order:Dictionary,goals:Dictionary)->Dictionary:
	return w.net.plan_bundle(goals,w.era(),local.forecast,methods(w,local,order),w.sandbox,order.get("portable",false))
