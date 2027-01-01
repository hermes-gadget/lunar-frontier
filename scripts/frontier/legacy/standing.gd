extends RefCounted
## Live readings only. Inspection, printing and navigation never advance
## the watch or book freight. Only the clock in projects.gd may do that.
const C:=preload("res://scripts/frontier/legacy/charters.gd")
const Record:=preload("res://scripts/frontier/legacy/record.gd")
const DEPTH:=8.
const CLEARANCE:=20.
const CROSS:=300.

static func present(w:Node,key:String,id:int)->bool:
	return id>1 and w.works.sites.get(id,{}).get("kind")==C.ANCHORS[key]

static func underground(w:Node,p:Vector3)->bool:
	return w.geo.height(p.x,p.z)-p.y>=DEPTH

static func room_above(w:Node,p:Vector3)->bool:
	# Keep the motors under open sky. A relay on a gantry is also valid.
	if w.geo.height(p.x,p.z)>p.y+2.:return false
	for other:Dictionary in w.works.sites.values():
		if other.pos.y<=p.y+3. or other.pos.y>p.y+34.:continue
		if Vector2(other.pos.x-p.x,other.pos.z-p.z).length()<CLEARANCE*.5:return false
	return true

static func issue(w:Node,key:String,id:int)->String:
	if not present(w,key,id):return "Select a "+C.SITE_NAMES[key]+" for this project."
	var p:Vector3=w.works.sites[id].pos
	if key=="vault" and not underground(w,p):return "Hearth needs 8 m of cover. Choose an underground site."
	if key=="array" and not room_above(w,p):return "Use a relay with clear sky and no raised structures overhead."
	return ""

static func candidates(w:Node,key:String)->Array:
	var sites:=[]
	for site:Dictionary in w.works.sites.values():
		if site.kind!=C.ANCHORS[key]:continue
		var d:float=w.actor.position.distance_squared_to(site.pos)
		sites.append({"id":site.id,"d":d})
	sites.sort_custom(func(a,b):return a.d<b.d if a.d!=b.d else a.id<b.id)
	return sites

static func _goal(read:Dictionary,label:String,actual:int,target:int,unit:="")->void:
	read.rows.append([label,"%d / %d%s"%[actual,target,unit],actual>=target])
	if actual<target and not read.issue:read.issue=label+"   ·   "+str(target-actual)+unit+" to go"

static func _flag(read:Dictionary,label:String,on:bool,hint:String)->void:
	read.rows.append([label,"Ready" if on else "Check",on])
	if not on and not read.issue:read.issue=hint

static func _vault(w:Node,id:int,tier:int,read:Dictionary)->void:
	var d=w.districts
	var pressurised:bool=w.hab.working(id) and not d.paused(id)
	_flag(read,"Air and crew watch",pressurised,"Restore pressure and resume the district watch.")
	var plan:Dictionary=d.town.floorplan(id)
	var spaces:=0
	for room:int in plan.rooms:
		if not w.hab.pressure_piece(room):continue
		if underground(w,w.hab.pieces[room].pos):spaces+=1
	var people:int=d.members(id).size()
	var goal:Array=C.TOWN[tier]
	_goal(read,"Rooms below rock",spaces,goal[1])
	_goal(read,"Residents on site",people,goal[0])
	_goal(read,"Beds and mess seats",mini(plan.beds,plan.seats),goal[0])
	if tier>0:
		var clinic:bool=plan.sites.has("clinic") and plan.sites.has("greenhouse")
		_flag(read,"Clinic and crops",clinic,"Link a recovery cot and cultivation rack to the main aisle.")
	if tier==2:_flag(read,"Research",plan.sites.has("lab"),"Fit an analysis bench or connect a working lab.")
	read.facts="%d residents   /   %d spaces under rock"%[people,spaces]

static func _total(line:Dictionary)->int:
	var units:int=line.delivered
	for n:int in line.get("returned",{}).values():units+=n
	for call:Dictionary in line.get("calls",[]):units+=int(call.get("delivered",0))
	return mini(Record.LIMIT,units)

# Build a connected component through stops where passengers can change.
# Path signals, road traffic and disconnected passenger loops do not count.
static func railway(w:Node,id:int)->Dictionary:
	var d=w.freight.transit
	var network:={"stops":{},"meters":{},"length":0.}
	if not d or not w.works.power(id):return network
	var stock:={}
	for v:Dictionary in d.fleet.values():
		if not v.recall:stock[v.line]=true
	var links:={}
	var ports:={}
	for line:Dictionary in d.lines.values():
		if line.kind!="station" or not line.enabled or line.id not in stock:continue
		if not w.works.power(line.a) or not w.works.power(line.b):continue
		var stops:=[line.a,line.b]
		for call:Dictionary in line.get("calls",[]):
			if w.works.power(call.id):stops.append(call.id)
		ports[line.id]=stops
		for stop:int in stops:links.get_or_add(stop,[]).append(line.id)
	var waiting:=[id]
	while waiting:
		var stop:int=waiting.pop_back()
		if stop in network.stops:continue
		network.stops[stop]=true
		for route:int in links.get(stop,[]):
			if route in network.meters:continue
			var line:Dictionary=d.lines[route]
			network.meters[route]=[mini(Record.LIMIT,line.get("passengers",0)),_total(line)]
			network.length+=line.length
			waiting.append_array(ports[route])
	return network

static func sample_trains(q:Dictionary,meters:Dictionary)->void:
	# Take a baseline at installation and on every new connection. Lifetime
	# counters already on a route are never retroactive programme receipts.
	for id:int in meters:
		if id not in q.meters:continue
		var before:Array=q.meters[id]
		q.rides=mini(Record.LIMIT,q.rides+maxi(0,meters[id][0]-before[0]))
		q.loads=mini(Record.LIMIT,q.loads+maxi(0,meters[id][1]-before[1]))
	q.meters=meters.duplicate(true)

static func _rail(w:Node,id:int,q:Dictionary,tier:int,read:Dictionary,network:Dictionary)->void:
	if not network:network=railway(w,id)
	var target:Array=C.TRACK[tier]
	_goal(read,"Linked platforms",network.stops.size(),target[0])
	_goal(read,"Track in service",floori(network.length),target[1]," m")
	_goal(read,"Rides to a terminus",q.rides,target[2])
	_goal(read,"Parcels delivered",q.loads,target[3])
	read.facts="%d stops   /   %.2f km online"%[network.stops.size(),network.length*.001]
	read.lines=network.meters.keys()

static func _array(w:Node,id:int,tier:int,read:Dictionary)->void:
	var origin:Vector3=w.works.sites[id].pos
	var relays:={}
	var far:=id
	var span:=0.
	for site:Dictionary in w.works.sites.values():
		if site.kind!="mast" or not w.works.power(site.id):continue
		if site.pos.y+2.<w.geo.height(site.pos.x,site.pos.z):continue
		var offset:Vector3=site.pos-origin
		offset.y=0.
		relays[site.id]=offset
		var distance:=offset.length()
		if distance>span or (is_equal_approx(span,distance) and site.id<far):
			far=site.id
			span=distance
	var triangle:=0.
	read.baseline=relays.get(far,Vector3.ZERO)
	if span>0.:
		var axis:Vector3=relays[far]/span
		for offset:Vector3 in relays.values():triangle=maxf(triangle,axis.cross(offset).length())
	_goal(read,"Powered sky relays",relays.size(),tier+1)
	if tier:_goal(read,"Baseline from dish",floori(span),C.BASE[tier]," m")
	if tier==2:_goal(read,"Off-axis distance",floori(triangle),int(CROSS)," m")
	read.facts="%d relays   /   %.2f km baseline"%[relays.size(),span*.001]

static func read(w:Node,key:String,q:Dictionary,id:int,network:Dictionary={})->Dictionary:
	var tier:=mini(2,q.level)
	var info:={"rows":[],"issue":issue(w,key,id),"facts":"Site required","live":false}
	if info.issue:return info
	_flag(info,"Local power",w.works.power(id),"Restore power at the project site.")
	match key:
		"vault":_vault(w,id,tier,info)
		"rail":_rail(w,id,q,tier,info,network)
		"array":_array(w,id,tier,info)
	info.live=info.issue.is_empty()
	return info
