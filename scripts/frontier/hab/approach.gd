extends RefCounted
## One ramp profile drives the walking surface and the clearance checks.
## Endpoints are local to the cabin, including the 90 cm H01 datum.
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
const LIP_WIDTH:=2.05
const FRONT:=["hearth","airlock"]
const KEEP:="Keep the airlock approach clear."
const SUPPORT:="Move the cut clear of the foundation."
const LANDING:="Keep solid ground at the foot of the airlock ramp."

static func threshold(p:Dictionary)->Vector3:
	return Vector3(0,-.9,-12.6) if p.kind=="hearth" else Vector3.FORWARD*2.

static func end(h,p:Dictionary,level:=Callable())->Vector3:
	if not level.is_valid():level=h.floor_level
	var toe:=threshold(p)
	var origin:Vector3=h.turn(toe,p.yaw)+p.pos
	var drop:float=origin.y-level.call(origin)
	if drop<.1 or drop>4.:return Vector3.INF
	var foot:=toe+Vector3.FORWARD*maxf(1.5,drop*2.4)
	foot.y=level.call(h.turn(foot,p.yaw)+p.pos)-p.pos.y-.08
	return foot

static func passage(h,p:Dictionary)->Array[AABB]:
	var toe:=threshold(p)
	var foot:=end(h,p)
	if not foot.is_finite():foot=toe+Vector3.FORWARD*1.5
	var boxes:Array[AABB]=[]
	# Follow the incline instead of reserving a solid box from ground
	# level. A deck can still meet the door and a tunnel can pass below.
	var steps:=ceili((toe.z-foot.z)*2.)
	for i in steps+1:
		var a:=toe.lerp(foot,float(i)/steps)
		var b:=toe.lerp(foot,float(i+1)/steps) if i<steps else foot+Vector3.FORWARD*.8
		var at:Vector3=p.pos+h.turn((a+b)*.5,p.yaw)
		at.y=p.pos.y+maxf(a.y,b.y)+.16
		var span:Vector3=h.turn(Vector3(1.5,1.95,a.z-b.z),p.yaw).abs()
		boxes.append(AABB(at-Vector3(span.x,0,span.z)*.5,span))
	return boxes

static func blocks(h,door:Dictionary,other:Dictionary,volume:AABB)->bool:
	if door.kind not in FRONT:return false
	var edge:Vector3=door.pos+h.turn(threshold(door),door.yaw)
	if edge.distance_to(edge.clamp(volume.position,volume.end))>12.:return false
	# Flat landings and the high end of a purpose-built ramp may meet
	# the sill. The guard is for objects in the walking space above it.
	if volume.end.y<=edge.y+.16 and other.kind in h.catalog and h.shape(other) in ["floor","roof","slope"]:return false
	# Keep a step inside the rear hatch too. The adjoining room and
	# docking wall supply the opening, everything else must leave it free.
	if door.kind=="airlock" and other.kind not in h.Catalog.DOCKS and not (other.kind in h.catalog and h.shape(other)=="module"):
		var size:Vector3=h.turn(Vector3(1.5,1.95,1.05),door.yaw).abs()
		var centre:Vector3=door.pos+h.turn(Vector3(0,1.07,2.525),door.yaw)
		if AABB(centre-size*.5,size).intersects(volume):return true
	for box in passage(h,door):
		if box.intersects(volume):return true
	return false

static func _after(point:Vector3,bed,brush:Dictionary)->float:
	var span:=Bed.section(Vector2(point.x,point.z),brush)
	if span.x>=span.y:return bed.below(point)
	# Cut the actual column. A thin roof over a cave is not a solid
	# foundation just because the cutting tool stopped near the surface.
	var stack:Array[float]=bed.column(point.x,point.z)
	Bed.apply_slice(stack,span,brush.mode)
	for i in range(1,stack.size(),2):
		if point.y<stack[i]:return stack[i-1]
	return stack.back()

static func _walking(local:Vector3,toe:Vector3,foot:Vector3)->bool:
	if not foot.is_finite() or absf(local.x)>LIP_WIDTH*.5+.32:return false
	var t:=(local.z-toe.z)/(foot.z-toe.z)
	return t>=0. and t<=1. and absf(local.y-lerpf(toe.y,foot.y,t))<.45

static func occupied(h,p:Dictionary,feet:Vector3)->bool:
	if p.kind not in FRONT:return false
	if not _walking(h.turn(feet-p.pos,-p.yaw),threshold(p),end(h,p)):return false
	# At the foot of a short lip the engineer can already stand on
	# the ground within the EVA controller's normal 22 cm floor snap.
	return feet.y-h.floor_level(feet)>.22

static func earth(w:Node,p:Dictionary,brush:Dictionary)->String:
	var h=w.hab
	if p.kind not in h.catalog:return ""
	var shape:String=h.shape(p)
	if shape not in ["module","lock","floor","column"]:return ""
	var level:=_after.bind(w.geo.bed,brush)
	if brush.mode!="fill" and h.rooted(p):
		var limit:=.55 if shape=="column" else 3.8
		if p.pos.y-level.call(p.pos)>limit:return SUPPORT
	if p.kind not in FRONT:return ""
	var toe:=threshold(p)
	var before:=end(h,p)
	var after:=end(h,p,level)
	if before==after:return ""
	for feet in w.occupants():
		var local:Vector3=h.turn(feet-p.pos,-p.yaw)
		if _walking(local,toe,before) or _walking(local,toe,after):return "Step off the airlock ramp before changing the grade."
	if not after.is_finite():
		var sill:Vector3=p.pos+h.turn(toe,p.yaw)
		if sill.y-level.call(sill)>4.:return LANDING
		return ""
	# Allow a buried ramp in an older save to settle onto the original
	# ground. A new slope must still be gentler than the EVA limit (40°).
	if absf(after.y-toe.y)>(toe.z-after.z)*.8:return LANDING
	if before.is_finite() and before.y-after.y>.38:
		# A spherical cut can leave a shallow ramp pointing into a
		# steep pit. Check the next few steps away from its foot.
		var heel:Vector3=p.pos+h.turn(after,p.yaw)
		for i in 3:
			heel+=h.turn(Vector3.FORWARD*.8,p.yaw)
			var ground:float=level.call(heel)
			if absf(heel.y-ground)>.64:return LANDING
			heel.y=ground
	return ""
