extends RefCounted
## Read the same loose stacks as the transfer panel. The result is a
## snapshot for navigation. It grants no access to the cargo it describes.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func _position(w:Node,id:int)->Vector3:
	if id in w.caches:return w.caches[id].pos
	if id==w.freight.vehicle:return w.freight.rover.position
	return w.works.sites[id].pos

static func _locations(w:Node)->Array:
	var ids:=w.net.machines.keys() as Array
	var vehicle:int=w.freight.vehicle
	if vehicle and not w.freight.driving and w.freight.rover.parked and vehicle not in ids:ids.append(vehicle)
	ids.append_array(w.caches.keys())
	return ids

static func _solid(w:Node,key:String)->bool:
	return key in w.net.items and not w.net.items[key].fluid and not w.ops.is_rare(key)

static func _present(w:Node,id:int)->bool:
	if id==w.freight.vehicle:return id!=0 and not w.freight.driving and w.freight.rover.parked
	return id in w.caches or (id in w.works.sites and id in w.net.machines)

static func _title(w:Node,id:int)->String:
	if id in w.caches:return "Recovery case" if w.caches[id].get("rescue",false) else "Field case"
	return w.works.site_name(id)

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
			if stack[key]<=0 or not (_solid(w,key) or (fluids and w.net.items[key].fluid)):continue
			var entry:Dictionary=totals.get_or_add(key,{"qty":0,"nearest":INF,"places":0,"id":0})
			entry.qty+=stack[key]
			entry.places+=1
			if distance<entry.nearest:
				entry.nearest=distance
				entry.id=id
	return totals

static func _queue(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var due:Dictionary=w.net.queue_missing(id)
	b.heading("Queue inputs","%s   %03d    /    Outstanding quantities"%[_title(w,id),id],[])
	if due.is_empty():
		b.row("ready","Queue supplied","No inputs outstanding","Previous orders, existing stock and parcels on their way cover the remaining work.","Return")
		return
	# The queue bill has already subtracted everything in this machine,
	# including useful outputs and inbound parcels. Count each once.
	var elsewhere:=summary(w,"",id,true)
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
		if short:detail+="\n\n%d still missing across the region."%short
		if fluid:detail+="\n\nSupply by pipe. Mark a source to plan the route."
		elif carried:detail+="\n\nReturn to Store queued inputs to unload from your pack."
		var alternate:="Scan seam" if raw else "View methods"
		b.row(key,w.item(key),note,detail,"Locations" if stored else alternate,alternate if stored else "",tag,b.WARN if short else b.OKAY)

static func _list(b)->void:
	var w:Node=b.w
	var totals:=summary(w)
	b.heading("Stock finder","Stored goods    /    %d materials"%totals.size(),[])
	var keys:=totals.keys()
	keys.sort_custom(func(a,c):return w.item(a)<w.item(c))
	for key in keys:
		var item:Dictionary=totals[key]
		var note:="%s away   /   %d location%s"%[b.distance_text(item.nearest),item.places,"s" if item.places!=1 else ""]
		var text:="In your pack    %d\nStored elsewhere    %d\n\nChoose a location to mark it on your visor. Machine stock changes as orders and shipments run.\n\nOnly loose, solid cargo is shown."%[w.pilot.cargo.get(key,0),item.qty]
		b.row(key,w.item(key),note,text,"Locations","Plan parts","×%d"%item.qty)
	if totals.is_empty():b.row("empty","No stored materials","Your pack is separate","Stock a depot or machine, park a loaded rover or drop a case to find it here.","")

static func _sources(b)->void:
	var w:Node=b.w
	var key:String=b.context.item
	var fluid:bool=b.context.has("exclude") and w.net.items[key].fluid
	var locations:=[]
	var count:=0
	for id in _locations(w):
		if id==b.context.get("exclude",0) or not _present(w,id):continue
		var qty:int=w.ops.stock(id).get(key,0)
		if qty<=0 or not (fluid or _solid(w,key)):continue
		var distance:float=w.actor.position.distance_to(_position(w,id))
		locations.append({"id":id,"qty":qty,"distance":distance})
		count+=qty
	locations.sort_custom(func(a,c):return a.distance<c.distance if a.distance!=c.distance else a.id<c.id)
	b.heading(w.item(key),"Stock finder    /    %d stored    ·    %d in pack"%[count,w.pilot.cargo.get(key,0)],[])
	for source in locations:
		var id:int=source.id
		var local:bool=not fluid and w.ops.within_reach(id)
		var kind:=_kind(w,id)
		var title:=_title(w,id)
		var range_text:String=b.distance_text(source.distance)
		var note:="%s    /    %03d    ·    %s"%[range_text,id,"Pipe connection" if fluid else "Within reach" if local else "Collect on site"]
		var text:="%s    ×%d\n%.1f kg    /    %s away\n\n"%[w.item(key),source.qty,w.net.items[key].kg*source.qty,range_text]
		if fluid:text+="Use a pipe to supply this fluid. Check flow direction and pressure at the destination."
		elif kind in ["depot","kestrel"]:
			text+="Supplies construction within 22 m of the build anchor."
			if source.distance<=Supply.RADIUS:text+=" This stock is available to build here."
		elif kind=="case":text+="Carry the goods back to a vehicle or depot, or collect them into your pack."
		else:text+="Machine buffer    /    "+str(w.net.machines[id].status)+"\nRemoving inputs can interrupt production."
		text+="\n\n"+("Open this hold to choose a quantity." if local else "Mark this location and return in person. Marking does not reserve stock.")
		b.row(str(id),title,note,text,"Open cargo" if local else "Mark on visor","Mark on visor" if local else "","×%d"%source.qty,b.OKAY if local else b.TEXT)
	if locations.is_empty():
		b.row("empty","No stored "+w.item(key),"Check other materials","No loose units in a depot, parked vehicle, case or machine. Goods in transit and production batches stay with the order.","Stock finder")

static func populate(b)->void:
	if b.page=="locator":_list(b)
	elif b.page=="inputs":_queue(b)
	else:_sources(b)

static func invoke(b,id:String,aux:bool)->void:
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
	if id=="empty":
		if not b.history.is_empty() and b.history.back()[0]=="locator":b.back()
		else:b.child("locator")
		return
	var uid:=int(id)
	var w:Node=b.w
	var key:String=b.context.item
	if not _present(w,uid) or w.ops.stock(uid).get(key,0)<1:
		b.tip("Stock has moved")
		return
	if not aux and not w.net.items[key].fluid and w.ops.within_reach(uid):
		b.child("transfer",{"id":uid})
		for i in b.rows.size():
			if b.rows[i].id=="stack/"+key:
				b.choose(i)
				b._reveal()
				break
		return
	var mark:={"name":w.item(key)+" · %03d"%uid,"pos":_position(w,uid)}
	mark["id" if uid in w.caches else "site"]=uid
	w.pilot.pin=mark
	b.close()
