extends RefCounted
## Fit a new run to nearby plant once, when it is quoted. Store the resolved
## bends with the line, so rebuilding a neighbour never moves installed cargo.
const MAX_BLOCKS:=16
const MARGIN:=12.
const Approach:=preload("res://scripts/frontier/hab/approach.gd")

static func clearance(kind:String)->float:
	return .24 if kind=="pipe" else .61

static func cuts(box:AABB,points:PackedVector3Array)->bool:
	for i in range(1,points.size()):
		if box.intersects_segment(points[i-1],points[i])!=null:return true
	return false

static func cabin(hab,piece:Dictionary)->bool:
	# Hearth is already a network terminal. Adjacent walkable volumes
	# aren't machines, but parcels must still go around their hulls.
	return piece.kind!="hearth" and piece.kind in hab.catalog and hab.shape(piece) in ["module","lock"]

static func rear_bay(hab,home:Dictionary)->AABB:
	# Use the real, offset expansion socket. The habitat datum is at
	# the cabin, not at the centre of the ramp-inclusive footprint.
	var yaw:=posmod(roundi(home.yaw/(PI*.5)),4)
	var port:Dictionary=hab.sockets({"kind":"hearth","pos":home.pos,"yaw":yaw})[0]
	var depth:float=hab.catalog.crew_wing.size.z
	return hab.bounds({"kind":"crew_wing","pos":port.pos+port.dir*depth*.5,"yaw":yaw})

static func _extent(points:PackedVector3Array)->AABB:
	var box:=AABB(points[0],Vector3.ZERO)
	for point in points:box=box.expand(point)
	return box.grow(MARGIN)

static func cabins(hab,points:PackedVector3Array,extra:Array,planned:Array)->Array:
	var boxes:=planned.duplicate()
	var extent:=_extent(points)
	for p in hab.near(extent.get_center(),extent.size.length()*.5+8.):
		if cabin(hab,p):
			var box:AABB=hab.bounds(p)
			if extent.intersects(box):boxes.append(box)
	for p in extra:
		if cabin(hab,p):boxes.append(hab.bounds(p))
	return boxes

static func _nearby(hab,source,points:PackedVector3Array,line:Dictionary,endpoints:bool,out:Array)->void:
	var extent:=_extent(points)
	for m:Dictionary in source.machines.values():
		var size:Vector3=m.size
		if absf(sin(m.yaw))>.5:size=Vector3(size.z,size.y,size.x)
		var box:=AABB(m.pos-Vector3(size.x,0.,size.z)*.5,size)
		if not extent.intersects(box):continue
		# A route ends exactly on the faces of its own two terminals.
		var own:bool=endpoints and (m.id==line.a or m.id==line.b)
		var outer:=box.grow(clearance(line.kind))
		out.append({"id":m.id,"box":box.grow(-.015) if own else outer,"outer":outer,"terminal":own})
		if m.get("site_kind")=="hearth":
			var home:={"kind":"hearth","pos":m.pos,"yaw":roundi(m.yaw/(PI*.5))}
			var ramps:=Approach.access_for_line(hab,home)
			var ramp:AABB=ramps[0]
			for i in ramps.size():
				ramps[i]=ramps[i].grow(clearance(line.kind))
				ramp=ramp.merge(ramps[i])
			# Keep a sloped landing to one routing obstacle. Its separate
			# slices still permit clear crossings over or under the tread.
			out.append({"id":m.id,"box":ramp,"outer":ramp,"treads":ramps})

static func _flat(v:Vector3)->Vector3:
	return Vector3(v.x,0.,v.z)

static func _walk(a:Vector3,b:Vector3,obstacles:Array,padding:=.14)->PackedVector3Array:
	# Visibility graph over just the footprints met so far. A hall full of
	# unrelated machines costs no extra nodes. Raised crossings stay raised.
	var graph:=AStar3D.new()
	graph.add_point(0,_flat(a))
	graph.add_point(1,_flat(b))
	var masks:=[]
	for box:AABB in obstacles:
		var rect:=AABB(box.position*Vector3(1.,0.,1.)-Vector3.UP,Vector3(box.size.x,2.,box.size.z))
		masks.append(rect)
		rect=rect.grow(padding)
		for x in [rect.position.x,rect.end.x]:
			for z in [rect.position.z,rect.end.z]:
				graph.add_point(graph.get_point_count(),Vector3(x,0.,z))
	for i in graph.get_point_count():
		var p:=graph.get_point_position(i)
		for j in i:
			var q:=graph.get_point_position(j)
			var open:=true
			for box:AABB in masks:
				if box.intersects_segment(p,q)!=null:
					open=false
					break
			if open:graph.connect_points(i,j)
	return graph.get_point_path(0,1)

# An outlet can point into the side of the receiving machine. If its
# standard lead ends inside that machine's clearance, the graph cannot
# leave its first node. Centre that elbow in the gap, keeping *both*
# full-width machine clearances on the walk between the two elbows.
static func _elbows(line:Dictionary,points:PackedVector3Array,plant:Array,obstacles:Array)->Dictionary:
	var faces:={}
	for item in plant:
		if item.get("terminal",false):faces[item.id]=item.outer
	if faces.size()!=2:return {}
	var inset:=clearance("belt")
	var result:={"a":points[1],"b":points[-2],"padding":.14}
	var adjusted:=false
	for from_start in [true,false]:
		var mouth:=points[0] if from_start else points[-1]
		var lead:=points[1] if from_start else points[-2]
		var across:AABB=faces[line.b if from_start else line.a]
		if across.intersects_segment(mouth,lead)==null:continue
		var dir:=mouth.direction_to(lead)
		var gap:float=(across.get_center()-mouth).dot(dir)-across.size.dot(dir.abs())*.5+inset
		var margin:=gap*.5-inset
		if margin<.01:return {"blocked":true}
		result["a" if from_start else "b"]=mouth+dir*(gap*.5)
		result.padding=minf(result.padding,margin)
		adjusted=true
	if not adjusted:return {}
	for wall:AABB in faces.values():
		if not obstacles.has(wall):obstacles.append(wall)
	return result

static func _grade(walk:PackedVector3Array,a:Vector3,b:Vector3,lift:bool)->Array:
	var span:=0.
	var widest:=0.
	var riser:=0
	for i in range(1,walk.size()):
		var run:=walk[i].distance_to(walk[i-1])
		span+=run
		if run>widest:
			widest=run
			riser=i
	if span<.05:return []
	var bends:=[a]
	var along:=0.
	for i in range(1,walk.size()):
		var position:=walk[i]
		along+=position.distance_to(walk[i-1])
		if lift and absf(a.y-b.y)>.1:
			if i==riser:
				var knee:=position.lerp(walk[i-1],.5)
				bends.append(knee+Vector3.UP*a.y)
				bends.append(knee+Vector3.UP*b.y)
			position.y=a.y if i<riser else b.y
		else:position.y=lerpf(a.y,b.y,along/span)
		bends.append(position)
	return bends

static func _blocked(w:Node,net,id:int,manual:bool)->String:
	# A template's local IDs are not installed station numbers.
	if id<0:
		return "Route crosses planned equipment · adjust supports" if manual else "Route blocked by planned equipment · add a support"
	if net!=w.net:
		return "Route crosses station %03d · adjust supports"%id if manual else "Route blocked at %03d · add a support"%id
	var kind:String=net.machines[id].kind
	var label:String="%s %03d"%[net.cards.get(kind,{}).get("name","Station"),id]
	if manual:return "Route crosses %s · undo the last support and aim wider."%label
	return "%s blocks the route. Aim at open ground beside it to add a support."%label

static func fit(w:Node,net,line:Dictionary,planned:Array=[])->String:
	if line.kind=="power":return ""
	var points:PackedVector3Array=net.path(line.kind,line.a,line.b,line.via)
	var plant:=[]
	_nearby(w.hab,net,points,line,true,plant)
	# A quoted blueprint has a local ID space and must also clear the
	# installed plant, even where those two sets of IDs happen to match.
	if net!=w.net:_nearby(w.hab,w.net,points,line,false,plant)
	for box:AABB in planned:
		var outer:=box.grow(clearance(line.kind))
		plant.append({"id":-1,"box":outer,"outer":outer})
	var constraints:=[]
	var first:=0
	var compact:=false
	var padding:=.14
	while true:
		var clear:=true
		for obstacle in plant:
			if not cuts(obstacle.box,points):continue
			if obstacle.has("treads"):
				var blocked:=false
				for tread in obstacle.treads:
					if cuts(tread,points):
						blocked=true
						break
				if not blocked:continue
			if first==0:first=obstacle.id
			clear=false
			if not line.via.is_empty() or points.size()<4:
				return _blocked(w,net,first,not line.via.is_empty())
			if constraints.has(obstacle.outer) or constraints.size()>=MAX_BLOCKS:
				return _blocked(w,net,first,false)
			constraints.append(obstacle.outer)
		if clear:
			if first!=0:
				line.via=Array(points.slice(1,points.size()-1))
				if first>0:line.detour=first
			return ""
		var a:=points[1]
		var b:=points[-2]
		var bends:=_grade(_walk(a,b,constraints,padding),a,b,line.kind=="lift")
		if bends.is_empty() and not compact and line.kind=="belt" and constraints.size()<=MAX_BLOCKS-2:
			# Only a failed automatic route can reach this fallback. Hand
			# supports, short straight couplings and paid lines stay fixed.
			var leads:=_elbows(line,points,plant,constraints)
			if leads.get("blocked",false):
				if net!=w.net:return "No room for the belt turn · rotate a machine or leave a 1.3 m gap."
				return "No room to turn between %03d and %03d. Rotate a machine or leave a 1.3 m gap."%[line.a,line.b]
			if leads:
				compact=true
				padding=leads.padding
				bends=_grade(_walk(leads.a,leads.b,constraints,padding),leads.a,leads.b,false)
		if bends.is_empty():
			return _blocked(w,net,first,false)
		points=net.path(line.kind,line.a,line.b,bends)
	return ""
