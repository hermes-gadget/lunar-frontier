extends RefCounted
## Read the last settled lunar tick. No stepping, dispatching or resource
## reservations. A deliberate pause or an empty berth is not a failure.
const KINDS:=["town","power","factory","rail"]
const TITLES:={"town":"Towns","power":"Grid","factory":"Factories","rail":"Rail"}
const LIMITS:={"town":[60,180,300,600,900,1800],"power":[5,10,20,35,50],
	"factory":[15,30,60,120,300],"rail":[15,30,60,120,300]}
const DEFAULTS:={"town":300,"power":20,"factory":60,"rail":60}
const LABELS:={"town":"Kit endurance","power":"Bank reserve","factory":"Job stalled","rail":"Freight delay"}
const FLAGS:=["air","refuge","empty","kits","shed","reserve","trip","hot","jam","stock","signal","supply","traction","room"]
const MAX_WAIT:=86400.

static func token(kind:String,id:int)->String:return kind+"/"+str(id)

static func _row(w,kind:String,id:int,site:int)->Dictionary:
	var piece:Dictionary=w.works.sites.get(site,{})
	var pos:Vector3=piece.get("pos",Vector3.ZERO)
	var name:String=w.works.site_name(site) if piece else "Site"
	return {"kind":kind,"id":id,"site":site,"pos":pos,"name":("%s %03d"%[name,site]).left(62),
		"status":"","note":"","hint":"","level":0,"code":"","delay":0.,"value":"","fill":-1.}

static func _alarm(q:Dictionary,level:int,code:String,hint:String)->void:
	q.level=level
	q.code=code
	q.hint=hint

static func _watch(q:Dictionary,delays:Dictionary,span:float,limit:int,code:String,hint:String)->void:
	# A change of cause is a new wait, even on the same machine.
	var key:=token(q.kind,q.id)
	var was:Array=delays.get(key,[])
	var age:=minf(MAX_WAIT,float(was[1])+span) if was and was[0]==code else 0.
	q.delay=age
	q.code=code
	q.hint=hint
	q.value="%d s held"%floori(age)
	q.fill=clampf(age/limit,0.,1.)
	if age>=limit:q.level=2

static func _homes(w,limit:int,rows:Array)->void:
	var d=w.districts
	for id:int in d.homes:
		if not d.hearth(id):continue
		var residents:int=d.members(id).size()
		if not residents:continue
		var q:=_row(w,"town",id,id)
		var kits:int=d.sealed(id)
		var seconds:float=d.duration(id)
		var old:bool=d.migration_cover(id)
		var duration:="Continuous" if not is_finite(seconds) else "%d min %02d s"%[floori(seconds/60.),floori(seconds)%60]
		q.value="%d people"%residents
		q.status="On watch   ·   "+duration
		q.note="%d residents   ·   %d sealed kits\nEndurance at this staffing level   /   %s"%[residents,kits,duration]
		q.hint="Each sealed kit supplies 30 crew-minutes. The watch includes remaining credit from an opened kit."
		if is_finite(seconds):q.fill=clampf(seconds/maxf(float(limit),1800.),0.,1.)
		if d.air_stop(id) or not w.hab.working(id):
			q.status="Air or pressure interrupted"
			_alarm(q,3,"air","Check power and the water feed. Seal leaks and restore breathing air before restarting the watch.")
		elif d.refuge(id):
			q.status="Crew in refuge"
			_alarm(q,3,"refuge","Bring %d sealed kits to this Hearth and restart at its console. Check the local relief chain."%residents)
		elif old:
			q.status="Arrival protection"
			q.note+="\n"+d.note(id)
			q.hint="Stock the Hearth before the old colony’s protection expires. A successful supply test ends protection at every Hearth."
			q.fill=-1.
		elif not w.unlimited and seconds<=0.:
			q.status="Kit supply exhausted"
			_alarm(q,3,"empty","Return sealed life-support kits to the Hearth rack. Check the local kit assembler and delivery line.")
		elif not w.unlimited and seconds<=limit:
			q.status="Kits low   ·   "+duration
			_alarm(q,2,"kits","Restock the Hearth before the watch runs out. Check the assembler for clean water, filters and seals.")
		rows.append(q)

static func _grid(w,limit:int,rows:Array)->void:
	for bus:Dictionary in w.net.grid.networks.values():
		if not bus.has("request"):continue
		if bus.request<=0. and bus.capacity<=0. and bus.generation<=0. and not bus.shed:continue
		var site:int=bus.shed.front() if bus.shed else bus.id
		var q:=_row(w,"power",bus.id,site)
		var demand:float=bus.request+bus.loss+bus.accessory
		var deficit:float=demand-bus.generation
		var pct:float=100.*bus.charge/bus.capacity if bus.capacity>0. else 0.
		q.name="Circuit %03d   /   "%bus.id+q.name
		q.value="%.0f%%"%pct if bus.capacity>0. else "No bank"
		q.fill=clampf(pct*.01,0.,1.) if bus.capacity>0. else -1.
		q.status="%.2f kW served"%bus.served
		q.note="Generating %.2f kW    ·    Asking %.2f kW\nStored %.2f / %.2f kWh"%[bus.generation,demand,bus.charge,bus.capacity]
		q.hint="Demand includes cable loss and accessory loads. A low bank that is charging needs no warning."
		if bus.shed:
			q.status="%d unserved   ·   %.2f kW short"%[bus.shed.size(),maxf(0.,bus.request-bus.served)]
			q.note+="\nFirst unserved load    /    %s %03d"%[w.works.site_name(site),site]
			_alarm(q,2,"shed","Check breaker positions and feeder limits at the named circuit. Prioritise life support before adding generation or reducing demand.")
		elif bus.capacity>0. and deficit>.0001:
			var seconds:=floori(float(bus.charge)*3600./deficit)
			q.note+="\nAt this load, about %d min of storage remains."%floori(seconds/60.)
			if pct<=limit:
				q.status="Depleting   ·   %.1f%% left"%pct
				_alarm(q,1,"reserve","Restore a steady generating source. Check battery discharge limits and sunlight before the next interruption.")
		rows.append(q)

static func _plants(w,limit:int,delays:Dictionary,span:float,rows:Array)->void:
	for m:Dictionary in w.net.machines.values():
		if not m.recipe and not m.jobs and not m.tripped:continue
		var q:=_row(w,"factory",m.id,m.id)
		var job:String=w.net.recipes.get(m.recipe,{}).get("name","No active recipe")
		q.status=m.status
		q.value="%d%%"%floori(m.progress*100.) if m.running else "%d jobs"%m.jobs.size()
		q.note="%s    /    %d queued\n%.1f °C    ·    %.2f kW requested"%[job,m.jobs.size(),m.heat,m.kw]
		q.hint="Inspect the inlet, drive and output buffer on site. Stopped manual orders keep their place."
		q.fill=clampf(m.progress,0.,1.) if m.running else -1.
		if m.tripped and m.enabled:
			q.status="Thermal trip"
			_alarm(q,2,"trip","Check radiators and coolant circulation. This drive resets after cooling below 45 °C.")
		elif not m.enabled or not m.commissioned or m.id in w.net.held:
			q.hint="The line is isolated, awaiting commissioning or held by its district. Check the district before restarting."
		elif m.running and m.heat>=75.:
			_alarm(q,1,"hot","Check radiator capacity or feed coolant before the drive trips.")
		elif not m.running and m.powered and (m.jobs or not m.limited):
			if m.status=="Output blocked":
				_watch(q,delays,span,limit,"jam","Clear the output buffer. Check belt direction, destination limits and downstream storage.")
			elif m.jobs and m.status.begins_with("Needs "):
				_watch(q,delays,span,limit,"stock","Open Queue inputs at this machine. Check receiving belts, pipe filters and the source buffer.")
		rows.append(q)

static func _rail(w,limit:int,delays:Dictionary,span:float,rows:Array)->void:
	var d=w.freight.transit
	if not d:return
	for train:Dictionary in d.fleet.values():
		var line:Dictionary=d.lines.get(train.line,{})
		if line.get("kind")!="station":continue
		var stop:int=train.get("doors",line.a if train.s<=line.length*.5 else line.b)
		if stop not in w.works.sites:stop=line.a
		var q:=_row(w,"rail",train.id,stop)
		var cargo:int=train.load
		if train.has("manifest"):
			cargo=0
			for count:int in train.manifest.get("stock",{}).values():cargo+=count
		q.name="Train %03d    /    Line %03d"%[train.id,line.id]
		q.status=train.status
		q.value="%d aboard"%cargo
		q.fill=clampf(train.s/maxf(line.length,.001),0.,1.)
		q.note="%s    →    %s\n%.2f / %.2f km    ·    %d aboard"%[d.label(line.a),d.label(line.b),train.s*.001,line.length*.001,cargo]
		q.hint="The position bar runs from origin to terminus. Scheduled stops, passenger waits and disabled lines do not raise delay alerts."
		if line.enabled and not train.recall and absf(train.speed)<.1:
			var status:String=train.status
			if status.begins_with("Feed offline") or status.begins_with("Power "):
				_watch(q,delays,span,limit,"traction","Restore power at both platforms. Check cable capacity while traction is drawing current.")
			elif status.begins_with("Blocked") or status.begins_with("Receiving storage short"):
				_watch(q,delays,span,limit,"room","Check the receiving yard. Clear inbound capacity or restore the booked hold before the next delivery.")
			elif train.blocked:
				_watch(q,delays,span,limit,"signal","Check opposing trains and signal reservations. Leave room for the next train to clear its block.")
			elif status.begins_with("Loading") and (line.item or line.has("mixed")):
				_watch(q,delays,span,limit,"supply","Check origin stock, route minimums and the assigned freight hold.")
		rows.append(q)

static func collect(w,limits:Dictionary,delays:Dictionary,span:float)->Array:
	var rows:=[]
	_homes(w,limits.town,rows)
	_grid(w,limits.power,rows)
	_plants(w,limits.factory,delays,span,rows)
	_rail(w,limits.rail,delays,span,rows)
	rows.sort_custom(func(a,b):
		if a.level!=b.level:return a.level>b.level
		if a.kind!=b.kind:return KINDS.find(a.kind)<KINDS.find(b.kind)
		return a.id<b.id)
	return rows
