extends RefCounted
## The test opens a source contactor, never the switch the player owns.
## Houses must stay on a real metered supply throughout. Every new delivery
## is compared with the same line's own count when the outage started.
const REQUIRED:=75.
const CEILING:=240.
const RADIUS:=160.
const FACTORY_GAP:=22.
const MINE_GAP:=48.
const LOT:=4

static func valid(state:Dictionary)->bool:
	var s:Variant=state.career.get("service",{})
	if not s is Dictionary:return false
	if s.is_empty():return true
	if not s.get("status") is String or s.status not in ["active","aborted","outage","late","passed"]:return false
	for k in ["home","source"]:
		if not s.get(k) is int or s[k]<=0:return false
	for k in ["start","elapsed"]:
		if not s.get(k) is float or not is_finite(s[k]) or s[k]<0.:return false
	if s.elapsed>CEILING+1. or not s.get("received") is bool or not s.get("meters") is Dictionary:return false
	if s.status=="active":
		if state.career.get("era")!=4 or s.meters.is_empty():return false
		if state.has("industry"):
			var clock:Variant=state.industry.get("clock")
			if not clock is float or not is_finite(clock) or clock<s.start+s.elapsed-.001:return false
	if s.status=="passed" and (not s.received or s.elapsed<REQUIRED):return false
	for tag in s.meters:
		if not tag is String or not s.meters[tag] is int or s.meters[tag]<0:return false
		var parts:PackedStringArray=tag.split("/")
		if parts[0] not in ["belt","to","back","stop"] or parts.size()!=(3 if parts[0]=="stop" else 2):return false
		for j in range(1,parts.size()):
			if not parts[j].is_valid_int() or int(parts[j])<=0:return false
	return true

static func _home(w)->int:
	if w.get("districts"):
		for i in w.districts.roster:
			var home:int=w.districts.roster[i]
			if w.net.machines.has(home):return home
	return w.career.housing.home

static func _near(d,home:Dictionary,id:int)->bool:
	return d.stops.has(id) and home.pos.distance_to(d.stops[id].pos)<=RADIUS

# Orders can ask the very same walk that qualifies a factory to report
# its closest miss. Do not construct labels on simulation or HUD ticks.
static func _hint(reading:Dictionary,degree:int,detail:String)->void:
	if degree>reading.get("priority",0):
		reading.priority=degree
		reading.local=detail

static func _campus(n,home:Dictionary,meters:Dictionary,reading:Dictionary={})->void:
	# Trace only used, enabled cargo lanes. A loop on a single store,
	# power lead, loose stack or cancelled projection is never a delivery.
	var before:={}
	var receivers:=[]
	for edge:Dictionary in n.links.values():
		if edge.kind=="power":continue
		var used:bool=edge.enabled and edge.delivered>0
		if used:before.get_or_add(edge.b,[]).append(edge.a)
		elif not reading:continue
		var sink:Dictionary=n.machines[edge.b]
		if sink.kind not in ["depot","store","warehouse","tank","cargo_bay"] and sink.id!=home.id:continue
		var reach:float=sink.pos.distance_to(home.pos)
		if reach<=RADIUS and used:
			receivers.append(edge)
		elif reading:
			if reach>RADIUS:
				_hint(reading,1,"Receiver %03d is %d m from home. Use one within %d m."%[sink.id,ceili(reach),int(RADIUS)])
			elif not edge.enabled:
				_hint(reading,2,"Delivery lane %03d to %03d is off. Enable it to count deliveries."%[edge.id,sink.id])
			else:
				_hint(reading,3,"No delivery yet on lane %03d. Check output, filter and space at %03d."%[edge.id,sink.id])
	for edge:Dictionary in receivers:
		var sink:Dictionary=n.machines[edge.b]
		var pending:=[[edge.a,0]]
		var seen:={}
		while pending:
			var hop:Array=pending.pop_back()
			var id:int=hop[0]
			var maker:int=hop[1]
			var token:=Vector2i(id,maker)
			if seen.has(token) or sink.id==id:continue
			seen[token]=true
			var box:Dictionary=n.machines[id]
			if box.kind in ["digger","bore"]:
				if not maker:
					if reading:_hint(reading,4,"Run ore through a working press before feeding %03d."%sink.id)
					continue
				var span:float=box.pos.distance_to(n.machines[maker].pos)
				var offset:float=box.pos.distance_to(home.pos)
				if span>=FACTORY_GAP and offset>=MINE_GAP:
					meters["belt/"+str(edge.id)]=edge.delivered
					if reading:_hint(reading,10,"Mine %03d → factory %03d → %03d. Leave room for new deliveries."%[id,maker,sink.id])
					break
				if reading:
					if offset<MINE_GAP:
						_hint(reading,9,"Mine %03d is only %d m from home. Use a mine at least %d m away."%[id,floori(offset),int(MINE_GAP)])
					else:
						_hint(reading,8,"Mine %03d to factory %03d is only %d m. Allow at least %d m."%[id,maker,floori(span),int(FACTORY_GAP)])
				continue
			if not maker and box.recipe!="":
				var spacing:float=box.pos.distance_to(sink.pos)
				if not box.made.is_empty() and spacing>=FACTORY_GAP:
					maker=id
					if reading:_hint(reading,7,"Feed factory %03d from a mine. Each lane must deliver at least once."%id)
				elif reading:
					if spacing<FACTORY_GAP:
						_hint(reading,6,"Factory %03d to receiver %03d is only %d m. Allow at least %d m."%[id,sink.id,floori(spacing),int(FACTORY_GAP)])
					else:
						_hint(reading,5,"Start production at %03d. Finish a full cycle."%id)
			for input in before.get(id,[]):pending.append([input,maker])

static func report(w,home_id:=0,explain:=false)->Dictionary:
	var id:int=home_id if home_id else _home(w)
	var home:Dictionary=w.net.machines.get(id,{})
	var d=w.freight.transit
	var report:={"home":id,"source":0,"meters":{},"trips":d.trips,"parcels":0,"path":"Build an automated supply route","ready":false}
	if not home:return report
	var route:Dictionary=w.net.grid.dispatch(id)
	report.source=route.get("source",0)
	var bins:Dictionary=report.meters
	_campus(w.net,home,bins,report if explain else {})
	for tag in bins:report.parcels+=bins[tag]
	for line in d.lines.values():
		if _near(d,home,line.b):bins["to/"+str(line.id)]=line.get("arrivals",0)
		if _near(d,home,line.a):bins["back/"+str(line.id)]=line.get("return_runs",0)
		for row in line.get("calls",[]):
			if _near(d,home,row.id):bins["stop/%d/%d"%[line.id,row.id]]=row.delivered
	report.ready=report.trips>=3 or report.parcels>=3*LOT
	if report.ready:report.path="Three freight runs" if report.trips>=3 else "Linked factory yards"
	elif report.trips or report.parcels:report.path="%d / 3 loads   ·   %d / 12 local units"%[report.trips,report.parcels]
	return report

static func reason(w,reading:Dictionary)->String:
	if not reading.ready:return "Complete three loads or supply 12 local units"
	if not reading.home or not w.career.staff_ok:return "Restore the occupied Hearth and its crew watch"
	if reading.meters.is_empty():return "Supply a stop or store within 160 m of Hearth"
	if not reading.source:return "Connect Hearth to an active supply"
	return ""

static func toggle(w,home:int,source:int)->String:
	var old:Dictionary=w.career.service
	if old.get("status")=="passed":return "Continuity proven"
	if old.get("status")=="active":
		old.status="aborted"
		w.net.grid.withheld=0
		return "Test cancelled   ·   primary available"
	if w.career.era!=4:return "Open Connected Settlements"
	var live:=report(w)
	var refusal:=reason(w,live)
	if refusal:return refusal
	if home!=live.home or source!=live.source:return "Active feeder changed. Review the new source."
	w.career.service={"status":"active","home":home,"source":source,"start":float(w.net.clock),"elapsed":0.,"received":false,"meters":live.meters}
	w.net.grid.withheld=source
	return "Source %03d isolated   ·   keep Hearth supplied"%source

static func apply(w)->void:
	var s:Dictionary=w.career.service
	w.net.grid.withheld=s.source if s.get("status")=="active" else 0

static func step(w)->void:
	var s:Dictionary=w.career.service
	if s.get("status")!="active":return
	var n=w.net
	s.elapsed=maxf(0.,n.clock-s.start)
	if s.elapsed<=0.:return
	var home:Dictionary=n.machines.get(s.home,{})
	if not home or not home.powered or not w.career.staff_ok or home.served_last<=.001 or s.source not in n.machines:
		s.status="outage"
	else:
		if not s.received:
			var now:=report(w,s.home)
			for tag in now.meters:
				if now.meters[tag]>s.meters.get(tag,0):
					s.received=true
					break
		if s.elapsed>=REQUIRED and s.received:s.status="passed"
		elif s.elapsed>=CEILING:s.status="late"
	if s.status!="active":
		n.grid.withheld=0
		s.elapsed=minf(s.elapsed,CEILING)
		var done:bool=s.status=="passed"
		if w.has_method("report"):w.report("Continuity proven" if done else "Primary restored",label(s))

static func label(s:Dictionary)->String:
	match s.get("status"):
		"active":return "%d / %d s   ·   "%[int(minf(REQUIRED,s.elapsed)),int(REQUIRED)]+("Delivery received" if s.received else "Waiting for a delivery")
		"passed":return "Town stayed supplied   ·   %.0f s"%s.elapsed
		"aborted":return "Cancelled   ·   primary available"
		"outage":return "Watch interrupted   ·   add a second source"
		"late":return "No delivery during test   ·   check storage"
	return "Keep Hearth online for 75 s and receive a delivery"
