extends RefCounted
## Deck-space visibility graph. Exact authored service marks are kept in
## metres, even when a room is rotated, rebuilt or far from the origin.
const CLEARANCE := .34
const LANE := .39
const NAMES := ["Inez","Sam","Noor"]
const WINGS := ["workshop","crew_wing"]
var _hab:WeakRef
var hab:
	get:return _hab.get_ref()
var decks := {}
var plans := {}
var _version := -1

func setup(h,fixtures_only:=false)->void:
	# A habitat also keeps an aisle graph for the pilot's local equipment.
	# Let the habitat disappear on a new game without a reference cycle.
	_hab=weakref(h)
	decks.clear()
	_version=-1
	if fixtures_only:return
	for key in WINGS:
		var file:String="res://assets/settlement/"+key+".json"
		plans[key]=JSON.parse_string(FileAccess.get_file_as_string(file))

static func _v(p:Array)->Vector3:
	return Vector3(p[0],p[1],p[2])

func _local(room:Dictionary,at:Vector3)->Vector3:
	return hab.turn(at-room.pos,-room.yaw)

func _world(room:Dictionary,at:Vector3)->Vector3:
	return room.pos+hab.turn(at,room.yaw)

static func _core(center:Vector3,size:Vector3,pad:=CLEARANCE)->AABB:
	var start:=center-size*.5
	start.y=-.2
	size.y=2.
	return AABB(start,size).grow(pad)

func deck(id:int)->Dictionary:
	if _version!=hab.revision:
		decks.clear()
		_version=hab.revision
	if decks.has(id):return decks[id]
	var p:Dictionary=hab.pieces[id]
	var walls:=[]
	var size:Vector3=hab.catalog[p.kind].size
	if p.kind=="hearth":
		# All H01 appliances lie beyond the 2.5 m wide clear aisle.
		size=Vector3(3.02,3.,10.)
	elif p.kind in plans:
		for box in plans[p.kind].godot_collision_boxes:
			var at:=_v(box.centre)
			var s:=_v(box.size)
			if box.has("follows") or at.y+s.y*.5<=.96 or at.y-s.y*.5>2.78:continue
			walls.append(_core(at,s))
	elif p.kind=="control":
		for x in [-1.15,1.15]:walls.append(_core(Vector3(x,0,-2.31),Vector3(2,1.21,2)))
	for fixture in hab.fixtures.get(id,[]):
		var box:AABB=hab.bounds(hab.pieces[fixture])
		var extent:Vector3=hab.turn(box.size,-p.yaw).abs()
		walls.append(_core(_local(p,box.get_center()),extent))
	var limit:=Vector3(size.x*.5-.53,0,size.z*.5-.53)
	decks[id]={"limit":limit,"walls":walls}
	return decks[id]

static func _inside(d:Dictionary,point:Vector3)->bool:
	if absf(point.x)>d.limit.x or absf(point.z)>d.limit.z:return false
	for wall:AABB in d.walls:
		if wall.has_point(point):return false
	return true

static func _free(d:Dictionary,a:Vector3,b:Vector3)->bool:
	for wall:AABB in d.walls:
		if wall.intersects_segment(a,b)!=null:return false
	return true

func clear(id:int,a:Vector3,b:Vector3)->bool:
	var p:Dictionary=hab.pieces[id]
	var d:=deck(id)
	return _inside(d,_local(p,b)) and _free(d,_local(p,a),_local(p,b))

func _path(d:Dictionary,start:Vector3,goal:Vector3)->Array:
	if not _inside(d,goal):return []
	# A builder can drop a free-standing furnishing over a resident. Exit
	# by the shortest exposed edge before planning around the new obstacle.
	for wall:AABB in d.walls:
		if not wall.has_point(start):continue
		var pad:=wall.grow(.025)
		var exits:=[]
		for x in [pad.position.x,pad.end.x]:exits.append(Vector3(x,0,start.z))
		for z in [pad.position.z,pad.end.z]:exits.append(Vector3(start.x,0,z))
		exits.sort_custom(func(a,b):return a.distance_squared_to(start)<b.distance_squared_to(start))
		for edge:Vector3 in exits:
			if not _inside(d,edge):continue
			var way:=_path(d,edge,goal)
			if not way.is_empty():return [edge]+way
		return []
	if _free(d,start,goal):return [goal]
	var points:=[start,goal]
	for obstacle:AABB in d.walls:
		var box:=obstacle.grow(.027)
		for x in [box.position.x,box.end.x]:
			for z in [box.position.z,box.end.z]:
				var corner:=Vector3(x,0,z)
				if _inside(d,corner):points.append(corner)
	var graph:=AStar3D.new()
	for i in points.size():
		graph.add_point(i,points[i])
		for j in i:
			if _free(d,points[i],points[j]):graph.connect_points(i,j)
	var result:=Array(graph.get_point_path(0,1))
	if not result.is_empty():result.pop_front()
	return result

func _walk(path:Array,id:int,from:Vector3,to:Vector3)->bool:
	var room:Dictionary=hab.pieces[id]
	var points:=_path(deck(id),_local(room,from),_local(room,to))
	for local in points:
		var point:=_world(room,local)
		if point.distance_to(from)>.015:path.append({"pos":point,"room":id})
	return not points.is_empty()

func open(id:int,slot:int,next:int)->bool:
	return hab.zones.has(id) and hab.zones.has(next) and hab.links.get(id,{}).get(slot)==next and hab.accessible(id,slot)

# A shaft is a transport edge, never a walkable column. A resident may
# cross to another collar on this floor or take the car to the other one.
# There must be a real pressure deck outside each door, including at the
# destination. Do not route through airlocks or an exposed personnel lift.
func landings(shaft:int)->Array:
	var stops:=[]
	for door in hab.sockets(hab.pieces[shaft]):
		var peer:int=hab.links.get(shaft,{}).get(door.slot,0)
		if not hab.zones.has(peer) or not hab.pieces.has(peer) or not hab.passage(shaft,door.slot):continue
		var room:Dictionary=hab.pieces[peer]
		if room.kind=="shaft" or absf(room.pos.y-door.pos.y)>.01:continue
		var through:Vector3=door.pos+door.dir.cross(Vector3.UP)*LANE
		var enter:Vector3=through+door.dir
		if not clear(peer,through,enter):continue
		stops.append({"room":peer,"gate":door.slot,"pos":enter})
	return stops

func _exits(id:int)->Array:
	var exits:=[]
	for door in hab.sockets(hab.pieces[id]):
		var peer:int=hab.links.get(id,{}).get(door.slot,0)
		if not peer or not hab.zones.has(peer) or not hab.passage(id,door.slot):continue
		var through:Vector3=door.pos+door.dir.cross(Vector3.UP)*LANE
		if not _free(deck(id),_local(hab.pieces[id],through-door.dir),_local(hab.pieces[id],through)):continue
		if hab.pieces[peer].kind=="shaft":
			if not hab.lift_online(peer):continue
			for stop in landings(peer):
				if stop.room==id:continue
				var ride:Dictionary=stop.duplicate()
				ride.merge({"shaft":peer,"origin":id,"slot":door.slot,"stage":0})
				exits.append({"id":stop.room,"exit":through-door.dir,"enter":stop.pos,"ride":ride})
			continue
		if absf(hab.pieces[peer].pos.y-door.pos.y)>.01:continue
		if not _free(deck(peer),_local(hab.pieces[peer],through),_local(hab.pieces[peer],through+door.dir)):continue
		exits.append({"id":peer,"slot":door.slot,"exit":through-door.dir,"enter":through+door.dir})
	return exits

func safe(id:int)->bool:
	return hab.zones.has(id) and hab.pieces.has(id) and hab.breathable(hab.pieces[id].pos)

# Inspect the very same right-hand sill segments that _exits() tests.
# The preview can then point at a real fixture rather than guessing which
# end of a connected, pressurised room made its berths unreachable.
func obstruction(ways:Dictionary)->Dictionary:
	for here in ways:
		var room:Dictionary=hab.pieces[here]
		for door in hab.sockets(room):
			var next:int=hab.links.get(here,{}).get(door.slot,0)
			if not next or next in ways or not hab.zones.has(next) or not hab.passage(here,door.slot):continue
			if not hab.working(next):continue
			var sill:Vector3=door.pos+door.dir.cross(Vector3.UP)*LANE
			for side in [here,next]:
				var stop:Vector3=sill+door.dir*(-1. if side==here else 1.)
				for id in hab.fixtures.get(side,[]):
					var box:AABB=hab.bounds(hab.pieces[id])
					var body:=_core(box.get_center(),box.size)
					body.position.y+=sill.y
					if body.intersects_segment(sill,stop)!=null:
						return {"fixture":id,"room":side,"blocked":next}
	return {}

func connected(id:int,point:Vector3)->Dictionary:
	if not safe(id):return {}
	var queue:=[id]
	var ways:={id:{"path":[],"pos":point}}
	while not queue.is_empty():
		var here:int=queue.pop_front()
		var leg:Dictionary=ways[here]
		if hab.pieces[here].kind=="shaft":continue
		for link in _exits(here):
			if ways.has(link.id):continue
			var path:Array=leg.path.duplicate()
			if not _walk(path,here,leg.pos,link.exit):continue
			# Different right-hand lanes let two people pass even in a hatch.
			if link.has("ride"):path.append(link.ride)
			else:path.append({"pos":link.enter,"room":link.id,"from":here,"slot":link.slot})
			ways[link.id]={"path":path,"pos":link.enter}
			queue.append(link.id)
	return ways

# A pilot can install free-standing furniture with every approach blocked.
# Check the same walk to a station that the arriving resident would use.
func reachable(ways:Dictionary,room:int,fixture:int)->bool:
	if not ways.has(room):return false
	for stop in approaches(room,fixture):
		if _walk([],room,ways[room].pos,stop.pos):return true
	return false

func approaches(room:int,fixture:int)->Array:
	var role:String={
		"bunk":"rest","mess":"meal","recreation":"break","chair":"break",
		"lab":"desk","workbench":"desk","observatory":"desk"
	}.get(hab.pieces[fixture].kind,"work")
	var stops:=[]
	_add_furniture(stops,room,fixture,1,role)
	return stops

func _marker(id:int,key:String)->Dictionary:
	var piece:Dictionary=hab.pieces[id]
	var doc:Dictionary=plans[piece.kind]
	var local:=_v(doc.godot_markers[key])
	local.y=0.
	return {"pos":_world(piece,local),"dir":hab.turn(_v(doc.godot_anchors[key].facing),piece.yaw)}

func _stop(id:int,at:Vector3,forward:Vector3,activity:String,source:int,score:int)->Dictionary:
	return {"room":id,"pos":at,"face":atan2(-forward.x,-forward.z),"action":activity,"station":source,"score":score}

func _add_furniture(stops:Array,id:int,item:int,slot:int,role:String)->void:
	var f:Dictionary=hab.pieces[item]
	var score:=0
	var act:="idle"
	match role:
		"meal":
			if f.kind!="mess":return
			score=7
		"rest":
			if f.kind!="bunk":return
			score=7
		"break":
			if f.kind not in ["recreation","chair","plant"]:return
			score=11 if f.kind!="plant" else 7
		"desk":
			if f.kind not in ["lab","workbench","observatory"]:return
			act="inspect"
			score=6
		"work":
			var jobs:Array=[["workbench","lab"],["greenhouse","lab","clinic"],["observatory","lab"]][slot]
			if not jobs.has(f.kind):return
			score=12-jobs.find(f.kind)*2
			act="operate"
	var size:Vector3=hab.catalog[f.kind].size
	# A desk has instruments across its back, and seats require a clear
	# approach from the front. The cultivation trays open on either face.
	for side in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
		if side==Vector3.BACK and f.kind in ["workbench","lab","observatory"]:continue
		if side.x and f.kind=="greenhouse":continue
		var dir:Vector3=hab.turn(side,f.yaw)
		var local:Vector3=side*(size*.5+Vector3.ONE*.46)
		if f.kind=="mess" and side.z!=0.:
			# Preserve the centre approach for standing access when a seat
			# is blocked. Real places on the cushion rank above it.
			stops.append(_stop(id,_world(f,local),-dir,act,item,score))
			# The real galley has two cushioned places on either long edge.
			# The hip is .094 m behind the rig origin in the Seated clip.
			for x:float in [-.414,.414]:
				var at:=Vector3.RIGHT*x
				var place:=_stop(id,_world(f,local+at),-dir,act,item,10+int(x*side.z<0.))
				place.seat=_world(f,at+side*.523)
				place.dining=true
				if x*side.z>0.:place.cup=0 if x<0. else 1
				stops.append(place)
			continue
		if f.kind in ["recreation","chair"]:
			for offset:float in ([-.45,.45] if f.kind=="recreation" else [0.]):
				var at:=Vector3.RIGHT*offset
				var spot:=_stop(id,_world(f,local+at),dir,act,item,score)
				spot.seat=_world(f,at+Vector3.FORWARD*.078)
				spot.lounge=true
				stops.append(spot)
			break
		stops.append(_stop(id,_world(f,local),-dir,act,item,score))
		score-=1

func _stations(id:int,slot:int,role:String)->Array:
	var p:Dictionary=hab.pieces[id]
	var stops:=[]
	for item in hab.fixtures.get(id,[]):_add_furniture(stops,id,item,slot,role)
	if p.kind=="crew_wing":
		var key:String={"rest":"Rest","meal":"Dine","break":"Rest","desk":"Work","work":"Work"}[role]
		var mark:=_marker(id,"Crew"+NAMES[slot]+key)
		# The shared standing approaches are closer together than two suits.
		# Space all three along that same edge of the mess table.
		if key=="Dine":mark.pos=_world(p,Vector3(-1.11,0,-2.59-.82*slot))
		var spot:=_stop(id,mark.pos,mark.dir,"idle",id,9 if role!="work" else 3)
		if key=="Work":
			spot.seat=_marker(id,"Crew"+NAMES[slot]+"Seat").pos
		if role=="break":spot.face+=PI
		stops.append(spot)
	if p.kind=="workshop" and role in ["work","desk"]:
		var key:String=NAMES[slot] if role=="work" else ["Traction","Assay","Optics"][slot]
		var mark:=_marker(id,"Workshop"+key+"Work")
		stops.append(_stop(id,mark.pos,mark.dir,"operate" if role=="work" else "inspect",id,10 if role=="work" else 4))
	if p.kind=="control" and slot==2 and role in ["work","desk"]:
		var seat:=_stop(id,_world(p,Vector3(1.15,0,-.83)),hab.turn(Vector3.FORWARD,p.yaw),"idle",id,11)
		seat.seat=_world(p,Vector3(1.15,0,-1.6))
		stops.append(seat)
	if p.kind=="hearth":
		var local:=Vector3(.86 if slot!=1 else -.86,0,1.7-1.7*slot)
		stops.append(_stop(id,_world(p,local),hab.turn(Vector3.RIGHT*signf(local.x),p.yaw),"inspect",id,1))
	return stops

func destination(ways:Dictionary,slot:int,role:String,reserved:Array)->Dictionary:
	var options:=[]
	for id in ways:
		if hab.room_functions(id).is_empty():continue
		options.append_array(_stations(id,slot,role))
	return _choose(ways,options,role,reserved)

func tea(ways:Dictionary,room:int,slot:int,reserved:Array,table:int)->Dictionary:
	if not ways.has(room) or not hab.working(room):return {}
	var options:=_stations(room,slot,"meal")
	if table:options=options.filter(func(spot):return spot.station==table)
	return _choose(ways,options,"meal",reserved)

func _choose(ways:Dictionary,options:Array,role:String,reserved:Array)->Dictionary:
	options.sort_custom(func(a,b):return a.score>b.score)
	for stop in options:
		var blocked:=false
		for dest:Vector3 in reserved:
			if stop.pos.distance_to(dest)<.78 or stop.get("seat",stop.pos).distance_to(dest)<.78:
				blocked=true
				break
		if blocked:continue
		var leg:Dictionary=ways[stop.room]
		var route:Array=leg.path.duplicate()
		if not _walk(route,stop.room,leg.pos,stop.pos):continue
		stop.path=route
		stop.role=role
		return stop
	return {}
