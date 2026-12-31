extends RefCounted
## Only Supply.commit spends inventory. Planning and handover inspect the
## same unpaid queues and the same enabled routes to those queues.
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

static func _carries(net,line:Dictionary,key:String)->bool:
	if not line.enabled or line.kind not in ["belt","lift"]:return false
	if line.filter!="" and line.filter!=key:return false
	return net.machines[line.b].limits.get(key,-1)!=0

static func _routes(net,key:String,orders:Dictionary)->Dictionary:
	# A station's own buffer and final inbound parcels have already been
	# charged by queue_missing. Stop at the first production outlet on each
	# branch. A depot, junction or belt loop may reach several buyers.
	var routes:={}
	for buyer:int in orders:
		var pending:=[buyer]
		var seen:={buyer:true}
		var at:=0
		while at<pending.size():
			var id:int=pending[at]
			at+=1
			for line:Dictionary in net._receivers.get(id,[]):
				if line.a in seen or not _carries(net,line,key):continue
				seen[line.a]=true
				routes.get_or_add(line.a,[]).append(buyer)
				if net.machines[line.a].kind in ["depot","junction"]:pending.append(line.a)
	return routes

static func _output(net,m:Dictionary,key:String,scheduled:bool)->Dictionary:
	var stock:int=net.outbound_stock(m,key)
	var pending:=0
	if m.jobs:
		var made:={}
		var cost:Dictionary=net._queue_cost(m,made)
		stock=mini(stock,maxi(0,m.stock.get(key,0)-cost.get(key,0)))
		# A construction preview has always considered scheduled runs.
		# Only credit a job to a new parts order once its inputs are funded.
		if made.has(key) and (scheduled or not net.queue_missing(m.id)):pending=made[key]
	return {"held":stock,"pending":pending}

static func _assign(source:int,limit:int,routes:Dictionary,need:Dictionary,paid:Dictionary,seen:Dictionary)->int:
	# Follow an augmenting path when an existing allocation can move to
	# another buyer. A dedicated feed must not leave a shared feed stranded.
	for buyer:int in routes[source]:
		if buyer in seen:continue
		seen[buyer]=true
		var supplied:Dictionary=paid.get_or_add(buyer,{})
		var units:=mini(limit,need[buyer])
		if units:
			need[buyer]-=units
		else:
			for other:int in supplied:
				if other==source or not supplied[other]:continue
				units=_assign(other,mini(limit,supplied[other]),routes,need,paid,seen)
				if units:
					supplied[other]-=units
					break
		if units:
			supplied[source]=int(supplied.get(source,0))+units
			return units
	return 0

static func _allow(group:Dictionary,id:int,units:int)->void:
	if units>0:group[id]=int(group.get(id,0))+units

static func _allocate(net,key:String,orders:Dictionary,freight:Dictionary,near:Dictionary,debits:Dictionary={},scheduled:=false,claims:Variant=null)->Dictionary:
	# A stock query needs to know which physical stack is spoken for.
	# Preserve the same allocation and priority as the aggregate quote.
	var future:={}
	var routes:=_routes(net,key,orders)
	var groups:={"other":{},"pending":{},"arriving":{},"held":{},"free":{}}
	for id:int in routes:
		var m:Dictionary=net.machines[id]
		if m.kind in ["depot","junction"]:
			var arriving:int=net.incoming(id).get(key,0)+freight.get(id,{}).get(key,0)
			_allow(groups.arriving if id in near else groups.other,id,arriving)
			if claims!=null and id not in near:future[id]=arriving
			var stock:int=m.stock.get(key,0)
			var requested:int=stock if id in near else mini(stock,debits.get(id,0))
			_allow(groups.free if m.kind=="depot" else groups.held,id,requested)
			_allow(groups.other,id,stock-requested)
		else:
			var output:=_output(net,m,key,scheduled)
			if claims!=null and id not in near:future[id]=output.pending
			for kind in output:_allow(groups[kind] if id in near else groups.other,id,output[kind])
	# Consume other reachable supply before the local quote. Leave as
	# much physical depot stock as possible free for immediate use.
	var need:=orders.duplicate()
	var paid:={}
	var reserved:={}
	var exposed:={}
	for kind in groups:
		if kind=="free":exposed=need.duplicate()
		for id:int in groups[kind]:
			var left:int=groups[kind][id]
			while left>0:
				var units:=_assign(id,left,routes,need,paid,{})
				if not units:break
				left-=units
				reserved[kind]=int(reserved.get(kind,0))+units
			if claims!=null and kind in ["other","held","free"]:
				var held:int=groups[kind][id]-left
				# Outside the forecast radius, the allocator groups physical
				# goods with incoming parcels and funded work. Use those first.
				if kind=="other":held-=int(future.get(id,0))
				if held>0:_allow(claims.get_or_add(key,{}),id,held)
	for buyer:int in need:
		exposed[buyer]-=need[buyer]
		if not exposed[buyer]:exposed.erase(buyer)
	return {"reserved":reserved,"exposed":exposed,"short":need}

static func _requests(net,items:Dictionary)->Dictionary:
	var requests:={}
	if not items:return requests
	for m:Dictionary in net.machines.values():
		if not m.jobs:continue
		var missing:Dictionary=net.queue_missing(m.id)
		for key in missing:
			if key in items and not net.items[key].fluid:requests.get_or_add(key,{})[m.id]=missing[key]
	return requests

# Navigation is a fresh read, never a reservation. A queue looking for
# its own input may use the feed assigned to itself, not another buyer's.
static func source_claims(net,items:Dictionary,near:Dictionary,buyer:=0)->Dictionary:
	var requests:=_requests(net,items)
	var claims:={}
	if not requests:return claims
	var freight:Dictionary=net.freight_bookings()
	for key in requests:
		requests[key].erase(buyer)
		if requests[key]:_allocate(net,key,requests[key],freight,near,{},false,claims)
	return claims

static func reserve(net,near:Dictionary,freight:Dictionary,q:Dictionary)->void:
	var items:={}
	for kind in ["pending","arriving","held","free"]:items.merge(q[kind])
	var requests:=_requests(net,items)
	for key in requests:
		var result:=_allocate(net,key,requests[key],freight,near)
		for kind in result.reserved:
			if kind=="other":continue
			var n:int=net.take(q[kind],key,result.reserved[kind])
			if n:q.committed[key]=int(q.committed.get(key,0))+n
		for buyer in requests[key]:
			if buyer in near:net.take(q.awaiting,key,requests[key][buyer]-result.short[buyer])

static func _risks(net,lines:Array,scheduled:bool)->Dictionary:
	var spending:={}
	for row in lines:
		if row.id not in net.machines or net.machines[row.id].kind!="depot":continue
		for key in row.parts:spending.get_or_add(key,{})[row.id]=row.parts[key]
	var requests:=_requests(net,spending)
	var risks:={}
	if requests:
		var freight:Dictionary=net.freight_bookings()
		for key in requests:
			var result:=_allocate(net,key,requests[key],freight,{},spending[key],scheduled)
			if result.exposed:risks[key]=result
	return risks

static func _forecast(net,lines:Array)->Dictionary:
	var risks:=_risks(net,lines,true)
	for key in risks:
		var exposed:Dictionary=risks[key].exposed
		return {"item":key,"units":risks[key].reserved.free,"destination":exposed.keys().front(),"orders":exposed.size()}
	return {}

static func diversions(net,lines:Array)->Array:
	# Attribute only the newly uncovered units, in actual queue order.
	# Including the job ID invalidates an approval if a job is replaced
	# by another run of the very same recipe while the review is open.
	var risks:=_risks(net,lines,false)
	var warnings:=[]
	for key in risks:
		var risk:Dictionary=risks[key]
		for id:int in risk.exposed:
			var breakdown:={}
			var bill:Dictionary=net._queue_cost(net.machines[id],{},breakdown)
			var diverted:int=risk.exposed[id]
			var covered:int=bill[key]-risk.short[id]-diverted
			for job:Dictionary in breakdown[key]:
				var units:=mini(diverted,maxi(0,job.units-covered))
				covered=maxi(0,covered-job.units)
				if not units:continue
				warnings.append({"destination":id,"order":job.order,"recipe":job.recipe,"item":key,"units":units})
				diverted-=units
				if not diverted:break
	return warnings
