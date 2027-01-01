extends RefCounted
## Shared building coordinate rules. A placement record is always the centre
## of the walk surface (or the centreline at the bottom of a wall).
const Catalog := preload("res://scripts/frontier/hab/catalog.gd")
const DIRS := [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
const EPS := .015
var catalog := Catalog.build()
var pieces := {}
var height_at: Callable
var floor_at: Callable
var solid: Callable
var revision := 0
var sectors := {}

static func turn(v:Vector3, yaw:int)->Vector3:
	match posmod(yaw,4):
		1: return Vector3(v.z,v.y,-v.x)
		2: return Vector3(-v.x,v.y,-v.z)
		3: return Vector3(-v.z,v.y,v.x)
	return v

func shape(piece:Dictionary)->String:
	return catalog[piece.kind].shape

func clean(piece:Dictionary)->Dictionary:
	var p := {"kind":piece.kind,"pos":piece.pos,"yaw":posmod(int(piece.get("yaw",0)),4),"color":posmod(int(piece.get("color",0)),Catalog.PAINT.size())}
	if piece.kind=="sign":p.label=str(piece.get("label","FIELD WORKS")).left(32)
	return p

func _sector(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/16.),floori(p.z/16.))

func index_piece(piece:Dictionary)->void:
	var key:=_sector(piece.pos)
	if not sectors.has(key):sectors[key]={}
	sectors[key][piece.id]=piece

func erase_piece(piece:Dictionary)->void:
	var key:=_sector(piece.pos)
	sectors[key].erase(piece.id)
	if sectors[key].is_empty():sectors.erase(key)

func near(pos:Vector3,radius:=28.)->Array:
	var out:=[]
	var key:=_sector(pos)
	var r:=ceili(radius/16.)
	for x in range(-r,r+1):
		for z in range(-r,r+1):
			var sector:Dictionary=sectors.get(key+Vector2i(x,z),{})
			for p in sector.values():
				if pos.distance_squared_to(p.pos)<=radius*radius:out.append(p)
	return out

func dims(piece:Dictionary)->Vector3:
	return turn(catalog[piece.kind].size,piece.get("yaw",0)).abs()

func bounds(piece:Dictionary)->AABB:
	var size:=dims(piece)
	var pos:Vector3=piece.pos
	if piece.kind=="hearth":
		pos+=turn(Vector3(0,-.9,-4),piece.get("yaw",0))
		size.y=4.6
	elif shape(piece) in ["floor","roof","beam"]:
		pos.y-=size.y
	return AABB(pos-Vector3(size.x,0,size.z)*.5,size)

func sockets(piece:Dictionary)->Array:
	var out:=[]
	var item:Dictionary=catalog[piece.kind]
	var mask:int=item.ports
	if piece.kind in Catalog.DOCKS:mask=5
	if not mask:return out
	var yaw:=int(piece.get("yaw",0))
	for i in 4:
		if (mask & (1<<i))==0:continue
		var dir:=turn(DIRS[i],yaw)
		var dist:float=item.size.x*.5 if i%2 else item.size.z*.5
		if piece.kind=="hearth":dist=5.
		if piece.kind in Catalog.DOCKS:dist=0.
		var at:Vector3=piece.pos+dir*dist
		out.append({"pos":at,"dir":dir,"slot":i})
		if piece.kind=="shaft":
			out.append({"pos":at+Vector3.UP*4,"dir":dir,"slot":4+i})
	return out

func floor_level(p:Vector3)->float:
	if floor_at.is_valid():return float(floor_at.call(p))
	if height_at.is_valid():return float(height_at.call(Vector2(p.x,p.z)))
	return 0.

func footings(piece:Dictionary)->Array:
	var box:=bounds(piece)
	var result:=[]
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var point:=box.get_center()+Vector3(x*maxf(.25,box.size.x*.5-.5),0,z*maxf(.25,box.size.z*.5-.5))
			point.y=piece.pos.y
			result.append(point)
	return result

func snap(kind:String,pos:Vector3,yaw:=0,fine:=false)->Vector3:
	if not catalog.has(kind):return pos
	var item:Dictionary=catalog[kind]
	var family:String=item.shape
	var ghost:={"kind":kind,"pos":Vector3.ZERO,"yaw":yaw}
	var size:=dims(ghost)
	var candidates:=near(pos,36.)
	var base:=Vector3.ZERO
	var nearest:=INF
	var datum:=false
	var join:Vector3=pos
	var best:=INF
	for q in candidates:
		var dist:=pos.distance_squared_to(q.pos)
		if dist<nearest and shape(q) in ["module","lock","floor","roof","wall","column","beam"]:
			nearest=dist
			base=q.pos
			datum=true
		if family in ["module","lock","wall"] and kind!="hearth" and not fine:
			for socket in sockets(q):
				for own in sockets(ghost):
					if socket.dir!=-own.dir:continue
					var target:Vector3=socket.pos-own.pos
					var err:=minf(pos.distance_to(target),pos.distance_to(socket.pos)+.25)
					if err<best and err<=4.75:
						join=target
						best=err
	if is_finite(best):return join
	if fine or family=="furniture":
		var anchor:=base if datum else Vector3.ZERO
		var target:=anchor+(pos-anchor).snapped(Vector3(.25,.25,.25))
		if not datum:target.y=snappedf(pos.y,.25)
		return target
	var deck:=base.y+snappedf(pos.y-base.y,4.) if datum else snappedf(pos.y,.25)
	if family in ["wall","rail"]:
		var d:=INF
		var edge:=pos
		for q in candidates:
			if shape(q) not in ["floor","roof","wall"]:continue
			var b:=bounds(q)
			var qy:float=q.pos.y
			if shape(q)=="wall":
				if family=="wall" and (yaw-int(q.get("yaw",0)))%2==0:
					var above:Vector3=q.pos+Vector3.UP*4.
					var err:=pos.distance_squared_to(above)
					if err<d:
						edge=above
						d=err
				continue
			var span:=size.x if size.x>size.z else size.z
			for signum in [-1.,1.]:
				var a:=Vector3(b.get_center().x,qy,b.get_center().z)
				if size.x>size.z:
					a.z+=signum*b.size.z*.5
					a.x=b.position.x+span*.5+snappedf(pos.x-b.position.x-span*.5,span)
				else:
					a.x+=signum*b.size.x*.5
					a.z=b.position.z+span*.5+snappedf(pos.z-b.position.z-span*.5,span)
				var dist:=pos.distance_squared_to(a)
				if dist<d:
					d=dist
					edge=a
		if d<20.:return edge
	# Continue a local grid from the nearest existing plate. When switching
	# widths, snap to a neighbour's edge, never to its centreline.
	var target:=base+(pos-base).snapped(Vector3(2,4,2))
	target.y=deck
	if family in ["floor","roof"]:
		var distance:=INF
		var site:=target
		for q in candidates:
			if shape(q) not in ["floor","roof","wall"]:continue
			var b:=bounds(q)
			var y:float=q.pos.y
			if shape(q)=="wall":
				y+=4.
				b.position.y=y
			for direction:Vector3 in DIRS:
				var candidate:Vector3=q.pos+direction*(size+b.size)*.5
				if shape(q)=="wall":
					if (b.size*direction).length()>.5:continue
					candidate=q.pos+direction*size*.5
				if direction.x:
					candidate.z=b.position.z+size.z*.5+snappedf(pos.z-b.position.z-size.z*.5,size.z)
					if absf(candidate.z-b.get_center().z)>=(b.size.z+size.z)*.5-.01:continue
				else:
					candidate.x=b.position.x+size.x*.5+snappedf(pos.x-b.position.x-size.x*.5,size.x)
					if absf(candidate.x-b.get_center().x)>=(b.size.x+size.x)*.5-.01:continue
				candidate.y=y
				var distance2:=pos.distance_squared_to(candidate)
				# At the exact top edge both sides are equally close.
				# Stack above an existing floor instead of letting compass
				# iteration choose an overhang. A slight offset selects it.
				var stack:=false
				if shape(q)=="wall" and is_equal_approx(distance2,distance):
					for lower in candidates:
						if shape(lower)=="floor" and candidate.is_equal_approx(lower.pos+Vector3.UP*4.):
							stack=true
							break
				if distance2<distance or stack:
					site=candidate
					distance=distance2
		if distance<32.:return site
	# Keep adjacent construction on its own level. Away from that edge,
	# don't extend a wall's top to infinity and strand a new floor in air.
	var clearance:=target.y-floor_level(target)
	if family in ["floor","module","lock"] and (not datum or clearance>3.8 or clearance<-.25):
		var highest:=floor_level(pos)
		ghost.pos=target
		for p in footings(ghost):
			highest=maxf(highest,floor_level(p))
		target.y=ceilf((highest+(.90 if kind=="hearth" else .3))*4.)*.25
	elif not datum:
		target.y=snappedf(floor_level(pos),.25)
	return target

func _overlap(a:Dictionary,b:Dictionary)->bool:
	var fa:=shape(a)
	var fb:=shape(b)
	if fa=="furniture" and fb=="module" or fb=="furniture" and fa=="module":
		var room:=a if fa=="module" else b
		var object:=b if fa=="module" else a
		var interior:=bounds(room)
		interior.position.y-=.5
		if room.kind in ["room","control","concourse","portico"] and interior.grow(-.25).encloses(bounds(object)):return false
	var soft:=["wall","rail","column","beam"]
	if fa in soft and fb in soft:
		if fa!=fb:return false
		if (a.get("yaw",0)-b.get("yaw",0))%2 and fa!="column":return false
	if fa in soft and fb in ["floor","roof","module","lock","slope","lift"] or fb in soft and fa in ["floor","roof","module","lock","slope","lift"]:
		var edge:=a if fa in soft else b
		var volume:=b if fa in soft else a
		var box:=bounds(volume)
		if shape(volume) in ["floor","roof"]:return false
		return box.grow(-.16).intersects(bounds(edge))
	return bounds(a).grow(-.002).intersects(bounds(b).grow(-.002))

func marker_seated(p:Dictionary,level:=Callable())->bool:
	for offset in ([-.55,0.,.55] if p.kind=="sign" else [0.]):
		var at:Vector3=p.pos+turn(Vector3(offset,0,0),p.get("yaw",0))
		var soil:float=level.call(at) if level.is_valid() else floor_level(at)
		if absf(at.y-soil)>.18:return false
	return true

func rooted(p:Dictionary)->bool:
	if p.kind in ["sign","lamp"]:return marker_seated(p)
	var family:=shape(p)
	if family in ["roof","beam","furniture","rail","wall"]:return false
	var offset:float=p.pos.y-floor_level(p.pos)
	return offset>=-.25 and offset<=(3.8 if family in ["floor","module","lock"] else .55)

func supports(lower:Dictionary,upper:Dictionary)->bool:
	var high:=shape(upper)
	var low:=shape(lower)
	if low in ["furniture","rail"]:return false
	if low=="module" and high=="furniture":
		return absf(upper.pos.y-lower.pos.y)<EPS and bounds(lower).grow(.01).encloses(bounds(upper))
	if high in ["module","lock"] and low in ["module","lock","wall"]:
		for a in sockets(lower):
			for b in sockets(upper):
				if a.dir==-b.dir and a.pos.distance_to(b.pos)<EPS:return true
	var base:=bounds(lower)
	var box:=bounds(upper)
	if not base.grow(EPS).intersects(box):return false
	var top:float=lower.pos.y
	if low in ["wall","column","module","lift","slope","lock"]:top+=dims(lower).y
	if absf(top-upper.pos.y)>EPS:return false
	if high=="furniture":
		return low in ["floor","roof"] and base.grow(EPS).has_point(upper.pos)
	if low in ["floor","roof"] and high in ["floor","roof","rail","wall"]:
		var dx:=minf(base.end.x,box.end.x)-maxf(base.position.x,box.position.x)
		var dz:=minf(base.end.z,box.end.z)-maxf(base.position.z,box.position.z)
		return maxf(dx,dz)>.4
	return true

func validate(piece:Dictionary,extra:Array=[])->String:
	if not catalog.has(piece.get("kind","")):return "Unknown building piece."
	if not piece.get("pos") is Vector3 or not piece.pos.is_finite():return "Choose a valid site."
	var family:=shape(piece)
	var supported:=rooted(piece)
	var neighbours:=near(piece.pos)+extra
	for q in neighbours:
		if _overlap(piece,q):
			if family=="furniture" and q.kind in ["hearth","crew_wing","workshop"]:
				return "Fixed interior · use a Living module, Control room or public hall"
			if q.kind=="hearth" and piece.kind in ["crew_wing","workshop","room","corridor","concourse","portico","skybridge"]:
				var rear:Dictionary=sockets(q)[0]
				for other in neighbours:
					if other==q or shape(other) not in ["module","lock","wall"]:continue
					for port in sockets(other):
						if port.dir==-rear.dir and port.pos.distance_to(rear.pos)<EPS:
							return "Hearth collar in use · extend from a free collar"
				for port in sockets(piece):
					if port.dir==-rear.dir:return "Aim at Hearth’s rear collar · opposite the ramp"
				return "Rotate 90° · aim at Hearth’s rear collar"
			return "Clear of "+str(catalog[q.kind].name)+" required."
		if family=="furniture" and shape(q)=="module":
			var box:=bounds(piece)
			for port in sockets(q):
				var access:=AABB(port.pos-Vector3(1.05,0,1.05),Vector3(2.1,2.25,2.1))
				if box.intersects(access):return "Keep the pressure collar clear."
			if q.kind=="control":
				var local:=turn(piece.pos-q.pos,-q.get("yaw",0))
				if local.z< -1.1 and absf(local.x)<2.5:return "Keep the observation desk clear."
		if not supported:supported=supports(q,piece)
	if not supported and piece.kind in ["sign","lamp"]:return "Needs support · choose level ground or a deck"
	if not supported:return "Needs support from the terrain, a deck or an adjoining structure."
	if family in ["module","lock","floor"] and solid.is_valid():
		for p:Vector3 in footings(piece):
			if solid.call(p+Vector3.UP*.1):return "Grade the ground or raise the deck."
			if family!="floor" and solid.call(p+Vector3.UP*3.5):return "Excavate more headroom."
	return ""

func unsupported_after(id:int)->bool:
	return unsupported_without({id:true})

func unsupported_without(removed:Dictionary)->bool:
	# Test against the *final* footprint. Two posts can each hold up a deck,
	# so checking the posts independently would let a group erase both.
	var waiting:={}
	for id in removed:
		for p in near(pieces[id].pos):
			if not removed.has(p.id) and supports(pieces[id],p) and not rooted(p):
				waiting[p.id]=p
	var safe:={}
	for start in waiting.values():
		var stack:=[start]
		var seen:={}
		var held:=false
		while not stack.is_empty():
			var q:Dictionary=stack.pop_back()
			if seen.has(q.id):continue
			seen[q.id]=true
			if safe.has(q.id) or rooted(q):
				held=true
				break
			for under in near(q.pos):
				if not removed.has(under.id) and not seen.has(under.id) and supports(under,q):
					stack.append(under)
		if not held:return true
		safe[start.id]=true
	return false

func cell_span(piece:Dictionary)->Vector3:
	var size:=dims(piece)
	var span:=Vector3(maxf(size.x,1),4,maxf(size.z,1))
	var wall:=shape(piece) in ["wall","rail"]
	if wall:
		span.x=maxf(size.x,size.z)
		span.z=span.x
	return span

func cell_count(piece:Dictionary,end:Vector3,mode:String)->Vector3i:
	var size:=dims(piece)
	var span:=cell_span(piece)
	var wall:=shape(piece) in ["wall","rail"]
	var n:=Vector3i(((end-piece.pos)/span).round().clamp(Vector3.ONE*-31,Vector3.ONE*31))
	if mode=="line":
		if wall:
			if size.x>size.z:n.z=0
			else:n.x=0
		if absi(n.x)>=absi(n.z):n.z=0
		else:n.x=0
	return Vector3i(n.x,0,n.z)

func cell_range(piece:Dictionary,end:Vector3,mode:="line")->Array:
	var n:=cell_count(piece,end,mode)
	var span:=cell_span(piece)
	var wall:=shape(piece) in ["wall","rail"]
	var out:=[]
	var nx:=absi(n.x)+1
	var nz:=absi(n.z)+1
	for x in nx:
		for z in nz:
			if mode=="perimeter" and x>0 and z>0 and x<nx-1 and z<nz-1:continue
			var p:=clean(piece)
			p.pos+=Vector3(x*span.x*signi(n.x),0,z*span.z*signi(n.z))
			if mode=="perimeter" and wall and nx>1 and nz>1:
				if z==0 or z==nz-1:
					if x==nx-1:continue
					p.yaw=0 if z==0 else 2
					p.pos.x+=span.x*signi(n.x)*.5
				else:continue
			out.append(p)
	if wall and mode=="perimeter" and nx>1 and nz>1:
		for x in [0,n.x]:
			for z in nz-1:
				var p:=clean(piece)
				p.pos+=Vector3(x*span.x,0,(z+.5)*span.z*signi(n.z))
				p.yaw=1 if x==0 else 3
				out.append(p)
	return out

func blueprint(selected:Array,anchor:Vector3,limit:=Vector3(24,16,24))->Dictionary:
	var parts:=[]
	var box:=AABB()
	for id in selected:
		if not pieces.has(id):return {"error":"A selected piece was removed."}
		var p:=clean(pieces[id])
		var extent:=bounds(p)
		box=extent if parts.is_empty() else box.merge(extent)
		p.pos-=anchor
		parts.append(p)
	if parts.is_empty():return {"error":"Select some pieces first."}
	if box.size.x>limit.x+.25 or box.size.y>limit.y+.25 or box.size.z>limit.z+.25:return {"error":"Reduce the selection to fit the blueprint volume."}
	return {"parts":parts,"size":box.size}

func stamp(plan:Dictionary,pos:Vector3,yaw:=0)->Array:
	var out:=[]
	for source in plan.get("parts",[]):
		var p:=clean(source)
		p.pos=pos+turn(p.pos,yaw)
		p.yaw=posmod(p.yaw+yaw,4)
		out.append(p)
	return out
