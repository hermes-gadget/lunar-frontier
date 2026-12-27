extends RefCounted
## A survey uses the same sparse enclosure solver as live atmosphere.
## A roof on the next hall, opposite side of a partition or another
## floor cannot end up on this estimate simply because it is nearby.
const Kit:=preload("res://scripts/frontier/hab/catalog.gd")
const Habitat:=preload("res://scripts/frontier/hab/habitat.gd")
const Layout:=preload("res://scripts/frontier/hab/layout.gd")
const Enclosure:=preload("res://scripts/frontier/hab/enclosure.gd")
const Account:=preload("res://scripts/frontier/sim/refit_account.gd")
const Design:=preload("res://scripts/frontier/sim/design.gd")
const STAND_OFF:=12.
const PLAIN:=["wall","window","half_wall","pressure_wall","pressure_glass","pressure_half_wall"]

static func eligible(kind:String)->bool:
	return kind in Kit.LINERS or kind in PLAIN or kind=="gate"

static func options(kind:String)->Array:
	var choices:=[]
	if kind in Kit.LINERS:choices.append("piece")
	if kind in PLAIN:choices.append("feed")
	if kind in PLAIN or kind=="gate":choices.append("door")
	return choices

static func _wall(kind:String,door:bool)->String:
	var small:=kind in ["half_wall","pressure_half_wall"]
	if door:return "half_bulkhead" if small else "bulkhead"
	return "pressure_half_port" if small else "pressure_port"

static func _crossing(w:Node,p:Dictionary,kind:String)->int:
	var wall:=p.duplicate()
	wall.kind=kind
	for line in w.net.links.values():
		if Design.conflicts(w.hab,wall,line.path):return line.id
	return 0

static func _corner(w:Node,id:int)->Vector3:
	var p:Dictionary=w.hab.pieces[id]
	return w.hab.bounds(p).get_center()

static func survey(w:Node,anchor:int)->Dictionary:
	var info:={"issue":"","zone":0,"volume":0.,"plants":0,"fill":0.,"air":0.,"reserve":0.,"peak":0.,
		"load":0.,"gap":0.,"seconds":0.,"leak":null,"ports":0,"dock":0,"members":[],"targets":{},"plants_at":{}}
	if not w.hab.pieces.has(anchor):
		info.issue="Select an installed building panel"
		return info
	var model:=Layout.new()
	model.pieces=w.hab.pieces.duplicate()
	for id in model.pieces:
		var p:Dictionary=model.pieces[id]
		if not Kit.LINERS.has(p.kind):continue
		var face:=p.duplicate()
		face.kind=Kit.LINERS[p.kind]
		model.pieces[id]=face
	var map:=Enclosure.new()
	map.rebuild(model)
	var zone:int=map.owners.get(anchor,0)
	if map.shared.has(anchor):
		info.issue="Shared partition · inspect a deck on one side"
		return info
	if not zone:
		var kind:String=model.pieces[anchor].kind
		info.issue="Match a floor and roof on the same grid"
		if kind=="gate":info.issue="A shutter cannot hold pressure"
		return info
	info.zone=zone
	info.volume=map.volumes[zone]
	info.members=map.boundaries[zone].keys()
	info.leak=map.leaks.get(zone)
	if info.leak!=null:info.issue="Open seam · finish the wall or replace the shutter"
	var best:=INF
	var proposed:=0
	var here:=_corner(w,anchor)
	for id in info.members:
		var p:Dictionary=w.hab.pieces[id]
		if p.kind in Kit.DOCKS and not map.shared.has(id):info.dock=id
		if p.kind in Kit.FEEDS:info.ports+=1
		if not Kit.LINERS.has(p.kind):continue
		var target:String=Kit.LINERS[p.kind]
		var crossing:=_crossing(w,p,target)
		if crossing:
			if p.kind in PLAIN:
				target=_wall(p.kind,false)
				info.ports+=1
			elif not info.issue:
				info.issue="Line %03d crosses a deck or roof · reroute it through a wall"%crossing
				info.leak=p.pos
		elif p.kind in PLAIN and not map.shared.has(id):
			# Put the dock at walk height. Inspecting a suitable wall gives
			# it first preference, followed by the nearest opaque wall.
			var normal:=Layout.turn(Vector3.BACK,p.yaw)
			var foot:=false
			for signum:float in [-1.,1.]:
				var at:Vector3=p.pos+signum*normal*.65
				if map.locate(at+Vector3.UP*.2)==zone and map.locate(at-Vector3.UP*.2)!=zone:foot=true
			if foot:
				var score:=0. if id==anchor else 1.+here.distance_to(p.pos)+(90. if p.kind=="window" else 0.)
				if score<best:
					proposed=id
					best=score
		info.targets[id]=target
	if not info.dock and proposed:
		info.dock=proposed
		info.targets[proposed]=_wall(w.hab.pieces[proposed].kind,true)
	if not info.issue:
		if info.targets.is_empty():info.issue="This shell is already pressure rated"
		elif not info.dock:info.issue="Fit a docking wall at floor level for access"
	for id in model.pieces:
		var p:Dictionary=model.pieces[id]
		if p.kind=="air_plant" and map.locate(p.pos+Vector3.UP*.25)==zone:
			info.plants+=1
			info.plants_at[id]=p.pos
			info.air+=w.hab.state[id].reserve
	info.fill=info.volume
	info.reserve=maxf(Habitat.LOCK_VOLUME,info.volume*.25)
	info.gap=maxf(0.,info.fill+info.reserve-info.air)
	info.load=Habitat.circulation(info.volume)
	info.peak=info.load+Habitat.pump_load(info.volume)
	info.seconds=info.volume/(maxi(1,info.plants)*Habitat.FLOW_PER_PLANT)
	return info

static func _near(w:Node,id:int)->bool:
	var p:Dictionary=w.hab.pieces[id]
	var box:AABB=w.hab.bounds(p)
	return w.actor.position.distance_to(w.actor.position.clamp(box.position,box.end))<=STAND_OFF

static func _pressurised(hab,p:Dictionary)->bool:
	if hab.hull.cells.is_empty():return false
	# Several small bays can share one long wall. Its midpoint may lie
	# entirely in a dry bay while another part still carries pressure.
	for room in hab.hull.boundaries:
		if hab.hull.boundaries[room].has(p.id) and hab.zones[room].air>.001:return true
	var size:Vector3=hab.dims(p)
	var centre:Vector3=hab.bounds(p).get_center()
	var normal:=Vector3.UP if size.y<1. else Layout.turn(Vector3.BACK,p.yaw)
	for s:float in [-1.,1.]:
		var zone:int=hab.hull.locate(centre+s*normal*.5)
		if zone and hab.zones[zone].air>.001:return true
	return false

static func _protection(w:Node,targets:Dictionary,undoing:=false)->String:
	w.hab.tick(0.)
	for id in targets:
		var p:Dictionary=w.hab.pieces.get(id,{})
		if not p or id not in w.works.bills:return "Structure changed · survey again"
		if _pressurised(w.hab,p):return "Live pressure boundary · recover air at a docking wall"
		if undoing and targets[id] in Design.SEALED and _crossing(w,p,targets[id]):
			return "Reroute the line before closing this crossing"
		if p.kind in Kit.DOCKS and w.hab.links.get(id,{}):return "Remove the attached lock or corridor first"
		if p.kind=="gate" and (w.hab.state[id].open or w.hab.state[id].outer>.001):
			return "Lower the shutter before changing the wall"
		if p.kind in Kit.DOCKS or targets[id] in Kit.DOCKS:
			var edge:AABB=w.hab.bounds(p).grow(.48)
			for feet:Vector3 in w.occupants():
				if edge.has_point(feet):return "Step away from the docking wall"
	return ""

static func quote(w:Node,id:int,mode:String,scan:Dictionary={})->Dictionary:
	var plan:={"error":"","mode":mode,"anchor":id,"targets":{},"order":{},"missing":{}}
	var panel:Dictionary=w.hab.pieces.get(id,{})
	if panel.is_empty() or not eligible(panel.kind) or id not in w.works.sites:
		plan.error="Select an installed factory panel"
		if panel and w.hab.catalog[panel.kind].rated:
			plan.error="Panel already pressure rated · inspect another piece"
		return plan
	if mode=="room":
		if scan.is_empty():scan=survey(w,id)
		plan.targets=scan.targets
		plan.error=scan.issue
	elif mode in options(panel.kind):
		var kind:String=Kit.LINERS[panel.kind] if mode=="piece" else _wall(panel.kind,mode=="door")
		plan.targets[id]=kind
		if _crossing(w,panel,kind):plan.error="Line crosses this panel · use a sealed feed-through"
	else:plan.error="Choose a compatible liner"
	if not plan.targets:return plan
	if not plan.error:plan.error=_protection(w,plan.targets)
	if not plan.error and not _near(w,id):plan.error="Stand within 12 m of the selected panel"
	if w.era()<w.works.cards.pressure_floor.era:plan.error="Unlock industrial pressure first"
	plan.order=Account.quote(w,id,plan.targets)
	plan.missing=plan.order.receipt.missing
	return plan

static func fit(w:Node,preview:Dictionary)->String:
	# Never install a stale survey or accept a caller's parts, credits or
	# material allocation. Rebuild both the geometry and the local bill.
	if not preview.has_all(["anchor","mode","targets","order"]):return "Survey the site again"
	var current:=quote(w,preview.anchor,preview.mode)
	if current.error:return current.error
	if current.targets!=preview.targets or current.order!=preview.order:return "Plan or stock changed · review the estimate"
	var result:=Account.install(w,current.order)
	if not result:
		if w.pilot.checklist.get("refit")==current.anchor and w.pilot.checklist.get("mode")==current.mode:
			w.pilot.checklist={}
		w.hab_view.sync()
		w.hands.event("place")
	return result

static func check_undo(w:Node,order:Dictionary)->String:
	if not Account.valid(w,order):return "A refitted piece has been removed"
	if not _near(w,order.anchor):return "Return to the refitted panel"
	var issue:=_protection(w,order.old,true)
	if issue:return issue
	var receipt:=Account.Supply.preview(order.returning,w.works.sources(order.at))
	if receipt.missing:return "Return "+w.goods(receipt.missing)+" to restore the old panels"
	return ""

static func undo(w:Node,order:Dictionary)->String:
	var issue:=check_undo(w,order)
	if issue:return issue
	issue=Account.undo(w,order)
	if not issue:w.hab_view.sync()
	return issue
