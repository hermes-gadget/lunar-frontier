extends RefCounted
## Two independent proposals. Foundation jacks are ordinary, paid pieces.
## A grade is one real cutter pass, never hidden inside a placement.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const Routing:=preload("res://scripts/frontier/sim/routing.gd")
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
const REACH:=64.
const CHANGED:="Site changed · review the estimate again"

static func _floors(w:Node,parts:Array)->Array:
	var out:=[]
	for p in parts:
		if not p is Dictionary or not p.get("kind") is String or p.kind not in w.works.cards:return []
		if not p.get("pos") is Vector3 or not p.pos.is_finite() or not p.get("yaw") is int:return []
		if p.kind in w.hab.catalog and w.hab.shape(p)=="floor":out.append(p)
	return out

static func _versions(w:Node)->Array:
	return [w.geo.revision,w.hab.revision,w.works.revision,w.net.revision,w.unlimited,w.era()]

static func _standing(w:Node,p:Dictionary,parts:Array)->bool:
	if w.hab.rooted(p):return true
	for lower in w.hab.near(p.pos)+parts:
		if lower.kind not in w.hab.catalog:continue
		# A neighbouring plate can cantilever the edge for placement.
		# Still offer a footing if there is no direct vertical load path.
		if w.hab.shape(lower) in ["column","module","wall","slope","lock"] and w.hab.supports(lower,p):
			return true
	return false

static func _intersects_line(w:Node,foot:Dictionary)->bool:
	var box:AABB=w.hab.bounds(foot)
	for line in w.net.links.values():
		if Routing.cuts(box.grow(Routing.clearance(line.kind)),line.path):return true
	return false

static func _legs(w:Node,deck:Dictionary,parts:Array,remote:int)->Array:
	var height:float=w.hab.catalog.foot.size.y
	var size:Vector3=w.hab.dims(deck)
	var points:=[deck.pos]
	points.append_array(w.hab.footings(deck))
	# Prefer the centre or the four shoes. On a slope the jack can bear
	# on a more suitable patch of exposed soil within the same panel.
	for i in range(1,roundi(size.x*2.)):
		for j in range(1,roundi(size.z*2.)):
			points.append(deck.pos+Vector3((i-size.x)*.5,0,(j-size.z)*.5))
	for top:Vector3 in points:
		var ground:float=w.hab.floor_level(top)
		var count:=roundi((top.y-ground)/height)
		if count<1 or count>16:continue
		var base:=top-Vector3.UP*(height*count)
		if base.y-ground<-.25 or base.y-ground>.55:continue
		var legs:=[]
		for level in count:
			var foot:={"kind":"foot","yaw":0,"pos":base+Vector3.UP*height*level,"color":deck.get("color",0)}
			if not remote and w.actor.position.distance_to(foot.pos)>REACH:break
			if w.works.check(foot,parts+legs)!="" or _intersects_line(w,foot):break
			legs.append(foot)
		if legs.size()==count:return legs
	return []

static func _price(w:Node,q:Dictionary)->String:
	var decks:=_floors(w,q.parts)
	if not decks:return "Select floor plates to check their footings"
	if q.remote:
		var issue:=Relay.issue(w,q.remote)
		if issue:return Relay.reason(issue,q.remote)
	else:
		for p in q.parts:
			if p.pos.distance_to(w.actor.position)>REACH:return "Move within 64 m of the selected work"
	var failed:=false
	for p in decks:
		if _standing(w,p,q.parts):continue
		q.unsupported.append(p.pos)
		var legs:=_legs(w,p,q.parts,q.remote)
		if legs.is_empty():failed=true
		q.supports.append_array(legs)
		q.parts.append_array(legs)
	if failed:return "No firm seat for a 4 m jack · change height or preview grading"
	var price:Dictionary=w.works.proposal(q.parts,q.remote,q.links)
	if price.error:return price.error
	for leg in q.supports:
		var box:AABB=w.hab.bounds(leg)
		for i in price.paths.size():
			if Routing.cuts(box.grow(Routing.clearance(q.links[i].kind)),price.paths[i]):
				return "Move the planned line clear of the jack"
	q.total=price.cost
	q.receipt=price.receipt
	q.missing=price.receipt.missing
	if not q.supports:return "The selected floor already has support"
	Supply.add(q.cost,w.hab.catalog.foot.cost,q.supports.size())
	return ""

static func supports(w:Node,parts:Array,links:Array=[],remote:=0)->Dictionary:
	var q:={"original":parts.duplicate(true),"parts":parts.duplicate(true),"links":links.duplicate(true),
		"remote":remote,"revisions":_versions(w),"unsupported":[],"supports":[],"receipt":{},
		"cost":{},"total":{},"missing":{}}
	q.problem=_price(w,q)
	q.error=q.problem
	if not q.error and q.missing:q.error="Need "+w.goods(q.missing)
	q.advice=q.error if q.error else "Fit %d foundation jack%s with this floor"%[q.supports.size(),"" if q.supports.size()==1 else "s"]
	return q

static func build_supported(w:Node,shown:Dictionary)->String:
	if not shown.get("original") is Array or not shown.get("links") is Array or not shown.get("remote") is int:return CHANGED
	var q:=supports(w,shown.original,shown.links,shown.remote)
	if q.error:return q.error
	if shown!=q:return CHANGED
	return w.works.place(q.parts,q.remote,q.links)

# Grade only the lowest storey. Never silently include the empty centre
# of a perimeter, a neighbouring yard or the hole between two rows.
static func _rectangle(w:Node,decks:Array,q:Dictionary)->String:
	if decks.is_empty():return "Choose a rectangular floor area"
	var y:=INF
	for p in decks:y=minf(y,p.pos.y)
	var panels:=[]
	var pad:=AABB()
	var area:=0.
	for p in decks:
		if absf(p.pos.y-y)>.01:continue
		if w.actor.position.distance_to(p.pos)>REACH:return "Move within 64 m of the floor"
		var box:AABB=w.hab.bounds(p)
		for other in panels:
			if other.intersects(box.grow(-.002)):return "Select each floor plate once"
		pad=box if not panels else pad.merge(box)
		area+=box.size.x*box.size.z
		panels.append(box)
	if absf(area-pad.size.x*pad.size.z)>.01:return "Grade one filled rectangle or row at a time"
	q.bounds=pad
	if minf(pad.size.x,pad.size.z)>64. or maxf(pad.size.x,pad.size.z)>128.:return "Select a smaller section · cutter limit 64 × 128 m"
	return ""

static func _profile(w:Node,q:Dictionary)->String:
	var pad:AABB=q.bounds
	var at:=pad.get_center()
	# Seat the underside of the slab on the finished soil. Use the same
	# half-metre sample centres and vertical layers as Bedrock.preview.
	at.y=pad.position.y
	var depth:=1.
	var gap:=INF
	for i in range(floori(pad.position.x*2.),ceili(pad.end.x*2.)):
		for j in range(floori(pad.position.z*2.),ceili(pad.end.z*2.)):
			var x:=i*.5+.25
			var z:=j*.5+.25
			if x<pad.position.x or x>pad.end.x or z<pad.position.z or z>pad.end.z:continue
			var column:Array=w.geo.bed.column(x,z)
			var layer:=0
			while layer+1<column.size() and column[layer+1]<=pad.end.y:layer+=2
			depth=maxf(depth,absf(at.y-column[layer])+.125)
			# The same rectangular cutter reaches up and down. Do not break
			# into another tunnel or bury an overhang behind the chosen pad.
			if layer:gap=minf(gap,at.y-column[layer-1])
			if layer+1<column.size():gap=minf(gap,column[layer+1]-at.y)
	if depth>=gap:return "A second rock layer crosses the pass · grade a smaller area"
	if depth>48.:return "Grade the cliff in smaller lifts"
	var flip:=pad.size.x>64.
	var size:=Vector3(pad.size.z,depth,pad.size.x) if flip else Vector3(pad.size.x,depth,pad.size.z)
	q.op={"mode":"grade","pos":at,"size":size,"yaw":PI*.5 if flip else 0.,"slope":0.}
	var brush:=Bed.prepare(q.op)
	q.bounds=brush.bounds
	for p in _floors(w,q.parts):
		if absf(p.pos.y-pad.end.y)>.01:continue
		for toe:Vector3 in w.hab.footings(p)+[p.pos]:
			if absf(w.geo.bed.floor_after(toe,brush)-at.y)>.02:
				return "A footing crosses a ledge · grade a smaller area"
	return ""

static func _estimate(w:Node,q:Dictionary)->String:
	if q.remote:return "Operate the cutter at the site"
	var issue:=_rectangle(w,_floors(w,q.parts),q)
	if issue:return issue
	issue=_profile(w,q)
	if issue:return issue
	# Field cutter protection collects sites within 60 m of its origin.
	# A large rectangular pad can also cover buildings beyond that radius.
	var outside:=[]
	for p in w.works.sites.values():
		if p.pos.distance_to(q.op.pos)<60.:continue
		var box:AABB=w.works.box(p)
		if box.intersects(q.bounds):outside.append(box)
	if outside:
		var guarded:Dictionary=w.geo.preview(q.op,outside)
		if not guarded.ok:return guarded.reason
	var result:Dictionary=w.ops.terrain(q.op,false)
	# The live cutter can refuse a pass for lack of material or battery.
	# Keep the real measured volumes visible even in that case.
	var volume:Dictionary=result if result.ok else w.geo.preview(q.op)
	q.cut=volume.cut
	q.fill=volume.fill
	if not w.unlimited:
		q.need=maxf(0.,q.fill-q.cut-q.spoil)
		q.charge=(q.cut+q.fill)*(.000035 if w.era()>=5 else .00025)
	if q.charge>1.:return "Too much for one charge · select a smaller section"
	return "" if result.ok else result.reason

static func grade(w:Node,parts:Array,remote:=0)->Dictionary:
	var q:={"parts":parts.duplicate(true),"remote":remote,"op":{},"bounds":AABB(),"cut":0.,"fill":0.,
		"charge":0.,"need":0.,"spoil":w.ops.spoil,"revisions":_versions(w)}
	q.error=_estimate(w,q)
	q.advice=q.error if q.error else "Grade the marked area only. Place the floor separately."
	return q

static func apply_grade(w:Node,shown:Dictionary)->String:
	if not shown.get("parts") is Array or not shown.get("remote") is int:return CHANGED
	var q:=grade(w,shown.parts,shown.remote)
	if q.error:return q.error
	if q!=shown:return CHANGED
	var result:Dictionary=w.ops.terrain(q.op,true)
	return "" if result.ok else result.reason
