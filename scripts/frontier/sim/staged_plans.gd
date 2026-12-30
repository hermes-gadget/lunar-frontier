extends RefCounted
## A plan owns no items, spatial occupancy, registrations or reserved site IDs.
## Its stable, zero-based slots are resolved against real installed IDs only
## when that section is accepted. Preview works from the current live world.
const GONE:="Plan no longer available"
const CHANGED:="Plan changed · review the selection and materials"
const Design=preload("res://scripts/frontier/sim/design.gd")
const Supply=preload("res://scripts/frontier/sim/supply.gd")
const Budget=preload("res://scripts/frontier/industry/order_budget.gd")
const Relay=preload("res://scripts/frontier/sim/relay_access.gd")
const Relocation=preload("res://scripts/frontier/sim/relocation.gd")
const Catalog=preload("res://scripts/frontier/industry/catalog.gd")
const Network=preload("res://scripts/frontier/industry/network.gd")
const Service=preload("res://scripts/frontier/sim/section_service.gd")
const Kit=preload("res://scripts/frontier/hab/catalog.gd")
const REACH:=64.
var _trial:RefCounted

static func reopen(plans:Dictionary,removed:Array)->void:
	if not plans or not removed:return
	for plan in plans.values():
		for slots in [plan.built,plan.wired]:
			for i in slots.keys():
				if slots[i] in removed:slots.erase(i)

const MAX_PARTS:=1024
const MAX_LINKS:=2048
const PART_FIELDS:=["kind","pos","yaw","color","label","seam","ore","recipe","priority",
	"pace","power_floor","heat_watch","jacket_enabled","sieve_enabled","limits","start_runs","services"]
const LINK_FIELDS:=["kind","a","b","filter","tier","priority","via","automatic"]
static var _catalog:RefCounted
static var _panels:Dictionary

static func _point(pos:Variant)->bool:
	return pos is Vector3 and pos.is_finite() and pos.length_squared()<144000000.

static func _part(p:Variant)->bool:
	if not p is Dictionary or not p.get("kind") is String or not _point(p.get("pos")):return false
	for key in p:
		if key not in PART_FIELDS:return false
	if not p.get("yaw") is int or p.yaw not in range(4):return false
	if not p.get("color",0) is int or p.get("color",0) not in range(Kit.PAINT.size()):return false
	if not p.get("label","") is String or p.get("label","").length()>32:return false
	if not _catalog:
		_catalog=Catalog.new()
		_panels=Kit.build()
	if p.has("services") and not Service.valid(p.services,_catalog):return false
	if p.kind in _panels:
		for key in p:
			if key=="services" and p.kind in ["hearth","air_plant"]:continue
			if key not in ["kind","pos","yaw","color","label"]:return false
		return true
	if p.kind not in _catalog.cards:return false
	if not Design.valid_fittings(p):return false
	if p.kind in ["digger","bore"]:
		if not p.get("seam") is String or not p.get("ore") is String or p.ore not in Catalog.RAW:return false
	elif p.kind=="oxy_station":
		if not p.get("seam") is String or p.seam.is_empty() or p.get("ore")!="frost":return false
	elif p.has("seam") or p.has("ore"):return false
	if not p.get("recipe","") is String or (p.get("recipe","")!="" and p.recipe not in _catalog.recipes):return false
	if p.has("start_runs") and (not p.start_runs is int or p.start_runs<1 or p.start_runs>9999 or not p.get("recipe","")):return false
	if not p.get("priority",1) is int or p.get("priority",1) not in range(4):return false
	if not p.get("pace",100) is int or p.get("pace",100) not in Network.SPEEDS:return false
	if p.has("power_floor") or p.has("heat_watch"):
		if p.kind not in Network.Rules.APPLIES or not p.get("heat_watch") is bool:return false
		if not p.get("power_floor") is int or p.power_floor not in Network.Rules.LEVELS:return false
	if p.has("limits"):
		if p.kind!="depot" or not p.limits is Dictionary:return false
		for key in p.limits:
			if not key is String or key not in _catalog.items or not p.limits[key] is int:return false
			if p.limits[key]< -1 or p.limits[key]>_catalog.cards.depot.capacity:return false
	return true

static func _link(line:Variant,parts:Array)->bool:
	if not line is Dictionary:return false
	for key in line:
		if key not in LINK_FIELDS:return false
	for end in ["a","b"]:
		if not line.get(end) is int or line[end]<0 or line[end]>=parts.size():return false
		var kind:String=parts[line[end]].kind
		if kind not in _catalog.cards and kind not in ["air_plant","hearth"]:return false
	if line.a==line.b or line.get("kind") not in ["power","lift","belt","pipe"]:return false
	if not line.get("tier") is int or line.tier not in range(1,6):return false
	if not line.get("priority",1) is int or line.get("priority",1) not in range(4):return false
	if not line.get("filter") is String or (line.filter!="" and line.filter not in _catalog.items):return false
	if not line.get("automatic",false) is bool or not line.get("via") is Array or line.via.size()>64:return false
	for pos in line.via:
		if not _point(pos):return false
	return true

static func _layout(plan:Dictionary)->bool:
	if not plan.get("name") is String or plan.name.is_empty() or plan.name.length()>48:return false
	if not plan.get("parts") is Array or plan.parts.is_empty() or plan.parts.size()>MAX_PARTS:return false
	if not plan.get("links") is Array or plan.links.size()>MAX_LINKS:return false
	for piece in plan.parts:
		if not _part(piece):return false
	for line in plan.links:
		if not _link(line,plan.parts):return false
	return true

static func valid(state:Dictionary)->bool:
	var save:Dictionary=state.construction
	# Older library entries have fewer fields than a staged layout.
	# Check the optional fitting switches without imposing the new format.
	if not save.get("templates",[]) is Array:return false
	for template in save.get("templates",[]):
		if not template is Dictionary or not template.get("parts") is Array:return false
		for p in template.parts:
			if not p is Dictionary or not Design.valid_fittings(p):return false
	var next:Variant=save.get("next_plan",1)
	if not next is int or next<1 or next>=2147483647:return false
	if not save.get("plans",{}) is Dictionary:return false
	if not save.get("plans",{}):return true
	if not save.get("sites") is Dictionary or not state.industry.get("links") is Dictionary:return false
	var owned:={}
	for key in save.plans:
		if not key is int or key<1 or key>=next:return false
		var p:Variant=save.plans[key]
		if not p is Dictionary or not is_same(p.get("id"),key) or not _layout(p):return false
		if not p.get("built") is Dictionary or not p.get("wired") is Dictionary:return false
		if p.built.size()==p.parts.size() and p.wired.size()==p.links.size():return false
		if not p.get("paths") is Array or p.paths.size()!=p.links.size():return false
		for path in p.paths:
			if not path is PackedVector3Array or path.size()<2 or path.size()>68:return false
			for pos in path:
				if not _point(pos):return false
		for i in p.built:
			if not i is int or i<0 or i>=p.parts.size():return false
			var id:Variant=p.built[i]
			if not id is int or id in owned or id<2 or id>=state.next_id or not save.sites.get(id) is Dictionary:return false
			var kind:Variant=save.sites[id].get("kind")
			# Installed panels can be retrofitted while other parts remain.
			if kind!=p.parts[i].kind and (kind not in _panels or p.parts[i].kind not in _panels):return false
			owned[id]=true
		for i in p.wired:
			if not i is int or i<0 or i>=p.links.size():return false
			var uid:Variant=p.wired[i]
			if not uid is int or uid in owned or uid<2 or uid>=state.next_id:return false
			var live:Variant=state.industry.links.get(uid)
			if not live is Dictionary or live.get("kind")!=p.links[i].kind:return false
			var a:Variant=p.built.get(p.links[i].a)
			var b:Variant=p.built.get(p.links[i].b)
			# Direction and tier can change after installation.
			if a==null or b==null or not live.has_all(["a","b"]):return false
			if not ((a==live.a and b==live.b) or (a==live.b and b==live.a)):return false
			owned[uid]=true
	return true

func stage(w:Node,parts:Array,links:Array,remote:int,append_to:int,title:String)->Dictionary:
	var works:RefCounted=w.works
	var failed:={"error":"Select structures or industrial equipment and valid internal routes","id":0}
	if parts.is_empty() and links.is_empty():return failed
	if append_to and append_to not in works.plans:return {"error":GONE,"id":0}
	var plan:Dictionary
	if append_to:
		plan=works.plans[append_to].duplicate(true)
	else:
		var name:=title.strip_edges().left(48)
		if name.is_empty():name="Site plan %02d"%works.next_plan
		plan={"name":name,"id":works.next_plan,"parts":[],"links":[],"built":{},"wired":{},"paths":[]}
	# A stamp has indices relative to this new block. For a route on its
	# own the operator selects existing plan terminals by absolute slot.
	var offset:int=0 if parts.is_empty() else plan.parts.size()
	plan.parts.append_array(parts.duplicate(true))
	for line in links.duplicate(true):
		if not line is Dictionary:return failed
		for end in ["a","b"]:
			if not line.get(end) is int or line[end]<0 or line[end]>=plan.parts.size()-offset:return failed
			line[end]+=offset
		plan.links.append(line)
	if not _layout(plan):return failed
	var q:=preview(w,plan,[],remote,true)
	if q.problem!="":return {"error":q.problem,"id":0}
	plan.paths.resize(plan.links.size())
	for i in q.connections.size():plan.paths[q.connections[i]]=q.paths[i]
	works.plans[plan.id]=plan
	if not append_to:works.next_plan+=1
	works.revision+=1
	return {"id":plan.id,"error":"","cost":q.cost,"missing":q.missing}

static func _select(w:Node,plan:Dictionary,selected:Array,q:Dictionary)->String:
	if plan.is_empty():return GONE
	var indices:Array=selected.duplicate()
	if indices.is_empty():
		for i in plan.parts.size():
			if not plan.built.has(i):indices.append(i)
	var addresses:Dictionary=plan.built.duplicate()
	for i in indices:
		if not i is int or i<0 or i>=plan.parts.size() or addresses.has(i):return "Select each unfinished piece once"
		var piece:Dictionary=plan.parts[i]
		if piece.kind in ["digger","bore"]:
			var issue:String=w.works.seam_issue(piece)
			if issue:return issue
		addresses[i]=w.next_id+q.parts.size()
		q.parts.append(piece.duplicate(true))
		q.indices.append(i)
		var cost:Dictionary=w.works.cards[piece.kind].cost.duplicate()
		if piece.kind=="hearth":
			var extra:Dictionary=w.works.landing_cost(piece)
			Supply.add(cost,extra)
			Supply.add(q.landing,extra)
		Supply.add(q.cost,cost)
		q.jobs.append({"pos":piece.pos,"cost":cost})
	if q.include_links:
		for i in plan.links.size():
			if plan.wired.has(i):continue
			var line:Dictionary=plan.links[i]
			if line.a not in addresses or line.b not in addresses:continue
			q.connections.append(i)
			var run:=line.duplicate(true)
			run.a=addresses[line.a]
			run.b=addresses[line.b]
			q.routes.append(run)
	if not q.parts and not q.routes:return "Select unfinished pieces or include pending routes"
	return ""

func _project(w:Node,plan:Dictionary,q:Dictionary)->String:
	var active:bool=not q.routes.is_empty()
	for p in q.parts:
		if p.kind in w.net.cards:active=true
	if not active:return ""
	if not _trial:_trial=Network.new()
	# The simulator owns the installed dictionaries. Existing machines are
	# read-only obstacles and endpoints. Never call wire on this projection,
	# which would notify running machines about a connection that isn't real.
	_trial.learned=w.net.learned
	_trial.machines=w.net.machines.duplicate()
	_trial.links=w.net.links.duplicate()
	var scene:=Relocation.PreviewWorld.new()
	scene.net=_trial
	scene.geo=w.geo
	scene.hab=w.hab
	scene.freight=w.freight
	scene.stage=w.era()
	var issue:=_route(w,scene,plan,q)
	scene.free()
	_trial.machines={}
	_trial.links={}
	return issue

func _route(w:Node,scene:Node,plan:Dictionary,q:Dictionary)->String:
	var uid:int=w.next_id
	for p in q.parts:
		var issue:=Design.register(_trial,uid,p,w)
		if issue!="":return issue
		uid+=1
	var panels:Array=q.parts.duplicate()
	var boxes:=[]
	if q.routes:Design.pending_geometry(w,plan,q.indices,panels,boxes)
	for line in q.routes:
		var issue:=Design.validate(scene,_trial,line,panels,0,boxes,false,Design.work_area(w,q.remote,REACH))
		if issue!="":return issue
		var source:Vector3=_trial.machines[line.a].pos
		var sink:Vector3=_trial.machines[line.b].pos
		q.ends.append_array([source,sink])
		q.ends.append_array(line.via)
		var installed:Dictionary=line.duplicate()
		installed.id=uid
		_trial.links[uid]=installed
		uid+=1
		var cost:Dictionary=_trial.link_cost(line.kind,line.a,line.b,line.tier,line.via)
		Supply.add(q.cost,cost)
		q.jobs.append({"cost":cost,"pos":sink})
		q.costs.append(cost)
		q.paths.append(_trial.path(line.kind,line.a,line.b,line.via))
	return ""

static func _access(w:Node,q:Dictionary)->String:
	if q.remote:
		var problem:=Relay.issue(w,q.remote)
		if problem:return Relay.reason(problem,q.remote)
		for point in q.ends:
			if point.distance_to(w.works.sites[q.remote].pos)>Relay.REACH:return "Keep all terminals and supports within 36 m of the mast"
	else:
		for pos in q.ends:
			if pos.distance_to(w.actor.position)>REACH:return "Stand within 64 m of the selected work or use a remote mast"
	return w.works._validate_layout(q.parts,q.remote) if q.parts else ""

# A job without a local supplier may need the pack already assigned to
# another piece. Follow existing claims to find a chain of replacements.
# Every edge is a source the original job can reach, even for remote work.
static func _reroute(jobs:Array,slot:int,need:int,left:Dictionary,claims:Dictionary,closed:Dictionary)->int:
	var queue:=[]
	var path:={}
	for id in jobs[slot].sources:
		if id not in left or id in closed:continue
		path[id]={"from":0,"job":slot,"limit":need}
		queue.append(id)
	var cursor:=0
	while cursor<queue.size():
		var id:int=queue[cursor]
		cursor+=1
		var edge:Dictionary=path[id]
		if left[id]:
			var qty:=mini(left[id],edge.limit)
			left[id]-=qty
			while id:
				edge=path[id]
				var users:Dictionary=claims.get_or_add(id,{})
				users[edge.job]=users.get(edge.job,0)+qty
				id=edge.from
				if id:
					claims[id][edge.job]-=qty
					if not claims[id][edge.job]:claims[id].erase(edge.job)
			return qty
		for owner in claims[id]:
			for other in jobs[owner].sources:
				if other not in left or other in path or other in closed:continue
				path[other]={"from":id,"job":owner,"limit":mini(edge.limit,claims[id][owner])}
				queue.append(other)
	# These stores are full of claims that can only use this same set.
	# No later job can displace them. Skip the set on repeated shortages.
	for id in queue:closed[id]=true
	return 0

static func _allocate(jobs:Array,live:Dictionary,cost:Dictionary)->Dictionary:
	var receipt:={"paid":{},"missing":{},"lines":[],"allocations":{}}
	var debits:={}
	for key in cost:
		var claims:={}
		var left:={}
		var spare:=0
		for id in live:
			var amount:int=live[id].get(key,0)
			if amount<=0:continue
			left[id]=amount
			spare+=amount
		var closed:={}
		for slot in jobs.size():
			var need:int=jobs[slot].cost.get(key,0)
			if not need:continue
			# Preserve pack, rover, depot order whenever it works.
			for id in jobs[slot].sources:
				var qty:=mini(need,left.get(id,0))
				if not qty:continue
				claims.get_or_add(id,{})[slot]=qty
				left[id]-=qty
				need-=qty
				spare-=qty
				if not need:break
			while need and spare:
				var moved:=_reroute(jobs,slot,need,left,claims,closed)
				if not moved:break
				need-=moved
				spare-=moved
			if need:receipt.missing[key]=receipt.missing.get(key,0)+need
		# Keep the source of every piece and route in the reviewed quote.
		receipt.allocations[key]=claims
		for id in claims:debits.get_or_add(id,{})[key]=live[id][key]-left[id]
	for id in live:
		if id not in debits:continue
		receipt.lines.append({"id":id,"parts":debits[id]})
		Supply.add(receipt.paid,debits[id])
	return receipt

static func _bill(w:Node,q:Dictionary,live:Dictionary)->void:
	if w.unlimited:return
	for job in q.jobs:
		job.sources=[]
		for source in w.works.sources(job.pos,q.remote):
			live[source.id]=source.stock
			job.sources.append(source.id)
	q.receipt=_allocate(q.jobs,live,q.cost)
	q.missing=q.receipt.missing

func preview(w:Node,plan:Dictionary,selected:Array,remote:int,include_links:bool,live:Dictionary={})->Dictionary:
	var q:={"id":plan.get("id",0),"remote":remote,"include_links":include_links,"indices":[],"connections":[],
		"parts":[],"routes":[],"cost":{},"costs":[],"paths":[],"missing":{},"landing":{},"jobs":[],"ends":[],
		"revisions":[w.works.revision,w.net.revision,w.hab.revision,w.geo.revision,w.next_id,w.unlimited]}
	q.receipt={"paid":{},"missing":q.missing,"lines":[]}
	q.problem=_select(w,plan,selected,q)
	for piece in q.parts:q.ends.append(piece.pos)
	if not q.problem:q.problem=_project(w,plan,q)
	if not q.problem:
		q.problem=_access(w,q)
		_bill(w,q,live)
	# A smaller surplus can expose a queue even when the debit is identical.
	# Review the fresh warning with the rest of the offer before spending.
	q.shared_parts=Budget.new().inspect(w.net,q.receipt) if not q.problem else {}
	q.erase("ends")
	q.erase("jobs")
	q.error=q.problem
	if not q.problem and q.missing:q.error=("Linked depot needs " if remote else "Need ")+w.goods(q.missing)
	return q

func commit(w:Node,offer:Dictionary)->String:
	if not offer.get("id") is int or not offer.get("remote") is int or not offer.get("indices") is Array or not offer.get("include_links") is bool:return CHANGED
	if offer.get("error",CHANGED)!="":return offer.get("error",CHANGED)
	var plan:Dictionary=w.works.plans.get(offer.id,{})
	var live:={}
	var q:=preview(w,plan,offer.indices,offer.remote,offer.include_links,live)
	if q.error:return q.error
	if q!=offer:return CHANGED
	# No waits or further validation below. Debit the exact sources reviewed
	# above and use the same installation path as ordinary construction.
	for row in q.receipt.lines:Supply.add(live[row.id],row.parts,-1)
	var pieces:=[]
	var lines:=[]
	for i in q.parts.size():
		var uid:int=w.works._install(q.parts[i])
		plan.built[q.indices[i]]=uid
		pieces.append(uid)
	for i in q.routes.size():
		var uid:int=w.allocate()
		var failure:String=w.works._connect(uid,q.routes[i],q.costs[i])
		assert(failure=="","Planned line diverged after validation")
		if not w.unlimited:w.pilot.credit_supplies(q.costs[i])
		plan.wired[q.connections[i]]=uid
		lines.append(uid)
	if plan.built.size()==plan.parts.size() and plan.wired.size()==plan.links.size():
		w.works.plans.erase(plan.id)
	w.works._log_build(pieces+lines)
	if pieces:w.on_constructed(pieces)
	else:w.net_view.refresh(w.camera.position)
	return ""
