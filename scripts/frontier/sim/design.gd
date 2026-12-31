extends RefCounted
## Quote multi-part layouts in an isolated network. The same port, tier,
## filtering, span and routing rules run here and in the installed network.
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Routing:=preload("res://scripts/frontier/sim/routing.gd")
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const SEALED:=["pressure_wall","pressure_glass","pressure_floor","pressure_roof",
	"pressure_half_floor","pressure_quarter_floor","pressure_half_roof","pressure_quarter_roof",
	"pressure_half_wall","bulkhead","half_bulkhead"]
const FITTINGS_ERROR:="Check the water jacket and recovery tray settings"
var network:=Network.new()

static func conflicts(hab,wall:Dictionary,path:PackedVector3Array)->bool:
	if wall.kind not in SEALED:return false
	var bounds:AABB=hab.bounds(wall)
	for i in range(1,path.size()):
		if bounds.intersects_segment(path[i-1],path[i])!=null:return true
	return false

static func clearance(w:Node,path:PackedVector3Array,extra:Array=[],kind:="belt")->String:
	var airspace:String=w.freight.transit.path_conflict({"kind":kind,"path":path})
	if airspace!="":return airspace
	# A twenty-centimetre wall can sit between any two terrain samples.
	# Intersect the full segment against each nearby rated boundary.
	var checked:={}
	for wall in extra:
		if conflicts(w.hab,wall,path):return "Use a sealed feed-through"
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		var length:=a.distance_to(b)
		for wall in w.hab.near(a.lerp(b,.5),length*.5+12.):
			if checked.has(wall.id):continue
			checked[wall.id]=true
			if conflicts(w.hab,wall,path):return "Use a sealed feed-through"
		var samples:=ceili(length/.75)
		for k in range(1,samples):
			if w.geo.solid(a.lerp(b,float(k)/samples)+Vector3.UP*.06):
				return "Route intersects terrain · add a support point"
	return ""

# Keep a staged route clear of the rest of its own plan. Unpaid slots
# contribute geometry only, never terminals, support or occupied world IDs.
static func pending_geometry(w:Node,plan:Dictionary,selected:Array,panels:Array,boxes:Array)->void:
	if plan.built.size()+selected.size()>=plan.parts.size():return
	var excluded:Dictionary=plan.built.duplicate()
	for slot in selected:excluded[slot]=true
	for i in plan.parts.size():
		if i in excluded:continue
		var p:Dictionary=plan.parts[i]
		if p.kind in SEALED or Routing.cabin(w.hab,p):panels.append(p)
		elif p.kind in w.net.cards or p.kind in ["hearth","air_plant"]:boxes.append(w.works.box(p))

static func pending_for_line(w:Node,line:Dictionary,panels:Array,boxes:Array)->void:
	for plan in w.works.plans.values():
		if plan.built.find_key(line.a)!=null or plan.built.find_key(line.b)!=null:
			pending_geometry(w,plan,[],panels,boxes)

static func work_area(w:Node,remote:int,local_reach:=0.)->Dictionary:
	if remote and remote in w.works.sites:return {"centre":w.works.sites[remote].pos,"radius":Relay.REACH}
	if local_reach>0.:return {"centre":w.actor.position,"radius":local_reach}
	return {}

static func _in_reach(points:Array,area:Dictionary)->bool:
	if area.is_empty():return true
	for point:Vector3 in points:
		if point.distance_to(area.centre)>area.radius:return false
	return true

static func validate(w:Node,net,line:Dictionary,extra:Array=[],replace:=0,planned:Array=[],review_bay:=false,area:Dictionary={})->String:
	if line.a not in net.machines or line.b not in net.machines:return "Select two compatible terminals"
	if not line.get("priority",1) is int or line.get("priority",1) not in range(4):return "Invalid output priority"
	# The projector remembers the chosen freight tier across tool changes.
	# Grid leads have a fixed rating, including in older saved drawings.
	if line.kind=="power" and line.tier in range(2,6):line.tier=1
	if line.tier>mini(5,1+w.era()/2):return "Line tier not yet unlocked"
	if line.kind=="pipe" and w.era()<3:
		if line.tier!=1 or net.machines[line.a].kind!="oxy_station" or line.filter not in ["","water"]:
			return "Use a shallow ice station and a water hose"
		if net.machines[line.b].get("site_kind")!="hearth":return "Connect the water hose to Hearth"
		line.filter="water"
		var points:PackedVector3Array=net.path("pipe",line.a,line.b,line.via)
		for point in points:
			if point.y-points[0].y>12.:return "Hose rises over 12 m   ·   Lower the route or choose higher ice"
	if line.kind in ["belt","lift"] and w.era()<1:
		return "Line technology not yet unlocked"
	var issue:String=net.can_wire(line.kind,line.a,line.b,line.filter,line.tier,line.via,replace)
	if issue!="":return issue
	line.automatic=line.get("automatic",line.via.is_empty())
	line.erase("detour")
	if line.kind=="power":return clearance(w,net.path(line.kind,line.a,line.b,line.via),extra,line.kind)
	var boxes:=Routing.cabins(w.hab,net.path(line.kind,line.a,line.b,line.via),extra,planned)
	var target:Dictionary=net.machines[line.b]
	if line.kind!="pipe" or target.get("site_kind")!="hearth" or not line.via.is_empty():
		return _fit(w,net,line,extra,replace,boxes)
	# Prefer a clear collar at the same price. A first hose must never
	# require more parts for a room that hasn't been ordered. Only a
	# deliberate reroute can quote an extra length to clear the bay.
	var ordinary:=line.duplicate()
	issue=_fit(w,net,ordinary,extra,replace,boxes)
	var bay:=Routing.rear_bay(w.hab,target)
	# Once the socket is occupied, repairing a legacy crossing must only
	# pay for the actual room. A larger, hypothetical wing has no claim.
	if review_bay:
		for box:AABB in boxes:
			if bay.intersects(box):
				review_bay=false
				break
	if issue!="" or Routing.cuts(bay.grow(Routing.clearance("pipe")),net.path("pipe",line.a,line.b,ordinary.via)):
		var bypass:=line.duplicate()
		var blocked:=_fit(w,net,bypass,extra,replace,boxes+[bay])
		if blocked=="":
			var price:Dictionary=net.link_cost("pipe",line.a,line.b,line.tier,bypass.via)
			var direct:Dictionary=net.link_cost("pipe",line.a,line.b,line.tier,ordinary.via)
			if issue!="" or ((review_bay or Supply.shortfall(price,direct).is_empty()) and _in_reach(bypass.via,area)):
				ordinary=bypass
				issue=""
		elif review_bay:return "Hearth collar blocked · "+blocked
	if issue=="":line.merge(ordinary,true)
	return issue

static func _fit(w:Node,net,line:Dictionary,extra:Array,replace:int,planned:Array)->String:
	var straight:bool=line.via.is_empty()
	var issue:=Routing.fit(w,net,line,planned)
	if issue!="":return issue
	if straight and not line.via.is_empty():
		issue=net.can_wire(line.kind,line.a,line.b,line.filter,line.tier,line.via,replace)
		if issue!="":return issue
	return clearance(w,net.path(line.kind,line.a,line.b,line.via),extra,line.kind)

static func valid_fittings(p:Dictionary)->bool:
	# Absence means unfitted. A false switch still owns its pipe or tray.
	if not p.has("jacket_enabled") and not p.has("sieve_enabled"):return true
	if p.has("recipe") and (not p.recipe is String or p.recipe.is_empty()):return false
	if p.has("jacket_enabled") and (not p.jacket_enabled is bool or p.get("kind") not in Network.Heat.SOURCES):return false
	if p.has("sieve_enabled") and (not p.sieve_enabled is bool or p.get("kind") not in Network.Heat.TRAYS):return false
	return true

func _legacy_port(p:Dictionary,out:bool,key:String)->void:
	# Earlier designs kept the filter but lost the switch. A recipe's
	# own water inlet is ambiguous. Never start a motor by inference.
	if not p.get("recipe",""):return
	if out and key=="mineral_fines" and p.kind in Network.Heat.TRAYS:
		p.get_or_add("sieve_enabled",false)
	if p.has("jacket_enabled") or p.kind not in Network.Heat.SOURCES:return
	if out and key==Network.Heat.WATER:p.jacket_enabled=false
	if not out and key=="water" and not network._ports(p.kind).sink.has("water"):p.jacket_enabled=false

func recover_fittings(plan:Dictionary)->void:
	for line in plan.links:
		if line.get("filter") not in ["water",Network.Heat.WATER,"mineral_fines"]:continue
		# The ordinary route quote reports stale terminals after stamping.
		for end in ["a","b"]:
			var i:Variant=line.get(end)
			if i is int and i>=0 and i<plan.parts.size():_legacy_port(plan.parts[i],end=="a",line.filter)
	for p in plan.parts:
		for port in p.get("services",[]):_legacy_port(p,port.out,port.filter)

static func register(net,id:int,p:Dictionary,w:Node)->String:
	if not valid_fittings(p):return FITTINGS_ERROR
	if p.kind in ["hearth","air_plant"]:
		net.consumer(id,p.pos,.05,0,w.hab.catalog[p.kind].size,p)
	elif p.kind in net.cards:
		if not net.add(id,p.kind,p.pos,p.yaw*PI*.5,p.get("ore","")):return "Check the industrial seam"
		if p.kind in ["bore","digger"]:
			var grade:int=preload("res://scripts/frontier/geo/provinces.gd").grade(w,p)
			if grade!=100:net.machines[id].grade=grade
		if p.has("priority"):
			if not p.priority is int or p.priority not in range(4):return "Invalid grid priority"
			net.machines[id].priority=p.priority
		if p.has("pace") and (not p.pace is int or not net.set_pace(id,p.pace)):return "Invalid drive speed"
		if p.has("power_floor") or p.has("heat_watch"):
			if not p.get("power_floor") is int or not p.get("heat_watch") is bool:return "Invalid load control"
			if not Network.Rules.set_rule(net.machines[id],p.power_floor,p.heat_watch):return "Check automatic load settings"
		if p.has("limits"):
			if p.kind!="depot" or not p.limits is Dictionary:return "Invalid depot settings"
			for key in p.limits:
				if not key is String or not p.limits[key] is int or not net.set_limit(id,key,p.limits[key]):
					return "Check depot intake limits"
		var recipe:String=p.get("recipe",net.machines[id].recipe)
		if not recipe.is_empty():
			var options:Array=net.options(id,w.era(),w.sandbox)
			if not options.has(recipe):
				if p.has("recipe"):return "Research the saved recipe first"
				recipe=options[0] if not options.is_empty() else ""
			var error:String=""
			if recipe=="":net.machines[id].recipe=""
			elif p.has("start_runs"):
				if not p.start_runs is int:return "Choose a whole number of cycles"
				error=net.enqueue(id,recipe,p.start_runs,w.era(),w.sandbox)
			else:error=net.configure(id,recipe)
			if error:return error
		# Let the live controls enforce the technology and process gates.
		# Initialise fresh equipment before validating any attached routes.
		if p.has("jacket_enabled") and not net.set_jacket(id,p.jacket_enabled,w.era()):return "Water jacket unavailable"
		if p.has("sieve_enabled") and not net.set_sieve(id,p.sieve_enabled,w.era()):return "Recovery tray unavailable"
	return ""

static func markers(net,id:int,include_power:=false)->Array:
	var ports:=[]
	for out in [false,true]:
		for kind in ["belt","pipe"]:
			if not net.has_port(id,kind,out):continue
			ports.append({"pos":net.port(id,kind,out),"kind":kind,"out":out})
	if include_power and net.has_port(id,"power",true):
		ports.append({"pos":net.port(id,"power",true),"kind":"power","out":true})
	return ports

func _prepare(w:Node,parts:Array)->String:
	network.machines.clear()
	network.links.clear()
	network._index()
	network.learned=w.net.learned
	for i in parts.size():
		var issue:=register(network,i+1,parts[i],w)
		if issue!="":return issue
	return ""

func drawing(w:Node,plan:Dictionary,cost:Dictionary)->Dictionary:
	var result:={"cost":cost,"paths":[],"ports":[]}
	if plan.links.is_empty() and plan.outside.is_empty():return result
	if _prepare(w,plan.parts)!="":return result
	for line in plan.links:
		Supply.add(cost,network.link_cost(line.kind,line.a+1,line.b+1,line.tier,line.via))
		result.paths.append({"points":network.path(line.kind,line.a+1,line.b+1,line.via),"kind":line.kind})
	for port in plan.outside:
		result.ports.append({"pos":network.port(port.part+1,port.kind,port.out),"kind":port.kind,"out":port.out})
	return result

func quote(w:Node,parts:Array,lines:Array,external:Array,info:Dictionary,remote:=0)->String:
	var issue:=_prepare(w,parts)
	if issue!="":return issue
	if parts.size()==1 and external.is_empty():
		info.ports=markers(network,1)
		if w.era()<3:
			# Before industrial plumbing, the water hose and the
			# belt/lift fittings are the only available material lines.
			var early_water:bool=parts[0].kind in ["hearth","oxy_station"]
			info.ports=info.ports.filter(func(p):return early_water if p.kind=="pipe" else w.era()>=1)
	else:
		for port in external:
			var id:int=port.part+1
			if network.has_port(id,port.kind,port.out):
				info.ports.append({"pos":network.port(id,port.kind,port.out),"kind":port.kind,"out":port.out})
	for i in lines.size():
		var line:Dictionary=lines[i].duplicate()
		line.a+=1
		line.b+=1
		issue=validate(w,network,line,parts,0,[],false,work_area(w,remote))
		if issue!="":return issue
		var uid:=parts.size()+i+1
		issue=network.wire(uid,line.kind,line.a,line.b,line.filter,line.tier,line.via)
		if issue!="":return issue
		var cost:=network.link_cost(line.kind,line.a,line.b,line.tier,line.via)
		Supply.add(info.cost,cost)
		info.costs.append(cost)
		info.routes.append(line)
		info.paths.append(network.links[uid].path)
	return ""
