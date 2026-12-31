extends RefCounted
## Directional lines. Parcels exist either at a station, in a batch or on a
## line. The rendered carriers interpolate the same time-stamped manifest.
const Holds=preload("res://scripts/frontier/industry/holds.gd")
const Catalog = preload("res://scripts/frontier/industry/catalog.gd")
const Supply = preload("res://scripts/frontier/industry/life_support.gd")
const Heat = preload("res://scripts/frontier/industry/heat_flow.gd")
const RATES := [15,30,60,120,240]
const LINKS := ["belt","lift","pipe","power"]
const STORAGE := ["tank","manifold","pump"]
const THROUGH := ["depot","junction","tank","manifold","pump"]
const TICK := .5
const WINDOW := 60.
const VAPOUR := {"oxygen_liquid":"oxygen","hydrogen_liquid":"hydrogen"}
var book := Catalog.new()
var cards := book.cards
var items := book.items
var recipes := book.recipes
var machines := {}
var links := {}
# A held drive freezes its parcels. A relief route may still unload
# specific finished goods with idle power, without restarting its job.
var held:={}
var relief_routes:={}
# District controller rebuilds this from physical dependencies, never from
# serialized flags. Exempt drives may only run the recipe it inspected.
var refuge_recipes:={}
# Loaded freight owns receiving space alongside physical line parcels.
# The dispatch node derives these claims from its manifests on demand.
var freight_claims:=Callable()
var shuttle_hold:=Callable()
var _freight_due:={}
var revision := 0
var clock := 0.
var _receivers := {}
var _senders := {}
var _port_map := {}


static func total(stock:Dictionary)->int:
	var count:=0
	for key:String in stock:count+=int(stock[key])
	return count


static func merge(target:Dictionary,stock:Dictionary)->void:
	for key:String in stock:target[key]=int(target.get(key,0))+int(stock[key])


static func take(stock:Dictionary,key:String,count:int)->int:
	var amount:=clampi(count,0,stock.get(key,0))
	if amount>0:
		stock[key]-=amount
		if stock[key]==0:stock.erase(key)
	return amount


func withdraw(id:int,key:String,count:int)->int:
	if id not in machines:return 0
	var m:Dictionary=machines[id]
	if m.get("lashed",false):return 0
	if key==Heat.WATER:Heat.remove(m,count)
	var amount:=take(m.stock,key,count)
	if amount and m.dispatch.has(key):take(m.dispatch,key,amount)
	return amount


func accepts(m:Dictionary,key:String)->bool:
	if key not in items:return false
	if Holds.owns(m):return Holds.valid_solid(items,key)
	if m.get("site_kind","")=="hearth":return key in ["water","life_kit"]
	if m.kind in STORAGE:return items[key].fluid
	if m.kind in ["depot","junction"]:return not items[key].fluid
	if m.kind=="fuel_cell":return key in ["hydrogen","oxygen"]
	if key=="water" and m.has("jacket") and m.jacket.enabled:return true
	if m.recipe=="" or m.kind in ["digger","bore"]:return false
	if m.has("program") and not m.limited and not refuge_recipes.has(m.id):
		for row:Dictionary in m.program:
			if row.calling and recipes[row.recipe].inputs.has(key):return true
	# The radiator can prefetch either called return fluid. Fresh coolant is its output.
	if m.kind=="radiator":return key in recipes[m.recipe].inputs
	return key in recipes[m.recipe].inputs or (key=="coolant" and m.kind!="chemical")


func set_limit(id:int,key:String,limit:int)->bool:
	if id not in machines:return false
	var m:Dictionary=machines[id]
	if (m.kind!="depot" and not Holds.owns(m)) or not Holds.has_box(m) or not accepts(m,key) or limit< -1 or limit>m.capacity:return false
	if limit==-1:m.limits.erase(key)
	else:m.limits[key]=limit
	return true


func compatible_fluid(m:Dictionary,key:String)->bool:
	if m.stock.is_empty() or m.stock.has(key):return true
	# Loading a pad can take the last liquid without emptying its vapour.
	# Refill that same dewar, accounting for gas still taking up space.
	return m.kind=="tank" and VAPOUR.has(key) and m.stock.size()==1 and m.stock.has(VAPOUR[key])


func available_space(id:int,key:String)->int:
	if id not in machines:return 0
	var m:Dictionary=machines[id]
	if not accepts(m,key):return 0
	if Holds.owns(m):return Holds.room(items,m,key)
	var limit:int=m.capacity
	if m.get("site_kind","")=="hearth":limit=2 if key=="water" else 12-int(m.get("opened_kits",0))
	elif m.kind=="depot":limit=m.limits.get(key,m.capacity)
	elif m.kind in STORAGE:
		if not compatible_fluid(m,key):return 0
	elif m.kind=="fuel_cell":limit=mini(limit,int(m.capacity/3.))
	elif key=="water" and m.has("jacket") and m.jacket.enabled:
		limit=2+int(recipes[m.recipe].inputs.get("water",0)) if m.recipe!="" else 2
	elif m.kind not in THROUGH:
		# Leave discrete slots for other ingredients and for blocked byproducts.
		var rule:Dictionary=recipes[m.recipe]
		limit=mini(limit,maxi(3,rule.inputs.get(key,1)*3))
		if m.has("program") and not m.limited and not refuge_recipes.has(m.id):
			var need:=0
			for row:Dictionary in m.program:
				if row.calling:need=maxi(need,recipes[row.recipe].inputs.get(key,0))
			# Prefetch one batch for each called ingredient. Stop ordering
			# when the high mark clears, even while the outlet drains.
			if key!="coolant":limit=mini(m.capacity,need)
		if m.limited and rule.inputs.has(key):
			if m.jobs.is_empty():return 0
			var runs:int=1 if m.run_next else m.jobs[0].remaining
			var remaining:int=rule.inputs[key]*runs-m.batch.get(key,0)
			limit=mini(limit,remaining)
	var room:int=m.capacity-total(m.stock)-maxi(total(m.batch),m.reserved)
	return maxi(0,mini(room,limit-int(m.stock.get(key,0))))


func deposit(id:int,key:String,count:int)->int:
	if count<=0:return 0
	var quantity:=mini(count,available_space(id,key))
	if quantity:
		var stock:Dictionary=machines[id].stock
		stock[key]=int(stock.get(key,0))+quantity
	return quantity


func _queue_cost(m:Dictionary,made:Dictionary={},breakdown:Variant=null)->Dictionary:
	# Reserve earlier products for later recipes at the same station. A
	# subsequent job cannot retroactively pay for an earlier one's inputs.
	var cost:={}
	var jobs:Array=m.jobs
	if m.run_next:
		# Cost the paid cycle, the promoted order, then the remainder.
		# This projection never splits a real order or creates an ID.
		var current:Dictionary=jobs[0]
		jobs=jobs.duplicate()
		jobs[0]={"id":current.id,"recipe":current.recipe,"remaining":1}
		jobs.insert(2,{"id":current.id,"recipe":current.recipe,"remaining":current.remaining-1})
	for i in jobs.size():
		var job:Dictionary=jobs[i]
		var r:Dictionary=recipes[job.recipe]
		for k in r.inputs:
			var amount:int=r.inputs[k]*job.remaining
			if i==0:amount-=m.batch.get(k,0)
			amount-=take(made,k,amount)
			if amount>0:
				cost[k]=int(cost.get(k,0))+amount
				if breakdown!=null:
					breakdown.get_or_add(k,[]).append({"order":job.id,"recipe":job.recipe,"units":amount})
		for k in r.outputs:
			made[k]=int(made.get(k,0))+int(r.outputs[k])*job.remaining
	return cost


func incoming(id:int)->Dictionary:
	var deliveries:={}
	for line in _receivers.get(id,[]):
		if (not line.enabled or (line.kind=="pipe" and line.head<0.)) and not Holds.owns(machines[id]):continue
		for packet in line.packets:
			deliveries[packet.item]=int(deliveries.get(packet.item,0))+1
	return deliveries


func queue_missing(id:int)->Dictionary:
	if id not in machines:return {}
	var m:Dictionary=machines[id]
	var bill:=_queue_cost(m)
	for stock in [m.stock,incoming(id)]:
		for key in stock:take(bill,key,stock[key])
	return bill


# The paid run belongs to the tool already. At the next changeover the
# promoted job, if any, goes ahead of the rest of the active order. Credit
# its predecessor's guaranteed product, never an optional recovery bonus.
func queue_window(id:int)->Dictionary:
	if id not in machines or machines[id].jobs.is_empty():return {}
	var m:Dictionary=machines[id]
	var bill:=_queue_cost(m)
	var head:Dictionary=m.jobs.front()
	var paid:=int(m.progress>0.)
	var runs:int=head.remaining-paid
	var promised:=incoming(id)
	var buffer:=manual_buffer(id)
	if paid:
		merge(promised,recipes[m.recipe].outputs)
		if runs==0 or m.run_next:
			if m.jobs.size()>1:
				head=m.jobs[1]
				runs=head.remaining
			else:head={}
	var room:={}
	var due:={}
	var gap:={}
	var growth:=0
	var recipe:String=head.get("recipe","")
	if runs:
		var rule:Dictionary=recipes[recipe]
		growth=maxi(0,total(rule.outputs)-total(rule.inputs))
		for k in rule.inputs:
			var held:int=m.stock.get(k,0)+promised.get(k,0)
			var need:int=rule.inputs[k]*runs-held
			if need>0:due[k]=need
			if rule.inputs[k]>held:gap[k]=rule.inputs[k]-held
	for key in m.stock:
		var count:int=m.stock[key]
		var reserved:=mini(count,bill.get(key,0))
		var one:int=recipes[recipe].inputs.get(key,0) if runs else 0
		var next:=mini(reserved,maxi(0,one-promised.get(key,0)))
		var order:=mini(reserved,maxi(0,one*runs-promised.get(key,0)))
		room[key]={"next":next,"later":reserved-next,"free":count-reserved,"order":order}
	# The open buffer includes escrow. Only the finished output will occupy
	# slots by the time another run can start. Do not unload for a false jam.
	var space:int=buffer.capacity-buffer.stored-buffer.incoming-m.reserved
	var blocked:=maxi(0,total(gap)+growth-space) if runs else 0
	return {"order":head.get("id",0),"recipe":recipe,"runs":runs,"due":due,"gap":gap,
		"room":room,"blocked":blocked,"space":space,"growth":growth,"promised":promised}


func manual_buffer(id:int)->Dictionary:
	# A running job needs room for its escrow or its output, whichever
	# is larger. Parcels on their way along belts have first claim too.
	var m:Dictionary=machines[id]
	var stored:=total(m.stock)
	var processing:=maxi(total(m.batch),m.reserved)
	var on_way:=total(incoming(id))
	return {"stored":stored,"processing":processing,"incoming":on_way,"capacity":m.capacity,
		"free":maxi(0,m.capacity-stored-processing-on_way)}


func freight_bookings()->Dictionary:
	# The movement tick has its own shared projection. A visitor may act
	# between ticks, immediately after a pickup, recall or partial unload.
	return freight_claims.call() if freight_claims.is_valid() else {}


func freight_reserved(id:int)->Dictionary:
	return freight_bookings().get(id,{})


func manual_space(id:int,key:String,pending:Dictionary={})->int:
	# Belts pace their own deliveries. A visitor on foot can unload for
	# the whole queue, subject to batch, byproduct and parcel reservations.
	if id not in machines or key not in items or items[key].fluid:return 0
	var m:Dictionary=machines[id]
	if Holds.owns(m):
		var staged:=freight_reserved(id).duplicate()
		merge(staged,pending)
		return hold_space(m,key,staged)
	if m.kind=="depot":return _delivery_space(m,key,freight_reserved(id))
	if not m.limited or m.jobs.is_empty():return _delivery_space(m,key)
	var bill:=queue_missing(id)
	if key not in bill:return 0
	var receipts:=incoming(id)
	var room:int=m.capacity-total(m.stock)-total(receipts)-maxi(total(m.batch),m.reserved)-total(pending)
	var next_job:=1 if m.progress>0. and (m.jobs[0].remaining==1 or m.run_next) else 0
	if next_job<m.jobs.size():
		var next:Dictionary=recipes[m.jobs[next_job].recipe]
		# Leave the active order enough space for missing ingredients and
		# any net increase in parcel count when the tool ejects its output.
		room-=maxi(0,total(next.outputs)-total(next.inputs))
		for k in next.inputs:
			if k!=key:room-=maxi(0,next.inputs[k]-m.stock.get(k,0)-receipts.get(k,0)-pending.get(k,0))
	return clampi(room,0,maxi(0,bill[key]-pending.get(key,0)))


func deliver_manual(id:int,key:String,n:int)->int:
	if n<1:return 0
	var count:=mini(n,manual_space(id,key))
	if count:
		var m:Dictionary=machines[id]
		m.stock[key]=int(m.stock.get(key,0))+count
	return count


func _queue_hold(m:Dictionary,key:String,bills:Dictionary)->int:
	if not bills.has(m.id):bills[m.id]=_queue_cost(m)
	var required:int=bills[m.id].get(key,0)
	# The active tool may be waiting on a different ingredient. Protect
	# the full bill for this input even when the buffer is almost full.
	if key in recipes[m.recipe].inputs:return required
	return mini(int(m.capacity/3.),required)


func dispatchable(id:int,key:String)->int:
	var m:Dictionary=machines[id]
	var count:int=m.stock.get(key,0)
	if count and shuttle_hold.is_valid() and Holds.owns(m):count=maxi(0,count-int(shuttle_hold.call(id,key)))
	return count

func outbound_stock(m:Dictionary,key:String,filter:="")->int:
	# Trace an existing connection without making a reservation. Present
	# the same free quantity the dispatch loop could transfer right now.
	var bills:={}
	if not _offers(m,key,filter,bills):return 0
	var units:=dispatchable(m.id,key)
	if bills.has(m.id):
		units=maxi(0,units-_queue_hold(m,key,bills))
		if key not in recipes[m.recipe].outputs:units=mini(units,m.dispatch.get(key,0))
	return units


func _offers(m:Dictionary,key:String,filter:="",bills:Dictionary={})->bool:
	if key==Heat.WATER and m.has("jacket"):return true
	# Finished tray output already receives a dispatch tag. A purifier
	# also takes fines as feed, including when the tray is switched off.
	if Holds.owns(m):return Holds.valid_solid(items,key) and (not m.stock.has(key) or dispatchable(m.id,key)>0)
	if m.kind in THROUGH:return true
	if m.kind=="oxy_station":return key=="water"
	if m.get("site_kind","")=="hearth":return key=="spent_kit"
	if m.kind=="fuel_cell":return key=="water"
	if m.recipe=="":return false
	# The cold plant shares an inventory between incoming gas and the
	# finished liquid. Only a dedicated gas line can tap the feed side.
	if m.kind=="cold" and key in ["oxygen","hydrogen"]:return filter==key
	if m.limited and m.jobs.is_empty() and m.dispatch.get(key,0)>0:
		# This finished recipe is still displayed, but no more runs will
		# consume its ingredients. Release unused earlier output.
		return true
	if m.limited and not m.jobs.is_empty() and m.dispatch.get(key,0)>0:
		# Hold local intermediates for the next tool change. Very large
		# orders can still spill excess to a connected depot.
		# Every outlet shares one cost projection for this movement tick.
		# Dispatch changes the stock, never the outstanding jobs.
		# After a tool change an old output may double as a new input.
		# Each withdrawal consumes its dispatch tag too.
		return m.stock.get(key,0)>_queue_hold(m,key,bills)
	# A completed order may leave output in the buffer while the station
	# starts another process. Never ship an input back to its own supplier.
	if m.dispatch.get(key,0)>0 and not recipes[m.recipe].inputs.has(key):return true
	return key in recipes[m.recipe].outputs or key=="spent_coolant"


func port(id:int,kind:String,outlet:bool)->Vector3:
	if id not in machines:return Vector3.ZERO
	return port_position(machines[id],kind,outlet)

func port_position(m:Dictionary,kind:String,outlet:bool)->Vector3:
	var size:Vector3=m.size
	var sign_x:=1. if outlet else -1.
	var point:=Vector3(size.x*.5*sign_x,minf(1.05,size.y*.5),0.)
	if m.get("site_kind")=="pad":point.z=8.45
	if kind=="pipe":point=Vector3(size.x*.5*sign_x,minf(1.62,size.y*.64),size.z*.24)
	# String the drop above the lane. The rear ceramic standoff keeps a
	# default span clear of a suit and rover even at maximum cable sag.
	if kind=="power":
		point=Vector3(size.x*-.3,maxf(4.45,size.y+.54),-size.z*.35)
		if m.kind=="pylon":point=Vector3.UP*7.
		elif m.kind=="consumer":
			# Roof bushings serve enclosed rooms and drive-through docks.
			# Open flight decks need a free-standing service mast to one side.
			match m.get("site_kind",""):
				"hopper":point=Vector3(3.44,4.45,-2.38)
				"pad":point=Vector3(10.8,5.4,-10.8)
				"telemetry","assembly_hall":point=Vector3(-size.x*.44,maxf(4.45,size.y+.4),-size.z*.45)
				_:point=Vector3(0.,maxf(3.2,size.y+.4),0.)
	return m.pos+point.rotated(Vector3.UP,m.yaw)


# Port hardware belongs to the station. A separator may run a gas order
# first and make solids next. It needs both outlets before either starts.
# Runtime acceptance and dispatch remain specific to the active job.
func _ports(kind:String)->Dictionary:
	if _port_map.has(kind):return _port_map[kind]
	var ports:={"source":{},"sink":{},"solid_in":false,"solid_out":false,"fluid_in":false,"fluid_out":false}
	for r:Dictionary in recipes.values():
		if r.maker!=kind:continue
		for key in r.inputs:
			ports.sink[key]=true
			ports["fluid_in" if items[key].fluid else "solid_in"]=true
		for key in r.outputs:
			ports.source[key]=true
			ports["fluid_out" if items[key].fluid else "solid_out"]=true
	_port_map[kind]=ports
	return ports

func has_port(id:int,kind:String,outlet:bool)->bool:
	if id not in machines or kind not in LINKS:return false
	return has_fitting(machines[id],kind,outlet)

func has_fitting(m:Dictionary,kind:String,outlet:bool)->bool:
	if m.kind=="field_crate":return false
	if kind=="power":return true
	if Holds.owns(m):return kind in ["belt","lift"]
	if m.kind=="oxy_station":return outlet and kind=="pipe"
	if m.get("site_kind","")=="hearth":return not outlet or kind!="pipe"
	if m.kind=="consumer":return false
	if kind=="pipe" and m.has("jacket"):return true
	if m.kind in STORAGE or m.kind in ["fuel_cell","radiator"]:return kind=="pipe"
	if m.kind in ["digger","bore"]:return outlet and kind!="pipe"
	if m.kind in ["depot","junction"]:return kind!="pipe"
	if m.recipe=="":return false
	if kind=="pipe" and m.kind!="chemical":return true # coolant supply and return
	var p:=_ports(m.kind)
	if kind=="pipe":return p.fluid_out if outlet else p.fluid_in
	return p.solid_out if outlet else p.solid_in


func path(kind:String,a:int,b:int,via:Array=[])->PackedVector3Array:
	if a not in machines or b not in machines:return PackedVector3Array()
	var p:=port(a,kind,true)
	var q:=port(b,kind,false)
	var points:=PackedVector3Array([p])
	if not via.is_empty():
		for v in via:
			if v is Vector3 and v.is_finite() and points[-1].distance_to(v)>.05:points.append(v)
	elif kind=="power":
		var distance:=p.distance_to(q)
		if machines[a].kind=="pylon" and machines[b].kind=="pylon":
			p=machines[a].pos+Vector3.UP*7.
			q=machines[b].pos+Vector3.UP*7.
			points[0]=p
		for i in range(1,7):
			var t:=float(i)/7.
			points.append(p.lerp(q,t)-Vector3.UP*minf(distance*.035,.65)*sin(t*PI))
	else:
		var d1:=Vector3.RIGHT.rotated(Vector3.UP,machines[a].yaw)
		var d2:=Vector3.LEFT.rotated(Vector3.UP,machines[b].yaw)
		var travel:=p.direction_to(q)
		var start:=p+d1*minf(.95,p.distance_to(q)*.25)
		var end:=q+d2*minf(.95,p.distance_to(q)*.25)
		if p.distance_to(q)>1.2:
			points.append(start)
			if d1.dot(travel)<-.25 or d2.dot(-travel)<-.25:
				# Walk a reversed pair around the rear of the machine footprints.
				var side:=Vector3.UP.cross(d1)
				if side.dot(travel)<0:side*=-1.
				var offset:=maxf(machines[a].size.z,machines[b].size.z)*.5+1.
				points.append(start+side*offset)
				points.append(end+side*offset)
			if kind=="lift" and absf(start.y-end.y)>.1:
				var elbow:=points[-1].lerp(end,.5)
				elbow.y=start.y
				points.append(elbow)
				elbow.y=end.y
				points.append(elbow)
			points.append(end)
	if points[-1].distance_to(q)>.05:points.append(q)
	return points


static func distance(points:PackedVector3Array)->float:
	var value:=0.
	for i in range(1,points.size()):value+=points[i-1].distance_to(points[i])
	return value


func link_cost(kind:String,a:int,b:int,tier:int=1,via:Array=[])->Dictionary:
	var hose:bool=kind=="pipe" and machines.get(a,{}).get("kind")=="oxy_station"
	return material_cost(kind,distance(path(kind,a,b,via)),tier,hose)


static func material_cost(kind:String,length:float,tier:int=1,hose:=false)->Dictionary:
	var bill:={}
	match kind:
		"power":bill["wire"]=maxi(1,ceili(length/60.))
		"pipe":bill["cable" if hose else "tube"]=maxi(1,ceili(length/24.))
		"belt","lift":
			bill["plate"]=maxi(1,ceili(length/24.))
			if kind=="lift":bill["wire"]=1
	if tier>1 and kind!="power":
		for i in range(1,mini(tier,5)):
			var material:String=["","wire","gear","circuit","superalloy"][i]
			bill[material]=bill.get(material,0)+maxi(1,ceili(length/48.))
	return bill


func span_limit(kind:String,a:int,b:int)->float:
	if kind!="power":return 240.
	if machines[a].kind=="substation" and machines[b].kind=="substation":return 2401.
	return 1401. if machines[a].kind in ["pylon","substation"] and machines[b].kind in ["pylon","substation"] else 185.

func can_wire(kind:String,a:int,b:int,filter:String="",tier:int=1,via:Array=[],replace:int=0)->String:
	if a==b:return "Choose two different installations"
	if a not in machines or b not in machines:return "Select a machine at both ends"
	if kind not in LINKS or tier<1 or tier>5:return "Unknown line or tier"
	if not has_port(a,kind,true):return "No compatible output port here"
	if not has_port(b,kind,false):return "No compatible input port here"
	if filter!="":
		if filter not in items or kind=="power" or items[filter].fluid!=(kind=="pipe"):return "Wrong cargo type for this line"
		var source:Dictionary=machines[a]
		var dest:Dictionary=machines[b]
		# A fitted accessory keeps its physical port when switched off.
		# Live transfers still require an open intake and actual output.
		var jacket:bool=filter=="water" and dest.has("jacket")
		var tray:bool=filter=="mineral_fines" and source.has("sieve")
		if not jacket and not accepts(dest,filter) and not _ports(dest.kind).sink.has(filter):
			return "Destination cannot receive "+items[filter].name
		if not tray and not _offers(source,filter,filter) and (source.kind in ["digger","bore"] or not _ports(source.kind).source.has(filter)):
			return "Source does not produce "+items[filter].name
	for point in via:
		if not point is Vector3 or not point.is_finite():return "Invalid route point"
	if via.size()>64:return "Add a relay after 64 route points"
	var points:=path(kind,a,b,via)
	var length:=distance(points)
	var limit:=span_limit(kind,a,b)
	if length<.1:return "Leave room between ports"
	if length>limit:return "Span exceeds %d m • place a relay" % floori(limit)
	if kind=="belt":
		for i in range(1,points.size()):
			var v:=points[i]-points[i-1]
			if absf(v.y)>maxf(.25,Vector2(v.x,v.z).length()*.8):return "Grade too steep • fit a lift"
	for line:Dictionary in links.values():
		if line.id==replace or line.kind!=kind:continue
		if kind=="power" and line.a==b and line.b==a:return "Power line already present"
		if line.a==a and line.b==b and line.filter==filter:return "Link already present"
	return ""


func wire(id:int,kind:String,a:int,b:int,filter:String="",tier:int=1,via:Array=[])->String:
	if id in links or id in machines or id<1:return "Line ID already in use"
	var error:=can_wire(kind,a,b,filter,tier,via)
	if error!="":return error
	var line:={"id":id,"kind":kind,"a":a,"b":b,"filter":filter,"tier":tier,"via":via.duplicate(),
		"enabled":true,"priority":1,"packets":[],"status":"Ready","rate":0.,"credit":1.,
		"history":[],"full":false,"delivered":0,"medium":"","flow":0.,"loss":0.}
	links[id]=line
	_profile(line)
	_index()
	if kind=="pipe":_balance_water(a)
	return ""


static func performance(kind:String,length:float,tier:int)->Dictionary:
	var speed:float=(3. if kind=="pipe" else 1.8)*pow(1.48,tier-1)
	var transit:=maxf(TICK,length/speed)
	var rate:int=RATES[tier-1]
	return {"speed":speed,"transit":transit,"limit":rate,"slots":maxi(1,ceili(transit*rate/60.)+1)}

func _profile(line:Dictionary)->void:
	line.path=path(line.kind,line.a,line.b,line.via)
	line.length=distance(line.path)
	line.cost=link_cost(line.kind,line.a,line.b,line.tier,line.via)
	line.merge(performance(line.kind,line.length,line.tier),true)
	var rise:=0.
	for point:Vector3 in line.path:rise=maxf(rise,point.y-line.path[0].y)
	line.head=(84. if machines[line.a].kind=="pump" else 12.)-rise
	if line.kind=="power":
		var trunk:bool=machines[line.a].kind in ["pylon","substation"] and machines[line.b].kind in ["pylon","substation"]
		var header:bool=machines[line.a].kind in ["solar_tower","reactor_hall"] or machines[line.b].kind in ["solar_tower","reactor_hall"]
		line.limit=360 if trunk else 192 if header else 64
		for id in [line.a,line.b]:
			if machines[id].kind=="substation":line.limit=mini(line.limit,machines[id].get("feeder",192))
		line.loss=minf(.25,line.length*(.000028 if trunk else .00019))


func _index()->void:
	_senders.clear()
	_receivers.clear()
	for line:Dictionary in links.values():
		if line.kind=="power":continue
		if not _senders.has(line.a):_senders[line.a]=[]
		if not _receivers.has(line.b):_receivers[line.b]=[]
		_senders[line.a].append(line)
		_receivers[line.b].append(line)
	revision+=1


func unwire(id:int)->Dictionary:
	var refunds:={}
	if id in links:
		var source:int=links[id].a if links[id].kind=="pipe" else 0
		for packet:Dictionary in links[id].packets:refunds[packet.item]=int(refunds.get(packet.item,0))+1
		links.erase(id)
		_index()
		if source:_balance_water(source)
	return refunds


func upgrade(id:int,tier:int)->String:
	if id not in links:return "Unknown line"
	var line:Dictionary=links[id]
	if line.kind=="power" or tier<=line.tier or tier>5:return "Select a higher cargo tier"
	# Keep the installed path and each parcel's physical position. Fresh
	# loads must never appear to overtake cargo sent at the old speed.
	line.tier=tier
	line.cost=link_cost(line.kind,line.a,line.b,tier,line.via)
	line.merge(performance(line.kind,line.length,tier),true)
	retime(line)
	revision+=1
	return ""


func route_change(line:Dictionary,flip:bool)->Dictionary:
	var proposal:=line.duplicate()
	proposal.via=[]
	if flip:
		proposal.a=line.b
		proposal.b=line.a
		if not line.get("automatic",line.via.is_empty()):
			proposal.via=line.via.duplicate()
			proposal.via.reverse()
	return proposal


func preview_change(proposal:Dictionary)->String:
	var line:Dictionary=links[proposal.id]
	if line.kind=="power":return "Power is bidirectional"
	if line.a!=proposal.a:
		for packet:Dictionary in line.packets:
			if not accepts(machines[proposal.b],packet.item):return "Empty the line before reversing it"
	_profile(proposal)
	if proposal.slots<line.packets.size():return "Wait for cargo to clear the shorter route"
	return ""


func apply_change(proposal:Dictionary)->void:
	# The UI and construction ledger must both accept this change first.
	# Keep the shared line dictionary, parcel order and delivery statistics.
	var line:Dictionary=links[proposal.id]
	var flip:bool=line.a!=proposal.a
	line.merge(proposal,true)
	if flip:line.packets.reverse()
	retime(line,flip)
	if flip:
		line.history.clear()
		line.rate=0.
		line.erase("water_share")
		line.erase("water_credit")
	_index()
	if line.kind=="pipe":
		if flip:_balance_water(line.b)
		_balance_water(line.a)

func retime(line:Dictionary,flip:=false)->void:
	for packet:Dictionary in line.packets:
		var t:=clampf((clock-packet.sent)/packet.duration,0.,1.)
		packet.duration=line.transit
		packet.sent=clock-(1.-t if flip else t)*packet.duration


func reverse(id:int)->String:
	if id not in links:return "Unknown line"
	var proposal:=route_change(links[id],true)
	var error:=can_wire(proposal.kind,proposal.a,proposal.b,proposal.filter,proposal.tier,proposal.via,id)
	if error!="":return error
	error=preview_change(proposal)
	if error!="":return error
	apply_change(proposal)
	return ""


func _line_held(line:Dictionary)->bool:
	if held.has(line.b):return true
	if not held.has(line.a):return false
	# A finite job may finish and select a suspended recipe while its
	# last output is still on the belt. Let only already dispatched
	# ingredients reach an authorised drive. Never restart the sender
	# or advance a mixed load containing unrelated work.
	if line.packets.is_empty():return true
	var inputs:Dictionary=relief_routes.get(line.id,{})
	for packet:Dictionary in line.packets:
		if not inputs.has(packet.item):return true
	return false

func _relief_output(m:Dictionary)->bool:
	if relief_routes.is_empty() or m.get("dispatch",{}).is_empty():return false
	var bills:={}
	for line:Dictionary in _senders.get(m.id,[]):
		if not line.enabled or held.has(line.b) or line.full:continue
		if not line.packets.is_empty() and _line_held(line):continue
		for item in relief_routes.get(line.id,{}):
			if m.dispatch.get(item,0)<=0 or m.stock.get(item,0)<=0:continue
			if _offers(m,item,line.filter,bills) and _delivery_space(machines[line.b],item)>0:return true
	return false

func _arrive(m:Dictionary,inputs:Array)->void:
	var start:int=m.receive_index
	for i in inputs.size():
		var idx:=(start+i)%inputs.size()
		var line:Dictionary=inputs[idx]
		if line.packets.is_empty():continue
		if line.medium==Heat.WATER:
			# Insulation reduces loss per second. Distance, blocked
			# outlets and disabled lines all cost real time in transit.
			var retention:=pow(1.-.003/line.tier,TICK)
			for packet:Dictionary in line.packets:
				if packet.has("heat_kj"):packet.heat_kj*=retention
		if _line_held(line) or not line.enabled or (line.kind=="pipe" and line.head<0):
			for packet:Dictionary in line.packets:packet.sent+=TICK
			continue
		while not line.packets.is_empty():
			var p:Dictionary=line.packets.front()
			if clock<p.sent+p.duration:break
			if not _receive(m,p.item):
				line.full=true
				break
			if p.item==Heat.WATER:Heat.receive(m,p.get("heat_kj",0.))
			line.packets.pop_front()
			line.full=false
			line.delivered+=1
			line.history.append(clock)
			while not m.arrivals.is_empty() and m.arrivals[0][0]<=clock-WINDOW:m.arrivals.pop_front()
			m.arrivals.append([clock,p.item])
			if p.item=="water" and m.get("site_kind","")=="hearth":m.life.inlet=line.id
			m.receive_index=idx+1
			if line.packets.is_empty():line.medium=""

func _receive(m:Dictionary,key:String)->bool:
	if Holds.owns(m):
		# A parcel dispatched before an intake edit keeps its berth.
		if Holds.room(items,m,key,{},false)<=0:return false
		m.stock[key]=int(m.stock.get(key,0))+1
		return true
	if deposit(m.id,key,1)>0:return true
	# The limit applies to dispatch. A shipment already on a belt owns
	# a physical berth even if the operator later stops intake.
	if m.kind=="depot" and accepts(m,key) and total(m.stock)<m.capacity:
		m.stock[key]=int(m.stock.get(key,0))+1
		return true
	# An order can change while a paid parcel is moving. It still owns
	# space in the station's intake. Leave it recoverable there instead
	# of blocking a mixed belt in front of the next recipe's inputs.
	if m.recipe=="" or m.kind in THROUGH:return false
	if m.capacity<=total(m.stock)+maxi(total(m.batch),m.reserved):return false
	m.stock[key]=int(m.stock.get(key,0))+1
	return true


# A half-full stack holds only its own product. Count all inbound goods,
# including parcels still travelling on temporarily paused conveyors.
func hold_space(m:Dictionary,key:String,claims:Dictionary={})->int:
	var due:=claims.duplicate()
	for line:Dictionary in _receivers.get(m.id,[]):
		for parcel:Dictionary in line.packets:
			due[parcel.item]=int(due.get(parcel.item,0))+1
	return Holds.room(items,m,key,due)

func _delivery_space(dest:Dictionary,item:String,bookings:Dictionary={})->int:
	if Holds.owns(dest):
		if not dest.get("feed",true) or dest.get("clamped",false):return 0
		return hold_space(dest,item,_freight_due.get(dest.id,bookings))
	var free:=available_space(dest.id,item)
	if free<=0:return 0
	# Count incoming parcels as reservations, including parallel feeders.
	# The final run of a finite order must not fill a belt with leftovers.
	var room:int=dest.capacity-total(dest.stock)-maxi(total(dest.batch),dest.reserved)
	var claimed:Dictionary=_freight_due.get(dest.id,bookings)
	if not claimed.is_empty():
		if dest.kind=="tank" and not claimed.has(item):return 0
		room-=total(claimed)
		free-=int(claimed.get(item,0))
	for line in _receivers.get(dest.id,[]):
		if not line.enabled:continue
		room-=line.packets.size()
		for packet in line.packets:
			if packet.item==item:free-=1
			elif dest.kind in STORAGE:return 0
	return maxi(0,mini(room,free))


func _stage_part(m:Dictionary,line:Dictionary,dest:Dictionary)->String:
	# A long queue can reserve many different products in one machine.
	# Use a two-way depot as temporary storage only when those reservations
	# stop the next run. Leave hand-delivered parts and active inputs alone.
	if not m.limited or m.jobs.is_empty() or m.dispatch.is_empty() or m.progress>0.:return ""
	if line.kind=="pipe" or dest.kind!="depot" or not dest.enabled or not dest.powered:return ""
	var recipe:Dictionary=recipes[m.recipe]
	if m.capacity-total(m.stock)>=maxi(total(recipe.inputs),total(recipe.outputs)):return ""
	if queue_window(m.id).blocked<=0:return ""
	for key:String in m.stock:
		if key in recipe.inputs or items[key].fluid or not m.dispatch.get(key,0):continue
		if line.filter!="" and line.filter!=key:continue
		if _delivery_space(dest,key)==0:continue
		for back in _receivers.get(m.id,[]):
			if back.a!=dest.id or not back.enabled or back.kind=="pipe":continue
			if back.filter=="" or back.filter==key:return key
	return ""


func _water_outlets(id:int)->Array:
	var outlets:=[]
	if id not in machines or machines[id].kind not in ["oxy_station","manifold","tank","pump"]:return outlets
	for line:Dictionary in _senders.get(id,[]):
		if line.kind!="pipe" or line.filter not in ["","water"]:continue
		if accepts(machines[line.b],"water"):outlets.append(line)
	return outlets


func _balance_water(id:int)->void:
	# When a third hose is added to a 25/75 pair, give the new hose
	# an equal branch and retain the old 1:3 ratio for the remainder.
	# A deliberately closed valve must survive unrelated topology edits.
	var outlets:=_water_outlets(id)
	var count:=0
	var total_weight:=0
	for line:Dictionary in outlets:
		if line.has("water_share"):
			count+=1
			total_weight+=line.water_share
	if not count or (count==outlets.size() and total_weight==100):return
	var extra:=maxi(1,roundi(100./count))
	total_weight+=extra*(outlets.size()-count)
	if total_weight==0:return
	var balance:=100
	for line:Dictionary in outlets:
		var weight:int=line.get("water_share",extra)
		var value:=roundi(float(balance*weight)/total_weight) if total_weight else 0
		line.water_share=value
		line.water_credit=0
		balance-=value
		total_weight-=weight


func water_split(line_id:int,percent:int)->bool:
	if percent<0 or percent>100 or not links.has(line_id):return false
	var chosen:Dictionary=links[line_id]
	var outlets:=_water_outlets(chosen.a)
	if not outlets.has(chosen):return false
	if outlets.size()==1 and percent not in [0,100]:return false
	# Keep the valve on the physical pipe. Give the selected branch its
	# requested share and divide the remainder evenly across its siblings.
	var left:=100-percent
	var n:=outlets.size()-1
	for line:Dictionary in outlets:
		line.water_credit=0
		if line.id==line_id:
			line.water_share=percent
			continue
		line.water_share=ceili(float(left)/n)
		left-=line.water_share
		n-=1
	return true


func _meter_water(m:Dictionary,outputs:Array)->bool:
	var controlled:=false
	var fresh:=false
	for line:Dictionary in outputs:
		if line.has("water_share"):controlled=true
		elif line.kind=="pipe" and line.filter in ["","water"]:fresh=true
	if not controlled:return false
	if fresh:_balance_water(m.id)
	# Smooth weighted round-robin also works for low-flow sources that
	# seldom have more than one parcel on hand. Closed branches never
	# siphon a packet even when all other receivers are full.
	while m.stock.has("water"):
		var best:={}
		var sum:=0
		for line:Dictionary in outputs:
			var share:int=line.get("water_share",0)
			if share<=0 or held.has(line.b) or not line.enabled or line.full or line.head<0.:continue
			if line.credit<1. or line.packets.size()>=line.slots:continue
			if line.filter not in ["","water"] or line.medium not in ["","water"]:continue
			if _delivery_space(machines[line.b],"water")<=0:continue
			line.water_credit+=share
			sum+=share
			if best.is_empty() or line.water_credit>best.water_credit:best=line
		if best.is_empty():break
		best.water_credit-=sum
		withdraw(m.id,"water",1)
		best.medium="water"
		best.packets.append({"item":"water","sent":clock,"duration":best.transit})
		best.credit-=1.
	return true


func _send(m:Dictionary,outputs:Array,bills:Dictionary={})->void:
	if m.get("lashed",false) or (Holds.owns(m) and not m.get("release",true)):return
	var unloading:=held.has(m.id)
	var metered:bool=not unloading and m.stock.has("water") and _meter_water(m,outputs)
	if m.stock.is_empty():return
	var start:int=m.send_index
	for priority in 4:
		for i in outputs.size():
			var idx:=(start+i)%outputs.size()
			var line:Dictionary=outputs[idx]
			if line.priority!=priority or held.has(line.b) or not line.enabled or line.full:continue
			if unloading and not line.packets.is_empty() and _line_held(line):continue
			if line.kind=="pipe" and line.head<0:continue
			var dest:Dictionary=machines[line.b]
			while line.credit>=1. and line.packets.size()<line.slots:
				var key:=""
				var candidates:Array=m.stock.keys()
				for j in candidates.size():
					var item:String=candidates[(m.item_index+j)%candidates.size()]
					if metered and item=="water":continue
					if unloading and (not relief_routes.get(line.id,{}).has(item) or m.dispatch.get(item,0)<=0):continue
					if not _offers(m,item,line.filter,bills) or items[item].fluid!=(line.kind=="pipe"):continue
					if line.filter!="" and line.filter!=item:continue
					if line.medium!="" and line.medium!=item:continue
					if not accepts(dest,item):continue
					if _delivery_space(dest,item)<=0:continue
					key=item
					m.item_index+=j+1
					break
				if key=="" and not unloading:key=_stage_part(m,line,dest)
				if key=="":break
				var packet:={"item":key,"sent":clock,"duration":line.transit}
				if key==Heat.WATER:packet.heat_kj=Heat.per_unit(m)
				withdraw(m.id,key,1)
				if line.kind=="pipe":line.medium=key
				line.packets.append(packet)
				line.credit-=1.
				m.send_index=idx+1
			if m.stock.is_empty():return


func _idle_status(line:Dictionary,bills:Dictionary={})->String:
	var source:Dictionary=machines[line.a]
	var receiver:Dictionary=machines[line.b]
	if not source.enabled:return "Source paused"
	if not source.get("release",true):return "Outlet closed"
	if not receiver.get("feed",true):return "Intake closed"
	if not Holds.has_box(source) or not Holds.has_box(receiver):return "Waiting for container"
	if not source.powered:return "No source power"
	if line.get("water_share",100)==0 and line.filter in ["","water"]:return "Water valve closed"
	if receiver.limited and receiver.jobs.is_empty():return "Destination order complete"
	var blocked:=""
	for key:String in source.stock:
		# A press can be carrying ore between frame batches. Only eligible
		# outbound products are evidence of a blocked output.
		if Holds.owns(source) and source.stock[key]>0 and not dispatchable(source.id,key):
			blocked="Reserved for shuttle"
			continue
		if not _offers(source,key,line.filter,bills) or items[key].fluid!=(line.kind=="pipe"):continue
		if line.filter!="" and line.filter!=key:
			if blocked=="":blocked="Waiting for "+str(items[line.filter].name)
			continue
		if line.medium!="" and line.medium!=key:
			blocked="Different fluid in pipe"
			continue
		if not accepts(receiver,key):
			blocked="Receiver cannot use "+str(items[key].name)
			continue
		if available_space(receiver.id,key)<=0:
			blocked="Receiving buffer full"
			if receiver.kind in STORAGE and not compatible_fluid(receiver,key):
				blocked="Contains "+str(items[receiver.stock.keys().front()].name)
			if (receiver.kind=="depot" or Holds.owns(receiver)) and receiver.limits.has(key) and receiver.stock.get(key,0)>=receiver.limits[key]:
				blocked="%s intake limit · %d"%[items[key].name,receiver.limits[key]]
			continue
		if _freight_due.has(receiver.id) and _delivery_space(receiver,key)<=0:
			blocked="Space reserved for freight"
			continue
		return "Queued for pickup"
	if blocked!="":return blocked
	if _stage_part(source,line,receiver)!="":return "Staging at depot"
	if source.limited and source.jobs.is_empty():return "Source order complete"
	if source.kind=="oxy_station" and line.kind=="pipe":return Supply.melt_note(source)
	if source.running or not source.batch.is_empty():return "Waiting for next batch"
	return "Waiting for cargo"


func _move()->void:
	var bills:={}
	for id:int in _receivers:_arrive(machines[id],_receivers[id])
	if freight_claims.is_valid() and not _senders.is_empty():_freight_due=freight_claims.call()
	for id:int in _senders:
		var m:Dictionary=machines[id]
		if m.powered and m.enabled and not m.stock.is_empty():_send(m,_senders[id],bills)
	for line:Dictionary in links.values():
		if line.kind=="power":continue
		while not line.history.is_empty() and line.history.front()<=clock-WINDOW:line.history.pop_front()
		line.rate=float(line.history.size())
		line.credit=minf(maxf(1.,TICK*line.limit/60.),line.credit+TICK*line.limit/60.)
		if _line_held(line):line.status="District in refuge"
		elif not line.enabled:line.status="Closed"
		elif line.kind=="pipe" and line.head<0:line.status="Insufficient head • fit a booster"
		elif line.full:line.status="Buffer blocked"
		elif not line.packets.is_empty():line.status="In transit"
		else:line.status=_idle_status(line,bills)
	_freight_due={}
