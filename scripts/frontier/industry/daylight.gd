extends RefCounted
## The compressed polar orbit repeats every 36 minutes. Cache actual terrain
## rays by orbital phase, independently of the rendered shadow distances.
const Lighting:=preload("res://scripts/world/lighting.gd")
const SLOT:=8
const PERIOD:=2160
const COUNT:=270
const SOLAR:=["solar","tracking","iris"]
const CLEAR_SLOTS:=6
var _terrain:=-1
var _rays:={}
var _report_cache:={}
var _last:=-1
var _network:=-1
var _warned:={}
var _dark:={}
var _check_visuals:=-1.
var hint:=""

static func time_text(seconds:float)->String:
	if seconds<0.:return "none this cycle"
	var t:=ceili(seconds)
	return "%dm %02ds"%[t/60,t%60] if t>=60 else "%ds"%t

static func direction(at:float)->Vector3:
	return Lighting.solar_direction(fposmod(at,PERIOD)/PERIOD)

func _visible(w:Node,point:Vector3,slot:int)->bool:
	if _terrain!=w.geo.revision or _rays.size()>65000:
		_terrain=w.geo.revision
		_rays.clear()
		_report_cache.clear()
	slot=posmod(slot,COUNT)
	var key:=Vector4i(roundi(point.x*2.),roundi(point.y*2.),roundi(point.z*2.),slot)
	if not _rays.has(key):
		_rays[key]=w.geo.sun_visible(point,direction(slot*SLOT))
	return _rays[key]

func light(w:Node,point:Vector3,offset:=0.)->float:
	return 1. if _visible(w,point,floori((w.elapsed+offset)/SLOT)) else 0.

func nearby(w:Node)->int:
	var dist:=INF
	var result:=0
	for m in w.net.machines.values():
		if m.kind not in SOLAR or not m.enabled:continue
		var d:float=m.pos.distance_squared_to(w.actor.position)
		if d<dist:
			dist=d
			result=m.id
	return result

func _panels(w:Node,id:int)->Array:
	if id not in w.net.machines:return []
	var m:Dictionary=w.net.machines[id]
	var candidates:Array=w.net.grid.networks.get(m.bus,{}).get("sources",[id])
	var stations:=[]
	for uid in candidates:
		var source:Dictionary=w.net.machines.get(uid,{})
		if source.is_empty() or source.kind not in SOLAR or not source.enabled:continue
		stations.append(source.pos+Vector3.UP*source.size.y*.7)
	return stations

func _count(w:Node,points:Array,slot:int)->int:
	var n:=0
	for point in points:
		if _visible(w,point,slot):n+=1
	return n

func forecast(w:Node,id:int)->Dictionary:
	var points:=_panels(w,id)
	if points.is_empty():return {}
	var slot:=floori(w.elapsed/SLOT)
	var info:Dictionary=_report_cache.get(w.net.machines[id].bus,{})
	if info.get("slot")==slot and info.get("points")==points and _terrain==w.geo.revision:
		return _times(w,info)
	var now:=_count(w,points,slot)
	var threshold:=ceili(points.size()*.5)
	info={"slot":slot,"points":points,"lit":now,"panels":points.size(),"shade":-1,"first":-1,"stable":-1}
	var run:=0
	# A brief gap in the mountains can give just a few seconds of power.
	# Flag a usable window only after at least 48 s of half-array exposure.
	for i in range(1,COUNT+CLEAR_SLOTS):
		var n:=_count(w,points,slot+i)
		if info.shade<0 and now>=threshold:
			if n>=threshold:continue
			info.shade=(slot+i)*SLOT
		if n and info.first<0:info.first=(slot+i)*SLOT
		run=run+1 if n>=threshold else 0
		if run>=CLEAR_SLOTS:
			info.stable=(slot+i-CLEAR_SLOTS+1)*SLOT
			break
	_report_cache[w.net.machines[id].bus]=info
	return _times(w,info)

func _times(w:Node,info:Dictionary)->Dictionary:
	var out:Dictionary=info.duplicate()
	for key in ["first","stable","shade"]:
		if out[key]>=0:out[key]=maxf(0.,out[key]-w.elapsed)
	return out

func explain(w:Node,id:int)->String:
	var f:=forecast(w,id)
	if f.is_empty():return "No solar arrays on this grid"
	if f.lit*2<f.panels:
		var s:="Ridge shadow   %d/%d lit"%[f.lit,f.panels]
		if f.first>=0. and (f.stable<0. or f.first+SLOT<f.stable):
			s+="\nBrief sunlight in "+time_text(f.first)
		return s+"\nSustained Sun in "+time_text(f.stable)
	if f.shade<0.:return "Sun across the full cycle"
	var span:float=f.stable-f.shade if f.stable>=0. else -1.
	return "Ridge shadow in "+time_text(f.shade)+"\nShadow window   "+time_text(span)

func watch(w:Node)->void:
	if w.net.grid.networks.is_empty():
		hint=""
		return
	var slot:=floori(w.elapsed/SLOT)
	if slot==_last and _network==w.net.revision:return
	_last=slot
	_network=w.net.revision
	hint=""
	var local:=nearby(w)
	var closest:int=w.net.machines[local].bus if local else -1
	for bus in w.net.grid.networks.values():
		if bus.sources.is_empty():continue
		var panels:=_panels(w,bus.id)
		if panels.is_empty():continue
		var dark:=_count(w,panels,slot)*2<panels.size()
		# Check a short look-ahead for every grid. Compute the whole window
		# only on demand, when the terrain moves across its actual sources.
		var due:=not dark and _count(w,panels,slot+23)*2<panels.size()
		if dark:
			var f:=forecast(w,bus.id)
			if bus.id==closest:hint="RIDGE SHADOW    /    SUN IN "+time_text(f.stable)
			if not _dark.get(bus.id,false):
				w.report("Grid %03d   /   Ridge shadow"%bus.id,"Sustained sunlight in "+time_text(f.stable)+" · check reserves")
			_dark[bus.id]=true
			_warned[bus.id]=true
		elif due:
			var f:=forecast(w,bus.id)
			if bus.id==closest:hint="SHADOW IN "+time_text(f.shade)
			if not _warned.get(bus.id,false):
				_warned[bus.id]=true
				var advice:="Install a reserve bank or supply a generator." if bus.capacity<=0. else "Store energy and prioritise vital circuits."
				w._halt("Ridge shadow approaching")
				w.report("Grid %03d   /   Shadow in "%bus.id+time_text(f.shade),advice)
		else:
			if _dark.get(bus.id,false):w.report("Grid %03d   /   Solar restored"%bus.id,"Arrays clear of terrain")
			_dark[bus.id]=false
			_warned[bus.id]=false

func shade_rigs(w:Node)->void:
	if not RenderingServer.render_loop_enabled or (w.elapsed>=_check_visuals and w.elapsed<_check_visuals+.5):return
	_check_visuals=w.elapsed
	var eye:Vector3=w.camera.position
	for id in w.net_view.stations:
		var item:Dictionary=w.net_view.stations[id]
		var m:Dictionary=item.model
		var point:Vector3=m.pos+Vector3.UP*m.size.y*.7
		if eye.distance_squared_to(point)>450.*450.:continue
		_shadow(w,item.rig,point)
	for id in w.hab_view.models:
		if not w.hab.pieces.has(id):continue
		var point:Vector3=w.hab.pieces[id].pos+Vector3.UP
		if eye.distance_squared_to(point)>260.*260.:continue
		_shadow(w,w.hab_view.models[id],point)
	_shadow(w,w.pod,w.pod.position+Vector3.UP*2.)

func _shadow(w:Node,rig:Node3D,point:Vector3)->void:
	var shade:=not _visible(w,point,floori(w.elapsed/SLOT))
	if rig.get_meta("in_terrain_shadow",false)!=shade:
		w.lighting.rim._set_layers(rig,shade)
		rig.set_meta("in_terrain_shadow",shade)
