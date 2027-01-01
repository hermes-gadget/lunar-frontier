extends RefCounted
## A pad, one reusable shuttle and one timetable. Everything in `load`
## is physically on the shuttle. A ticket contains counts for the flight log
## only. An idle order never removes consignments or cryogens from storage.
const M:=preload("res://scripts/frontier/orbit/manifest.gd")
const H:=M.Holds
const UP:=26.
const DOWN:=22.
const INTERVAL:=180.
const WINDOW:=24.
const CABIN:=45.
const PHASES:=["stand","climb","approach","berth","fall","apron"]
const NAMES:=["Loading","Ascent","Docking","Turnaround","Descent","Unloading"]
const FUEL:=["oxygen_liquid","hydrogen_liquid"]
const EMPTY:="Waiting for cargo"
var o
var fleet:={}
var alerts:={}
var logbook:=[]
var serial:=1
var turns:=0
var deliveries:=0
var receipts:={}
var fractions:=0.
var _last_window:=-1
var _loading:={}
var _refresh:={}

static func new_order(id:int)->Dictionary:
	return {"pad":id,"installed":false,"mode":"off","priority":1,"dock":0,"stand":id,"cradle":0,
		"up":M.rules(true),"back":M.rules(false),"empty":false,"core":false,"request":"",
		"phase":"stand","spent":0.,"elapsed":0.,"turnaround":0.,"returned":0,"skipped":0,"last":-1,
		"load":M.fresh(),"ticket":{},"recall":false}

func order(id:int)->Dictionary:
	if id not in fleet:fleet[id]=new_order(id)
	return fleet[id]

func aloft()->bool:
	for r:Dictionary in fleet.values():
		if r.phase!="stand":return true
	return false

func active(id:int)->bool:
	return id in fleet and (fleet[id].phase!="stand" or fleet[id].mode!="off")

func clock_period()->float:
	return INTERVAL*.5 if o.w.expeditions.story.done(1,1) else INTERVAL

func window()->float:
	var phase:=fposmod(o.w.elapsed,clock_period())
	return 0. if phase<WINDOW else clock_period()-phase

func orbital_shift()->int:
	# Absolute slot ID is stable across activation of the second tracker.
	return floori(o.w.elapsed/(INTERVAL*.5))

func connections(r:Dictionary,kind:String)->Array:
	var w=o.w
	var found:=[]
	if not r.pad in w.port.manifests:return found
	for m:Dictionary in w.net.machines.values():
		if (m.kind!=kind and m.id!=r.pad) or (m.id==r.pad and kind!="cargo_bay"):continue
		if m.pos.distance_to(w.port.stations[r.pad].pos)>110.:continue
		found.append(m.id)
	found.sort()
	return found

func assigned(id:int,except:=0)->bool:
	for r:Dictionary in fleet.values():
		if r.pad==except:continue
		if (r.mode!="off" or r.phase!="stand") and id in [r.stand,r.cradle]:return true
	return false

func release_reason(id:int)->String:
	if fleet.has(id) and fleet[id].installed:return "Return Oriole to the bay before dismantling"
	if assigned(id):return "Stop the shuttle service and let it return"
	return ""

func forget(id:int)->void:
	fleet.erase(id)
	for r:Dictionary in fleet.values():
		if r.cradle==id:r.cradle=0
		if r.stand==id:r.stand=r.pad

func attach(r:Dictionary,mount:bool)->String:
	if r.phase!="stand" or r.mode!="off":return "Stop service before changing vehicles"
	if r.installed==mount:return "Already connected" if mount else "Empty stand"
	var net=o.w.net
	var source:Dictionary=net.machines[r.pad]
	if o.w.port.in_flight() or source.get("lashed",false) or assigned(r.pad,r.pad):return "Release the launch bay first"
	if mount:
		# Park Harrier in the integration hall. Its manifest stays with this pad.
		if net.withdraw(r.pad,M.SHIP,1)!=1:return "Stage one Oriole in the pad hold"
		o.w.port.manifests[r.pad].loading=false
		o.w.port.manifests[r.pad].automatic=false
	else:
		if net.manual_space(r.pad,M.SHIP)<1 or net.deposit(r.pad,M.SHIP,1)!=1:return "Clear a bay slot for Oriole"
	r.installed=mount
	o.w.port._pose(r.pad)
	o.redraw(r.pad)
	return ""

func queue(r:Dictionary,mode:String,core:=false,request:="")->String:
	if mode not in ["once","repeat","off"]:return "Unknown service"
	if mode=="off":
		if r.request and r.phase!="stand":return "Passenger in transit"
		r.mode="off"
		r.request=""
		if r.phase=="stand":
			r.core=false
			r.spent=0.
		elif r.phase=="berth" and not r.core:r.recall=true
		alerts.erase(r.pad)
		return ""
	if r.phase!="stand" or r.mode!="off":return "Service already dispatched"
	var w=o.w
	if not r.installed:return "Fit Oriole at the pad"
	if not r.pad in w.port.manifests or w.port.in_flight():return "Clear the pad first"
	if request=="up" and o.where!="moon" or request=="back" and o.where!="orbit":return "Wrong boarding stop"
	if not o.online() and not core:return "Deploy Cairn first"
	if core:
		if o.online() or mode!="once" or request:return "The orbital core already has a berth"
		for other:Dictionary in fleet.values():
			if other.core:return "Core launch already scheduled"
	if r.dock>=o.docks():return "Select a commissioned dock"
	if assigned(r.stand,r.pad) or r.cradle and assigned(r.cradle,r.pad):return "Another service has this bay"
	if r.stand not in connections(r,"cargo_bay"):return "Connect a 32-slot hold within 110 m"
	if r.cradle and r.cradle not in connections(r,"cradle"):return "Connect a freight cradle within 110 m"
	if r.cradle and not core:
		var issue:String=preload("res://scripts/frontier/transit/consignment.gd").issue(w.freight.transit,r.cradle)
		if issue:return issue
	if request!="" and o.boarding() or request not in ["","up","back"]:return "Another passage is booked"
	r.mode=mode
	r.request=request
	r.core=core
	r.recall=false
	r.spent=0.
	alerts.erase(r.pad)
	# Belts may continue to feed the hold. Dispatch never steals the
	# contents of another warehouse, a suit or a construction depot.
	return ""

func board_next(r:Dictionary,request:String)->String:
	if r.phase!="stand" or r.mode!="repeat" or r.core:return "Wait for the active service to return"
	if request=="":
		r.request=""
		return ""
	if request not in ["up","back"] or o.boarding():return "Another passage is booked"
	var trial:=r.duplicate()
	trial.request=request
	var reason:String=o.passage_hold(trial)
	if reason:return reason
	r.request=request
	return ""

func _fuel(r:Dictionary)->int:
	return M.CORE_FUEL if r.core else M.BASE_FUEL

func stocks(id:int)->Dictionary:
	var stock:={}
	for tank:Dictionary in o.w.port._sources(id):
		if tank.kind=="tank":M.add(stock,tank.stock)
	return stock

func _tanks(r:Dictionary,amounts:Dictionary)->Dictionary:
	var due:=amounts.duplicate()
	var splits:={}
	var tanks:Array=o.w.port._sources(r.pad)
	tanks.sort_custom(func(a,b):return a.id<b.id)
	for m:Dictionary in tanks:
		if m.kind!="tank" or m.get("lashed",false):continue
		for key in due.keys():
			var n:=mini(m.stock.get(key,0),due[key])
			if n==0:continue
			if not splits.has(m.id):splits[m.id]={}
			splits[m.id][key]=n
			due[key]-=n
			if due[key]==0:due.erase(key)
	if due:return {}
	return splits

func inbound(except:=0)->Dictionary:
	var due:={"stock":o.station.refunds(),"bulk":o.voyage.refunds(true) if o.get("voyage") else {}}
	for r:Dictionary in fleet.values():
		if r.pad==except or r.phase not in ["climb","approach"]:continue
		M.add(due.stock,M.solids(r.load))
		M.add(due.bulk,r.load.bulk)
	return due

# The physical inventory stays at the pad until departure. Block other
# automatic consumers only up to the promised maximum. Explicit manual
# changes remain possible and invalidate the launch quote in place.
func committed(id:int,key:String)->int:
	for r:Dictionary in fleet.values():
		if r.phase!="stand" or r.mode=="off":continue
		if r.cradle==id and not r.core:
			var cradle:Dictionary=o.w.net.machines.get(id,{})
			if cradle.get("dispatch",{}).get(key,0)>r.up.filter.get(key,0):return 0
			return 2400
		if r.stand!=id:continue
		if r.core:return 1 if key==M.CORE else 0
		var promised:int=r.up.filter.get(key,2400 if r.up.fill else 0)
		if r.up.fill and not r.up.filter.has(key):
			var hold:Dictionary=o.w.net.machines.get(id,{})
			var dropped:int=hold.get("dispatch",{}).get(key,0)
			if dropped:promised=maxi(0,hold.stock.get(key,0)-dropped)
		var box:Dictionary=o.w.net.machines.get(r.cradle,{})
		if box:promised=maxi(0,promised-int(box.stock.get(key,0)))
		return promised
	return 0

func claims()->Dictionary:
	var result:={}
	for r:Dictionary in fleet.values():
		if r.phase not in ["fall","apron"] or not r.load.loose:continue
		if not r.stand in result:result[r.stand]={}
		M.add(result[r.stand],r.load.loose)
	return result

func _occupied(r:Dictionary)->bool:
	for other:Dictionary in fleet.values():
		if other.pad==r.pad or r.dock!=other.dock:continue
		if other.phase in ["climb","approach","berth"]:return true
	return false

func cargo_capacity(r:Dictionary)->float:
	if r.request:return M.MAN+CABIN
	return 3.*M.MAN if o.station.life.booked(r) else 0.

func _fault(r:Dictionary)->String:
	var w=o.w
	var net=w.net
	if not r.installed:return "Fit Oriole at this pad"
	if r.pad not in w.port.manifests:return "Select another pad"
	if w.port.in_flight():return "Tanker using the range"
	var fault:String=w.port._block(r.pad)
	if fault:return fault
	if r.stand not in net.machines or not w.works.power(r.stand):return "Power the 32-slot hold"
	if net.machines[r.stand].get("lashed",false):return "Release the payload lock"
	if r.core and o.online():return "Cairn already deployed"
	if not r.core and not o.online():return "Launch a Cairn core from this pad"
	if r.dock>=o.docks() or _occupied(r):return "Dock occupied"
	var issue:String=o.station.dock_issue(r.dock)
	if issue:return issue
	if r.cradle and not r.core:
		var socket:Dictionary=net.machines.get(r.cradle,{})
		if not socket or not w.works.power(r.cradle):return "Power the freight cradle"
		if not socket.get("box_id",0) or socket.get("clamped",false) or socket.get("lashed",false):return "Waiting for the freight box"
		if net.incoming(socket.id) or net.freight_reserved(socket.id):return "Wait for the last box delivery"
		for key in socket.get("dispatch",{}):
			if mini(socket.dispatch[key],socket.stock.get(key,0))>int(r.up.filter.get(key,0)):
				return "Unload %s at Cradle %03d or list it outbound"%[w.item(key),r.cradle]
	return ""

func _charge(r:Dictionary,weight:float)->int:
	if r.core:return M.CORE_FUEL
	# Loaded ascent plus reserve for descending at the certified gross mass.
	return M.BASE_FUEL+ceili(8.*weight/M.LIMIT)

func quote(r:Dictionary)->Dictionary:
	var net=o.w.net
	var q:={"load":M.fresh(),"fuel":_fuel(r),"issue":_fault(r),"tanks":{},"ready":false}
	if q.issue:return q
	var hold:Dictionary=net.machines[r.stand]
	var stock:Dictionary=hold.stock
	# Keep returned parts available to local belts and the player. The
	# spare-space policy must never take a delivery back on the next
	# passenger service. A deliberate outbound limit opts it back in.
	if not r.core and r.up.fill and hold.get("dispatch",{}):
		stock=stock.duplicate()
		for key in hold.dispatch:
			if key in r.up.filter or not key in stock:continue
			stock[key]-=int(hold.dispatch[key])
			if stock[key]<=0:stock.erase(key)
	var liquids:=stocks(r.pad)
	var due:=inbound(r.pad)
	var room:Dictionary=o.dry().duplicate()
	M.add(room,due.stock)
	var capacity:int=o.bulk_capacity()-M.sum(o.bulk)-M.sum(due.bulk)
	var carry:=cargo_capacity(r)
	if r.core:
		if not stock.get(M.CORE,0):
			q.issue="Stage a Cairn core in Hold %03d"%r.stand
			return q
		q.load.loose[M.CORE]=1
	else:
		var box:Dictionary=net.machines.get(r.cradle,{})
		var manifest:=M.from_box(box)
		if box:
			var test:=room.duplicate()
			M.add(test,manifest.boxed)
			if not H.fits(net.items,test,o.cells(),o.limit()):
				q.issue="Clear orbital space for the whole box"
				return q
		var supply:=liquids.duplicate()
		# Propulsion and tank freight are independent draws from the
		# same reservoirs. Safeguard the maximum fuel draw before quoting.
		if r.up.fluid in FUEL and supply.has(r.up.fluid):
			supply[r.up.fluid]=maxi(0,supply[r.up.fluid]-16)
		q.load=M.plan(net.items,r.up,stock,supply,manifest,room,o.cells(),o.limit(),capacity,carry)
		q.fuel=_charge(r,M.kg(net.items,q.load)+carry)
		var units:=M.count(q.load)
		if r.request=="":
			# A confirmed watch is a paid payload. Carry the residents even
			# when the freight hold is empty. Keep both route limits.
			if not units and not r.empty and carry==0.:
				q.issue=EMPTY
				if stock and (r.up.fill or stock.keys().any(func(k):return k in r.up.filter)):
					q.issue="Orbital store full" if H.used(net.items,room)>=o.cells() or H.mass(net.items,room)>o.limit()-1. else "No eligible stacks fit"
				if r.up.fluid and not capacity:q.issue="Orbital tanks full"
				return q
			if units<r.up.minimum:
				q.issue="Below minimum   ·   %d / %d"%[units,r.up.minimum]
				return q
			if r.spent<r.up.wait and not M.full(net.items,q.load,r.up,carry):
				q.issue="Loading   ·   up to %d s"%ceili(r.up.wait-r.spent)
				return q
	if not M.load_ok(net.items,q.load,carry):
		q.issue="Over the shuttle limit"
		return q
	var due_liquid:Dictionary=q.load.bulk.duplicate()
	for key in FUEL:due_liquid[key]=due_liquid.get(key,0)+q.fuel
	q.tanks=_tanks(r,due_liquid)
	if not q.tanks:
		for key in due_liquid:
			var need:int=due_liquid[key]-liquids.get(key,0)
			if need>0:
				q.issue="%d more %s in powered tanks"%[need,o.w.item(key)]
				return q
		q.issue="Check reservoir locks"
		return q
	if r.request:
		q.issue=o.passage_hold(r)
		if q.issue:return q
	q.ready=true
	return q

func _withdraw(splits:Dictionary)->void:
	for id:int in splits:
		for key:String in splits[id]:
			var n:int=splits[id][key]
			var moved:int=o.w.net.withdraw(id,key,n)
			assert(n==moved)

func depart(r:Dictionary)->String:
	if r.phase!="stand" or r.mode=="off":return "Activate this service first"
	if window()>0.:return "Window in %d s"%ceili(window())
	if _last_window==orbital_shift():return "Launch corridor in use"
	var q:=quote(r)
	if not q.ready:return q.issue
	var net=o.w.net
	# Requote, then transfer without yielding. Physical source stock
	# changes only here. Partial loads never count towards a later order.
	_withdraw(q.tanks)
	var hold:Dictionary=net.machines[r.stand]
	var delivered:Dictionary=hold.get("dispatch",{}).duplicate()
	_withdraw({r.stand:q.load.loose})
	if r.up.fill and not r.core:
		for key in q.load.loose:
			if key in delivered and not key in r.up.filter:hold.dispatch[key]=delivered[key]
	if q.load.box:
		var socket:Dictionary=net.machines[r.cradle]
		var box:=M.Bill.load_from(socket,socket.stock.duplicate(),false)
		assert(box.box==q.load.box)
		socket.lashed=true
	r.load=q.load
	r.ticket={"id":serial,"pad":r.pad,"dock":r.dock,"start":o.w.elapsed,"fuel":q.fuel,
		"up":M.solids(r.load),"bulk":r.load.bulk.duplicate(),"box":r.load.box,"core":r.core,
		"returned":{},"pumped":{},"passenger":r.request,"recall":false,"regular":r.mode=="repeat","watch":o.station.life.booked(r)}
	serial+=1
	r.spent=0.
	r.phase="climb"
	r.elapsed=0.
	_last_window=orbital_shift()
	alerts.erase(r.pad)
	o.redraw(r.pad)
	o.report(r,"Cairn ascending" if r.core else "Oriole ascending","%d parcels   /   Dock %02d"%[M.count(r.load),r.dock+1])
	if r.request=="up":o.ride(r.pad,true)
	return ""

func _admit(r:Dictionary)->String:
	if r.phase!="approach":return "Approach the receiving dock first"
	if r.core:
		if not o.online():o.commission(r.pad)
		else:return "Core already deployed"
	else:
		# Hand the passenger over on physical contact, even when the
		# receiving racks have since filled. Only freight waits for room.
		if r.request=="up":
			o.arrive(r.pad,true)
			r.request=""
		var incoming:=M.solids(r.load)
		var after:Dictionary=o.dry().duplicate()
		M.add(after,incoming)
		M.add(after,o.station.refunds())
		var fits:bool=o.rack_fits(after) if o.has_method("rack_fits") else H.fits(o.w.net.items,after,o.cells(),o.limit())
		if not fits:return "Orbital racks full   ·   make space or recall"
		var committed_bulk:=M.sum(o.voyage.refunds(true)) if o.get("voyage") else 0
		if M.sum(o.bulk)+M.sum(r.load.bulk)+committed_bulk>o.bulk_capacity():return "Orbital tanks full"
		# An invitation stays escrowed if the manifest cannot cross the
		# receiving hatch. Recall and retry must never strand a group.
		if r.ticket.get("watch",0):o.station.life.arrive(r.ticket.watch)
		M.add(o.dry(),incoming)
		M.add(o.bulk,r.load.bulk)
		M.add(receipts,incoming)
		if incoming and o.w.get("legacy"):o.w.legacy.delivered(incoming)
		M.add(receipts,r.load.bulk)
		if M.count(r.load):
			deliveries+=1
			if incoming:o.w.channel.offer("tess_load")
	var uid:int=r.load.box
	r.load=M.fresh()
	r.load.box=uid
	r.phase="berth"
	r.elapsed=0.
	r.turnaround=o.docking_time()
	if r.core:o.report(r,"Cairn online","Dock 01 ready   ·   Watch Cairn unfold in Spaceway")
	else:o.report(r,"Dock %02d   /   transfer complete"%(r.dock+1),o.w.goods(r.ticket.up) if r.ticket.up else "Checking the return order")
	return ""

func _back(r:Dictionary)->String:
	if r.phase!="berth" and not (r.phase=="approach" and r.recall):return "No departure clearance"
	var net=o.w.net
	var hold:Dictionary=net.machines[r.stand]
	var target:Dictionary=hold.stock.duplicate()
	M.add(target,net.incoming(r.stand))
	M.add(target,net.freight_reserved(r.stand))
	var board:bool=r.request=="back"
	if board:
		var reason:String=o.passage_hold(r)
		if reason:
			# The passenger went exploring or picked up more bags since
			# booking. Do not take them without warning or trap the ship.
			r.request=""
			board=false
			o.report(r,"Missed boarding",reason+"   ·   Call the next flight")
	var load:Dictionary=r.load
	if not r.core and not r.recall:
		var capacity:=_tank_space(r.pad,r.back.fluid) if r.back.fluid else 0
		var available:Dictionary=o.free_dry() if o.has_method("free_dry") else o.dry()
		if r.back.fill and r.ticket.up:
			available=available.duplicate()
			for k in r.ticket.up:
				if k in r.back.filter or not k in available:continue
				available[k]-=int(r.ticket.up[k])
				if available[k]<=0:available.erase(k)
		load=M.plan(net.items,r.back,available,o.bulk,r.load,target,32,M.LIMIT,capacity,M.MAN+CABIN if board else 0.,true)
		if not board and r.mode!="off":
			if M.count(load)<r.back.minimum:return "Awaiting return minimum   /   %d of %d"%[M.count(load),r.back.minimum]
			if r.elapsed<r.turnaround+r.back.wait and not M.full(net.items,load,r.back):
				return "At dock   /   loading for %d s"%ceili(r.turnaround+r.back.wait-r.elapsed)
		var lifted:=M.solids(load)
		var dry_ok:=M.take(o.dry(),lifted)
		var wet_ok:=M.take(o.bulk,load.bulk)
		assert(dry_ok and wet_ok)
	r.load=load
	if board:r.ticket.passenger="back"
	r.ticket.returned=M.solids(load)
	r.ticket.pumped=load.bulk.duplicate()
	r.phase="fall"
	r.elapsed=0.
	if board:o.ride(r.pad,false)
	return ""

func _tank_split(id:int,key:String,maximum:int)->Dictionary:
	var splits:={}
	var net=o.w.net
	var options:Array=o.w.port._sources(id)
	options.sort_custom(func(a,b):return a.id<b.id)
	for m:Dictionary in options:
		if maximum<=0:break
		if m.kind!="tank" or m.get("lashed",false):continue
		var pending:Dictionary=net.incoming(m.id)
		if pending and (pending.size()!=1 or not pending.has(key)):continue
		var n:=mini(maximum,net.available_space(m.id,key)-M.sum(pending))
		if n>0:
			splits[m.id]=n
			maximum-=n
	return splits

func _tank_space(id:int,key:String)->int:
	return M.sum(_tank_split(id,key,M.CELL_UNITS))

func _unload(r:Dictionary)->String:
	if r.phase!="apron":return "Waiting for touchdown"
	var net=o.w.net
	var hold:Dictionary=net.machines[r.stand]
	if not o.w.works.power(r.pad):
		if o.w.port.has_method("_utility"):
			var reason:String=o.w.port._utility(r.pad)
			if reason:return reason
		return "Restore power to pad %03d"%r.pad
	if not o.w.works.power(r.stand):return "Restore power to hold %03d"%r.stand
	if hold.get("lashed",false):return "Release the bay latches"
	var next:Dictionary=hold.stock.duplicate()
	M.add(next,net.incoming(r.stand))
	# Freight bookings include this shuttle's own downward bill. The
	# actual delivery ignores later filter changes but never capacity.
	var booked:Dictionary=net.freight_reserved(r.stand).duplicate()
	if not M.take(booked,r.load.loose):booked={}
	M.add(next,booked)
	M.add(next,r.load.loose)
	if not H.valid_stock(net.items,"cargo_bay",next):return "Clear the return hold"
	var box:Dictionary=net.machines.get(r.cradle,{})
	if r.load.box:
		if not box or box.box_id or not o.w.works.power(r.cradle):return "Restore the box cradle"
	var split:={}
	var fluid:=""
	if r.load.bulk:
		fluid=r.load.bulk.keys()[0]
		split=_tank_split(r.pad,fluid,r.load.bulk[fluid])
		if M.sum(split)!=r.load.bulk[fluid]:return "Connect a free tank for "+o.w.item(fluid)
	for id:int in split:
		var pumped:int=net.deposit(id,fluid,split[id])
		assert(pumped==split[id])
	M.add(hold.stock,r.load.loose)
	if not r.ticket.recall:M.add(hold.dispatch,r.load.loose)
	if r.load.box:
		box.box_id=r.load.box
		box.stock=r.load.boxed.duplicate()
		box.dispatch={} if r.ticket.recall else box.stock.duplicate()
		box.erase("lashed")
	r.ticket.finish=o.w.elapsed
	logbook.push_front(r.ticket)
	if logbook.size()>96:logbook.pop_back()
	var receipt:="%d loose at Hold %03d"%[M.sum(r.load.loose),r.stand]
	if r.load.box:receipt+="   /   Box %03d at Cradle %03d"%[r.load.box,r.cradle]
	if r.load.bulk:receipt+="   /   %d fluid"%M.sum(r.load.bulk)
	o.report(r,"Oriole %03d returned"%r.ticket.id,receipt)
	if not r.ticket.recall:
		r.returned+=1
		turns+=1
		if r.ticket.box:o.w.channel.offer("tess_cargo")
		if r.ticket.get("regular",r.mode=="repeat") and (r.ticket.up or r.ticket.bulk):o.runs+=1
	r.ticket={}
	r.load=M.fresh()
	r.elapsed=0.
	r.turnaround=0.
	r.phase="stand"
	r.core=false
	r.request=""
	r.recall=false
	r.spent=0.
	if r.mode!="repeat":r.mode="off"
	o.redraw(r.pad)
	return ""

func recall(r:Dictionary)->String:
	if r.phase=="stand":return queue(r,"off")
	if r.phase not in ["climb","approach","berth"]:return "Already returning"
	if r.request or r.core:return "Passenger and core launches must complete"
	r.recall=true
	r.mode="off"
	return ""

func _continue(r:Dictionary,dt:float)->String:
	r.elapsed+=dt
	match r.phase:
		"climb":
			if r.elapsed>=UP:
				r.phase="approach"
				r.elapsed=0.
				return _continue(r,0.)
		"approach":
			if r.recall:
				r.ticket.recall=true
				return _back(r)
			return _admit(r)
		"berth":
			if r.elapsed>=r.turnaround:return _back(r)
		"fall":
			if r.elapsed>=DOWN:
				r.phase="apron"
				r.elapsed=0.
				if r.request=="back":
					o.arrive(r.pad,false)
					r.request=""
				return _unload(r)
		"apron":return _unload(r)
	return ""

func tick(dt:float)->void:
	if not fleet:return
	# Run time-critical transitions per slice. Poll network availability
	# at one-second intervals even on faster displays.
	fractions+=dt
	var poll:=fractions>=1.
	if poll:fractions=fposmod(fractions,1.)
	var queue_ids:=[]
	for id:int in fleet:
		var r:Dictionary=fleet[id]
		if r.phase=="stand":
			if r.mode=="off":continue
			r.spent=minf(r.spent+dt,86400.)
			if poll:queue_ids.append(id)
			continue
		if not poll and (r.phase in ["apron","approach"] or r.phase=="berth" and r.elapsed>=r.turnaround):
			r.elapsed+=dt
			continue
		var result:=_continue(r,dt)
		if result:alerts[id]=result
		else:alerts.erase(id)
	if not queue_ids:return
	queue_ids.sort_custom(func(a,b):
		var one:Dictionary=fleet[a]
		var two:Dictionary=fleet[b]
		if one.request and not two.request:return true
		if two.request and not one.request:return false
		if one.priority!=two.priority:return one.priority>two.priority
		if one.spent!=two.spent:return one.spent>two.spent
		return a<b)
	for id:int in queue_ids:
		var r:Dictionary=fleet[id]
		var issue:=""
		if window()>0.:
			issue=quote(r).issue
			if not issue:issue="Window in %d s"%ceili(window())
		else:
			issue=depart(r)
			var serial_id:=orbital_shift()
			if serial_id!=r.last:
				r.last=serial_id
				if issue:r.skipped+=1
		if issue:alerts[id]=issue
		else:alerts.erase(id)
