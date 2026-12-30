extends RefCounted
## Read the same loose stacks as the transfer panel. The result is a
## snapshot for navigation. It grants no access to the cargo it describes.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")

static func _position(w:Node,id:int)->Vector3:
	if id in w.caches:return w.caches[id].pos
	if id==w.freight.vehicle:return w.freight.rover.position
	return w.works.sites[id].pos

static func _locations(w:Node)->Array:
	var ids:=w.net.machines.keys() as Array
	var vehicle:int=w.freight.vehicle
	if vehicle and not w.freight.driving and w.freight.rover.parked and vehicle not in ids:ids.append(vehicle)
	ids.append_array(w.caches.keys())
	ids.append_array(w.hab.drawers.holds.keys())
	return ids

static func _solid(w:Node,key:String)->bool:
	return key in w.net.items and not w.net.items[key].fluid and not w.ops.is_rare(key)

static func _present(w:Node,id:int)->bool:
	if id==w.freight.vehicle:return id!=0 and not w.freight.driving and w.freight.rover.parked
	return id in w.caches or (id in w.works.sites and (id in w.net.machines or id in w.hab.drawers.holds))

static func _title(w:Node,id:int)->String:
	if id in w.caches:return "Emergency rations" if w.caches[id].get("rescue_cache",false) else "Lost pack" if w.caches[id].get("rescue",false) else "Field case"
	if id in w.hab.drawers.holds:return w.works.site_name(id)+" drawer"
	return w.works.site_name(id)

static func stock_pin(w:Node,uid:int,item:String)->Dictionary:
	if uid in w.caches:
		var box:Dictionary=w.caches[uid]
		var mark:=Readouts.case_pin(box)
		# Use the same public case number as the atlas. The negative supply
		# ID is still needed to clear this pin when the case is collected.
		if box.get("rescue",false):mark.name+=" · "+item
		elif not box.get("rescue_cache",false):mark.name=item+" · "+Readouts.case_number(box)
		return mark
	return {"name":item+" · %03d"%uid,"pos":_position(w,uid),"site":uid}

static func _kind(w:Node,id:int)->String:
	if id in w.caches:return "case"
	if id==w.freight.vehicle:return "kestrel"
	return w.works.sites[id].kind

static func summary(w:Node,only:="",exclude:=0,fluids:=false)->Dictionary:
	var totals:={}
	for id in _locations(w):
		if id==exclude or not _present(w,id):continue
		var stack:Dictionary=w.ops.stock(id)
		if only!="" and not stack.has(only):continue
		if stack.is_empty():continue
		var distance:float=w.actor.position.distance_to(_position(w,id))
		for key in stack:
			if only!="" and key!=only:continue
			if stack[key]<=0 or not (_solid(w,key) or ((fluids or id in w.caches) and w.net.items[key].fluid)):continue
			var entry:Dictionary=totals.get_or_add(key,{"qty":0,"nearest":INF,"places":0,"id":0})
			entry.qty+=stack[key]
			entry.places+=1
			if distance<entry.nearest:
				entry.nearest=distance
				entry.id=id
	return totals

# Report work separately from stock. Another line may use these outputs
# first, and two buyers must never both get credit for the same order.
static func _producers(w:Node,wanted:Dictionary,exclude:int)->Dictionary:
	var result:={}
	for m:Dictionary in w.net.machines.values():
		if m.id==exclude or m.id not in w.works.sites or m.recipe=="":continue
		var seen:={}
		for i in (m.jobs.size() if m.limited else 1):
			var recipe:Dictionary=w.net.recipes[m.jobs[i].recipe if m.limited else m.recipe]
			for item in recipe.outputs:
				if item in seen or item not in wanted:continue
				seen[item]=true
				var running:bool=i==0 and m.running and m.powered and m.progress>0.
				var rank:=0 if running else 1 if i>0 else 2
				var status:String="Producing   ·   %d%%"%floori(100.*m.progress) if running else "Queued   ·   order %02d"%(i+1) if i else m.status
				var distance:float=w.actor.position.distance_to(m.pos)
				var rows:Array=result.get_or_add(item,[])
				rows.append({"id":m.id,"rank":rank,"distance":distance,"status":status,"units":recipe.outputs[item],"recipe":recipe.name})
	for matches:Array in result.values():
		matches.sort_custom(func(a,b):
			if a.rank!=b.rank:return a.rank<b.rank
			return a.distance<b.distance if a.distance!=b.distance else a.id<b.id)
	return result

static func _queue(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var order:int=b.context.get("order",0)
	var window:Dictionary=w.net.queue_window(id) if order else {}
	var due:Dictionary=window.get("due",{}) if order else w.net.queue_missing(id)
	b.heading("Order #%03d"%order if order else "Queue inputs","%s   %03d    /    Outstanding quantities"%[_title(w,id),id],[])
	if order and window.get("order",0)!=order:
		b.row("ready","Order changed","Review the current queue","Return to the machine for the next order.","Return")
		return
	if due.is_empty():
		b.row("ready","Order supplied" if order else "Queue supplied","No inputs outstanding","Previous orders, existing stock and parcels on their way cover the remaining work.","Return")
		return
	# The queue bill has already subtracted everything in this machine,
	# including useful outputs and inbound parcels. Count each once.
	var elsewhere:=summary(w,"",id,true)
	var making:=_producers(w,due,id)
	for key in due:
		var stock:Dictionary=elsewhere.get(key,{})
		var fluid:bool=w.net.items[key].fluid
		var stored:int=stock.get("qty",0)
		var carried:int=0 if fluid else w.pilot.cargo.get(key,0)
		var short:=maxi(0,due[key]-carried-stored)
		var raw:bool=key in w.net.book.RAW
		var note:="%d needed   ·   %d carried   ·   %d stored"%[due[key],carried,stored]
		var tag:="PIPE" if fluid else "IN PACK" if carried>=due[key] else "IN STOCK"
		if short:tag=("MINE" if raw else "MAKE")+" ×%d"%short
		var detail:="The queue already counts this buffer, incoming parcels and parts made by earlier orders."
		if stored:
			var nearest:int=stock.id
			detail+="\n\nNearest stock    /    %s %03d\n%d × %s   ·   %s away"%[_title(w,nearest),nearest,w.ops.stock(nearest)[key],w.item(key),b.distance_text(stock.nearest)]
			if _kind(w,nearest) not in ["case","depot","kestrel","tank"]:
				detail+="\nTaking machine inputs can interrupt another order."
		if short:detail+="\n\n%d still needed after collecting stock."%short
		if key in making:
			var job:Dictionary=making[key][0]
			if short:tag=["RUNNING","QUEUED","CHECK"][job.rank]
			detail+="\n%s %03d   /   %s"%[_title(w,job.id),job.id,job.status]
		if fluid:detail+="\n\nSupply by pipe. Mark a source to plan the route."
		elif carried:detail+="\n\nReturn to Store queued inputs to unload from your pack."
		var alternate:="Scan seam" if raw else "View methods"
		var trace:bool=stored>0 or key in making
		b.row(key,w.item(key),note,detail,"Locations" if trace else alternate,alternate if trace else "",tag,b.WARN if short else b.OKAY,
			{"required":due[key],"carried":carried,"stored":stored,"short":short})

static func _list(b)->void:
	var w:Node=b.w
	var totals:=summary(w)
	b.heading("Stock finder","Stored goods    /    %d materials"%totals.size(),[])
	var keys:=totals.keys()
	keys.sort_custom(func(a,c):return w.item(a)<w.item(c))
	for key in keys:
		var item:Dictionary=totals[key]
		var note:="%s away   /   %d location%s"%[b.distance_text(item.nearest),item.places,"s" if item.places!=1 else ""]
		var text:="In your pack    %d\nStored elsewhere    %d\n\nChoose a location to mark it on your visor. Machine stock changes as orders and shipments run."%[w.pilot.cargo.get(key,0),item.qty]
		if w.net.items[key].fluid:text+="\n\nOnly sealed cases are shown. Recover the contents into a nearby reservoir."
		b.row(key,w.item(key),note,text,"Locations","Plan parts","×%d"%item.qty,b.TEXT,
			{"nearest":item.id,"stored":item.qty,"places":item.places,"carried":w.pilot.cargo.get(key,0)})
	if totals.is_empty():b.row("empty","No stored materials","Your pack is separate","Stock a depot or machine, park a loaded rover or drop a case to find it here.","")

static func _sources(b)->void:
	var w:Node=b.w
	var key:String=b.context.item
	var fluid:bool=w.net.items[key].fluid
	var locations:=[]
	var count:=0
	for id in _locations(w):
		if id==b.context.get("exclude",0) or not _present(w,id):continue
		if fluid and not b.context.has("exclude") and id not in w.caches:continue
		var qty:int=w.ops.stock(id).get(key,0)
		if qty<=0 or not (fluid or _solid(w,key)):continue
		var distance:float=w.actor.position.distance_to(_position(w,id))
		locations.append({"id":id,"qty":qty,"distance":distance})
		count+=qty
	locations.sort_custom(func(a,c):return a.distance<c.distance if a.distance!=c.distance else a.id<c.id)
	b.heading(w.item(key),"Stock finder    /    %d stored    ·    %d in pack"%[count,w.pilot.cargo.get(key,0)],[])
	for source in locations:
		var id:int=source.id
		var sealed:bool=fluid and id in w.caches
		var local:bool=(not fluid or sealed) and w.ops.within_reach(id)
		var kind:=_kind(w,id)
		var title:=_title(w,id)
		var range_text:String=b.distance_text(source.distance)
		var serial:=Readouts.case_number(w.caches[id]) if id in w.caches else "%03d"%id
		var note:="%s    /    %s    ·    %s"%[range_text,serial,"Sealed case" if sealed else "Pipe connection" if fluid else "Within reach" if local else "Collect on site"]
		var text:="%s    ×%d\n%.1f kg    /    %s away\n\n"%[w.item(key),source.qty,w.net.items[key].kg*source.qty,range_text]
		if sealed:text+="Use Recover fluid while standing near the case and a compatible reservoir. Pipe it from the reservoir."
		elif fluid:text+="Use a pipe to supply this fluid. Check flow direction and pressure at the destination."
		elif kind in ["depot","kestrel"]:
			text+="Supplies construction within 22 m of the build anchor."
			if source.distance<=Supply.RADIUS:text+=" This stock is available to build here."
		elif kind=="case" and key=="ration":text+="Collect the ration into your pack. Eat it in a pressurised room to restore health."
		elif kind=="case":text+="Carry the goods back to a vehicle or depot, or collect them into your pack."
		elif kind=="bunk":text+="Personal storage. Collect supplies by hand from this berth."
		else:text+="Machine buffer    /    "+str(w.net.machines[id].status)+"\nRemoving inputs can interrupt production."
		text+="\n\n"+("Open this hold to choose a quantity." if local else "Mark this location and return in person. Marking does not reserve stock.")
		b.row(str(id),title,note,text,"Open cargo" if local else "Mark on visor","Mark on visor" if local else "","×%d"%source.qty,b.OKAY if local else b.TEXT,
			{"site":id,"kind":kind,"qty":source.qty,"pos":_position(w,id),"loose":count,"fluid":fluid})
	var suppliers:Array=[]
	if b.context.has("exclude"):
		suppliers=_producers(w,{key:1},b.context.exclude).get(key,[])
	for job:Dictionary in suppliers:
		var title:String=_title(w,job.id)+"   %03d"%job.id
		var note:String=job.status+"   /   "+b.distance_text(job.distance)
		var text:="%s\n%d × %s per cycle\n\n%s\n\nThis output may serve another order. It counts as stock only when ready to collect."%[job.recipe,job.units,w.item(key),job.status]
		b.row("making/"+str(job.id),title,note,text,"Mark on visor","",["RUNNING","QUEUED","CHECK"][job.rank],b.OKAY if job.rank==0 else b.WARN,
			{"site":job.id,"kind":_kind(w,job.id),"pos":_position(w,job.id),"job":job,"loose":count,"fluid":fluid})
	var held:int=w.pilot.cargo.get(key,0)
	if held>0 and not fluid:
		b.row("carried","Field pack","Already carried","These parts travel with you. Open the pack to review this stack.","Open pack","","×%d"%held,b.OKAY,
			{"carried":held,"loose":count})
	elif locations.is_empty() and suppliers.is_empty():
		var advice:="No loose units in storage. Goods in transit and active batches stay with their orders."
		if fluid:advice="No fluid available in a reservoir or machine. Use a separate pipe for each fluid."
		var raw:bool=key in w.net.book.RAW
		b.row("empty",w.item(key),"None in storage",advice,"Scan for seams" if raw else "View recipes","Stock finder")

static func _advice(w,info:Dictionary,key:String)->String:
	var focus:Dictionary=w.net.machines[info.focus]
	match info.why:
		"Depot full":
			var most:=""
			for item in focus.stock:
				if most=="" or focus.stock[item]>focus.stock[most]:most=item
			var note:="Move some stock out, then lower a frequent delivery under Intake limits."
			if most!="":note+=" Largest stack   ·   %d × %s."%[focus.stock[most],w.item(most)]
			return note
		"Intake limit":return "Raise the %d parcel limit for this material at the receiving depot."%focus.limits[key]
		"Line closed":return "Open the line from the station’s Network tab."
		"Breaker open","Source offline":return "Check the breaker and the power outlook at the marked station."
		"Insufficient head":return "Fit a booster or lower the highest point on the pipe."
		"Filter excludes input":return "Check the line’s cargo filter or add a dedicated line."
		"Different fluid in tank","Different fluid in pipe":return "Route the other fluid to a separate reservoir."
		"Buffer full":return "Clear the receiving buffer. Check the outgoing lines for a blockage."
		"On the way":return "%d in transit. Next parcel reaches the end of this span in about %.0f s."%[info.count,ceil(info.eta)]
		"In stock":return "%d available for dispatch. Other lines can draw from the same stock."%info.count
		"Producing":return "The marked machine is making this ingredient. Check its output once the cycle ends."
		"Waiting for cargo":return "The feeder has none to send. Load it or choose a recipe that makes this ingredient."
		"Held for production":return "A local order is using this part. Check the source queue before collecting it."
	return "Inspect production and storage at the marked source."

static func _trace(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	b.heading("Supply trace","%s   %03d    /    Current recipe"%[_title(w,id),id],[],false)
	var m:Dictionary=w.net.machines[id]
	var inputs:Dictionary=w.net.recipes[m.recipe].inputs
	var cycle:=Trace.cycle(w.net,m)
	var due:Dictionary=w.net.queue_missing(id) if m.limited else {}
	b.context.targets={}
	for key:String in inputs:
		# An inlet is a possible future route, not provenance. A cell
		# commonly makes its own subassemblies earlier in the same queue.
		var local:bool=key not in cycle.gap and key not in cycle.pending
		var info:Dictionary={"focus":0,"source":0,"path":[],"why":"","rank":99} if local else Trace.find(w.net,id,key)
		var note:="%d per cycle   ·   %d in buffer"%[inputs[key],m.stock.get(key,0)]
		if cycle.paid:note="%d in batch   ·   %d in buffer"%[m.batch.get(key,0),m.stock.get(key,0)]
		var noun:String="pipe" if w.net.items[key].fluid else "belt"
		if not local and not info.focus:
			b.row(key,w.item(key),note,"No incoming "+noun+" for this ingredient. Find stock nearby or plan a connection.","Locations","","NO LINE",b.WARN)
			continue
		var focus:int=id if local else info.focus
		var start:int=info.source if info.source else id
		var reason:String=info.why
		var advice:=""
		if local:
			if cycle.complete:
				reason="Complete"
				advice="This order has finished. No further inputs are due."
			elif cycle.paid:
				reason="In batch"
				advice="Already committed to the current run."
			else:
				reason="In buffer"
				advice="This run has its full supply."
				if not cycle.gap.is_empty():advice="Still needed for this run    /    "+w.goods(cycle.gap)
				elif not cycle.pending.is_empty():advice="On the way    /    "+w.goods(cycle.pending)
			if due.has(key):
				advice+="\nLater orders need %d more. Check Locations for stock and active jobs."%due[key]
			elif not m.limited:
				advice+="\nCheck Locations for supplies for the next run."
		else:
			advice=_advice(w,info,key)
			if key in cycle.gap and key in cycle.pending:
				advice+="\n%d more needed after delivery."%cycle.gap[key]
		var detail:="%s   ·   %s %03d\n"%[reason,_title(w,focus),focus]+advice
		var route:="%03d"%start
		var length:=0.
		for link_id:int in info.path:
			var link:Dictionary=w.net.links[link_id]
			length+=link.length
			route+=" → %03d"%link.b
		var action:="Locations"
		if info.focus:
			detail+="\n\n%s   /   %.1f m\n%s"%[noun.capitalize(),length,route]
			b.context.targets[key]=info.focus
			action="Mark on visor"
		var label:String=reason if local else reason.to_upper()
		if not local and key in cycle.gap and key in cycle.pending:label="Partial"
		b.row(key,w.item(key),note,detail,action,"Locations" if info.focus else "",label,b.OKAY if local or (info.rank<3 and label!="Partial") else b.WARN,
			{"focus":focus,"path":info.path,"start":start,"reason":reason,"length":length,"advice":advice})

static func populate(b)->void:
	if b.page=="locator":_list(b)
	elif b.page=="trace":_trace(b)
	elif b.page=="inputs":_queue(b)
	else:_sources(b)

static func invoke(b,id:String,aux:bool)->void:
	if b.page=="trace":
		var target:int=b.context.targets.get(id,0)
		if aux or not target:
			b.child("sources",{"item":id,"exclude":b.subject()})
		elif _present(b.w,target):
			b.w.pilot.pin=stock_pin(b.w,target,b.w.item(id))
			b.close()
		else:b.tip("Route changed")
		return
	if b.page=="inputs":
		if id=="ready":
			b.back()
		elif not aux and b.current().verb=="Locations":
			b.child("sources",{"item":id,"exclude":b.subject()})
		elif id in b.w.net.book.RAW:
			b.w.pilot.preferred=id
			b.w.wheel.seam=true
			b.close()
			b.w.scan()
		else:b.child("catalog",{"output":id})
		return
	if b.page=="locator":
		b.child("plan" if aux else "sources",{"item":id})
		return
	if id=="carried":
		var held:String=b.context.item
		if not b.w.pilot.cargo.has(held):
			b.tip("Stock has moved")
			return
		b.child("inventory")
		for i in b.rows.size():
			if b.rows[i].id=="stack/"+held:
				b.choose(i)
				b._reveal()
				break
		return
	if id=="empty":
		if not aux:
			var supply:String=b.context.item
			if supply in b.w.net.book.RAW:
				b.w.pilot.preferred=supply
				b.w.wheel.seam=true
				b.close()
				b.w.scan()
			else:b.child("catalog",{"output":supply})
		elif not b.history.is_empty() and b.history.back()[0]=="locator":b.back()
		else:b.child("locator")
		return
	var producer:=id.begins_with("making/")
	var uid:=int(id.get_slice("/",1)) if producer else int(id)
	var w:Node=b.w
	var key:String=b.context.item
	if not _present(w,uid) or (not producer and w.ops.stock(uid).get(key,0)<1):
		b.tip("Stock has moved")
		return
	if not producer and not aux and (not w.net.items[key].fluid or uid in w.caches) and w.ops.within_reach(uid):
		b.child("transfer",{"id":uid})
		for i in b.rows.size():
			if b.rows[i].id=="stack/"+key:
				b.choose(i)
				b._reveal()
				break
		return
	w.pilot.pin=stock_pin(w,uid,w.item(key))
	b.close()
