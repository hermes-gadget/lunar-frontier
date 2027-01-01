extends RefCounted
## Every occupied cell has a permanent local identity. Modules and the
## crane's escrow are authoritative even with the Moon camera active.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const Life:=preload("res://scripts/frontier/orbit/housekeeping.gd")
const M:=Life.M
const H:=M.Holds
const REACH:=7.5
const METHODS:=["crane","eva"]
var o
var modules:={}
var life:=Life.new()
var project:={}
var serial:=2
var revision:=0
var builds:={"crane":0,"eva":0}
var _occupied:={}
var _by_kind:={}
var _dock_ids:=[]

func bind(orbit)->void:
	o=orbit
	life.owner=orbit

func commission()->void:
	if modules:return
	modules=P.first()
	_index()

func _index()->void:
	revision+=1
	_occupied=P.footprints(modules)
	_by_kind.clear()
	_dock_ids=[1]
	for id:int in modules:
		var kind:String=modules[id].kind
		if not kind in _by_kind:_by_kind[kind]=[]
		_by_kind[kind].append(id)
		if kind=="dock":_dock_ids.append(id)
	_dock_ids.sort()
	life.update_grid(0.)
	# The pad audit and both modes of spacecraft always quote against
	# the same rack limits, even when there is no mounted scene.
	o.w.port.freight.racks=count("rack")+int(o.get("voyage")!=null and o.voyage.yard>0)

func snapshot()->Dictionary:
	return {"version":1,"modules":modules.duplicate(true),"serial":serial,"project":project.duplicate(true),
		"builds":builds.duplicate(),"life":life.snapshot()}

func restore(data:Dictionary)->void:
	if not o.online():return
	if data.is_empty():
		commission()
		return
	modules=data.modules.duplicate(true)
	serial=data.serial
	project=data.project.duplicate(true)
	builds=data.builds.duplicate()
	_index()
	life.restore(data.life)

func count(kind:String)->int:return _by_kind.get(kind,[]).size()
func first(kind:String)->int:return _by_kind[kind][0] if count(kind) else 0
func online(id:int)->bool:return life.ok.has(id)
func has_live(kind:String)->bool:
	for id in _by_kind.get(kind,[]):
		if online(id):return true
	return false

func dock_count()->int:return maxi(1,_dock_ids.size())
func dock_issue(n:int)->String:
	if n<0 or n>=dock_count():return "Dock not fitted"
	if n and not online(_dock_ids[n]):return "Restore power to Dock %02d"%(n+1)
	return ""

func collar(n:int)->Transform3D:
	var m:Dictionary=modules.get(_dock_ids[n],{}) if n>=0 and n<_dock_ids.size() else {}
	return P.socket(m,2 if not n else m.face) if m else Transform3D(Basis.IDENTITY,Vector3.BACK*6.)

func node_name(id:int)->String:
	return "%s   %02d"%[P.TITLE[modules[id].kind],id] if modules.has(id) else "Unfitted"

func occupants()->int:return life.crew

func sockets()->Array:
	var result:=[]
	for id:int in modules:
		var parent:Dictionary=modules[id]
		for face:int in 4:
			if not P.access(parent,face):continue
			if parent.cell+P.DIR[face] in _occupied:continue
			result.append({"id":id,"face":face,"point":P.socket(parent,face).origin})
	return result

func technology(kind:String)->String:
	if kind not in P.PROJECTS:return "Select a module"
	if kind=="spine":return ""
	if not count("spine"):return "Build a pressure spine first"
	if kind in ["radiator","wing","rack"]:return ""
	if not count("wing") or not count("radiator"):return "Fit a solar wing and a thermal wing"
	if kind=="dock" and dock_count()>=16:return "All docking channels occupied"
	if kind=="wheel":
		if count(kind):return "Cairn already has a wheel"
		if not count("habitat") or not count("farm"):return "Build watch quarters and a farm"
	if kind=="gantry":
		if count(kind):return "Expand the existing yard"
		if not life.crew:return "Welcome a resident watch to the wheel"
	return ""

func quote(kind:String,parent:int,face:int,method:="crane",funds:=true)->Dictionary:
	var offer:={"issue":"","fit":"","cost":{},"short":{},"piece":{},"method":method,"parent":parent,"face":face}
	if kind not in P.PROJECTS or not parent in modules or face<0 or face>3 or method not in METHODS:
		offer.issue="Select an open attachment"
		offer.fit=offer.issue
		return offer
	var piece:=P.offer(parent,modules[parent],face,kind)
	offer.piece=piece
	offer.cost=P.COST[kind].duplicate()
	offer.fit=P.issue(modules,piece,_occupied)
	offer.issue=offer.fit
	if not offer.issue:offer.issue=technology(kind)
	if not offer.issue and project:offer.issue="Complete or cancel the current assembly"
	if method=="eva" and not offer.issue:
		if not o.room.eva:offer.issue="Use the exterior airlock first"
		elif P.socket(modules[parent],face).origin.distance_to(o.room.at)>REACH:offer.issue="Move within 7.5 m of the selected port"
		elif encloses(piece,o.room.at):offer.issue="Stand clear of the incoming hull"
	var racks:Dictionary=o.dry()
	for key in offer.cost:
		var short:int=offer.cost[key]-int(racks.get(key,0))
		if short>0:offer.short[key]=short
	if not offer.issue and funds and offer.short:offer.issue="Deliver "+o.w.goods(offer.short)
	return offer

static func encloses(piece:Dictionary,point:Vector3)->bool:
	var relative:=P.location(piece).affine_inverse()*point
	if piece.kind=="wheel":
		return absf(relative.z)<6.35 and Vector2(relative.x,relative.y).length()<42.6
	return maxf(absf(relative.z),maxf(absf(relative.x),absf(relative.y)))<6.38

func begin(kind:String,parent:int,face:int,method:String)->String:
	if o.where!="orbit":return "Run assembly from Cairn"
	if o.get("voyage") and o.voyage.job:return "Wait for Halcyon assembly or refund its section"
	if o.boarding():return "Release your seat before starting a lift"
	if method=="crane" and not o.room.safe():return "Return to a cabin to operate the crane"
	var q:=quote(kind,parent,face,method)
	if q.issue:return q.issue
	if not M.take(o.dry(),q.cost):return "The manifest changed"
	project={"piece":q.piece,"cost":q.cost,"method":method,"elapsed":0.,"duration":duration(kind)}
	return ""

static func duration(kind:String)->float:
	return 9. if kind=="wheel" else 6. if kind=="gantry" else 3.2

func cancel()->void:
	if not project:return
	M.add(o.dry(),project.cost)
	project={}

func refunds()->Dictionary:
	var reserved:Dictionary=project.get("cost",{}).duplicate()
	if life.call:M.add(reserved,Life.TRANSFER)
	if o.get("voyage") and o.voyage.job:M.add(reserved,o.voyage.refunds())
	return reserved

func signal_event(title:String,body:String)->void:
	if o.away():
		o._notice=title
		o._detail=body
		o._time=5.
	else:o.w.report(title,body)

func _finish()->void:
	var piece:Dictionary=project.piece
	if o.where=="orbit" and o.room.eva and encloses(piece,o.room.at):return
	var method:String=project.method
	modules[serial]=piece
	builds[method]+=1
	serial+=1
	project={}
	_index()
	var message:String=life.fault.get(serial-1,"Operational")
	signal_event(node_name(serial-1),message)
	if piece.kind=="wheel":o.w.channel.offer("tess_wheel")

func switch_module(id:int)->String:
	if not id in modules or id==1:return "The core stays live"
	var m:Dictionary=modules[id]
	if m.kind=="dock" and m.enabled:
		for r:Dictionary in o.routes.fleet.values():
			if r.dock==_dock_ids.find(id) and r.phase!="stand":return "Docking interlock active"
	m.enabled=not m.enabled
	life.update_grid(0.)
	return ""

func release_reason(id:int)->String:
	if not id in modules or id==1:return "The core is permanent"
	if project:return "Finish the current lift"
	if o.get("voyage") and id==o.voyage.anchor:return "The transfer shipyard occupies this gantry"
	if o.where!="orbit" or not o.room.safe():return "Return to a cabin"
	var m:Dictionary=modules[id]
	if encloses(m,o.room.at):return "Step outside the module first"
	if m.kind in ["wheel","habitat"] and life.crew+life.call and count(m.kind)==1:return "The watch needs these berths"
	if m.kind=="wheel" and (count("gantry") or life.speed>.005):return "Stop the wheel and remove the gantry first"
	for other in modules:
		if modules[other].parent==id:return "Supports "+node_name(other)
	if m.kind=="dock":
		if id!=_dock_ids.back():return "Remove the outermost numbered dock first"
		for r:Dictionary in o.routes.fleet.values():
			if r.dock==_dock_ids.find(id):return "Move the schedule at pad %03d to another dock"%r.pad
	var linked:String=o.trade.release_reason(id)
	if linked:return linked
	var removing:int=int(m.kind=="rack")
	var pending:Dictionary=o.routes.inbound()
	var goods:Dictionary=o.dry().duplicate()
	M.add(goods,pending.stock)
	M.add(goods,P.COST[m.kind])
	if not H.fits(o.w.net.items,goods,o.cells()-32*removing,o.limit()-2400.*removing):return "Clear space for all recovered parts and arrivals"
	if M.sum(o.bulk)+M.sum(pending.bulk)>o.bulk_capacity()-96*removing:return "Empty the attached tanks first"
	return ""

func remove(id:int)->String:
	var reason:=release_reason(id)
	if reason:return reason
	var m:Dictionary=modules[id]
	M.add(o.dry(),P.COST[m.kind])
	modules.erase(id)
	_index()
	return ""

func tick(dt:float)->void:
	if not o.online():return
	if project:
		project.elapsed=minf(project.duration,project.elapsed+dt)
		if project.elapsed+.00001>=project.duration:_finish()
	life.tick(dt)
