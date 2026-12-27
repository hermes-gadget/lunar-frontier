extends RefCounted
## A construction preview can draw from a depot that still owes a machine
## its ingredients. The forecast is advisory. Only Supply.commit spends stock.
var _tick:=-1.
var _revision:=-1
var _lines:=[]
var _warning:={}

func inspect(net,receipt:Dictionary)->Dictionary:
	if not receipt.missing.is_empty() or receipt.lines.is_empty():return {}
	if net.clock==_tick and net.revision==_revision and receipt.lines==_lines:return _warning
	_tick=net.clock
	_revision=net.revision
	_lines=receipt.lines.duplicate(true)
	_warning=_forecast(net,receipt.lines)
	return _warning

static func _forecast(net,lines:Array)->Dictionary:
	var spending:={}
	for row in lines:
		if row.id not in net.machines or net.machines[row.id].kind!="depot":continue
		for key in row.parts:
			var depots:Dictionary=spending.get_or_add(key,{})
			depots[row.id]=row.parts[key]
	for key:String in spending:
		var debits:Dictionary=spending[key]
		for source:int in debits:
			var orders:=_orders(net,source,key)
			if orders.is_empty():continue
			var exposure:=_uncovered(net,key,orders,debits)
			if exposure>0:
				return {"item":key,"units":exposure,"destination":orders.keys().front(),"orders":orders.size()}
	return {}

static func _carries(net,line:Dictionary,key:String)->bool:
	if not line.enabled or line.kind not in ["belt","lift"]:return false
	if line.filter!="" and line.filter!=key:return false
	return net.machines[line.b].limits.get(key,-1)!=0

static func _orders(net,depot:int,key:String)->Dictionary:
	var queue:=[depot]
	var seen:={depot:true}
	var orders:={}
	var at:=0
	while at<queue.size():
		var id:int=queue[at]
		at+=1
		for link in net._senders.get(id,[]):
			if link.b in seen or not _carries(net,link,key):continue
			seen[link.b]=true
			var sink:Dictionary=net.machines[link.b]
			if sink.kind in ["depot","junction"]:queue.append(sink.id)
			elif not sink.jobs.is_empty():
				var outstanding:int=net.queue_missing(sink.id).get(key,0)
				if outstanding>0:orders[sink.id]=outstanding
	return orders

static func _product(net,m:Dictionary,key:String)->int:
	# Only manufactured dispatch stock and scheduled batches are promised.
	# Continuous production and optional recovery bonuses may still help.
	if m.jobs.is_empty():return net.outbound_stock(m,key)
	var available:int=m.stock.get(key,0)+m.batch.get(key,0)
	var dispatch:int=m.dispatch.get(key,0)
	for job in m.jobs:
		var recipe:Dictionary=net.recipes[job.recipe]
		var makes:int=job.remaining*recipe.outputs.get(key,0)
		dispatch+=makes
		available+=makes-job.remaining*int(recipe.inputs.get(key,0))
	return clampi(available,0,dispatch)

static func _uncovered(net,key:String,orders:Dictionary,debits:Dictionary)->int:
	# Walk upstream once for all buyers sharing a depot. Two branches
	# reaching the same belt must not count its load twice.
	var pending:=orders.keys()
	var seen:={}
	var debt:=0
	for id in pending:
		seen[id]=true
		debt+=int(orders[id])
	var covered:=0
	var spent:=0
	var at:=0
	while at<pending.size():
		var id:int=pending[at]
		at+=1
		for line in net._receivers.get(id,[]):
			if not _carries(net,line,key) or line.a in seen:continue
			seen[line.a]=true
			var m:Dictionary=net.machines[line.a]
			if m.kind in ["depot","junction"]:
				pending.append(m.id)
				covered+=int(m.stock.get(key,0))+int(net.incoming(m.id).get(key,0))
				spent+=int(debits.get(m.id,0))
			else:covered+=_product(net,m,key)
	# queue_missing already credited the receiving tool's stock and inbound
	# parcels. Warn only for the additional shortfall caused by this build.
	return maxi(0,debt-covered+spent)-maxi(0,debt-covered)
