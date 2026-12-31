extends RefCounted
## A preview projects the installed machine, never a blueprint copy. No temporary
## pose or line mutation is visible to the live grid, logistics or save system.
const Design:=preload("res://scripts/frontier/sim/design.gd")
const Routing:=preload("res://scripts/frontier/sim/routing.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Lines:=preload("res://scripts/frontier/industry/logistics.gd")
const REACH:=32.
const CHANGED:="Move changed · review the new routes and materials"
var _trial:RefCounted

# Routing.fit considers the world's other machines unless the two networks
# are identical. Use a private world view so it never avoids the *old* pose.
class PreviewWorld extends Node:
	var net:RefCounted
	var geo:Node
	var hab:RefCounted
	var freight:Node
	var stage:int
	func era()->int:return stage

static func issue(w:Node,id:int)->String:
	var p:Dictionary=w.works.sites.get(id,{})
	if p.is_empty() or p.kind not in w.net.cards or id not in w.net.machines:
		return "Select an installed industrial machine"
	if p.kind in Lines.Holds.SLOTS:
		if w.get("orbit"):
			var reserved:String=w.orbit.routes.release_reason(id)
			if reserved:return reserved
		var bound:String=w.freight.can_remove(id)
		if bound!="":return bound
	if p.kind in ["digger","bore","roadheader","oxy_station"]:return "Excavators must remain at their seam or heading"
	if w.works.timers.has(id) or not w.net.machines[id].commissioned:return "Wait for commissioning"
	if w.actor.position.distance_to(p.pos)>REACH:return "Move within 32 m of the machine"
	return ""

func preview(w:Node,id:int,piece:Dictionary)->Dictionary:
	var q:={"id":id,"error":issue(w,id),"piece":{},"cost":{},"refund":{},"missing":{},
		"receipt":{},"paths":[],"rerouted":[],"disconnected":[],"reasons":{},"returned":{},
		"cargo":0,"power":[],"pressure":[],"changes":{}}
	if q.error!="":return q
	if not piece.get("pos") is Vector3 or not piece.pos.is_finite() or not piece.get("yaw") is int:
		q.error="Choose a position and rotation"
		return q
	var old:Dictionary=w.works.sites[id]
	var p:=old.duplicate(true)
	p.pos=piece.pos
	p.yaw=posmod(piece.yaw,4)
	q.piece=p
	if p.pos.is_equal_approx(old.pos) and p.yaw==old.yaw:
		q.error="Move or rotate the machine"
		return q
	if old.pos.distance_to(p.pos)>REACH or w.actor.position.distance_to(p.pos)>REACH:
		q.error="Keep both ends of the move within 32 m"
		return q
	q.error=_geometry(w,id,old,p)
	if q.error!="":return q
	var m:Dictionary=w.net.machines[id]
	q.revisions=[w.works.revision,w.net.revision,w.hab.revision,w.geo.revision,w.unlimited]
	q.source=old.duplicate(true)
	q.destination=[p.pos,p.yaw]
	q.machine=_state(m)
	_routes(w,id,p,q)
	var supplies:=_sources(w,id,p.pos)
	q.receipt=Supply.preview(q.cost,supplies,w.unlimited)
	q.missing=q.receipt.missing.duplicate()
	if q.missing:q.error="Need "+w.goods(q.missing)
	return q

static func _geometry(w:Node,id:int,old:Dictionary,p:Dictionary)->String:
	var problem:String=w.works.check(p,[],id)
	if problem!="":return problem
	var bounds:AABB=w.works.box(p)
	for line in w.net.links.values():
		if line.a==id or line.b==id or line.kind=="power":continue
		if Routing.cuts(bounds.grow(Routing.clearance(line.kind)),line.path):
			return "Crosses %s %03d · move clear of the line"%[line.kind,line.id]
	# A move must neither pass through a sealed wall nor change rooms by
	# going around the wall's end. Use the machine centre above the floor.
	var a:Vector3=w.works.box(old).get_center()
	var b:=bounds.get_center()
	if w.hab.zone_at(old.pos)!=w.hab.zone_at(p.pos):return "Keep the machine in the same pressure zone"
	if not a.is_equal_approx(b):
		for wall in w.hab.near(a.lerp(b,.5),a.distance_to(b)*.5+12.):
			if Design.conflicts(w.hab,wall,PackedVector3Array([a,b])):
				return "Move would cross a pressure boundary"
	return ""

static func _state(m:Dictionary)->Dictionary:
	# The live cycle and grid clock continue. A changed job, stock or
	# calibration does require a fresh review. Never overwrite live progress.
	var state:={}
	for key in ["stock","batch","reserved","jobs","recipe","limited","serial","run_next","priority",
		"pace","enabled","tripped","boost","orbit_fit","recovery","limits","heat_watch","power_floor"]:
		state[key]=m.get(key)
	return state.duplicate(true)

static func _sources(w:Node,id:int,pos:Vector3)->Array:
	# A moving depot cannot finance the move out of its own inventory.
	var result:=[]
	for source in w.works.sources(pos):
		if source.id!=id:result.append(source)
	return result

func _routes(w:Node,id:int,p:Dictionary,q:Dictionary)->void:
	if not _trial:_trial=Lines.new()
	_trial.machines=w.net.machines.duplicate()
	_trial.links=w.net.links
	var projected:Dictionary=_trial.machines[id].duplicate()
	projected.pos=p.pos
	projected.yaw=p.yaw*PI*.5
	_trial.machines[id]=projected
	var scene:=PreviewWorld.new()
	scene.net=_trial
	scene.geo=w.geo
	scene.freight=w.freight
	scene.hab=w.hab
	scene.stage=w.era()
	for live:Dictionary in w.net.links.values():
		if live.a==id or live.b==id:_project(w,scene,live,q)
	scene.free()
	_trial.machines={}
	_trial.links={}

func _project(w:Node,scene:PreviewWorld,live:Dictionary,q:Dictionary)->void:
	var uid:int=live.id
	var automatic:bool=live.get("automatic",live.via.is_empty())
	var line:={"id":uid,"a":live.a,"b":live.b,"kind":live.kind,"tier":live.tier,
		"filter":live.filter,"priority":live.priority,"enabled":live.enabled,
		"automatic":automatic,"via":[] if automatic else live.via.duplicate()}
	var problem:=Design.validate(scene,_trial,line,[],uid)
	# Prefer the engineer's bends. If they no longer fit try a routed
	# bypass before offering to detach and recover the line.
	if problem!="" and not automatic:
		line.via=[]
		line.automatic=true
		problem=Design.validate(scene,_trial,line,[],uid)
	var packets:=[]
	for packet:Dictionary in live.packets:packets.append(packet.item)
	q.cargo+=packets.size()
	var paid:Dictionary=w.works.bills.get(uid,{}).duplicate()
	var change:={"parcels":packets,"old":live.path.duplicate(),"paid":paid,"debit":{},
		"refund":{},"keep":0,"line":line}
	q.changes[uid]=change
	if problem=="":
		_trial._profile(line)
		if live.kind=="pipe" and line.head<0. and live.head>=0.:problem="Insufficient pump head"
	if problem!="":
		q.disconnected.append(uid)
		q.reasons[uid]=problem
		if live.kind=="power":
			q.power.append(uid)
			if _life_support(w,live):q.pressure.append(uid)
		change.refund=paid.duplicate()
	else:
		q.paths.append(line.path.duplicate())
		if line.path!=live.path:q.rerouted.append(uid)
		change.keep=mini(line.slots,packets.size())
		if not w.unlimited:change.debit=Supply.shortfall(line.cost,live.cost)
		change.refund=Supply.shortfall(paid,line.cost)
	Supply.add(q.cost,change.debit)
	Supply.add(q.refund,change.refund)
	# Retain the leading parcels if the new run is shorter than its load.
	for i in range(change.keep,packets.size()):
		var item:String=packets[i]
		q.returned[item]=q.returned.get(item,0)+1

static func _life_support(w:Node,line:Dictionary)->bool:
	var buses:=[w.net.machines[line.a].bus,w.net.machines[line.b].bus]
	for m in w.net.machines.values():
		if m.get("site_kind","") not in ["hearth","air_plant"]:continue
		if m.id==line.a or m.id==line.b or (m.bus!=0 and m.bus in buses):return true
	return false

func commit(w:Node,shown:Dictionary)->String:
	if not shown.get("id") is int or not shown.get("piece") is Dictionary:return CHANGED
	if shown.get("error",CHANGED)!="":return shown.get("error",CHANGED)
	var q:=preview(w,shown.id,shown.piece)
	if q.error!="":return q.error
	if q!=shown:return CHANGED
	var id:int=q.id
	if not Supply.commit(q.receipt,_sources(w,id,q.piece.pos)):return CHANGED
	# All checks are complete. Mutate the live dictionaries in place, keeping
	# references held by current jobs, the station rig and grid instruments.
	var m:Dictionary=w.net.machines[id]
	var site:Dictionary=w.works.sites[id]
	site.pos=q.piece.pos
	site.yaw=q.piece.yaw
	m.pos=site.pos
	m.yaw=site.yaw*PI*.5
	for uid:int in q.changes:
		var change:Dictionary=q.changes[uid]
		if uid in q.disconnected:
			w.net.unwire(uid)
			w.works.bills.erase(uid)
			if w.pilot.checklist.get("link_tier")==uid:w.pilot.checklist={}
			continue
		var live:Dictionary=w.net.links[uid]
		live.via=change.line.via.duplicate()
		live.automatic=change.line.automatic
		live.packets.resize(change.keep)
		w.net._profile(live)
		w.net.retime(live)
		var bill:Dictionary=change.paid.duplicate()
		Supply.add(bill,change.debit)
		Supply.add(bill,change.refund,-1)
		w.works.bills[uid]=bill
	w.works.revision+=1
	w.net.revision+=1
	if is_same(w.pilot.pin.get("id"),id) or is_same(w.pilot.pin.get("site"),id):w.pilot.pin.pos=m.pos
	var entry:Dictionary=w.net_view.stations.get(id,{})
	if not entry.is_empty():
		entry.rig.position=m.pos
		entry.rig.rotation.y=m.yaw
	var recovered:Dictionary=q.refund.duplicate()
	Supply.add(recovered,q.returned)
	if recovered:w.refund(recovered,w.actor.position)
	return ""
