extends RefCounted
## Project against the same hardware as a commissioned machine. Never
## relocate a seam, override Precision or snap vertical terrain height.
const REACH:=24.
const TOLERANCE:=.55
const VEHICLES:=["kestrel","terminal","station"]

static func align(w:Node,p:Dictionary,raw:Vector3,skip:=0)->Array:
	if p.kind not in w.net.cards or p.kind in ["digger","bore","oxy_station"]:return []
	var facing:=Vector3.RIGHT.rotated(Vector3.UP,p.yaw*PI*.5)
	var ghost:={"kind":p.kind,"pos":raw,"yaw":p.yaw*PI*.5,"size":w.net.cards[p.kind].size,"recipe":"projected"}
	var best:={}
	for id in w.net.machines:
		if id==skip:continue
		var m:Dictionary=w.net.machines[id]
		var delta:Vector3=m.pos-raw
		if absf(delta.y)>3. or delta.length_squared()>REACH*REACH or m.kind=="consumer":continue
		var common:bool=absf(facing.dot(Vector3.RIGHT.rotated(Vector3.UP,m.yaw)))>.99
		for axis in [0,2]:
			var here:Vector3=raw+Vector3.UP*.22
			var there:Vector3=m.pos+Vector3.UP*.22
			var rail:=false
			# Same-facing, in-line fittings have priority over centre marks.
			if common and absf(facing[axis])<.1 and facing.dot(Vector3.RIGHT.rotated(Vector3.UP,m.yaw))>.99:
				var out:bool=facing.dot(delta)>0.
				for k in ["belt","pipe"]:
					if not w.net.has_fitting(ghost,k,out) or not w.net.has_fitting(m,k,not out):continue
					var a:Vector3=w.net.port_position(ghost,k,out)
					var b:Vector3=w.net.port_position(m,k,not out)
					if absf(a[axis]-b[axis])>TOLERANCE:continue
					here=a
					there=b
					rail=true
					break
			var shift:=there[axis]-here[axis]
			if absf(shift)>TOLERANCE:continue
			var score:=absf(shift)+delta.length()*.003-(1. if rail else 0.)
			if best.has(axis) and best[axis].score<=score:continue
			best[axis]={"score":score,"shift":shift,"here":here,"there":there}
	var guides:=[]
	for axis in best:p.pos[axis]=raw[axis]+best[axis].shift
	for v in best.values():guides.append([v.here+(p.pos-raw),v.there])
	return guides

# The construction record stores a quarter-turn deployment. The parked
# rover has a separate continuous pose which also survives a reload.
static func vehicle_frame(works,bay:Dictionary)->Transform3D:
	var frame:=Transform3D(Basis(Vector3.UP,bay.yaw*PI*.5),bay.pos)
	if bay.kind=="kestrel" and bay.get("id")==works.w.freight.vehicle and works.w.freight.rover:
		var rover:Node3D=works.w.freight.rover
		var ahead:=-rover.basis.z.slide(Vector3.UP)
		frame.origin=rover.position
		if ahead.length_squared()>.0001:frame.basis=Basis.looking_at(ahead.normalized())
	return frame

static func chassis(works)->AABB:
	var size:Vector3=works.cards.kestrel.size
	return AABB(Vector3(-.5*size.x,0.,-.5*size.z),size)

# A vehicle bay can use either end. An obstructed shoulder or the loss
# of only one way out is advisory. Walls cannot close the last usable end.
static func lanes(works,bay:Dictionary,local:=false)->Array:
	var size:Vector3=works.cards[bay.kind].size
	var width:=3.2 if bay.kind=="kestrel" else 4.6
	var run:=3.8 if bay.kind=="kestrel" else 5.
	var ext:=Vector3(width,2.9,run)
	var front:=AABB(Vector3(-width*.5,.19,-size.z*.5-run),ext)
	var rear:=AABB(Vector3(-width*.5,.19,size.z*.5),ext)
	if local:return [front,rear]
	var frame:=vehicle_frame(works,bay)
	return [frame*front,frame*rear]

static func access(works,p:Dictionary,extra:Array=[],moving:=0,preview:=false)->Dictionary:
	var nearby:=[]
	var bays:=[]
	var volume:AABB=works.box(p)
	if p.kind in VEHICLES:bays.append(p)
	for q in [works.sites.values(),extra]:
		for part:Dictionary in q:
			if moving and part.get("id")==moving:continue
			if absf(p.pos.x-part.pos.x)>38 or absf(p.pos.z-part.pos.z)>38:continue
			if preview and (works._blocked(p,part) or works._access(p,volume,part)):
				return {"blocking":[works.box(part)],"name":works.cards[part.kind].name}
			if part.kind in VEHICLES:bays.append(part)
			nearby.append(part)
	if bays.is_empty():return {}
	nearby.append(p)
	var caution:={}
	for bay in bays:
		var blocked:=[]
		var tight:=false
		var changed:bool=is_same(bay,p)
		var frame:=vehicle_frame(works,bay)
		var inverse:=frame.inverse()
		for region:AABB in lanes(works,bay,true):
			var lane:=frame*region
			var shoulder:=region.grow(.55)
			var margin:=frame*shoulder
			var first:=true
			for part in nearby:
				if is_same(part,bay):continue
				var bounds:AABB=works.box(part)
				# Test both sets of horizontal axes. A diagonal lane's
				# enclosing box alone would reject its clear corners.
				if lane.intersects(bounds) and region.intersects(inverse*bounds):
					if is_same(part,p):changed=true
					if first:
						blocked.append(bounds if not is_same(part,p) else lane)
						first=false
				elif preview and bounds.end.y>lane.position.y and margin.intersects(bounds) and shoulder.intersects(inverse*bounds):
					tight=true
					if is_same(part,p):changed=true
		if not changed:continue
		var name:String=works.cards[bay.kind].name
		if blocked.size()==2:return {"error":"Leave one approach clear for "+name,"blocking":blocked}
		if blocked or tight:caution={"warning":name+"  ·  "+("Only one approach clear" if blocked else "Tight clearance")}
	return caution
