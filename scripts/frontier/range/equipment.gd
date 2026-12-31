extends RefCounted
## Finite field kit. A winch is a straight cable between two walkable
## points. Sample the body envelope before installing and on every move,
## so fresh terrain cuts or a wall never become a way through solid rock.
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
const FOLD:=600.
const LIGHT:=1800.
const REACH:=3.7
const TETHER:=75.
const FOOT:=.33
var r
var clip:=0
var line:=0.
var speed:=0.
var last_stop:=""
var _shape:=CapsuleShape3D.new()

func snapshot()->Dictionary:return {"id":clip,"line":line}
func restore(data:Dictionary)->void:
	clip=data.id
	line=data.line
	if clip:
		r.w.actor.seat(true)
		r.w.actor.position=locus(r.kit[clip],line)

func clear(p:Vector3,radius:=FOOT,h:=1.95)->bool:
	var w=r.w
	if not p.is_finite() or maxf(absf(p.x),absf(p.z))>7980.:return false
	for offset in [Vector3.ZERO,Vector3.RIGHT*radius,Vector3.LEFT*radius,Vector3.BACK*radius,Vector3.FORWARD*radius]:
		if w.geo.solid(p+offset+Vector3.UP*.26) or w.geo.solid(p+offset+Vector3.UP*h):return false
	if not w.is_inside_tree():return true
	_shape.radius=radius
	_shape.height=maxf(h-.11,2.*radius)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=_shape
	query.collision_mask=5
	query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*(_shape.height*.5+.13))
	return w.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func foot(p:Vector3,limit:float)->Vector3:
	var base:float=r.w.geo.floor_at(p+Vector3.UP*1.04)
	if absf(base-p.y)>limit:return Vector3.INF
	return Vector3(p.x,base+.063,p.z)

func exit_point(p:Vector3,back:Vector3)->Vector3:
	for run:float in [.42,1.1,1.73]:
		for step:float in [0.,.77,-.77]:
			var q:=foot(p+(back*run+back.cross(Vector3.UP)*step).slide(Vector3.UP),1.7)
			if q.is_finite() and clear(q):return q
	return Vector3.INF

func _end(p:Vector3)->Vector3:
	var w=r.w
	var origin:Vector3=w.camera.position
	var look:Vector3=-w.camera.global_basis.z
	var ray:Dictionary=w.cast_ray(origin,origin+look*TETHER,false)
	if ray and ray.normal.y>.69:
		var b:=foot(ray.position,.58)
		if b.is_finite() and b.y<p.y-1.6 and p.distance_to(b)<=TETHER and clear(b):return b
	# Terrain outside the current physics patch still has an authoritative
	# floor. Try the ground beneath the projected boom, then further out.
	var front:=look.slide(Vector3.UP).normalized()
	for span in [2.6,4.,6.,10.,17.,25.,38.]:
		var drop:Vector3=p+front*span
		var bottom:float=w.geo.floor_at(drop+Vector3.UP*.51)
		var b:=Vector3(drop.x,bottom+.061,drop.z)
		if bottom>=p.y-1.8 or b.distance_to(p)>TETHER or not clear(b):continue
		if not route_issue(p,b):return b
	return Vector3.INF

static func locus(q:Dictionary,l:float)->Vector3:
	# A folding derrick lifts the belay clear of the lip. Reach the flat
	# at either end before unclipping. The harness hangs below the line.
	return q.p.lerp(q.end,l)+Vector3.UP*(minf(1.,minf(l,1.-l)*q.p.distance_to(q.end)*.45)*.79)

func route_issue(a:Vector3,b:Vector3)->String:
	var q:={"p":a,"end":b}
	var steps:=ceili(a.distance_to(b)/.45)
	for i in range(1,steps):
		if not clear(locus(q,float(i)/steps)):return "Line touches rock   ·   move to the lip or aim further out"
	return ""

func propose(kind:String)->Dictionary:
	var w=r.w
	if kind not in Parts.EQUIPMENT or w.era()<Parts.KIT[kind][1]:return {"error":"Equipment locked"}
	if not r.usable() or r.inside or r.in_tent or clip or w.actor.comfortable:return {"error":"Stand outside in your suit"}
	if r.kit.size()>=128:return {"error":"Pack one of 128 field tools"}
	var fore:Vector3=Vector3.FORWARD.rotated(Vector3.UP,w.actor.yaw)
	var tent:=kind=="field_tent"
	var p:=foot(w.actor.position+fore*(3.65 if tent else (.64 if kind=="drop_anchor" else 1.56)),.77)
	if not p.is_finite():return {"error":"Choose a stable ledge"}
	var radius:=1.54 if tent else .38
	if not clear(p,radius,2.64 if tent else 1.96):return {"error":"Clear the footprint and headroom"}
	for prop:Dictionary in r.kit.values():
		if prop.p.distance_to(p)<radius+(1.71 if prop.kind=="field_tent" else .53):return {"error":"Leave space between tools"}
	if tent:
		for off in [Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
			if not foot(p+off*1.47,.42).is_finite():return {"error":"Find a flatter site for the refuge"}
	var tip:=p
	var height:=0.
	if kind=="drop_anchor":
		tip=_end(p)
		if not tip.is_finite():return {"error":"Aim at the lower landing from a cliff lip   ·   2–75 m descent"}
		var issue:=route_issue(p,tip)
		if issue:return {"error":issue}
	if kind=="rock_jack":
		var where:int=r.story.nearest(p,20.,true)
		if where<0 or not r.story.unstable(where) or not r.story.progress[where].staff:return {"error":"Survey an unstable archive first   ·   stand within 20 m"}
		if r.braced(where):return {"error":"Already supported"}
		for i in range(20,501):
			if w.geo.solid(p+Vector3.UP*i*.1):
				height=i*.1
				break
		if not height:return {"error":"No roof above   ·   move inside"}
	return {"kind":kind,"p":p,"yaw":w.actor.yaw,"end":tip,"height":height,"air":FOLD if tent else (LIGHT if kind=="survey_lamp" else 0.)}

func deploy(kind:String)->String:
	var item:=propose(kind)
	if item.has("error"):return item.error
	var why:String=r.pay(r.w.actor.position,{kind:1})
	if why:return why
	var id:int=r.serial
	r.serial+=1
	r.kit[id]=item
	r.art.refresh()
	if kind=="strata_probe":return r.story.scan(r,item.p)
	return Parts.KIT[kind][0]+" deployed   ·   approach for controls"

func nearest(p:Vector3,limit:=REACH)->int:
	var chosen:=0
	for id:int in r.kit:
		var item:Dictionary=r.kit[id]
		var distance:=minf(p.distance_to(item.p),p.distance_to(item.end))
		if distance<limit:
			chosen=id
			limit=distance
	return chosen

func use(id:int,action:String)->String:
	if id not in r.kit:return "Equipment packed"
	var item:Dictionary=r.kit[id]
	var lower:bool=item.end.distance_to(r.w.actor.position)<item.p.distance_to(r.w.actor.position)
	if not r.reach(item.end if lower else item.p,REACH):return "Approach the equipment on foot"
	if r.driving or r.inside or clip or (r.in_tent and r.in_tent!=id):return "Finish the current transfer first"
	match action:
		"pack":
			if r.in_tent:return "Exit the refuge first"
			if lower:return "Pack at the upper winch"
			if item.kind=="rock_jack" and r.story.rescue in ["window","escort"] and item.p.distance_to(r.story.records[4])<=20.:return "Prop in use by the rescue team"
			if item.kind=="field_tent" and item.air<FOLD-.1:return "Replace the oxygen pack before folding"
			if item.kind=="survey_lamp" and item.air<LIGHT-15.:return "Fit a fresh cell before packing"
			if not r.w.pilot.retain(item.kind,1):return "Free space in Pack"
			r.kit.erase(id)
			r.art.refresh()
			return "Equipment in pack"
		"scan":
			if item.kind=="strata_probe":return r.story.scan(r,item.p)
		"fill":
			if item.kind not in ["survey_lamp","field_tent"]:return "No socket here"
			var lamp:bool=item.kind=="survey_lamp"
			var top:=LIGHT if lamp else FOLD
			if item.air>=top:return "Already full"
			var reason:String=r.pay(item.p,{"cell":1} if lamp else {"oxygen_pack":1})
			if reason:return reason
			item.air=top
			r.art.refresh()
			return "Fresh cell fitted" if lamp else "Refuge filled"
		"enter":
			if item.kind!="field_tent":return "No lock here"
			var back:=Vector3.BACK.rotated(Vector3.UP,item.yaw)
			if r.in_tent:
				var dest:=exit_point(item.p+back*1.6,back)
				if not dest.is_finite():return "Clear the entrance"
				r.in_tent=0
				r.w.actor.warp(dest,item.yaw+PI)
			else:
				if item.air<5.:return "Fit oxygen first"
				if r.story.rescue=="escort":return "Reach the crawler with the surveyors"
				if not clear(item.p+Vector3.UP*.155):return "Refuge obstructed"
				r.in_tent=id
				r.w.actor.warp(item.p+Vector3.UP*.173,item.yaw)
			r.weather.next=0.
			r.w.camera.transform=r.w.actor.eye_transform()
			r.w.audio.one("latch")
			return ""
		"ride":
			if item.kind!="drop_anchor" or r.story.rescue=="escort":return "Cannot hoist the escort"
			var issue:=route_issue(item.p,item.end)
			if issue:return issue
			clip=id
			line=1. if lower else 0.
			last_stop=""
			speed=0.
			r.w.actor.seat(true)
			r.w.actor.position=locus(item,line)
			return ""
	return "No matching control"

func drive(dt:float,active:bool)->void:
	if not clip:return
	var w=r.w
	if active:w.actor.look(w.controls.look(dt))
	var item:Dictionary=r.kit[clip]
	var length:float=item.p.distance_to(item.end)
	var axis:float=w.controls.drive_demand() if active else 0.
	if w.controls.held("jump"):axis=0.
	# The ratchet can always lower a stranded engineer by hand.
	if axis<0. and w.pilot.charge<=.001:axis=0.
	speed=move_toward(speed,axis*3.6,dt*(8. if is_zero_approx(axis) else 3.4))
	var next:=clampf(line+speed*dt/length,0.,1.)
	var pos:=locus(item,next)
	if clear(pos):
		if next<line:w.pilot.charge=maxf(0.,w.pilot.charge-(line-next)*length*.001)
		w.actor.position=pos
		line=next
		last_stop=""
	else:
		speed=0.
		last_stop="Blocked    /    reverse to a landing"
	if line in [0.,1.]:speed=0.
	w.camera.transform=w.actor.eye_transform()

func release(place:=true)->String:
	if not clip:return ""
	if place:
		if line>.001 and line<.999:return "Finish the descent or return to the upper landing"
		var p:=locus(r.kit[clip],roundf(line))
		if not clear(p):return "Landing blocked"
		r.w.actor.seat(false)
		r.w.actor.warp(p,r.w.actor.yaw,r.w.actor.pitch)
	clip=0
	return ""
