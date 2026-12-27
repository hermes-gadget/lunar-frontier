extends RefCounted
## Explain a single ingredient without claiming stock or changing dispatch.
## Follow actual upstream connections only. A depot can pass cargo onward
## but a production machine transforms it and ends this ingredient's path.

## Keep delivery diagnostics independent of the current cycle. An empty
## feeder is normal after a finite job receives its last part. Parts in a
## kit that has started still belong to it through a brownout or a trip.
static func cycle(net,m:Dictionary)->Dictionary:
	var complete:bool=m.limited and m.jobs.is_empty()
	var gap:={}
	var pending:={}
	var paid:bool=not m.batch.is_empty()
	if not complete and not paid and m.recipe!="":
		var needed:Dictionary=net.recipes[m.recipe].inputs
		var incoming:Dictionary=net.incoming(m.id)
		for key:String in needed:
			var short:int=needed[key]-m.stock.get(key,0)
			if short<=0:continue
			var moving:int=mini(short,incoming.get(key,0))
			if moving>0:pending[key]=moving
			if short>moving:gap[key]=short-moving
	return {"complete":complete,"paid":paid,"gap":gap,"pending":pending}

static func _hold(net,line:Dictionary,key:String,travelling:bool)->Dictionary:
	var a:Dictionary=net.machines[line.a]
	var b:Dictionary=net.machines[line.b]
	if not line.enabled:return {"at":a.id,"why":"Line closed"}
	if line.kind=="pipe" and line.head<0.:return {"at":a.id,"why":"Insufficient head"}
	if not travelling:
		if line.filter!="" and line.filter!=key:return {"at":a.id,"why":"Filter excludes input"}
		if line.medium!="" and line.medium!=key:return {"at":a.id,"why":"Different fluid in pipe"}
		if not a.enabled:return {"at":a.id,"why":"Breaker open"}
		if not a.powered:return {"at":a.id,"why":"Source offline"}
		if b.kind=="depot" and key in b.limits and b.stock.get(key,0)>=b.limits[key]:
			return {"at":b.id,"why":"Intake limit"}
	if b.kind in net.STORAGE and not net.compatible_fluid(b,key):
		return {"at":b.id,"why":"Different fluid in tank"}
	if net.total(b.stock)+maxi(net.total(b.batch),b.reserved)>=b.capacity:
		return {"at":b.id,"why":"Depot full" if b.kind=="depot" else "Buffer full"}
	return {}

static func _production(net,m:Dictionary,key:String)->String:
	if m.recipe!="" and key in net.recipes[m.recipe].outputs and (not m.limited or not m.jobs.is_empty()):
		return "Producing" if m.running else m.status
	for job in m.jobs:
		if key in net.recipes[job.recipe].outputs:return "Queued"
	return ""

## If a co-product has filled a feeder, a later order may be able to
## consume it. Verify the actual direction, medium, filter and current
## demand before suggesting a change. Never resequence on the player's behalf.
static func relieve(net,m:Dictionary)->Dictionary:
	if m.jobs.size()<2 or m.progress>0. or not m.status.begins_with("Needs "):return {}
	var incoming:Dictionary=net.incoming(m.id)
	var inputs:Dictionary=net.recipes[m.recipe].inputs
	for key in inputs:
		if int(m.stock.get(key,0))+int(incoming.get(key,0))>=inputs[key]:continue
		var trace:=find(net,m.id,key)
		if trace.get("why")!="Output blocked" or trace.path.size()!=1:continue
		var feeder:Dictionary=net.machines[trace.source]
		if feeder.recipe=="" or key not in net.recipes[feeder.recipe].outputs:continue
		for i in range(1,m.jobs.size()):
			var rule:Dictionary=net.recipes[m.jobs[i].recipe]
			for alt in rule.inputs:
				if alt==key or alt not in net.recipes[feeder.recipe].outputs:continue
				# A second dedicated line may be the only path for the
				# alternative gas. An already arriving parcel needs no help.
				if incoming.get(alt,0)>0:continue
				for link in net._receivers.get(m.id,[]):
					if link.a!=feeder.id or not _hold(net,link,alt,false).is_empty():continue
					if (link.kind=="pipe")!=net.items[alt].fluid:continue
					var qty:int=net.outbound_stock(feeder,alt,link.filter)
					if qty<=0:continue
					var ready:=true
					for item in rule.inputs:
						if int(m.stock.get(item,0))+(qty if alt==item else 0)<rule.inputs[item]:
							ready=false
							break
					if ready:return {"helper":i,"site":feeder.id,"input":key,"item":alt,"qty":qty}
	return {}

static func find(net,sink:int,key:String)->Dictionary:
	if key not in net.items or sink not in net.machines:return {}
	# Revisit a junction on an open branch if a shorter, blocked path
	# reached it first. Store parent links instead of copying whole routes.
	var states:=[{"id":sink,"parent":-1,"hold":{}}]
	var visited:={sink:true}
	var best:={"source":0,"focus":0,"why":"No feeder","rank":99,"path":[],"count":0,"eta":0.}
	var cursor:=0
	var selected:={}
	while cursor<states.size():
		var state:Dictionary=states[cursor]
		var index:=cursor
		cursor+=1
		for line:Dictionary in net._receivers.get(state.id,[]):
			if (line.kind=="pipe")!=net.items[key].fluid or line.a==sink:continue
			var sender:Dictionary=net.machines[line.a]
			var parcels:=0
			var eta:=INF
			for p:Dictionary in line.packets:
				if p.item!=key:continue
				parcels+=1
				eta=minf(eta,maxf(0.,p.sent+p.duration-net.clock))
			var available:int=net.outbound_stock(sender,key,line.filter) if sender.stock.get(key,0)>0 else 0
			var has_goods:=available>0
			var hold:Dictionary=state.hold
			if hold.is_empty():hold=_hold(net,line,key,parcels>0)
			var open:bool=hold.is_empty()
			var source:String=_production(net,sender,key)
			# A press can still have output from the previous order even
			# while the current tool uses some of it as an ingredient.
			if source=="" and sender.stock.get(key,0)>0 and sender.dispatch.get(key,0)>0:
				source="Held for production"
			var why:="On the way" if parcels else "In stock" if has_goods else source
			var rank:=0 if parcels else 1 if has_goods else 2 if source=="Producing" else 3 if source!="" else 20
			if not open:
				rank+=5
				why=hold.why
			elif why=="":why="Waiting for cargo"
			var entry:={"id":sender.id,"parent":index,"line":line.id,"hold":hold}
			if rank<best.rank:
				var focus:int=sender.id if open else hold.at
				best={"source":sender.id,"focus":focus,"why":why,"rank":rank,"path":[],
					"count":parcels if parcels else available,
					"eta":eta if parcels else 0.}
				selected=entry
			if sender.kind not in net.THROUGH or visited.get(sender.id,false) or (sender.id in visited and not open):continue
			visited[sender.id]=open
			states.append(entry)
	while selected.has("line"):
		best.path.append(selected.line)
		selected=states[selected.parent]
	return best
