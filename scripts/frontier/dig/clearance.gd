extends RefCounted
## Hand tools can cut below a bridge or raise a bank beside an exchange.
## Reserve the actual changed columns against only the nearby segments of
## each fixed path. A cut and a fill on the same grade have different risks.
const Routing:=preload("res://scripts/frontier/sim/routing.gd")
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
const BRIDGE:="Keep the Switchback bridge footings clear"
var passages:Array[AABB]=[]
var _cases:Array[AABB]=[]
var _feet:Array[AABB]=[]
var _piers:Array[AABB]=[]
var _buried:Array[Dictionary]=[]
var _exposed:Array[Dictionary]=[]
var _flight:=Callable()
var _carrier:=Callable()

static func foundation(w:Node,p:Dictionary,brush:Dictionary)->String:
	if p.kind in w.hab.catalog:return Approach.earth(w,p,brush)
	if p.kind=="kestrel" or brush.mode=="fill":return ""
	# Match the placement test in Works. Ground can end exactly on the
	# bottom of a machine's box, so a cut need never intersect that box.
	var probe:Vector3=p.pos+Vector3.UP*.5
	var limit:float=p.pos.y-1.3
	if w.geo.floor_at(probe)<=limit or w.geo.bed.floor_after(probe,brush)>limit:return ""
	for deck in w.hab.near(p.pos):
		if w.hab.shape(deck) in ["floor","roof"] and w.works.box(deck).grow(.07).has_point(p.pos):return ""
	return "Keep solid ground under "+w.works.site_name(p.id)

static func piers(w:Node,line:Dictionary,box:AABB)->Array[AABB]:
	# Match the paired legs of the installed viaduct in Transit View.
	# A deep crossing can be a long way below the deck itself.
	var found:Array[AABB]=[]
	if line.kind!="station":return found
	var area:=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)).grow(1.2)
	var path:PackedVector3Array=line.path
	for i in range(1,path.size()):
		var u:=path[i-1]
		if u.y<box.position.y or not area.has_point(Vector2(u.x,u.z)):continue
		var ground:float=w.geo.floor_at(u)
		var rise:=u.y-ground
		if rise-.23<=.24:continue
		var side:=Basis.looking_at(path[i]-u).x*.84
		for leg:Vector3 in [u-side,u+side]:
			var support:=AABB(Vector3(leg.x-.34,ground-.28,leg.z-.34),Vector3(.68,rise,.68))
			if support.intersects(box):found.append(support)
	return found

# Clip once for the whole brush. Preserve the endpoints of each passing
# segment so a diagonal never reserves its entire bounding rectangle.
static func _gauge(out:Array[Dictionary],box:AABB,path:PackedVector3Array,half_width:float,low:float,high:float,issue:String)->void:
	var offset:=Vector3(half_width,high,half_width)
	var grow:=Vector3(half_width*2.,high-low,half_width*2.)
	var reach:=AABB(box.position-offset,box.size+grow)
	for i in range(1,path.size()):
		if reach.intersects_segment(path[i-1],path[i])!=null:
			out.append({"a":path[i-1],"b":path[i],"offset":offset,"grow":grow,"issue":issue})

static func _crossing(cell:AABB,segments:Array[Dictionary])->String:
	for span in segments:
		var zone:=AABB(cell.position-span.offset,cell.size+span.grow)
		if zone.intersects_segment(span.a,span.b)!=null:return span.issue
	return ""

func _fill(cell:AABB)->String:
	for box in passages:
		if cell.intersects(box):return Approach.KEEP
	for box in _cases:
		if cell.intersects(box):return "Collect the cargo case before filling"
	if _carrier.is_valid() and _carrier.call(cell):return "Move the Outrider clear of the fill"
	if _flight.is_valid():
		var airspace:String=_flight.call(cell)
		if airspace:return airspace
	return _crossing(cell,_buried)

func _cut(cell:AABB)->String:
	for box in _feet:
		if cell.intersects(box):return "Collect the cargo case before digging"
	for pier in _piers:
		if cell.intersects(pier):return BRIDGE
	return _crossing(cell,_exposed)

func review(w:Node,op:Dictionary,keep:Array,q:Dictionary)->Dictionary:
	var box:AABB=q.bounds
	for item:Dictionary in w.caches.values():
		var feet:Vector3=item.pos
		if not box.grow(.8).has_point(feet):continue
		if q.fill>0.:
			var height:=.53 if item.get("rescue",false) else .28
			_cases.append(AABB(feet-Vector3(.39,0,.30),Vector3(.78,height,.60)))
		# Leave the top of an old buried case open to restorative digs.
		if q.cut>0.:_feet.append(AABB(feet-Vector3(.39,.3,.30),Vector3(.78,.25,.60)))
	var d=w.freight.transit
	if q.fill>0.:
		if d.flight_conflict(box)!="":_flight=d.flight_conflict
		if w.freight.carrier and w.freight.carrier.overlaps(box):_carrier=w.freight.carrier.overlaps
		for link:Dictionary in w.net.links.values():
			var radius:=Routing.clearance(link.kind)
			_gauge(_buried,box,link.path,radius,-radius,radius,"Reroute %s %03d outside the fill"%[link.kind,link.id])
	for line:Dictionary in d.lines.values():
		if line.kind=="hopper":continue
		var rail:bool=line.kind=="station"
		var why:="Keep %s %03d clear or retire it in Dispatch"%[d.CLASS[line.kind],line.id]
		if q.fill>0.:
			_gauge(_buried,box,line.path,1.4,-.26 if rail else .08,3.1 if rail else 2.65,why)
		if q.cut>0.:
			# Protect the shallow roadbed. Deeper bores can pass below.
			_gauge(_exposed,box,line.path,1.2,-1. if rail else -.62,-.55 if rail else -.18,why)
			if rail:_piers.append_array(piers(w,line,box))
	var fills:=_fill if passages or _cases or _buried or _flight.is_valid() or _carrier.is_valid() else Callable()
	var cuts:=_cut if _feet or _piers or _exposed else Callable()
	if not fills.is_valid() and not cuts.is_valid():return q
	return w.geo.preview(op,keep,fills,cuts)
