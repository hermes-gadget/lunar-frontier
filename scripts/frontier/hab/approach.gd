extends RefCounted
## One ramp profile drives the walking surface and the clearance checks.
## Endpoints are local to the cabin, including the 90 cm H01 datum.
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
const LIP_WIDTH:=2.05
const FRONT:=["hearth","airlock"]
const KEEP:="Keep the airlock approach clear."
const SUPPORT:="Move the cut clear of the foundation."
const LANDING:="Keep solid ground at the foot of the airlock ramp."
const RELOCATE:="Ramp has no safe landing · rotate Hearth or move to level ground"
const STANDARD_RUN:=4.
const MAX_RUN:=9.6
const EXTRA_SECTION:=3.

static func threshold(p:Dictionary)->Vector3:
	return Vector3(0,-.9,-12.6) if p.kind=="hearth" else Vector3.FORWARD*2.

static func end(h,p:Dictionary,level:=Callable())->Vector3:
	if not level.is_valid():level=h.floor_level
	var toe:=threshold(p)
	var origin:Vector3=h.turn(toe,p.yaw)+p.pos
	var drop:float=origin.y-level.call(origin)
	# A capsule hitting even a 10 cm toe sees a wall normal beyond 40°.
	# Seat the lip on the soil for shallow drops too, even on restored sites.
	if drop<=(0. if p.kind=="hearth" else .1) or drop>4.:return Vector3.INF
	var run:=maxf(1.5,drop*2.4)
	# The terrain can fall away under the first proposed foot. Extend to
	# the nearest usable grade, without changing the built-in lock design.
	while run<=MAX_RUN+.001:
		var foot:=toe+Vector3.FORWARD*run
		foot.y=level.call(h.turn(foot,p.yaw)+p.pos)-p.pos.y-.08
		if p.kind!="hearth" or absf(foot.y-toe.y)<=run*.72:return foot
		if run>=MAX_RUN:break
		run=minf(run+.5,MAX_RUN)
	return Vector3.INF

# The standard telescoping lip is part of H01. A longer run needs
# pressed tread sections. Every placement pays for its own terrain.
static func sections(foot:Vector3)->int:
	if not foot.is_finite():return 0
	return maxi(0,ceili((-foot.z-12.6-STANDARD_RUN-.0001)/EXTRA_SECTION))

static func landing(h,p:Dictionary,level:=Callable())->String:
	if p.kind!="hearth":return ""
	if not level.is_valid():level=h.floor_level
	var toe:=threshold(p)
	var foot:=end(h,p,level)
	if not foot.is_finite():
		var at:Vector3=p.pos+h.turn(toe,p.yaw)
		var drop:float=at.y-level.call(at)
		# Flush landings need no extension. A buried threshold or a cliff
		# beyond the outriggers cannot be remedied by the telescoping lip.
		if drop>0. or drop<-.12:return RELOCATE
		foot=toe
	# Sample from the hatch down the fixed ramp, along the extension
	# and onto solid terrain. Include shoulders for a suited walker.
	var length:float=-foot.z-8.6
	var steps:=ceili(length/.5)
	for x in [-.45,0.,.45]:
		var last_y:=0.
		for i in range(steps+4):
			var d:=length*float(mini(i,steps))/steps+maxi(i-steps,0)*.5
			var y:=maxf(-.9,-.225*d)
			if d>4.:y=lerpf(toe.y,foot.y,clampf((d-4.)/maxf(.01,length-4.),0.,1.))
			var check:Vector3=p.pos+h.turn(Vector3(x,y,-8.6-d),p.yaw)
			var ground:float=level.call(check)-p.pos.y
			if i<=steps and ground>y+.26:return RELOCATE
			var tread:=maxf(ground,y) if i<steps else ground
			if absf(tread-last_y)>.36:return RELOCATE
			last_y=tread
	return ""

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

static func access_for_line(h,p:Dictionary)->Array[AABB]:
	# A hose is low enough to catch a helmet on the fixed descent,
	# before the start of the powered landing. Follow the tread rather
	# than reserving a solid block all the way down to ground level.
	var sections:=passage(h,p)
	if p.kind=="hearth":
		var size:Vector3=h.turn(Vector3(LIP_WIDTH,2.12,.5),p.yaw).abs()
		for step in 8:
			var at:Vector3=p.pos+h.turn(Vector3(0.,-.1125*(step+1),-8.85-.5*step),p.yaw)
			sections.append(AABB(at-Vector3(size.x,0.,size.z)*.5,size))
	return sections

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
	var level:Callable=w.geo.bed.floor_after.bind(brush)
	if p.kind in ["sign","lamp"]:
		if h.rooted(p) and not h.marker_seated(p,level):return SUPPORT
		return ""
	if shape not in ["module","lock","floor","column"]:return ""
	if brush.mode!="fill" and h.rooted(p):
		var limit:=.55 if shape=="column" else 3.8
		if p.pos.y-level.call(p.pos)>limit:return SUPPORT
	if p.kind not in FRONT:return ""
	var toe:=threshold(p)
	var before:=end(h,p)
	var after:=end(h,p,level)
	if p.kind=="hearth" and (sections(after)>sections(before) or landing(h,p,level)!=""):return LANDING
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
