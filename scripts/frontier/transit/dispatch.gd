extends Node3D
## Freight conserves the actual manifests in transit. Movement and interlocks
## run on a fixed clock independently of the camera and driver.
const Calls:=preload("res://scripts/frontier/transit/calls.gd")
const Mixed=preload("res://scripts/frontier/transit/consignment.gd")
const Profile=preload("res://scripts/frontier/transit/profile.gd")
const Road=preload("res://scripts/frontier/transit/road_clearance.gd")
const Traction=preload("res://scripts/frontier/transit/traction.gd")
const Returns=preload("res://scripts/frontier/transit/return_cargo.gd")
const Policy=preload("res://scripts/frontier/transit/policy.gd")
const Interlock=preload("res://scripts/frontier/transit/interlock.gd")
const Electric=preload("res://scripts/frontier/transit/electric.gd")
const Skipjack=preload("res://scripts/frontier/transit/skipjack.gd")
const Menu=preload("res://scripts/frontier/transit/menu.gd")
const View=preload("res://scripts/frontier/transit/view.gd")
const Supply=preload("res://scripts/frontier/sim/supply.gd")
const TICK:=.2
const INK={"terminal":Color("e9b070"),"station":Color("70d8e4"),"hopper":Color("98c791"),"signal":Color("cbb585")}
const CLASS={"terminal":"Tern","station":"Switchback","hopper":"Skipjack","signal":"Signal"}
const VEHICLE={"terminal":{"hauler":1},"station":{"frame":4,"motor":2,"cable":2},"hopper":{"engine":1,"tank":1}}
const CARDS={
	"terminal":{"name":"Tern exchange","era":3,"size":Vector3(8.8,4.,10.),"kw":1.4,"cost":{"frame":3,"cable":1},
		"category":"Logistics","description":"Power two exchanges with a depot within 22 m of each. Record the drive in Kestrel. Each vehicle needs one Tern drive kit at the origin."},
	"station":{"name":"Switchback station","era":4,"size":Vector3(8.,4.,14.),"kw":2.4,"cost":{"frame":4,"cable":2,"railstock":1},
		"category":"Logistics","description":"Electric bulk freight and passenger stop. Route track through signals. Use a nearby depot for solids or a fluid reservoir for tank cars."},
	"signal":{"name":"Rail signal","era":4,"size":Vector3(1.,3.6,1.),"kw":0.,"cost":{"plate":1,"wire":1},
		"category":"Logistics","description":"Place before laying track. Add to a service as a bend and choose block or path protection. Powered from rail."},
	"hopper":{"name":"Skipjack pad","era":6,"size":Vector3(8.,3.,8.),"kw":2.,"cost":{"tiles":5,"plate":3,"cable":2},
		"category":"Logistics","description":"Fly up to 8 parcels or 96 kg. Power both pads, place depots within 22 m and supply liquid hydrogen and oxygen at the origin. Leave the sky clear."}
}
var cards:=CARDS.duplicate(true)
var w:Node
var stops:Dictionary={}
var lines:Dictionary={}
var fleet:Dictionary={}
var tonnes:=0.
var trips:=0
var delivered:={}
var by_mode:={}
var time:=0.
var _fraction:=0.
var _spatial:={}
var _conflicts:={}
var rail:=Interlock.new()
var motor:=Electric.new()
var air:=Skipjack.new()
var _menu:=Menu.new()
var _view:View
var seat_eye:=Transform3D.IDENTITY
var seat_id:=0
var revision:=0
var road_obstacles:=Callable()

func setup(owner:Node)->void:
	w=owner
	w.net.freight_claims=_reservations
	_menu.d=self
	rail.build(self)
	air.bind(self)


func flight_conflict(zone:AABB)->String:
	return air.flight_conflict(zone)

func path_conflict(line:Dictionary)->String:
	# Apply the same gauge in both build orders. A cable that would block
	# takeoff must not be routable across the return leg of a paid flight.
	for active in air.active.values():
		var crossing:=false
		if active.has("ballistic"):
			crossing=Skipjack.Flight.cuts(active.ballistic,line)
		else:
			var gauge:=5. if line.kind in ["terminal","station"] else 3.35
			for i in range(1,line.path.size()):
				for j in range(1,active.path.size()):
					var points:=Geometry3D.get_closest_points_between_segments(line.path[i-1],line.path[i],active.path[j-1],active.path[j])
					if points[0].distance_to(points[1])<gauge:
						crossing=true
						break
				if crossing:break
		if crossing:return "Wait for Skipjack line %d to land before crossing its corridor"%active.id
	return ""


func snapshot()->Dictionary:
	return {"format":1,"stops":stops.duplicate(true),"lines":lines.duplicate(true),"fleet":fleet.duplicate(true),
		"tonnes":tonnes,"trips":trips,"time":time,"fraction":_fraction,"delivered":delivered.duplicate(),"by_mode":by_mode.duplicate()}


func restore(data:Dictionary)->void:
	seat_id=0
	w.net.freight_claims=_reservations
	stops=data.get("stops",{}).duplicate(true)
	lines=data.get("lines",{}).duplicate(true)
	fleet=data.get("fleet",{}).duplicate(true)
	tonnes=data.get("tonnes",0.)
	trips=data.get("trips",0)
	time=data.get("time",0.)
	_fraction=data.get("fraction",0.)
	delivered=data.get("delivered",{}).duplicate()
	by_mode=data.get("by_mode",{}).duplicate()
	_reindex()
	air.bind(self)


func install(piece:Dictionary)->void:
	var card:Dictionary=cards[piece.kind]
	stops[piece.id]={"id":piece.id,"kind":piece.kind,"pos":piece.pos,"yaw":piece.yaw,"path":false}
	if card.kw>0.:w.net.consumer(piece.id,piece.pos,card.kw,1,card.size,piece)
	revision+=1


func check(piece:Dictionary)->String:
	if piece.kind=="hopper" and w.geo.height(piece.pos.x,piece.pos.z)>piece.pos.y+.5:
		return "Place the launch pad under open sky"
	return ""


func can_remove(id:int)->String:
	var bound:=Mixed.issue(self,id)
	if bound!="":return bound
	for line:Dictionary in lines.values():
		if line.a==id or line.b==id or id in line.via:return "Retire freight line %d in Dispatch first"%line.id
	return ""


func remove(id:int)->Dictionary:
	if can_remove(id)!="":return {}
	stops.erase(id)
	revision+=1
	return {}


func label(id:int)->String:
	if id not in stops:return "Missing stop"
	# Stop records contain signalling state. Resolve names from the actual
	# site, so a rename takes effect on existing lines and after a reload.
	var site:Dictionary=w.works.sites.get(id,{})
	return site.get("label","%s %d"%[CLASS[stops[id].kind],id])


func bill(kind:String,length:float)->Dictionary:
	var parts:Dictionary=VEHICLE[kind].duplicate()
	if kind=="station":
		parts.railstock=ceili(length/180.)
		parts.cable+=ceili(length/500.)
	return parts


func proposal(a:int,b:int,via:Array=[],siding:Dictionary={})->Dictionary:
	if a not in stops or b not in stops or a==b or stops[a].kind!=stops[b].kind:return {"error":"Choose two stops of the same type"}
	if stops[a].kind=="terminal" and w.freight.get("recording")==true:
		return {"error":"Stop Kestrel’s recorder before reviewing the road"}
	if stops[a].kind=="terminal" and w.freight.get("stretch") and w.freight.stretch.active():
		return {"error":"Accept or discard the stretch in Kestrel first"}
	var platforms:={}
	if stops[a].kind=="station":
		for line:Dictionary in lines.values():
			if line.kind!="station":continue
			for id:int in [a,b]+via:
				if id in platforms or id not in stops or stops[id].kind!="station":continue
				if id not in [line.a,line.b] and id not in line.signals:continue
				var s:float=0. if id==line.a else line.length if id==line.b else line.signals[id]
				var axis:=Profile.sample(line,s+3.5)-Profile.sample(line,s-3.5)
				platforms[id]=axis.slide(Vector3.UP).normalized()
	for uid in siding:
		if not uid is int or uid not in via or stops.get(uid,{}).get("kind")!="signal" or stops[a].kind!="station" or not siding[uid] is int or absi(siding[uid])!=1:
			return {"error":"Select a valid siding at a signal on this line"}
	var result:=Profile.build(w,stops[a],stops[b],via,w.freight.trail,platforms,lines,siding)
	if result.get("error","")!="":return result
	if result.kind!="hopper":
		var conflict:=path_conflict(result)
		if conflict!="":return {"error":conflict}
	result.cost=bill(result.kind,result.length)
	if siding:
		result.cost.railstock+=siding.size()
		result.cost.cable+=2*siding.size()
	return result


func preparation(a:int,parts:Dictionary)->Dictionary:
	var p:Vector3=stops[a].pos
	var distance:=p.distance_to(w.actor.position)
	var present:bool=w.unlimited or distance<=Supply.RADIUS
	var sources:Array=w.works.sources(p)
	if not present:
		# Remote review can see the origin stores. A remote backpack will
		# only count once the operator reaches this terminal.
		sources=sources.filter(func(source):return source.id!=1)
	var ticket:=Supply.preview(parts,sources,w.unlimited)
	return {"ticket":ticket,"near":present,"distance":distance,"ready":ticket.missing.is_empty()}


func _spend(a:int,parts:Dictionary)->String:
	var quote:=preparation(a,parts)
	if not quote.near:return "Commission within 22 m of %s"%label(a)
	if not quote.ready:return "Deliver "+w.goods(quote.ticket.missing)+" to "+label(a)
	if not Supply.commit(quote.ticket,w.works.sources(stops[a].pos)):return "Origin stock changed · review the order"
	if not w.unlimited:w.pilot.credit_supplies(parts)
	return ""


func capacity(kind:String,item:String)->int:
	return Returns.capacity(kind,item,w.net.items)


func set_policy(id:int,changes:Dictionary)->String:
	if not lines.has(id):return "Service no longer exists"
	if lines[id].has("mixed"):
		for key in changes:
			if key not in ["minimum","max_wait","priority"]:return "Edit the mixed waybill in Schedule"
	return Policy.apply(self,lines[id],changes)


func metering(id:int)->Dictionary:
	if not lines.has(id):return {}
	return Policy.reading(self,lines[id])


func set_return(id:int,key:String)->String:
	if lines.get(id,{}).has("mixed"):return "Edit the mixed waybill in Schedule"
	if not lines.has(id):return "Service no longer exists"
	var line:Dictionary=lines[id]
	if not Returns.supported(line):return "Choose a Tern or rail freight line"
	if line.get("return_item","")==key:return ""
	if key==line.item:return "Choose a different cargo for the return"
	if key!="" and not Returns.allowed(line,key,w.net.items):return "Choose cargo within this vehicle's limits"
	if key=="":line.erase("return_item")
	else:line.return_item=key
	# The origin funds a specific return on departure. Withdraw unfilled
	# orders now. Never relabel or drop a manifest already aboard.
	for field:String in ["return_wait","return_minimum","home_store"]:line.erase(field)
	for v:Dictionary in vehicles(id):
		v.erase("return_order")
		if v.mode=="away":v.erase("wait_ticks")
	return ""


func create(a:int,b:int,item:String,via:Array=[],review:Dictionary={})->String:
	var line:=proposal(a,b,via,review.get("siding",{}))
	if line.error!="":return line.error
	if line.kind=="station" and review.has("path") and line.path!=review.path:return "Platform or track changed · review the alignment"
	if line.kind=="terminal" and review and line.path!=review.get("path"):return "Road changed · review the new drive"
	var bay:=road_ahead(line,0.,false,0.)
	if bay:return "Move %s off the loading bay first"%bay.name
	if capacity(line.kind,item)<=0 and not (item=="" and line.kind=="station"):return "Choose cargo within this vehicle's limits"
	var problem:=_spend(a,line.cost)
	if not problem.is_empty():return problem
	# The survey is a placement aid. Only the approved path is permanent.
	line.erase("bed")
	var uid:int=w.allocate()
	line.merge({"id":uid,"item":item,"interval":20,"minimum":0,"enabled":true,
		"start":time,"next":time,"delivered":0,"arrivals":0,"last":0.,"units":0,
		"recent":[],"created":time,"paid":{} if w.unlimited else line.cost.duplicate()})
	lines[uid]=line
	_spawn(line)
	_reindex()
	return ""


func _spawn(line:Dictionary)->void:
	if w.unlimited and line.kind=="terminal" and w.pilot.checklist.get("item","")=="hauler":
		w.pilot.credit("item/hauler",1)
	var id:int=w.allocate()
	fleet[id]={"id":id,"line":line.id,"s":0.,"previous":0.,"speed":0.,"mode":"home","timer":0.,"load":0,
		"phase":0.,"status":"Ready","blocked":0,"recall":false,"departed":0.}


func add_vehicle(id:int)->String:
	if not lines.has(id):return "Service no longer exists"
	var line:Dictionary=lines[id]
	var bay:=road_ahead(line,0.,false,0.)
	if bay:return "Move %s off the loading bay first"%bay.name
	if line.get("mixed",{}).get("box",false):return "One train per box exchange"
	var charge:Dictionary=VEHICLE[line.kind]
	var reason:=_spend(line.a,charge)
	if reason!="":return reason
	if not w.unlimited:Supply.add(line.paid,charge)
	_spawn(line)
	return ""


func _traction_live(line:Dictionary,v:Dictionary)->bool:
	var a:bool=w.works.power(line.a)
	var b:bool=w.works.power(line.b)
	# A recalled service can limp home on a single live feed. It still
	# pays for every acceleration and follows the normal interlock.
	return (a and b) or (v.recall and (a or b))


func vehicles(line_id:int)->Array:
	var result:=[]
	for v:Dictionary in fleet.values():
		if v.line==line_id:result.append(v)
	return result


func retire(id:int)->String:
	if id not in lines:return "Service no longer exists"
	var line:Dictionary=lines[id]
	for v:Dictionary in vehicles(id):
		if w.freight.train==v.id:return "Leave the passenger seat first"
		if v.mode!="home" or v.has("manifest"):
			recall(id)
			return "Returning to origin · retire when every vehicle is home"
		if v.has("return_item"):
			recall(id)
			return "Unload %s at %s before retiring"%[w.item(v.return_item),label(line.a)]
	if line.get("mixed",{}).get("box",false):
		for site in [line.mixed.a,line.mixed.b]:w.net.machines[site].erase("clamped")
	var refund:Dictionary=line.paid.duplicate()
	for v:Dictionary in vehicles(id):
		if v.load>0:refund[line.item]=int(refund.get(line.item,0))+v.load
		fleet.erase(v.id)
	lines.erase(id)
	w.refund(refund,stops[line.a].pos)
	_reindex()
	return ""


func recall(id:int)->void:
	var line:Dictionary=lines[id]
	line.enabled=false
	for v:Dictionary in vehicles(id):
		v.recall=true
		v.erase("call")
		v.erase("return_order")
		v.erase("wait_ticks")
		if not v.has("return_item"):v.erase("dropoff")
		if v.mode=="away" and not v.has("return_item"):v.timer=0.


func reroute_hold(id:int)->String:
	if id not in lines:return "Missing route"
	var line:Dictionary=lines[id]
	if line.kind!="terminal":return "Retire the line before moving the tracks"
	if line.enabled:return "Recall the fleet before updating the route"
	for v:Dictionary in vehicles(id):
		if v.mode!="home":return "Recall Tern %d · %s"%[v.id,v.status]
		if v.load:return "Tern %d · %d aboard · %s"%[v.id,v.load,v.status]
	return ""

func reroute(id:int,via:Array=[],review:Dictionary={})->String:
	var hold:=reroute_hold(id)
	if hold!="":return hold
	var line:Dictionary=lines[id]
	var revised:=proposal(line.a,line.b,via)
	if revised.error!="":return revised.error
	if review and revised.path!=review.get("path"):return "Road changed · review the new drive"
	var bay:=road_ahead(revised,0.,false,0.)
	if bay:return "Move %s off the loading bay first"%bay.name
	line.merge(revised,true)
	line.erase("traction")
	_reindex()
	return ""


func _reindex()->void:
	revision+=1
	_spatial.clear()
	_conflicts.clear()
	for line:Dictionary in lines.values():
		_conflicts[line.id]={}
		if line.kind!="terminal":continue
		for key:Vector3i in Profile.occupied(line):
			for other:int in _spatial.get(key,[]):
				_conflicts[line.id][other]=true
				_conflicts[other][line.id]=true
			_spatial.get_or_add(key,[]).append(line.id)
	rail.build(self)
	motor.rebuild(lines)


func stores(id:int,key:String)->Array:
	if key=="" or key not in w.net.items:return []
	return _stores(id,"tank" if w.net.items[key].fluid else "depot")


# The manifest can point to a dark store without offering its contents
# for collection. Prefer one that already holds the requested cargo.
func offline_store(id:int,key:String,pickup:bool)->int:
	if id not in stops or key not in w.net.items:return 0
	var kind:="tank" if w.net.items[key].fluid else "depot"
	var best:=0
	var score:=-1
	for site:int in _stores(id,kind,false):
		if site not in w.net.machines:continue
		var units:=int(w.net.machines[site].stock.get(key,0)) if pickup else 0
		if units>score or (units==score and site<best):
			best=site
			score=units
	# An empty offline shed does not explain an empty powered pickup.
	if pickup and score==0 and not stores(id,key).is_empty():return 0
	return best


func _stores(id:int,kind:String,online:=true)->Array:
	var result:=[]
	var origin:Vector3=stops[id].pos
	for p:Dictionary in w.works.sites.values():
		var supported:bool=p.kind==kind or (kind=="depot" and p.kind in ["store","warehouse","cargo_bay","pad"])
		if supported and not w.net.machines[p.id].get("lashed",false) and p.pos.distance_squared_to(origin)<=22.*22. and w.works.power(p.id)==online:
			result.append(p.id)
	return result


func inventory(id:int)->Dictionary:
	var goods:={}
	for kind in ["depot","tank"]:
		for site in _stores(id,kind):
			for key in w.net.machines[site].stock:
				var n:int=w.net.dispatchable(site,key)
				if n:goods[key]=goods.get(key,0)+n
	return goods


# UI only. The dispatcher's inventory(), route quotes and pickup commands
# must never use the contents of an offline store.
func stranded_cargo(id:int)->Dictionary:
	var goods:={}
	for kind in ["depot","tank"]:
		for site:int in _stores(id,kind,false):
			if site not in w.net.machines:continue
			var stock:Dictionary=w.net.machines[site].stock
			for key:String in stock:
				var units:int=stock[key]
				if units<=0 or key not in w.net.items or w.net.items[key].fluid!=(kind=="tank"):continue
				var row:Dictionary=goods.get(key,{"total":0,"site":0,"largest":0})
				row.total+=units
				if units>row.largest or (units==row.largest and site<row.site):
					row.site=site
					row.largest=units
				goods[key]=row
	return goods


func stock(id:int,key:String)->int:
	var n:=0
	for site in stores(id,key):n+=w.net.dispatchable(site,key)
	return n


func charger_kw(id:int)->float:
	return stops[id].get("charger_kw",Traction.DEFAULT_KW)


func _full_mass(kind:String,item:String)->float:
	return capacity(kind,item)*w.net.items[item].kg if item!="" else 0.


func running_cost(line:Dictionary,item:String,back:Variant=null)->Dictionary:
	var key:String=line.get("return_item","") if back==null else back
	return Traction.price(line,capacity("terminal",item),w.net.items[item].kg,charger_kw(line.a),
		capacity("terminal",key),_full_mass("terminal",key))


func _charge_needed(line:Dictionary,v:Dictionary)->float:
	return Traction.need(line,v,w.net.items[line.item].kg,_full_mass("terminal",line.get("return_item","")))


func _plug(stop:Dictionary)->float:
	# One exchange has one rated feed. All Terns at this origin share it,
	# including those on other routes. Distribute only paid grid work.
	var socket:Dictionary=w.net.machines[stop.id]
	var supplied:=float(socket.get("charger_kj",0.))*Traction.CHARGER
	var rated:=float(socket.get("charger_kw",0.))
	socket.charger_kj=0.
	var waiting:=[]
	var remaining:=0.
	for v:Dictionary in fleet.values():
		var line:Dictionary=lines[v.line]
		if line.a!=stop.id:continue
		var previous:=float(v.get("plug_kw",0.))
		if previous>0. and rated>0. and supplied>0.:
			v.battery_kj=float(v.get("battery_kj",0.))+supplied*previous/rated
		v.plug_kw=0.
		var need:=_charge_needed(line,v)
		if need>.002:
			remaining+=need
			waiting.append(v)
	var draw:=minf(charger_kw(stop.id),remaining/Traction.CHARGER)
	for v:Dictionary in waiting:v.plug_kw=draw/waiting.size()
	socket.charger_kw=draw
	return draw


func _free(site:int,key:String,expected:Dictionary)->int:
	var n:int=w.net.available_space(site,key)
	if not n:return 0
	var m:Dictionary=w.net.machines[site]
	if w.net.Holds.owns(m):return w.net.hold_space(m,key,expected.get(site,{}))
	# Belts and pipes have already committed their parcels. Reserve both
	# total volume and the particular product's intake allowance.
	var free:int=m.capacity-w.net.total(m.stock)-maxi(w.net.total(m.batch),m.reserved)
	for due:Dictionary in [w.net.incoming(site),expected.get(site,{})]:
		if m.kind=="tank" and not due.is_empty() and (due.size()!=1 or not due.has(key)):return 0
		free-=w.net.total(due)
		n-=int(due.get(key,0))
	return maxi(0,mini(free,n))


func room(id:int,key:String)->int:
	var targets:=stores(id,key)
	if targets.is_empty():return 0
	var due:=_reservations()
	var n:=0
	for site in targets:n+=_free(site,key,due)
	return n


# A hand transfer cannot spend space reserved for a train or a pipe.
func receiving_space(sites:Array,key:String)->Dictionary:
	var space:={}
	if sites.is_empty():return space
	var due:=_reservations()
	for id:int in sites:
		var n:=_free(id,key,due)
		if n>0:space[id]=n
	return space


func _reservations(assigned:Dictionary={},allocations:Dictionary={})->Dictionary:
	# One claim per physical vehicle. Reconstruct from the remaining
	# manifest so reload, recall and partial unload cannot leave ghosts.
	var due:Dictionary=w.orbit.routes.claims() if w.get("orbit") else {}
	for v:Dictionary in Policy.booked(fleet):
		var line:Dictionary=lines[v.line]
		if v.has("manifest"):
			Mixed.book(self,line,v,due)
			continue
		var item:=Returns.item(line,v)
		if item=="":continue
		var receiver:=Returns.receiver(line,v)
		var remaining:int=v.load
		var target:=Policy.target(line,v)
		var bays:={}
		for site in stores(receiver,item):
			if target and target!=site:continue
			var n:=mini(remaining,_free(site,item,due))
			if n<=0:continue
			var claims:Dictionary=due.get_or_add(site,{})
			claims[item]=int(claims.get(item,0))+n
			bays[site]=n
			remaining-=n
			if not remaining:break
		assigned[v.id]=v.load-remaining
		allocations[v.id]=bays
	return due


func cargo_window(a:int,b:int,key:String,target:=0)->Dictionary:
	# Quote the same eligible holds as a real pickup. The open amount
	# includes depot intake limits and other lines' outstanding claims.
	if key=="" or a not in stops or b not in stops or key not in w.net.items:return {}
	var assigned:={}
	var due:=_reservations(assigned)
	var free:=0
	var destinations:=stores(b,key)
	var booked:={}
	var stores_at:=[]
	for site in destinations:
		if target and site!=target:continue
		var space:=_free(site,key,due)
		free+=space
		stores_at.append({"id":site,"free":space,"held":due.get(site,{})})
		for item in due.get(site,{}):
			booked[item]=booked.get(item,0)+due[site][item]
	var have:=stock(a,key)
	var cap:=capacity(stops[a].kind,key)
	return {"item":key,"available":have,"free":free,"capacity":cap,"ready":mini(cap,mini(have,free)),
		"destinations":stores_at,"booked":booked,"assigned":assigned}


func _land(v:Dictionary,item:String)->int:
	var allocations:={}
	_reservations({},allocations)
	var unloads:Dictionary=allocations.get(v.id,{})
	var count:=0
	for site:int in unloads:count+=w.net.deposit(site,item,unloads[site])
	if count==v.load:Policy.clear(v)
	return count


func _transfer(stop:int,item:String,n:int,unload:bool)->int:
	var count:=0
	for id in stores(stop,item):
		if unload:count+=w.net.deposit(id,item,mini(n-count,_free(id,item,{})))
		else:count+=w.net.withdraw(id,item,mini(n-count,w.net.dispatchable(id,item)))
		if n==count:break
	return count


func propellant(line:Dictionary)->int:
	if line.has("ballistic"):
		if line.get("item","")!="":return air.cost(line,line.item).pairs
		return Skipjack.Flight.fuel(line.ballistic,Profile.LIMIT_KG.hopper).pairs
	return maxi(1,ceili(line.length/3500.))


func _block(line:Dictionary,at:float)->int:
	return clampi(line.blocks.bsearch(at,false)-1,0,line.blocks.size()-2)


func path_end(line:Dictionary,index:int,reverse:bool)->int:
	var step_by:=-1 if reverse else 1
	var end:=index
	if line.via.is_empty():return index
	while end>=0 and end<line.blocks.size()-1:
		var sig:=end-1 if reverse else end
		if sig<0 or sig>=line.via.size():break
		if not stops[line.via[sig]].path:break
		end+=step_by
	return end


func signal_owner(id:int)->int:
	return rail.owner(id)


func toggle_signal(id:int)->String:
	if signal_owner(id):return "Wait for this signal to clear"
	stops[id].path=not stops[id].path
	rail.compile_routes()
	return ""


func rail_cost(line:Dictionary,item:String,back:Variant=null)->Dictionary:
	var key:String=line.get("return_item","") if back==null else back
	var return_units:=capacity("station",key)
	var units:=capacity("station",item)
	var kg:float=units*w.net.items[item].kg if item!="" else 90.
	var supply:=motor.rating(stops[line.a])+motor.rating(stops[line.b])
	var quote:=motor.price(line,kg,supply,_full_mass("station",key)).duplicate()
	var dwell:=11.+units*.05
	if line.kind=="station" and w.get("districts") and w.districts.get("town") and w.districts.town.enabled(3):
		for id in [line.a,line.b]:
			var district:int=w.districts.owner(id)
			if district and w.districts.town.enabled(3,district):dwell-=2.
	if return_units:dwell+=4.+return_units*.05
	quote.cycle=maxf(quote.cycle+dwell,line.get("interval",0.))
	quote.rate=60.*units/quote.cycle
	quote.return_rate=60.*return_units/quote.cycle
	return quote


func call_train(line_id:int,stop:int)->String:
	var line:Dictionary=lines[line_id]
	if line.kind!="station" or line.item!="" or stop not in [line.a,line.b]:return "Select a passenger service"
	if not line.enabled:return "Resume scheduled departures first"
	var available:=0
	for v in vehicles(line_id):
		var home:bool=stop==line.a
		if v.mode==("home" if home else "away"):
			var holder:=rail.boarding_hold(v)
			if holder:return "Platform clearing · train %d"%holder
			return "Train %d at the platform"%v.id
		if v.mode==("return" if home else "out") or v.get("call")==stop:return "Train %d inbound"%v.id
		if not available and not v.recall and v.mode in ["home","away"] and w.freight.train!=v.id:available=v.id
	if not available:return "No empty train available"
	fleet[available].call=stop
	return "Train %d called to %s"%[available,label(stop)]


# Recorded road routes use convoy spacing. The rail interlock separately
# protects crossings between a recorded road and a railway.
func _blocker(line:Dictionary,car:Dictionary,back:bool)->int:
	var first:int=line.blocks.size()-2 if back else 0
	var limit:=path_end(line,first,back)
	for v:Dictionary in fleet.values():
		if v.id==car.id or v.mode not in ["out","return"]:continue
		if lines[v.line].kind=="station":continue
		if v.line!=line.id:
			if _conflicts[line.id].has(v.line):return v.id
			var other:Dictionary=lines[v.line]
			if line.a in [other.a,other.b] or line.b in [other.a,other.b]:return v.id
			continue
		if (v.mode=="return")!=back:return v.id
		var tail:float=v.s+(10. if back else -10.)
		if back and _block(line,tail)>=limit:return v.id
		if not back and _block(line,tail)<=limit:return v.id
	return 0


func road_ahead(line:Dictionary,at:=0.,back:=false,reach:=Road.APRON)->Dictionary:
	if line.kind!="terminal" or not road_obstacles.is_valid():return {}
	return Road.ahead(line,at,back,reach,road_obstacles.call())

func _yield_road(v:Dictionary,hazard:Dictionary)->void:
	v.road_hold=hazard.name
	v.status=("Braking   ·   %s ahead" if v.speed>.001 else "Move %s off the road")%hazard.name

func _departure(line:Dictionary,v:Dictionary,back:bool)->void:
	if line.kind=="hopper":
		air.prepare(line,v)
		return
	if line.kind=="station":
		v.draw=true
		if v.cap_kj<1.:
			v.status="Charging traction buffer"
			return
	if line.kind=="terminal" and not back:
		var need:=_charge_needed(line,v)
		if need>.002:
			var rate:=float(v.get("plug_kw",0.))
			var seconds:=ceili(need/(rate*Traction.CHARGER)) if rate>.0 else 0
			v.status="Charging · %d:%02d"%[seconds/60,seconds%60] if seconds>0 else "Connecting charger"
			return
	# Keep the loaded cab on its socket until the apron is clear. Do
	# not spend the trip's energy or reserve a rail crossing while held.
	var hazard:=road_ahead(line,v.s,back)
	if hazard:
		_yield_road(v,hazard)
		return
	# Save enough time for a platform attendant and for the last
	# carriage to clear a berth on multiple-vehicle services.
	for peer:Dictionary in fleet.values():
		if peer.id==v.id or peer.line!=line.id or peer.mode not in ["out","return"]:continue
		if not back and peer.mode=="out" and time-peer.departed<8.:
			v.status="Clearing platform"
			return
	v.blocked=0 if line.kind=="station" else _blocker(line,v,back)
	if v.blocked!=0:
		v.status="Signal hold · vehicle %d"%v.blocked
		return
	if rail.protects(line.id) and not rail.admit(line,v,back):
		v.draw=false
		return
	if line.kind=="terminal":Traction.debit(line,v,w.net.items[Returns.item(line,v)].kg,back)
	if not back and line.has("return_item"):v.return_order=line.return_item
	Policy.departed(self,line,v,back)
	v.phase=0.
	v.speed=0.
	v.departed=time
	v.mode="return" if back else "out"
	if line.has("calls"):v.next_call=0
	v.status="Returning" if back else "En route"
	if not back:line.next=time+line.interval


func _collect_return(line:Dictionary,v:Dictionary)->bool:
	# Default returns are opportunistic. A scheduled wait is bounded and
	# never holds a seated passenger, recall or a sheltered district.
	var item:String=v.get("return_order","")
	v.erase("return_order")
	if item=="" or not line.enabled or v.recall or line.get("return_item")!=item:return false
	if w.get("districts") and w.districts.hold(line.b)!="":
		v.return_skip="refuge"
		return false
	var offer:=cargo_window(line.b,line.a,item,line.get("home_store",0))
	var required:=Policy.required(line,offer.capacity,true)
	if offer.ready<required:
		if Policy.wait_for(line,v,true,offer.ready,w.freight.train==v.id):
			v.return_order=item
			return true
		if offer.ready and (Policy.wait_limit(line,true)==0 or Policy.remaining(line,v,true)>0.):
			v.return_skip="minimum"
			return false
	if not offer.ready:
		v.return_skip="stock" if not offer.available else "space"
		return false
	if line.kind=="terminal":
		var kg:float=offer.ready*w.net.items[item].kg
		if Traction.legs(line,kg).y>float(v.get("battery_kj",0.))+.004:
			v.return_skip="charge"
			return false
	v.load=_transfer(line.b,item,offer.ready,false)
	if not v.load:return false
	Policy.secure(line,v,true,time)
	v.return_item=item
	v.timer=2.+float(v.load)*(.05 if line.kind=="station" else .14)
	v.status="Securing return cargo"
	return true


func unload(line:Dictionary,v:Dictionary)->void:
	if not v.load:return
	var homebound:=v.has("return_item")
	var item:=Returns.item(line,v)
	var delivered_now:=_land(v,item)
	v.load-=delivered_now
	if delivered_now>0:
		if homebound:
			var tally:Dictionary=line.get_or_add("returned",{})
			tally[item]=int(tally.get(item,0))+delivered_now
		else:line.delivered+=delivered_now
		line.last=time
		line.recent.append([time,delivered_now,item,homebound])
		delivered[item]=int(delivered.get(item,0))+delivered_now
		tonnes+=float(w.net.items[item].kg)*delivered_now/1000.
		line.units+=delivered_now
	if v.load>0:
		v.status="Blocked · free storage at home" if homebound else "Blocked · free receiving storage or recall"
		if v.has("dropoff"):v.status="Blocked · restore store %03d or release its booking"%v.dropoff
		return
	trips+=1
	by_mode[line.kind]=int(by_mode.get(line.kind,0))+1
	if homebound:
		line.return_runs=int(line.get("return_runs",0))+1
		v.erase("return_item")
	else:line.arrivals+=1
	# The cargo scan and the stock transfer happen on the same tick. Retire
	# the old countdown now, even if the player opens Fleet before the next tick.
	v.status="Delivered at home" if homebound else "Delivered"
	v.timer=2.


func _dock(line:Dictionary,v:Dictionary)->void:
	var home:bool=v.mode=="home"
	var station:int=line.a if home else line.b
	var rider:bool=w.freight.train==v.id
	var live:bool=w.works.power(station)
	if line.kind=="hopper":
		if not home:
			air.turnaround(line,v)
			return
		if air.recover(line,v):return
	if line.kind=="station":
		if rider and v.get("alight",false):
			v.status="At platform · dismount"
			return
		v.alight=false
	if (line.kind!="station" and not live) or (line.kind=="station" and not _traction_live(line,v)):
		v.status="Power "+label(station)
		if line.kind=="station":
			var dark:int=line.b if w.works.power(line.a) else line.a
			v.status="Feed offline · "+label(dark)
			v.draw=v.get("charging",false)
		return
	if v.timer>0.:
		v.timer=maxf(0.,v.timer-TICK)
		var securing:bool=not home and v.has("return_item")
		if v.timer>0.:
			v.status=("Securing return cargo" if securing else "Dock cycle")+" · %ds"%ceili(v.timer)
		else:
			v.status="Return cargo secured" if securing else "Docked"
		return
	if line.has("mixed"):
		Mixed.dock(self,line,v,home,rider)
		return
	if line.kind=="station" and line.item=="":
		if v.recall and home:v.recall=false
		if not v.recall:
			if not line.enabled:
				v.status="Paused"
				return
			if line.has("calls") and not rider and home and time<line.next:
				v.status="Scheduled departure · %d s"%ceili(line.next-time)
				return
			if not rider and not line.has("calls") and v.get("call",station)==station:
				v.status="Awaiting passenger"
				return
		_departure(line,v,not home)
		return
	if not home:
		if v.load>0 and not v.recall and not v.has("return_item"):
			unload(line,v)
			return
		if not v.load and v.has("return_order") and _collect_return(line,v):return
		# The far district can close while the return is being secured or
		# waiting for a signal. Keep its paid load and destination reserved.
		# Empty vehicles and recalled outbound cargo still travel home.
		if v.has("return_item") and w.get("districts"):
			var hold:String=w.districts.hold(line.b)
			if hold!="":
				v.status=hold
				return
		_departure(line,v,true)
		return
	# Cargo booked at the far stop still belongs at home after a pause,
	# recall or schedule change. Free the bay before securing another load.
	if v.has("return_item"):
		unload(line,v)
		return
	if v.recall or not line.enabled:
		if v.load:v.load-=_land(v,line.item)
		v.erase("wait_ticks")
		v.status="Paused · cargo aboard" if v.load else "At rest"
		v.recall=false
		return
	# Stop new outbound jobs at the affected platform only. Always unload
	# arrivals and recalled cargo, and let a passenger call an empty train.
	if w.get("districts") and line.item!="":
		var pause:String=w.districts.hold(line.a)
		if pause!="":
			if rider and not v.load:_departure(line,v,false)
			else:v.status=pause
			return
	if time<line.next and not rider:
		v.status="Timetable · %ds"%ceili(line.next-time)
		return
	if v.load==0 and line.item!="":
		var offer:=cargo_window(line.a,line.b,line.item,line.get("to_store",0))
		var available:int=offer.available
		var space:int=offer.free
		var required:=Policy.required(line,offer.capacity)
		# Boarding during the first dock tick must not skip an available
		# load. A passenger may still leave an idle yard empty. Respect
		# the scheduled minimum rather than claiming a partial shipment.
		if rider and mini(available,space)<required:
			_departure(line,v,false)
			return
		if offer.ready<required and Policy.wait_limit(line,false)>0:
			if Policy.wait_for(line,v,false,offer.ready,rider):return
			required=1
		if available<required:
			v.status="Loading · %d/%d available"%[available,required]
			return
		if space<required:
			v.status="Receiving storage short · %d/%d free"%[space,required]
			return
		v.load=_transfer(line.a,line.item,offer.ready,false)
		if not v.load:return
		Policy.secure(line,v,false,time)
		v.timer=2.+float(v.load)*(.05 if line.kind=="station" else .14)
		v.status="Securing manifest"
		return
	if line.item=="" and not rider:
		v.status="Awaiting passenger"
		return
	_departure(line,v,false)


func _travel(line:Dictionary,v:Dictionary)->void:
	if v.has("doors"):
		Calls.wait_here(self,line,v)
		return
	var back:bool=v.mode=="return"
	v.status="Returning" if back else "En route"
	if back and v.has("return_skip"):
		match v.return_skip:
			"stock":v.status="Empty · no return stock"
			"space":v.status="Empty · no room at home"
			"charge":v.status="Empty · low reserve"
			"refuge":v.status="Empty · pickup district in refuge"
			"minimum":v.status="Empty · return minimum not met"
	var remaining:float=v.s if back else line.length-v.s
	if line.kind=="station":
		v.draw=true
		if not _traction_live(line,v):
			var dark:int=line.b if w.works.power(line.a) else line.a
			v.status="Feed offline · "+label(dark)
			v.speed=0.
			v.wheel_kw=0.
			return
		var clear:=minf(rail.authority(line,v,back),Calls.distance(line,v))
		if clear<.001 and v.blocked:v.draw=false
		var mass:float=v.load*w.net.items[Returns.item(line,v)].kg if line.item!="" else 0.
		if v.has("manifest"):mass=Mixed.Bill.weight(w.net.items,v.manifest)
		if w.freight.train==v.id:mass+=90.
		motor.drive(line,v,mass,clear,TICK)
		if Calls.distance(line,v)<.001:
			Calls.arrive(self,line,v)
			return
		if (v.s if back else line.length-v.s)>.001:return
		v.erase("next_call")
		v.alight=w.freight.train==v.id
		if v.alight:line.passengers=int(line.get("passengers",0))+1
		v.erase("call")
		v.erase("permit")
		v.draw=false
		rail.reset(v)
	elif line.kind=="hopper":
		if not air.travel(line,v):return
	else:
		var acceleration:=Road.BRAKE
		if rail.protects(line.id):remaining=rail.authority(line,v,back)
		var speed:float=Profile.SPEED[line.kind]
		speed=minf(speed,sqrt(remaining*2.*acceleration))
		var hazard:=road_ahead(line,v.s,back,minf(remaining,Road.horizon(v.speed,TICK)))
		if hazard:
			remaining=minf(remaining,hazard.distance)
			if remaining<.01:remaining=0.
			speed=minf(speed,Road.safe_speed(remaining,TICK))
		v.speed=move_toward(v.speed,speed,acceleration*TICK)
		var movement:=minf(remaining,v.speed*TICK)
		v.s+=movement*(-1. if back else 1.)
		if hazard:
			if remaining-movement<.01:v.speed=0.
			_yield_road(v,hazard)
			return
		if remaining-movement>.01 or v.blocked:return
		v.erase("permit")
	v.s=0. if back else line.length
	if back:v.erase("return_skip")
	v.timer=5. if not back else 4.
	if line.kind=="station" and w.get("districts") and w.districts.get("town") and w.districts.town.enabled(3):
		var district:int=w.districts.owner(line.a if back else line.b)
		if district and w.districts.town.enabled(3,district):v.timer-=2.
	v.mode="home" if back else "away"
	v.status="Docking"
	v.speed=0.


func step(dt:float)->void:
	_fraction+=maxf(0.,dt)
	while _fraction+.000001>=TICK:
		_fraction-=TICK
		time+=TICK
		for line:Dictionary in lines.values():
			while not line.recent.is_empty() and line.recent[0][0]<time-60.:line.recent.pop_front()
			if line.has("load_history"):
				while not line.load_history.is_empty() and line.load_history[0][0]<=time-60.:line.load_history.pop_front()
		motor.distribute(self)
		air.distribute()
		var priority:=rail.order()
		priority.append_array(air.order())
		for v:Dictionary in fleet.values():
			if lines[v.line].kind!="hopper" and not rail.protects(v.line):priority.append(v)
		Policy.pickups(self,priority)
		for v:Dictionary in priority:
			var line:Dictionary=lines[v.line]
			v.previous=v.s
			var stopped:bool=v.has("road_hold") and v.speed==0.
			v.erase("road_hold")
			if rail.protects(v.line):v.blocked=0
			if v.mode in ["home","away"]:_dock(line,v)
			else:_travel(line,v)
			if not stopped and v.has("road_hold") and v.speed==0. and w.has_method("report"):
				if w.has_method("_halt"):w._halt(v.status)
				w.report("Tern %03d waiting"%v.id,v.status+"   ·   The drive is saved")
			if not v.blocked and v.has("waiting"):rail.reset(v)
			if not v.blocked:v.erase("slot")
		rail.sync()
		air.sync()
		for stop:Dictionary in stops.values():
			if stop.kind=="signal":continue
			var demand:float=cards[stop.kind].kw
			if stop.kind=="terminal":demand+=_plug(stop)
			if stop.kind=="station":demand+=motor.request(self,stop)
			if stop.kind=="hopper":demand+=air.request(stop)
			w.net.consumer(stop.id,stop.pos,demand,w.net.machines[stop.id].priority,cards[stop.kind].size)


func frame_fraction(line:Dictionary)->float:
	var elapsed:=_fraction
	if line.kind in ["station","hopper"]:
		# The expedition accumulates tenths of a second before dispatch.
		# Include that fraction so the passenger moves every physics frame.
		var pending:Variant=w.get("_sim_dt")
		if pending is float:elapsed+=pending
	return clampf(elapsed/TICK,0.,1.)


func pose(id:int)->Transform3D:
	var v:Dictionary=fleet[id]
	var line:Dictionary=lines[v.line]
	var alpha:=frame_fraction(line)
	if line.kind=="hopper" and line.has("ballistic"):return air.pose(line,v,alpha)
	return Profile.pose(line,{"s":lerpf(v.previous,v.s,alpha)})


func instruments(id:int)->Dictionary:
	var panel:={"name":"RAIL","speed":0.,"charge":1.,"limit":Profile.SPEED.station,"prompt":"","detail":""}
	if id not in fleet:return panel
	var v:Dictionary=fleet[id]
	var line:Dictionary=lines[v.line]
	panel.name="RAIL   %03d"%id
	panel.speed=v.speed
	var back:bool=v.mode in ["return","away"]
	var target:int=line.a if back else line.b
	var stop:=Calls.upcoming(line,v) if v.mode in ["out","return"] else {}
	if v.has("doors"):
		panel.prompt=label(v.doors)+"   /   Platform"
		panel.detail="Dismount here    ·    %d s"%ceili(v.dwell)
	elif stop:
		panel.prompt="%s   ·   %.0f m"%[label(stop.id),absf(v.s-stop.at)]
		panel.detail=v.status
	elif v.mode in ["home","away"]:
		panel.prompt=label(line.b if back else line.a)+"    /    Platform"
		panel.detail="Dismount here · train waiting" if v.get("alight",false) else v.status
	else:
		panel.prompt="%s    ·    %.0f m"%[label(target),v.s if back else line.length-v.s]
		panel.detail=v.status if v.blocked or v.speed<.1 else "%s   ·   Block %02d / %02d"%[v.status,_block(line,v.s)+1,line.blocks.size()-1]
	return panel


func passenger(id:int)->Transform3D:
	if not fleet.has(id):return Transform3D.IDENTITY
	var p:=pose(id)
	var back:bool=fleet[id].mode in ["return","away"]
	if fleet[id].get("alight",false):back=not back
	if back:p.basis=p.basis.rotated(Vector3.UP,PI)
	p.origin+=p.basis*Vector3(0,2.07,-3.21)
	seat_eye=p
	seat_id=id
	return p


func platform(id:int)->Vector3:
	if not fleet.has(id):return Vector3.INF
	var v:Dictionary=fleet[id]
	if not Calls.boarding(v):return Vector3.INF
	var line:Dictionary=lines[v.line]
	var stop:Dictionary=stops[v.get("doors",line.a if v.mode=="home" else line.b)]
	if not v.has("doors") and line.kind=="station" and w.freight.train!=id and rail.boarding_hold(v):
		return Vector3.INF
	var tr:=pose(id)
	var side:=tr.basis.x.slide(Vector3.UP).normalized()
	# Dismount onto the platform, clear of the train, gantry and semaphore.
	var p:Vector3=stop.pos+side*2.12+side.cross(Vector3.UP)*4.4
	p.y=maxf(stop.pos.y+.17,w.geo.floor_at(p+Vector3.UP*.8))
	return p


func refresh(eye:Vector3)->void:
	if not _view:
		_view=View.new()
		_view.d=self
		add_child(_view)
	_view.refresh(eye)


func populate(panel)->void:_menu.populate(panel)
func invoke(panel,id:String,aux:bool)->void:_menu.invoke(panel,id,aux)


func draw_map(chart)->void:
	var caution:=Color("ff9667")
	for line:Dictionary in lines.values():
		var interval:=maxi(1,ceili(line.path.size()/160.))
		for i in range(0,line.path.size()-1,interval):
			chart._line(line.path[i],line.path[mini(line.path.size()-1,i+interval)],INK[line.kind])
	for stop:Dictionary in stops.values():
		var owner:=signal_owner(stop.id) if stop.kind=="signal" else 0
		var title:=label(stop.id)
		if stop.kind=="signal":title+="  /  #%d"%owner if owner else "  /  Clear"
		chart._spot(stop.pos,title,caution if owner else INK[stop.kind])
	for v:Dictionary in fleet.values():
		chart._spot(pose(v.id).origin,"#%d%s"%[v.id,"  /  Hold" if v.blocked else ""],caution if v.blocked else Color.WHITE)
