extends RefCounted
## One station, one tethered cutter and one job. A pass has no uncommitted
## terrain to serialize. Its progress lives alongside the breaker and heat in
## the machine record. Every completed stroke is a normal geological edit.
const Course=preload("res://scripts/frontier/dig/course.gd")
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const Routing=preload("res://scripts/frontier/sim/routing.gd")
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
const Clearance:=preload("res://scripts/frontier/dig/clearance.gd")
var w:Node


func setup(owner:Node)->void:
	w=owner
	w.net.roadheader=tick


func engaged(id:int)->bool:
	var m:Dictionary=w.net.machines.get(id,{})
	return m.get("kind")=="roadheader" and Course.busy(m)


func _traffic(zone:AABB)->String:
	for p:Vector3 in w.occupants():
		if zone.intersects(AABB(p-Vector3(.46,.3,.46),Vector3(.92,2.35,.92))):
			return "Clear people from the cutting path"
	if w.freight.vehicle and is_instance_valid(w.freight.rover):
		var rover:Vector3=w.freight.rover.position
		if zone.intersects(AABB(rover-Vector3(3.8,1.,3.8),Vector3(7.6,4.,7.6))):
			return "Move Kestrel clear of the cut"
	if w.freight.carrier and w.freight.carrier.overlaps(zone):return "Move the Outrider clear of the cut"
	return w.freight.transit.flight_conflict(zone)


func _sweep(op:Dictionary)->AABB:
	# The chassis runs immediately behind the pick drum. Its rear still
	# occupies part of the previous stroke while the new face is cutting.
	var ahead:=Vector3.FORWARD.rotated(Vector3.UP,op.yaw).round()
	var box:AABB=Bed.prepare(op).bounds.grow(.35)
	return box.merge(AABB(box.position-ahead*2.8,box.size))


func guard(op:Dictionary,id:int)->String:
	# Test the whole swept volume, even across already open terrain.
	# Finishing a stroke under an existing foundation would otherwise
	# remove its support without cutting into the building itself.
	var brush:=Bed.prepare(op)
	var zone:AABB=brush.bounds.grow(.35)
	var issue:=_traffic(_sweep(op))
	if issue!="":return issue
	if zone.intersects(AABB(w.geo.spawn-Vector3(2.5,.8,2.5),Vector3(5.,4.8,5.))):
		return "Keep clear of the descent stage"
	for box:Dictionary in w.caches.values():
		if zone.intersects(AABB(box.pos-Vector3(.65,.35,.65),Vector3.ONE*1.3)):
			return "Collect the cargo case in the path"
	for site:Dictionary in w.works.sites.values():
		if site.id==id or site.kind=="kestrel":continue
		if site.pos.distance_squared_to(op.pos)<6400.:
			if zone.intersects(w.works.box(site).grow(.25)):return "Keep clear of "+w.works.site_name(site.id)
			if site.kind in Approach.FRONT:
				for box in Approach.passage(w.hab,site):
					if zone.intersects(box):return Approach.KEEP
			issue=Clearance.foundation(w,site,brush)
			if issue:return issue
		if site.kind=="roadheader" and engaged(site.id):
			var other:Dictionary=w.net.machines[site.id]
			var j:Dictionary=other.drive
			var reach:AABB=Bed.prepare(Course.stroke(other,j.plan,0)).bounds
			reach=reach.merge(Bed.prepare(Course.stroke(other,j.plan,j.plan.count-1)).bounds)
			if zone.intersects(reach):return "Another roadheader holds this route"
	for link:Dictionary in w.net.links.values():
		if Routing.cuts(zone.grow(Routing.clearance(link.kind)),link.path):
			return "Reroute %s %03d outside the cut"%[link.kind,link.id]
	for line:Dictionary in w.freight.transit.lines.values():
		if line.kind!="hopper" and Routing.cuts(zone.grow(2.),line.path):
			return "Keep the freight route clear"
		if not Clearance.piers(w,line,zone).is_empty():return Clearance.BRIDGE
	return ""


func _survey(m:Dictionary,p:Dictionary,i:int,costs:Variant=null)->Dictionary:
	var op:=Course.stroke(m,p,i)
	var issue:=guard(op,m.id)
	if issue!="":return {"error":issue}
	# The projector can reuse volume integrals while the operator looks
	# around. Guards remain live, and start and impact always survey afresh.
	if costs!=null and costs.has(i) and costs[i].revision==w.geo.revision and costs[i].op==op:
		return costs[i]
	var q:Dictionary=w.geo.preview(op)
	# Let the head traverse previous cuts. It earns no spoil on empty passes.
	if not q.ok and q.reason!="No terrain change here":return {"error":q.reason}
	if p.mode=="tunnel":
		var side:=Course.forward(m).cross(Vector3.UP)
		for k in 9:
			var footing:=Course.point(m,p,i*Course.TRAVEL+k)-Vector3.UP*.35
			for track in [-1.,0.,1.]:
				if not w.geo.solid(footing+side*track):
					return {"error":"Open span · lower the floor or grade first"}
	var value:={"error":"","op":op,"cut":q.cut,"fill":q.fill,"time":Course.time_for(q),"revision":w.geo.revision}
	if costs!=null:costs[i]=value
	return value


func quote(id:int,p:Dictionary,costs:Variant=null)->Dictionary:
	var q:={"error":"","at":-1,"time":0.,"cut":0.,"fill":0.,"first":0.}
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("kind")!="roadheader" or w.era()<5 or not Course.valid(p):
		q.error="Check the roadheader and profile"
		return q
	for i in p.count:
		var info:=_survey(m,p,i,costs)
		if info.error!="":
			q.at=i
			q.error="Stroke %d · "%(i+1)+info.error
			return q
		if i==0:q.first=info.time
		q.time+=info.time
		q.cut+=info.cut
		q.fill+=info.fill
		var shortfall:float=q.fill-q.cut-w.ops.spoil
		if shortfall>.00001:
			q.at=i
			q.error="Stroke %d · need %.1f m³ more loose spoil"%[i+1,shortfall]
			return q
	if q.cut+q.fill<=.001:q.error="No new cut or fill along this profile"
	return q


func start(id:int,p:Dictionary)->String:
	if engaged(id):return "Finish or stop the active pass"
	var q:=quote(id,p)
	if q.error!="":return q.error
	var m:Dictionary=w.net.machines[id]
	if m.pos.distance_to(w.actor.position)>18.:return "Return to the launch skid to engage"
	m.drive={"plan":p.duplicate(),"phase":"cutting","index":0,"spent":0.,"need":q.first,
		"energy":0.,"cut":0.,"fill":0.,"reason":""}
	m.demand=Course.LOAD
	return ""


func pause(id:int,reason:="Operator hold")->String:
	if not engaged(id):return "No active pass"
	var m:Dictionary=w.net.machines[id]
	m.drive.phase="paused"
	m.drive.reason=reason
	m.drive.spent=minf(m.drive.spent,m.drive.need)
	m.demand=Course.IDLE
	m.running=false
	m.status=reason
	return ""


func resume(id:int)->String:
	if not engaged(id):return "No active pass"
	var m:Dictionary=w.net.machines[id]
	var j:Dictionary=m.drive
	if j.phase!="paused":return "Already cutting"
	var info:=_survey(m,j.plan,j.index)
	if info.error!="":return info.error
	if info.fill-info.cut>w.ops.spoil+.00001:return "Collect more loose spoil"
	j.phase="cutting"
	j.reason=""
	j.need=info.time
	j.spent=minf(j.spent,j.need)
	m.demand=Course.LOAD
	return ""


func stop(id:int)->void:
	if not engaged(id):return
	pause(id,"Pass stopped")
	w.net.machines[id].drive.phase="stopped"


func _hold(m:Dictionary,why:String)->void:
	pause(m.id,why)
	w.report("Mole %03d   ·   Safety hold"%m.id,why)


func tick(m:Dictionary,dt:float)->void:
	if not m.has("drive") or m.drive.phase!="cutting":
		if m.running:m.status=Course.station_label(m)
		m.running=false
		return
	var j:Dictionary=m.drive
	if m.powered:j.energy+=m.kw*dt
	if not m.running:return
	m.status=Course.station_label(m)
	var op:=Course.stroke(m,j.plan,j.index)
	var warning:=_traffic(_sweep(op))
	if warning!="":
		_hold(m,warning)
		return
	j.spent+=dt
	if j.spent+.00001<j.need:
		if j.need>4. and j.need-j.spent<=2.:w.geo.stage_stroke(op)
		return
	# Re-price at the face. Another worker could have installed a wall,
	# routed a train, spent the spoil or filled the planned cut mid-stroke.
	var info:=_survey(m,j.plan,j.index)
	if info.error!="":
		_hold(m,info.error)
		return
	j.need=info.time
	if j.spent+.00001<j.need:return
	if info.fill-info.cut>w.ops.spoil+.00001:
		_hold(m,"Need %.1f m³ more loose spoil"%(info.fill-info.cut-w.ops.spoil))
		return
	if info.cut+info.fill>.001:
		var result:Dictionary=w.geo.edit(info.op)
		if not result.ok:
			_hold(m,result.reason)
			return
		w.ops.spoil=maxf(0.,w.ops.spoil+result.cut-result.fill)
		j.cut+=result.cut
		j.fill+=result.fill
		w.career.record("cuts")
	j.index+=1
	j.spent=0.
	if j.index>=j.plan.count:
		j.phase="finished"
		m.running=false
		m.status=Course.station_label(m)
		m.demand=Course.IDLE
		w.report("Mole %03d   ·   Drive complete"%m.id,"%d m   ·   %+.1f m³ spoil   ·   %.2f kWh"%[j.index*Course.TRAVEL,j.cut-j.fill,j.energy/3600.])
		return
	var next:=_survey(m,j.plan,j.index)
	if next.error!="":
		_hold(m,next.error)
		return
	j.need=next.time
