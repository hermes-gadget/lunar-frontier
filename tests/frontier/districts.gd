extends SceneTree
## Rehearse the resource chain on bare, non-sandbox landings. Commands run
## through the live expedition. Walking uses sampled paths and advances
## the suit clock, then places the actor at the demonstrated endpoint.
## field_run.gd separately exercises actual input and locomotion.
const Expedition=preload("res://scripts/frontier/expedition.gd")
const Net=preload("res://scripts/frontier/industry/network.gd")
# The northward return from silica in Hollow Highlands on 601531
# crosses a 3 m boulder. Require a detour, never a cleared starting zone.
const SEEDS=[115810,7118,601531]
const SAMPLES=["ore","basalt","silica"]
const LEVEL={"ore":1,"basalt":1,"silica":1,"ice":3,"ilmenite":4,"sulphur":4,"nickel":5,"zircon":5}
var failures:=0
var checks:=0
var w:Expedition
var controls:=Expedition.Inputs.new()
var mix:=Expedition.Audio.new()
var case_id:=""
var path_m:=0.
var _local:={}
var _witnesses:=0
var _longest:=0.
var _backup:=0

func _initialize()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an isolated LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	_run.call_deferred()


func expect(ok:bool,why:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL %s · %s"%[case_id,why])
	return ok


func _run()->void:
	controls.configure()
	root.add_child(mix)
	# Thousands of commands on a single frame outrun the audio driver.
	mix.library.clear()
	for code in SEEDS:
		for district in 5:
			if "--frost" in OS.get_cmdline_user_args() and district!=2:continue
			w=Expedition.new()
			w.process_mode=Node.PROCESS_MODE_DISABLED
			root.add_child(w)
			w.begin(controls,mix,0,district,code,false,false)
			w._descend(w.TOUCHDOWN)
			case_id="%d %s"%[code,w.geo.SPAWNS[district]]
			_local={}
			path_m=0.
			var previous:=failures
			_apron()
			if _bootstrap() and _miner():_resources()
			print("%s · %s · %.0f m opening · %d s reserve"%[case_id,"ok" if previous==failures else "FAILED",path_m,w.pilot.reserve])
			w.free()
			await process_frame
			if "--first" in OS.get_cmdline_user_args():break
		if "--first" in OS.get_cmdline_user_args():break
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d district checks · %d terrain routes · %d alternate bearings · longest %.0f m · %d failures"%[checks,_witnesses,_backup,_longest,failures])
	quit(1 if failures else 0)


func _clock(t:float)->void:
	while t>.0001:
		w._simulate(minf(.5,t))
		t-=.5


func _survey(item:String,seam:=false)->Array:
	w.pilot.preferred=item
	w.wheel.begin(true)
	if not expect(item in w.wheel.options,item+" unavailable at era %d"%w.era()):return []
	w.wheel.seam=seam
	w.scan()
	w.wheel.dismiss()
	expect(w.returns.size()==3,"three returns for "+item)
	return w.returns.duplicate()


func _apron()->void:
	# Reserve the descent hull and all boulders currently in the physics
	# neighbourhood. Their coarse envelopes are intentionally conservative.
	var spawn:=w.geo.spawn
	for i in range(-3,4):
		for j in range(-3,4):
			if i*i+j*j<=7:_local[Vector2i(roundi(spawn.x)+i,roundi(spawn.z)+j)]=true
	for k in w.geo._geology._physical.keys():
		for row in w.geo._geology._zones[k]:
			var pose:Transform3D=row[0]
			var p:=Vector2i(roundi(pose.origin.x),roundi(pose.origin.z))
			var radius:=ceili(pose.basis.x.length()*.65+.36)
			for i in range(-radius,radius+1):
				for j in range(-radius,radius+1):_local[p+Vector2i(i,j)]=true


func _walk(target:Vector3)->bool:
	var metres:=_route(w.actor.position,target,1)
	if not expect(metres>=0.,"blocked local route to %s"%target):return false
	_clock(metres/3.+.5)
	path_m+=metres
	w.actor.warp(target+Vector3.UP*.05)
	return true


func _mine(item:String,n:int)->bool:
	for attempt in 6:
		if w.pilot.cargo.get(item,0)>=n:return true
		var returns:=_survey(item)
		var worked:=false
		for d:Dictionary in returns:
			if d.kind!="sample":continue
			for angle in 12:
				var q:Vector3=d.pos+Vector3.FORWARD.rotated(Vector3.UP,TAU*angle/12.)*2.75
				q.y=w.geo.height(q.x,q.z)
				if _local.has(Vector2i(roundi(q.x),roundi(q.z))):continue
				if w.geo.covers_ray(q+Vector3.UP*1.3,d.pos+Vector3.UP*.45,.22):continue
				if not _walk(q):return false
				w.camera.position=w.actor.position+Vector3.UP*1.59
				w.camera.look_at(d.pos+Vector3.UP*.42)
				w._survey()
				if w._resource.get("id")!=d.id:continue
				while d.amount and w.pilot.cargo.get(item,0)<n:
					var result:=w.ops.collect(d)
					if not expect(result.begins_with("+1"),item+" · "+result):return false
					_clock(.75)
				worked=true
				break
			if worked:break
		if not expect(worked,"no accessible "+item+" sample"):return false
	return expect(false,"insufficient "+item)


func _craft(key:String,n:int)->bool:
	var result:=w.ops.craft("field_"+key,n)
	if not expect(not w.ops.forge.is_empty(),"craft "+key+" · "+result):return false
	_clock(n*w.net.recipes["field_"+key].seconds+.5)
	return expect(w.ops.forge.is_empty() and w.caches.size()==5 and w.caches.values().all(func(c):return c.rescue_cache and c.stock=={"ration":2}),"field batch fits suit")


func _bootstrap()->bool:
	expect(w.works.sites.is_empty() and w.net.machines.is_empty() and w.hab.pieces.is_empty(),"bare start")
	expect(w.pilot.cargo=={"liner":1,"regulator":1,"cartridge":1,"cell":2,"ration":5},"survival kit and rations")
	expect(not w.sandbox and not w.unlimited and w.career.era==0,"campaign rules")
	expect(w.geo.sun_visible(w.actor.position+Vector3.UP*1.6,w.lighting.HOME),"visible Earth")
	for k in SAMPLES:
		var readings:=_survey(k)
		expect(readings.size()==3 and readings[0].kind=="sample","initial scanner "+k)
	if not _mine("ore",10) or not _craft("frame",4) or not _craft("plate",2):return false
	if not _mine("basalt",4) or not _mine("silica",2):return false
	if not _craft("tiles",2) or not _craft("seal",2):return false
	var candidates:=[]
	for v:Vector2 in [Vector2(0,-34),Vector2(48,28),Vector2(-73,49)]:
		var target:=w.geo.ground(Vector2(w.geo.spawn.x,w.geo.spawn.z)+v)
		var home:=w.works.snap("hearth",target,0,false,0)
		var apron:Vector3=home.pos+w.hab.turn(Vector3.FORWARD*13.5,home.yaw)
		apron.y=w.geo.floor_at(apron+Vector3.UP*.5)
		if w.works.check(home)!="" or absf(home.pos.y-apron.y)>2.1:continue
		if _route(w.actor.position,apron,1)<0.:continue
		candidates.append([home,apron])
	if not expect(candidates.size()>=2,"two viable Hearth sites"):return false
	var choice:Array=candidates[0]
	if not _walk(choice[1]):return false
	var id:=w.next_id
	var problem:=w.works.place([choice[0]])
	if not expect(problem=="","place Hearth · "+problem):return false
	expect(w.commission.at_ramp(id),"within commissioning reach")
	for stage in 3:
		w.commission.use(id)
		_clock(1.5)
	_clock(14.)
	if not expect(w.hab.inspect(id).commissioned,"pressure test"):return false
	var origin:Vector3=w.works.sites[id].pos
	# Keep later routes outside the walls. Model the airlock separately.
	var box:=w.works.box(w.works.sites[id])
	for x in range(floori(box.position.x),ceili(box.end.x)+1):
		for z in range(floori(box.position.z)+1,ceili(box.end.z)+1):
			_local[Vector2i(x,z)]=true
	w.hab.interact(id,w.actor.position)
	_clock(3.)
	expect(w.hab.state[id].outer>.98,"outer lock")
	w.actor.warp(origin+Vector3.FORWARD*6.8)
	expect(w.hab.chamber_at(w.actor.position)==id,"real pressure chamber")
	w.hab.interact(id,w.actor.position)
	_clock(7.)
	expect(w.hab.state[id].inner>.98,"inner lock")
	w.career.observe_entry(w,w.actor.position)
	expect(not w.actor.comfortable and w.career.era==0,"suit stays on in pressurised lock")
	expect(w.pilot.reserve>400. and not w.pilot.rescued,"safe suit margin")
	# _clock runs the model without world physics. Exercise its normal hatch
	# observation on each side of the threshold, then walk into the cabin.
	for z in [-5.2,-5.0,-4.9,-1.9]:
		var before:Vector3=w.actor.position
		w.actor.warp(origin+Vector3.BACK*z)
		w.career.observe_entry(w,before)
		if z==-5.0:
			expect(w.hab.chamber_at(w.actor.position)==0 and w.career.counts.get("cabin_entered",0)==1,"exact threshold belongs to cabin and counts entry")
	_clock(3.)
	if not expect(w.actor.comfortable and w.career.era==0 and not w.survival.proven(),"Sealed cabin alone does not prove continuity"):return false
	w.hab.interact(id,w.actor.position)
	_clock(4.)
	w.actor.warp(origin+Vector3.FORWARD*6.8)
	expect(w.hab.chamber_at(w.actor.position)==id,"real pressure chamber")
	w.hab.interact(id,w.actor.position)
	_clock(7.)
	expect(w.hab.state[id].outer>.98,"can leave Hearth")
	w.actor.warp(w.hab.entry(id))
	return _utilities(id)

func _wire(source:int,target:int,media:String)->bool:
	var line:={"a":source,"b":target,"kind":media,"tier":1,"filter":"water" if media=="pipe" else "","via":[]}
	var issue:=w.works.validate_wire(line)
	if not expect(issue=="","quote "+media+" · "+issue):return false
	var cost:=w.works.line_cost(line)
	if media=="pipe" and not expect(cost.has("cable") and not cost.has("tube"),"A field hose uses cable"):return false
	var supplies:=w.pilot.cargo.duplicate()
	issue=w.works.connect_line(line)
	if not expect(issue=="",media+" · "+issue+"   "+str(cost)+" "+str(supplies)):return false
	for key in cost:
		expect(supplies[key]-w.pilot.cargo.get(key,0)==cost[key],"charge the quoted "+key)
	return true

func _utilities(home:int)->bool:
	# Install the field station with the same finite hand samples that
	# must still support the factory. A dry home has not granted suit air.
	w.survival.select_project("oxy_station")
	if not _mine("ore",4) or not _mine("basalt",1):return false
	for key in ["frame","plate","wire","filter","oxy_housing"]:
		if not _craft(key,1):return false
	var patch:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost").front()
	var plan:=w.works.snap("oxy_station",patch.pos,0,false,0)
	var valve:=w.geo.ground(Vector2(plan.pos.x,plan.pos.z-2.4))
	if not _walk(valve):return false
	var station:=w.next_id
	var problem:=w.works.place([plan])
	if not expect(problem=="","place field station · "+problem):return false
	w.survival.connect_suit(station)
	if not expect(w.survival.station==station,"dock for hand refill"):return false
	_clock(20.)
	if not expect(w.pilot.reserve>879. and not w.survival.station,"hand generator releases the full tank"):return false
	# Two arrays give the low morning Sun some headroom. No power or
	# materials are granted by the test. The backup starts discharged.
	if not _mine("ore",10) or not _craft("frame",2) or not _craft("plate",1) or not _craft("wire",5):return false
	if not _mine("silica",3) or not _craft("glass",1):return false
	var hose:={"a":station,"b":home,"kind":"pipe","tier":1,"filter":"water","via":[]}
	problem=w.works.validate_wire(hose)
	if not expect(problem=="","hose route · "+problem):return false
	var runs:=ceili(w.works.line_cost(hose).cable*.5)
	if not _mine("basalt",runs) or not _craft("cable",runs):return false
	if not _walk(valve):return false
	if not _wire(station,home,"pipe"):return false
	var first:=0
	for kind:String in ["battery","solar","solar"]:
		var id:=w.next_id
		var best_part:={}
		var score:=-1.
		for i in 36:
			var at:Vector3=plan.pos+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12.)*[10.,17.,24.][i/12]
			at.y=w.geo.height(at.x,at.z)
			var part:=w.works.snap(kind,at,0,false,0)
			if w.works.proposal([part]).error!="":continue
			if kind=="battery":
				best_part=part
				break
			var sunlight:=w.daylight.prospect(w,part,280)
			var rank:float=1./(1.+sunlight.stable) if sunlight.stable>=0. else 0.
			if sunlight.lit:rank=1.+(2160. if sunlight.shade<0. else sunlight.shade)
			if rank>score:
				best_part=part
				score=rank
			if score>166.:break
		if kind=="solar" and best_part:
			var outlook:=w.daylight.prospect(w,best_part,280)
			print(case_id," · projection ",outlook.text," · ",roundi(best_part.pos.distance_to(plan.pos))," m · next ",outlook.stable)
		if best_part:problem=w.works.place([best_part])
		if not expect(id in w.works.sites,"build "+kind+" · "+problem):return false
		if not first:first=id
		elif not _wire(first,id,"power"):return false
	if not _wire(first,home,"power") or not _wire(first,station,"power"):return false
	# Water can flow while the engineer is refilling. A ridge may hide
	# the Sun for most of this shift. The hand crank remains available.
	w.survival.connect_suit(station)
	_clock(20.)
	for i in 300:
		if w.pilot.reserve<180. and not w.survival.station:
			w.survival.connect_suit(station)
			if not expect(w.survival.station==station,"Can ride out a long shadow at the working valve"):return false
		_clock(8.)
		if OS.get_cmdline_user_args().has("--trace") and i%3==0:print(w.elapsed," · ",w.net.life_reading(home))
		if w.career.era==1 and w.net.life_reading(station).online:break
	if not expect(w.survival.proven(home) and w.career.era==1,"Foundations after real water and battery proof · "+w.survival.home_status(home)):return false
	w.survival.connect_suit(station)
	_clock(6.)
	return expect(w.pilot.reserve>890. and w.pilot.health==100.,"Grid refill without injury")

func _miner()->bool:
	if not _mine("ore",9) or not _craft("frame",3) or not _craft("plate",1) or not _craft("wire",2):return false
	if not _mine("silica",2) or not _craft("glass",1):return false
	var readings:=_survey("ore",true)
	if readings.is_empty():return false
	var seam:Dictionary=readings[0]
	var point:Vector3=seam.pos
	var foot:=point+Vector3.BACK*8.
	foot.y=w.geo.height(foot.x,foot.z)
	if not _walk(foot):return false
	var miner:=w.works.snap("digger",point,0,false,0)
	var id:=w.next_id
	var problem:=w.works.place([miner])
	if not expect(problem=="","place miner · "+problem):return false
	var solar:=w.next_id
	for i in 12:
		var at:=point+Vector3.FORWARD.rotated(Vector3.UP,i*TAU/12.)*9.
		at.y=w.geo.height(at.x,at.z)
		var part:=w.works.snap("solar",at,0,false,0)
		if w.works.check(part)!="":continue
		problem=w.works.place([part])
		if problem=="":break
	if not expect(solar in w.works.sites,"place Sundial · "+problem):return false
	problem=w.works.connect_line({"a":solar,"b":id,"kind":"power","via":[],"filter":"","tier":1})
	if not expect(problem=="","power line · "+problem):return false
	for tick in 72:
		_clock(15.)
		if w.net.produced.get("ore",0)>0:break
	return expect(w.net.produced.get("ore",0)>0 and w.pilot.rescued==0,"ore produced with local sun")


func _route(start:Vector3,end:Vector3,spacing:int)->float:
	# A* chooses tentative polyline segments. Probe each segment on the
	# actual near terrain at one-metre intervals, reject slopes over 38°
	# (EVA limit 40°), then plan around the failed cells. We do not assume
	# a clear drive, a built road or any previous grading.
	var a:=Vector2(start.x,start.z)
	var b:=Vector2(end.x,end.z)
	var s:=Vector2i((a/spacing).round())
	var t:=Vector2i((b/spacing).round())
	var extent:=34 if spacing==1 else 57
	var graph:=AStarGrid2D.new()
	graph.region=Rect2i(s,Vector2i.ONE).expand(t).grow(extent)
	graph.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ALWAYS
	graph.update()
	if spacing==1:
		for cell:Vector2i in _local:
			if graph.region.has_point(cell) and cell!=s and cell!=t:graph.set_point_solid(cell)
	var valid:={}
	for iteration in 64:
		var route:=graph.get_id_path(s,t)
		if route.is_empty():return -1.
		var blocked:=false
		var length:=0.
		for i in range(1,route.size()):
			var from:=a if i==1 else Vector2(route[i-1])*spacing
			var to:=b if i==route.size()-1 else Vector2(route[i])*spacing
			var key:=Vector4i(route[i-1].x,route[i-1].y,route[i].x,route[i].y)
			if key not in valid:valid[key]=_segment(from,to)
			if valid[key]<0.:
				blocked=true
				var cell:=route[i] if route[i]!=t else route[i-1]
				if cell==s:break
				graph.set_point_solid(cell)
			else:length+=valid[key]
		if not blocked:return length
	return -1.


func _segment(a:Vector2,b:Vector2)->float:
	var n:=maxi(1,ceili(a.distance_to(b)))
	var prev:=w.geo.ground(a)
	var length:=0.
	for j in range(1,n+1):
		var p:=w.geo.ground(a.lerp(b,float(j)/n))
		if maxf(absf(p.x),absf(p.z))>7980.:return -1.
		var delta:=p-prev
		if absf(delta.y)>Vector2(delta.x,delta.z).length()*.78:return -1.
		length+=delta.length()
		prev=p
	return length


func _approach(d:Dictionary)->float:
	var goal:Vector3=d.pos
	var extra:=0.
	if d.item in ["nickel","zircon"]:
		var cavity:={}
		for c:Dictionary in w.geo.caves:
			if d.name.begins_with(c.name+" · "):
				cavity=c
				break
		if cavity.is_empty():return -1.
		var prev:Vector3=cavity.pos
		goal=prev
		var sections:=ceili(cavity.length/.45)
		for i in sections+1:
			var t:=float(i)/sections-1.
			var offset:float=sin(cavity.center.x+cavity.center.z)*cavity.width*.48*sin(t*TAU)*(1.-absf(t))
			var q:Vector2=Vector2(cavity.center.x,cavity.center.z)+cavity.axis*t*cavity.length-cavity.axis.orthogonal()*offset
			var stack:Array=w.geo.bed.column(q.x,q.y)
			var p:=Vector3(q.x,stack[0],q.y)
			if stack.size()>1 and stack[1]-p.y<2.1:return -1.
			if i and absf(prev.y-p.y)>Vector2(prev.x-p.x,prev.z-p.z).length()*.78:return -1.
			extra+=prev.distance_to(p)
			prev=p
		if prev.distance_to(d.pos)>5. or w.geo.covers_ray(prev+Vector3.UP*1.6,d.pos+Vector3.UP,.22):return -1.
	var distance:=_route(w.geo.spawn,goal,18)
	return -1. if distance<0. else distance+extra


func _extract(d:Dictionary,p:Dictionary)->bool:
	# Bench the seam in its own power circuit. Later equipment is supplied
	# by a cooled reactor fixture, never injected into the playable world.
	var net:=Net.new()
	if not net.add(1,p.kind,d.pos,0.,p.ore):return false
	if not net.add(2,"fission",d.pos+Vector3.RIGHT*17.,0.):return false
	if net.wire(3,"power",2,1)!="":return false
	if not net.add(4,"radiator",d.pos+Vector3.RIGHT*24.,0.):return false
	if net.wire(5,"power",2,4)!="":return false
	net.step(420.,0.)
	var amount:int={"nickel":8,"zircon":6,"ice":12}.get(d.item,1)
	return net.produced.get(d.item,0)>=amount and d.amount==-1 and not net.machines[2].tripped


func _deep_clearance(p:Dictionary)->bool:
	# A valid aim point alone is insufficient. Check the full height of
	# the real borer over a 5 × 5 footprint. A skylight has no upper layer.
	var box:=w.works.box(p)
	for x in 5:
		for z in 5:
			var q:=box.position+Vector3(box.size.x*x*.25,.68,box.size.z*z*.25)
			var stack:=w.geo.bed.column(q.x,q.z)
			if absf(stack[0]-box.position.y)>.68:return false
			if stack.size()>1 and stack[1]<box.end.y+.06:return false
	return true


func _resources()->void:
	# Once the opening succeeds, isolate later era gates. No mining result
	# from these tests feeds the player's inventory or campaign objectives.
	var opening:=w.career.era
	for key:String in LEVEL:
		# Prospect one era before the matching extraction procedure.
		w.career.era=maxi(1,LEVEL[key]-1)
		var returns:=_survey(key,true)
		w.career.era=LEVEL[key]
		var clear:=false
		for d:Dictionary in returns:
			if d.item!=key or d.kind!="seam":continue
			var kind:=w.net.extractor_for(key)
			var p:=w.works.snap(kind,d.pos,0,false,0)
			if w.works.proposal([p]).error!="" or p.get("seam","")!=d.id:continue
			if kind=="bore" and not _deep_clearance(p):continue
			var meters:=_approach(d)
			if meters<0.:continue
			if not _extract(d,p):continue
			_longest=maxf(_longest,meters)
			_witnesses+=1
			if d!=returns[0]:
				_backup+=1
				if "--trace" in OS.get_cmdline_user_args():print("Alternative ",case_id," ",key," ",d.name," ",roundi(meters)," m")
			clear=true
			break
		expect(clear,"reach and extract "+key)
	w.career.era=opening
