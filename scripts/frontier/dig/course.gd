extends RefCounted
## A run is stored in local, discrete units. Reconstruct each cut from the
## installed skid, never from an arbitrary world position in a saved command.
const TRAVEL:=8.
const LIMIT:=24
const START:=3.5
const LOAD:=18.
const IDLE:=.08
const STANDARD:={"mode":"tunnel","count":6,"grade":-12,"lift":-1,"width":8,"height":6}
const LIMITS:={"count":[1,LIMIT],"grade":[-20,20],"lift":[-6,6],"width":[6,12],"height":[4,8]}
const PHASES:=["cutting","paused","finished","stopped"]


static func valid(p:Variant)->bool:
	if not p is Dictionary or p.get("mode") not in ["tunnel","grade"]:return false
	for key in LIMITS:
		if not p.get(key) is int or p[key]<LIMITS[key][0] or p[key]>LIMITS[key][1]:return false
	return true


static func valid_job(m:Dictionary)->bool:
	if not m.has("drive"):return true
	var j:Variant=m.drive
	if not j is Dictionary or not valid(j.get("plan")) or j.get("phase") not in PHASES:return false
	if not j.get("index") is int or j.index<0 or j.index>j.plan.count:return false
	if j.phase in ["cutting","paused"] and j.index>=j.plan.count:return false
	if not j.get("reason") is String:return false
	for k in ["spent","need","energy","cut","fill"]:
		if not j.get(k) is float or not is_finite(j[k]) or j[k]<0.:return false
	return j.need>0. and j.spent<=j.need and j.need<500.


static func busy(m:Dictionary)->bool:
	return m.has("drive") and m.drive.phase in ["cutting","paused"]


static func forward(m:Dictionary)->Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP,m.yaw).round()


static func point(m:Dictionary,p:Dictionary,along:float)->Vector3:
	# Align the joint to the half-metre integration lattice, including
	# when the skid itself was placed in precision mode. No shared samples.
	var base:=Vector3(snappedf(m.pos.x,.5),m.pos.y,snappedf(m.pos.z,.5))
	return base+forward(m)*(START+along)+Vector3.UP*(p.lift*.25+along*p.grade*.01)


static func stroke(m:Dictionary,p:Dictionary,i:int)->Dictionary:
	return {"mode":p.mode,"pos":point(m,p,(i+.5)*TRAVEL),"size":Vector3(p.width,p.height,TRAVEL),
		"slope":p.grade*.01,"yaw":m.yaw}


static func time_for(q:Dictionary)->float:
	# Allow four seconds per stroke for advancing and rewinding the reel.
	# Bill whole half-second grid ticks, including the travel through voids.
	return ceilf((4.+q.cut*.095+q.fill*.06)*2.)*.5


static func station_label(m:Dictionary)->String:
	if not m.has("drive"):return "Ready to survey"
	var j:Dictionary=m.drive
	return "%s   ·   %d / %d m"%[j.phase.capitalize(),int(j.index*TRAVEL),int(j.plan.count*TRAVEL)]


static func change(p:Dictionary,key:String,by:int)->void:
	if key=="mode":
		p.mode="grade" if p.mode=="tunnel" else "tunnel"
		p.grade=0 if p.mode=="grade" else STANDARD.grade
	elif key in LIMITS:
		var inc:=2 if key=="grade" else 1
		p[key]=clampi(p[key]+by*inc,LIMITS[key][0],LIMITS[key][1])
