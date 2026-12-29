extends RefCounted
## Explicit service connections and one-tier upgrades use one fresh receipt for
## the entire selection. A quote contains no cargo, packet or simulation state.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const Design:=preload("res://scripts/frontier/sim/design.gd")
const CHANGED:="Connections or supplies changed. Review the section again."
const LOCAL_REACH:=64.
const PORT_FIELDS:=["name","kind","tier","out","filter","priority"]

static func name_for(w:Node,port:Dictionary,i:int)->String:
	if port.get("name","")!="":return port.name
	var label:String=w.item(port.filter) if port.get("filter","") else port.kind.capitalize()
	var side:="grid" if port.kind=="power" else "out" if port.out else "in"
	return "%s %s %02d"%[label.left(14),side,i+1]

static func rename(value:String,ports:Array,index:int)->String:
	if index<0 or index>=ports.size():return "Connection no longer available"
	var label:=value.strip_edges().left(24)
	if label.is_empty():return "Enter a connection name"
	for i in ports.size():
		if i!=index and str(ports[i].get("name","")).nocasecmp_to(label)==0:return "Use a distinct connection name"
	ports[index].name=label
	return ""

static func attach(w:Node,plan:Dictionary)->void:
	# Copy descriptors only. No original site, link, stock or queue IDs travel.
	for i in plan.outside.size():
		var edge:Dictionary=plan.outside[i]
		var part:Dictionary=plan.parts[edge.part]
		var socket:={"name":name_for(w,edge,i),"kind":edge.kind,"out":edge.out,
			"filter":edge.get("filter",""),"tier":1 if edge.kind=="power" else edge.get("tier",1),"priority":edge.get("priority",1)}
		part.get_or_add("services",[]).append(socket)

static func valid(ports:Variant,catalog)->bool:
	if not ports is Array or ports.size()>2048:return false
	for p in ports:
		if not p is Dictionary or not p.get("name") is String or p.name.strip_edges()=="" or p.name.length()>24:return false
		for key in p:
			if key not in PORT_FIELDS:return false
		if p.get("kind") not in ["power","belt","lift","pipe"] or not p.get("out") is bool:return false
		if not p.get("tier") is int or p.tier not in range(1,6):return false
		if not p.get("priority") is int or p.priority not in range(4):return false
		if not p.get("filter") is String:return false
		if p.kind=="power" and (p.filter!="" or p.tier!=1):return false
		if p.filter and (p.filter not in catalog.items or catalog.items[p.filter].fluid!=(p.kind=="pipe")):return false
	return true

static func ports(w:Node,ids:Array)->Dictionary:
	var out:={}
	for id in ids:
		if id not in w.net.machines:continue
		var slots:Array=w.works.sites.get(id,{}).get("services",[])
		for i in slots.size():
			var socket:Dictionary=slots[i].duplicate()
			socket.site=id
			out["%d/%d"%[id,i]]=socket
	return out

static func _line(socket:Dictionary,target:int)->Dictionary:
	return {"kind":socket.kind,"a":socket.site if socket.out else target,
		"b":target if socket.out else socket.site,"tier":socket.tier,
		"filter":socket.filter,"priority":socket.priority,"automatic":true,"via":[]}

static func _reachable(w:Node,pos:Vector3,remote:int)->bool:
	if remote:return remote in w.works.sites and pos.distance_to(w.works.sites[remote].pos)<=Relay.REACH
	return pos.distance_to(w.actor.position)<=LOCAL_REACH

static func line_issue(w:Node,line:Dictionary,remote:int)->String:
	if remote:
		var problem:=Relay.issue(w,remote)
		if problem:return Relay.reason(problem,remote)
		for id in [line.a,line.b]:
			if not _reachable(w,w.net.machines[id].pos,remote):return "Keep both terminals inside mast coverage"
		for point in line.path:
			if not _reachable(w,point,remote):return "Keep the full route inside mast coverage"
		return ""
	# A long line can also be inspected in the field between its terminals.
	for i in range(1,line.path.size()):
		var near:=Geometry3D.get_closest_point_to_segment(w.actor.position,line.path[i-1],line.path[i])
		if _reachable(w,near,0):return ""
	return "Approach the line or use a remote survey mast"

static func candidates(w:Node,ids:Array,socket:Dictionary,remote:int)->Array:
	var results:=[]
	if socket.site not in w.net.machines:return results
	var origin:Vector3=w.net.machines[socket.site].pos
	for id in w.net.machines:
		if id in ids or id not in w.works.sites:continue
		var pos:Vector3=w.net.machines[id].pos
		if remote and not _reachable(w,pos,remote):continue
		var distance:=pos.distance_to(origin)
		if distance>1450.:continue
		var line:=_line(socket,id)
		if w.net.can_wire(line.kind,line.a,line.b,line.filter,line.tier,line.via):continue
		results.append({"target":id,"distance":distance})
	results.sort_custom(func(a,b):return a.distance<b.distance or (a.distance==b.distance and a.target<b.target))
	return results

static func _anchor(w:Node,ids:Array,remote:int,q:Dictionary)->bool:
	if remote:
		var problem:=Relay.issue(w,remote)
		if problem:q.error=Relay.reason(problem,remote);return false
	if not ids or ids[0] not in w.works.sites:q.error="Select installed equipment";return false
	q.pos=w.works.sites[ids[0]].pos
	if not _reachable(w,q.pos,remote):q.error="Move closer to the section";return false
	return true

static func connect_quote(w:Node,ids:Array,choices:Dictionary,remote:=0)->Dictionary:
	var q:={"ids":ids.duplicate(),"remote":remote,"choices":choices.duplicate(),"cost":{},"routes":[],"error":""}
	if not _anchor(w,ids,remote,q):return q
	var available:=ports(w,ids)
	var unique:={}
	for key in choices:
		var target:int=choices[key]
		if not available.has(key) or target in ids or target not in w.works.sites:
			q.error="Selected terminal is unavailable"
			return q
		var socket:Dictionary=available[key]
		if not _reachable(w,w.works.sites[socket.site].pos,remote):q.error="Move closer to "+socket.name;return q
		var route:=_line(socket,target)
		var identity:=[route.kind,route.a,route.b,route.filter]
		# A grid lead may have either orientation on the blueprint, but
		# either direction uses the same pair of terminals.
		if route.kind=="power":identity=[route.kind,mini(route.a,route.b),maxi(route.a,route.b)]
		if identity in unique:q.error="Choose different endpoints for "+socket.name;return q
		unique[identity]=true
		var panels:=[]
		var boxes:=[]
		for plan in w.works.plans.values():
			if plan.built.find_key(route.a)!=null or plan.built.find_key(route.b)!=null:
				Design.pending_geometry(w,plan,[],panels,boxes)
		var issue:String=Design.validate(w,w.net,route,panels,0,boxes)
		if issue:q.error=socket.name+"   ·   "+issue;return q
		var path:PackedVector3Array=w.net.path(route.kind,route.a,route.b,route.via)
		if remote:
			for point in path:
				if not _reachable(w,point,remote):q.error="Keep the full route inside mast coverage";return q
		var cost:Dictionary=w.works.line_cost(route)
		Supply.add(q.cost,cost)
		q.routes.append({"key":key,"name":socket.name,"route":route,"cost":cost,"path":path})
	q.receipt=w.works.bill(q.pos,q.cost,remote)
	if not choices:q.error="Select a service and choose a terminal"
	return q

static func connect_selected(w:Node,offer:Dictionary)->String:
	var q:=connect_quote(w,offer.ids,offer.choices,offer.remote)
	if q.error:return q.error
	if q!=offer:return CHANGED
	if q.receipt.missing:return "Need "+w.goods(q.receipt.missing)
	if not Supply.commit(q.receipt,w.works.sources(q.pos,q.remote)):return CHANGED
	var built:=[]
	for item in q.routes:
		var id:int=w.allocate()
		var issue:String=w.works._connect(id,item.route,item.cost)
		assert(not issue,"A checked service connection changed during commit")
		built.append(id)
	if not w.unlimited:w.pilot.credit_supplies(q.cost)
	w.works._log_build(built)
	return ""

static func tracks(w:Node,ids:Array)->Array:
	var options:=[]
	var set:={}
	for id in ids:set[id]=true
	for line in w.net.links.values():
		if line.kind=="power" or (line.a not in set and line.b not in set):continue
		options.append(line.id)
	return options

static func step_offer(w:Node,id:int)->Dictionary:
	var line:Dictionary=w.net.links.get(id,{})
	if not line:return {"error":"Line no longer installed"}
	if line.tier>=5:return {"error":"At maximum tier"}
	var step:Dictionary=w.works.upgrade_terms(id)
	if step.error:return {"error":step.error}
	return {"error":"","id":id,"cost":step.cost,"kind":line.kind,"a":line.a,"b":line.b,
		"path":line.path.duplicate(),"filter":line.filter,"before":line.tier,"after":step.tier,
		"limit":line.limit,"target":step.target.limit}

static func upgrade_quote(w:Node,ids:Array,chosen:Array,remote:=0)->Dictionary:
	var q:={"ids":ids.duplicate(),"remote":remote,"chosen":chosen.duplicate(),"cost":{},"steps":[],"error":""}
	if not _anchor(w,ids,remote,q):return q
	var available:=tracks(w,ids)
	for uid in chosen:
		if uid not in available:q.error="An installed line changed";return q
		available.erase(uid)
		var step:=step_offer(w,uid)
		if step.error:q.error=step.error;return q
		var selected:int=step.a if step.a in ids else step.b
		if not _reachable(w,w.works.sites[selected].pos,remote):q.error="Move closer to the selected lines";return q
		if remote:
			for point in step.path:
				if not _reachable(w,point,remote):q.error="Keep the full route inside mast coverage";return q
		Supply.add(q.cost,step.cost)
		q.steps.append(step)
	q.receipt=w.works.bill(q.pos,q.cost,remote)
	if not chosen:q.error="Select lines for the next stage"
	return q

static func upgrade(w:Node,offer:Dictionary)->String:
	var q:=upgrade_quote(w,offer.ids,offer.chosen,offer.remote)
	if q.error:return q.error
	if q!=offer:return CHANGED
	if q.receipt.missing:return "Need "+w.goods(q.receipt.missing)
	if not Supply.commit(q.receipt,w.works.sources(q.pos,q.remote)):return CHANGED
	for step in q.steps:
		w.works.apply_upgrade(step.id,step.after,step.cost)
	return ""
