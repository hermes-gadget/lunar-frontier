extends RefCounted
## A mixed line books one actual hold at each end. Rebuild the bookings
## from the rolling stock, including after reload and mid-route recall.
const Bill:=preload("res://scripts/frontier/industry/waybill.gd")
const Holds:=Bill.Holds
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const Policy:=preload("res://scripts/frontier/transit/policy.gd")
const SLOTS:=32

static func candidates(d,stop:int)->Array:
	var result:=[]
	for p in d.w.works.sites.values():
		if (p.kind in Bill.STORES or p.kind=="pad") and p.id in d.w.net.machines and p.pos.distance_squared_to(d.stops[stop].pos)<=484.:result.append(p.id)
	return result

static func issue(d,site:int,except:=0)->String:
	for line:Dictionary in d.lines.values():
		if line.id!=except and line.has("mixed") and site in [line.mixed.a,line.mixed.b]:
			return "Detach this hold in line %03d · Schedule"%line.id
	return ""

static func configure(d,line:Dictionary,a:int,b:int,outgoing:Dictionary={},returns:Dictionary={})->String:
	if line.kind!="station":return "Select a rail service"
	for v in d.vehicles(line.id):
		if v.has("manifest") or v.load or v.mode!="home" or v.timer>0.:return "Recall and unload all trains first"
	if not a and not b:
		if line.get("mixed",{}).get("box",false):
			for site in [line.mixed.a,line.mixed.b]:d.w.net.machines[site].erase("clamped")
		line.erase("mixed")
		return ""
	if d.w.get("orbit"):
		for site in [a,b]:
			if d.w.net.machines.get(site,{}).get("kind","")=="cradle" and d.w.orbit.routes.assigned(site):
				return "Let the spacecraft return the freight box and stop service first"
	if a==b or a not in candidates(d,line.a) or b not in candidates(d,line.b):return "Select distinct holds within 22 m of their platforms"
	var net=d.w.net
	if not Bill.valid_filter(net.items,outgoing) or not Bill.valid_filter(net.items,returns):return "Check the material and quantity"
	for k in returns:
		if k in outgoing:return "Choose a different return product to avoid a circular shipment"
	var box:bool=net.machines[a].kind=="cradle"
	if box!=(net.machines[b].kind=="cradle"):return "A detachable box needs a cradle at both ends"
	if box:
		if returns or outgoing:return "A cradle sends the complete container"
		if d.vehicles(line.id).size()!=1:return "Container shuttles need a single train"
		for site:int in [a,b]:
			var reason:=issue(d,site,line.id)
			if reason!="":return reason
			if not Holds.has_box(net.machines[site]):return "Wait for the box at %03d"%site
	for field in ["return_item","return_wait","return_minimum","to_store","home_store"]:line.erase(field)
	if line.get("mixed",{}).get("box",false):
		for site in [line.mixed.a,line.mixed.b]:net.machines[site].erase("clamped")
	line.mixed_history=true
	line.mixed={"a":a,"b":b,"outgoing":outgoing.duplicate(),"returns":returns.duplicate(),"box":box}
	return ""

static func receiver(line:Dictionary,v:Dictionary)->int:
	if v.manifest.back or v.recall or (not line.enabled and v.mode=="home"):return line.mixed.a
	return line.mixed.b

static func book(d,line:Dictionary,v:Dictionary,due:Dictionary)->void:
	if v.manifest.box:return
	var site:=receiver(line,v)
	var reserved:Dictionary=due.get_or_add(site,{})
	d.w.net.merge(reserved,v.manifest.stock)

static func _receipt(d,line:Dictionary,received:Dictionary,back:bool,complete:bool)->void:
	for k in received:
		var n:int=received[k]
		if back:
			var returned:Dictionary=line.get_or_add("returned",{})
			returned[k]=returned.get(k,0)+n
		else:line.delivered+=n
		line.last=d.time
		line.recent.append([d.time,n,k,back])
		d.delivered[k]=d.delivered.get(k,0)+n
		d.tonnes+=d.w.net.items[k].kg*n*.001
		line.units+=n
	if not complete:return
	d.trips+=1
	d.by_mode.station=d.by_mode.get("station",0)+1
	if back:line.return_runs=line.get("return_runs",0)+1
	else:line.arrivals+=1

static func _receive(d,line:Dictionary,v:Dictionary,home:bool)->void:
	var net=d.w.net
	var id:int=line.mixed.a if home else line.mixed.b
	var target:Dictionary=net.machines[id]
	var cargo:Dictionary=v.manifest
	if not d.w.works.power(id):
		v.status="Power receiving hold %03d"%id
		return
	var due:Dictionary=net.incoming(id)
	var received:Dictionary
	var swap:={}
	if cargo.box:
		if due:
			v.status="Clear conveyor to cradle %03d"%id
			return
		if home and target.box_id:
			v.status="Return cradle occupied"
			return
		received=cargo.stock
		target.erase("clamped")
		swap=Bill.place_box(target,cargo)
		if home:net.machines[line.mixed.b].erase("clamped")
		v.load=0
	else:
		received=Bill.release(net.items,cargo,target,due)
		v.load=net.total(cargo.stock)
	if received and (cargo.back or not home):_receipt(d,line,received,cargo.back,v.load==0)
	if v.load:
		v.status="Free space at hold %03d · %d aboard"%[id,v.load]
		return
	v.erase("manifest")
	if swap:
		v.manifest=swap
		v.load=net.total(swap.stock)
	v.timer=3.
	v.status="Changing boxes" if cargo.box else "Unloading"

static func dock(d,line:Dictionary,v:Dictionary,home:bool,rider:bool)->void:
	var net=d.w.net
	var service:Dictionary=line.mixed
	if v.has("manifest"):
		var back:bool=v.manifest.back
		if (home and (back or v.recall or not line.enabled)) or (not home and not back and not v.recall):
			_receive(d,line,v,home)
		else:d._departure(line,v,not home)
		return
	if home and (v.recall or not line.enabled):
		v.recall=false
		if service.box:
			for site in [service.a,service.b]:net.machines[site].erase("clamped")
		v.erase("wait_ticks")
		v.status="At rest"
		return
	if home and d.time<line.next and not rider:
		v.status="Timetable · %ds"%ceili(line.next-d.time)
		return
	if not home and (v.recall or not line.enabled or service.returns.is_empty()):
		d._departure(line,v,true)
		return
	var id:int=service.a if home else service.b
	var dest:int=service.b if home else service.a
	var origin:Dictionary=net.machines[id]
	var target:Dictionary=net.machines[dest]
	var district:String=d.w.districts.hold(line.a if home else line.b) if d.w.get("districts") else ""
	if origin.get("lashed",false) or target.get("lashed",false) or not d.w.works.power(id) or not d.w.works.power(dest) or district!="":
		if not home:d._departure(line,v,true)
		else:v.status=district if district!="" else "Power holds %03d and %03d"%[id,dest]
		return
	var stock:Dictionary
	var minimum:int
	if service.box:
		if not origin.box_id or not target.box_id:
			v.status="Waiting for container"
			return
		if target.stock:
			origin.erase("clamped")
			v.status="Unload return box at cradle %03d"%dest
			return
		stock=origin.stock.duplicate()
		minimum=Policy.required(line,Holds.SLOTS.cradle)
	else:
		var limits:Dictionary=service.outgoing if home else service.returns
		var due:Dictionary=net.incoming(dest)
		net.merge(due,net.freight_reserved(dest))
		var available:Dictionary=origin.duplicate()
		available.stock={}
		for item in origin.stock:
			var amount:int=net.dispatchable(id,item)
			if amount:available.stock[item]=amount
		stock=Bill.cargo(net.items,available,target,limits,service.returns if home else {},due,
			SLOTS,Profile.LIMIT_KG.station,Profile.CAPACITY.station)
		minimum=Policy.required(line,Profile.CAPACITY.station)
	var amount:int=Holds.used(net.items,stock) if service.box else net.total(stock)
	if home and amount<minimum:
		# A player or outgoing belt can empty the source during the
		# final belt drain. Reopen the feeder so the order can recover.
		if service.box:origin.erase("clamped")
		if amount and Policy.wait_limit(line,false)>0:
			if Policy.wait_for(line,v,false,amount,rider):return
		elif rider or v.get("call",line.a)==line.b:
			d._departure(line,v,false)
			return
		else:
			v.status="Load %d/%d · check %03d stock and %03d space"%[amount,minimum,id,dest]
			return
	if stock.is_empty():
		d._departure(line,v,true)
		return
	if service.box:
		if net.incoming(id) or net.incoming(dest):
			origin.clamped=true
			target.clamped=true
			v.status="Securing belts · let the last parcels arrive"
			return
		origin.erase("clamped")
		target.clamped=true
	v.manifest=Bill.load_from(origin,stock,not home)
	v.load=net.total(stock)
	v.timer=2.+.05*Holds.used(net.items,stock)
	v.status="Securing %d stacks"%Holds.used(net.items,stock)
