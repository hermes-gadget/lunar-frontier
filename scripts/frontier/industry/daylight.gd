extends RefCounted
## The compressed polar orbit repeats every 36 minutes. Cache actual terrain
## rays by orbital phase, independently of the rendered shadow distances.
const Lighting:=preload("res://scripts/world/lighting.gd")
var supervision:=preload("res://scripts/frontier/industry/shift_guard.gd").new()
const SLOT:=8
const PERIOD:=2160
const COUNT:=270
const SOLAR:=["solar","tracking","iris"]
const CLEAR_SLOTS:=6
const LEAD:=23
const RAYS_PER_TICK:=4
const SAMPLES_PER_TICK:=320
var _terrain:=-1
var _rays:={}
var _report_cache:={}
var _last:=-1
var _network:=-1
var _landscape:=-1
var _warm:=[]
var _cursor:=0
var _preview:={}
var _site:={}
var _traced:=0
var _warned:={}
var _dark:={}
var _check_visuals:=-1.
var hint:=""
var _visor_at:=-1.
var _shade_at:=-1.
var _visor_prefix:=""
var _second:=-1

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
		_traced+=1
	return _rays[key]

func light(w:Node,point:Vector3,offset:=0.)->float:
	return 1. if _visible(w,point,floori((w.elapsed+offset)/SLOT)) else 0.

# One preview can span many physics frames. Trace the prospective panel
# at exactly the same height, orientation and phase as a live generator.
# The first ray gives output immediately, then the horizon scan is bounded.
func prospect(w:Node,p:Dictionary,budget:=RAYS_PER_TICK)->Dictionary:
	if p.get("kind","") not in SOLAR:return {}
	var size:Vector3=w.net.cards[p.kind].size
	var pos:Vector3=p.pos+Vector3.UP*size.y*.7
	var slot:=floori(w.elapsed/SLOT)
	var rig:={"pos":p.pos,"size":size,"yaw":p.yaw*PI*.5,"kind":p.kind,
			"enabled":true,"commissioned":true,"tripped":false}
	var lit:=_visible(w,pos,slot)
	var output:float=w.net.grid._raw(rig,w.net.clock,float(lit),direction(w.elapsed))
	if _site.get("slot",-1)!=slot or _site.get("terrain",-1)!=w.geo.revision or _site.get("lit",-1)!=int(lit) or _site.get("point",Vector3.INF).distance_squared_to(pos)>.04:
		_site=_new_report(slot,[pos],int(lit))
		_site.point=pos
		_site.terrain=w.geo.revision
		_site.complete=false
	if not _site.complete:_site.complete=_scan(w,_site,_traced+maxi(1,budget))
	var estimate:=_times(w,_site)
	var text:="%.2f kW now"%output
	if lit:
		if estimate.shade>=0.:text+="   ·   Shade in "+time_text(estimate.shade)
		elif _site.complete:text+="   ·   Sun all cycle"
		else:text+="   ·   Surveying horizon"
	else:
		text="In shadow   ·   "
		if estimate.stable>=0.:text+="Sun in "+time_text(estimate.stable)
		elif _site.complete:text+="No sustained Sun here"
		else:text+="Surveying horizon"
	return {"kw":output,"lit":lit,"complete":_site.complete,"text":text,"shade":estimate.shade,"stable":estimate.stable}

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
	info=_new_report(slot,points,_count(w,points,slot))
	_scan(w,info)
	_report_cache[w.net.machines[id].bus]=info
	return _times(w,info)

func _new_report(slot:int,points:Array,lit:int)->Dictionary:
	return {"slot":slot,"points":points,"lit":lit,"panels":points.size(),"shade":-1,"first":-1,"stable":-1,
			"step":1,"run":0,"index":0,"lit_now":0}

func _scan(w:Node,info:Dictionary,limit:=-1)->bool:
	# Interactive reports resolve immediately. The visor follows the very
	# same sequence but can yield halfway through an array or a sunrise.
	var threshold:=ceili(info.panels*.5)
	var samples:=0
	# A brief gap in the mountains can give just a few seconds of power.
	# Flag a usable window only after at least 48 s of half-array exposure.
	while info.step<COUNT+CLEAR_SLOTS:
		var slot:int=info.slot+info.step
		while info.index<info.panels:
			if limit>=0 and (_traced>=limit or samples>=SAMPLES_PER_TICK):return false
			if _visible(w,info.points[info.index],slot):info.lit_now+=1
			info.index+=1
			samples+=1
		var n:int=info.lit_now
		info.index=0
		info.lit_now=0
		info.step+=1
		if info.shade<0 and info.lit>=threshold:
			if n>=threshold:continue
			info.shade=slot*SLOT
		if n and info.first<0:info.first=slot*SLOT
		info.run=info.run+1 if n>=threshold else 0
		if info.run>=CLEAR_SLOTS:
			info.stable=(slot-CLEAR_SLOTS+1)*SLOT
			break
	return true

func _times(w:Node,info:Dictionary)->Dictionary:
	var out:Dictionary=info.duplicate()
	for key in ["step","run","index","lit_now","bus"]:out.erase(key)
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

func shade_soon(at:float)->bool:
	# Allow enough time to hear the call before the array goes dark.
	var lead:=_shade_at-at
	return lead>=6. and lead<=90.

func begin_shift(guarded:bool)->void:
	supervision.begin(guarded)
	# Already in shadow or returning from a solar alert partway through an
	# eight-second slot. Check the current loads before advancing further.
	if guarded:_last=-1

func watch(w:Node)->void:
	if w.net.grid.networks.is_empty():
		hint=""
		_visor_prefix=""
		_shade_at=-1.
		_last=-1
		return
	var slot:=floori(w.elapsed/SLOT)
	if slot==_last and _network==w.net.revision and _landscape==w.geo.revision:
		_pending(w)
		return
	_last=slot
	_network=w.net.revision
	_landscape=w.geo.revision
	_warm.clear()
	_cursor=0
	_preview={}
	hint=""
	_visor_prefix=""
	_shade_at=-1.
	var local:=nearby(w)
	var closest:int=w.net.machines[local].bus if local else -1
	var watched:bool=supervision.enabled and w.fast>0
	var risk:=""
	for bus in w.net.grid.networks.values():
		if bus.sources.is_empty():continue
		var panels:=_panels(w,bus.id)
		if panels.is_empty():continue
		_warm.append_array(panels)
		var lit:=_count(w,panels,slot)
		var dark:=lit*2<panels.size()
		# Check both time-critical samples synchronously, even during
		# fast-forward. The long report is only needed on the local visor.
		var due:=not dark and _count(w,panels,slot+LEAD)*2<panels.size()
		if bus.id==closest and (dark or due):
			_preview=_new_report(slot,panels,lit)
			_preview.bus=bus.id
			hint="RIDGE SHADOW    /    CHECK RESERVES" if dark else "SHADOW APPROACHING"
		if not dark and not due:supervision.clear(bus.id)
		if watched and risk=="" and (dark or due):
			risk=supervision.inspect(w,bus.id)
			if risk!="":
				_warned[bus.id]=true
				_dark[bus.id]=dark
				continue
		if dark:
			if not _dark.get(bus.id,false):
				w.report("Grid %03d   /   Ridge shadow"%bus.id,"Grid watch   ·   Loads covered at the current draw" if watched else "Check reserves and the grid forecast for sustained sunlight")
			_dark[bus.id]=true
			_warned[bus.id]=true
		elif due:
			if not _warned.get(bus.id,false):
				_warned[bus.id]=true
				var advice:="Install a reserve bank or supply a generator." if bus.capacity<=0. else "Store energy and prioritise vital circuits."
				if watched:advice="Grid watch   ·   Loads covered at the current draw"
				else:w._halt("Ridge shadow approaching")
				# The lookahead sample is an alarm threshold, never an ETA.
				# Only show the arrival time once the intervening rays resolve.
				w.report("Grid %03d   /   Shade forecast"%bus.id,advice)
		else:
			if _dark.get(bus.id,false):w.report("Grid %03d   /   Solar restored"%bus.id,"Arrays clear of terrain")
			_dark[bus.id]=false
			_warned[bus.id]=false
	# Preserve the reason for the stop over routine shade messages.
	if risk!="":w._halt(risk)
	_pending(w)

func _countdown(w:Node)->void:
	_second=floori(w.elapsed)
	hint=_visor_prefix+time_text(maxf(0.,_visor_at-w.elapsed) if _visor_at>=0. else -1.)

func _pending(w:Node)->void:
	if _visor_prefix!="" and _second!=floori(w.elapsed):_countdown(w)
	if _preview.is_empty() and _warm.is_empty():return
	var limit:=_traced+RAYS_PER_TICK
	if not _preview.is_empty():
		var bus:int=_preview.bus
		var cached:Dictionary=_report_cache.get(bus,{})
		if cached.get("slot")==_last and cached.points==_preview.points:
			_preview=cached
		elif not _scan(w,_preview,limit):return
		_report_cache[bus]=_preview
		var dark:bool=_preview.lit*2<_preview.panels
		_visor_prefix="RIDGE SHADOW    /    SUN IN " if dark else "SHADOW IN "
		_visor_at=_preview.stable if dark else _preview.shade
		_shade_at=-1. if dark else _preview.shade
		_countdown(w)
		_preview={}
	# Prepare the next live power sample, then the next 184 s warning.
	# Production always asks for the real ray even if this work is not done.
	var size:=_warm.size()
	while _cursor<2*size and _traced<limit:
		_visible(w,_warm[_cursor%size],_last+1+(LEAD if _cursor>=size else 0))
		_cursor+=1
	if _cursor>=2*size:_warm.clear()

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
