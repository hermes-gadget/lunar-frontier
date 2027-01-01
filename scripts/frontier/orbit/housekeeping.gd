extends RefCounted
## The wheel's boarding passes and utilities are part of the colony.
## No render tick or hidden inventory can generate station provisions.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const M:=preload("res://scripts/frontier/orbit/manifest.gd")
const Spin:=preload("res://scripts/frontier/orbit/spin.gd")
const SUN:=480.
const PERIOD:=660.
const RPM:=1.92
const TRANSFER:={"meal":3,"life_kit":1}
const TEAMS:=[
	["Garden",["Ines","Palo","Vera"],"The first crew take the leaf racks and air loop."],
	["Commons",["Bo","Selam","Tala"],"A second shift opens the commons through eclipse."],
	["Observatory",["Kit","Ren","Aliya"],"The night shift takes over the observatory."],
	["Workshop",["Xun","Priya","Nils"],"The workshop has somebody on call all day."]]
var owner
var s:RefCounted:
	get:return owner.station
var charge:=.42
var phase:=0.
var speed:=0.
var crew:=0
var call:=0
var water:=0.
var food:=0.
var supplied:=0.
var record:=0.
var service:=0.
var ok:={}
var fault:={}
var reasons:={}
var produced:=0.
var load_kw:=0.
var demand:=0.
var rejected:=0.
var heat:=0.
var capacity:=.5
var max_kw:=0.
var sunlit:=true
var until:=0.
var air_cap:=1800.
var pantry:=1800.
var _age:=0.
var _by_priority:=[]
var _rev:=-1

func snapshot()->Dictionary:
	return {"charge":charge,"phase":phase,"speed":speed,"crew":crew,"call":call,"water":water,
		"food":food,"supplied":supplied,"record":record,"service":service}

static func valid(data:Variant,modules:Dictionary)->bool:
	if not data is Dictionary:return false
	if not data.get("crew") is int or data.crew not in [0,3,6,9,12]:return false
	if not data.get("call") is int or (data.call and (data.call!=1+floori(data.crew/3.) or data.call>4)):return false
	if data.crew or data.call:
		if not P.count(modules,"wheel") or not P.count(modules,"habitat"):return false
	var limits:={"charge":.5+1.4*P.count(modules,"wing"),"speed":Spin.rpm_to_rad(RPM),"phase":TAU,
		"water":minf(28800.,1800.+P.count(modules,"habitat")*5400.),"food":minf(14400.,1800.+P.count(modules,"farm")*1800.),"supplied":1.e10,"record":1.e10,"service":.25}
	for key in limits:
		var v=data.get(key)
		if not v is float or not is_finite(v) or v<0. or v>limits[key]+.0001:return false
	return data.supplied<=data.record+.0001

func restore(data:Dictionary)->void:
	for key in snapshot():set(key,data[key])
	_rev=-1
	update_grid(0.)

func onboard()->int:
	for r:Dictionary in s.o.routes.fleet.values():
		if r.phase in ["climb","approach"] and r.ticket.get("watch",0):return r.pad
	return 0

func need()->String:
	if crew>=12:return "All twelve residents have arrived"
	if not s.has_live("habitat"):return "Operate a watch quarters module"
	if not s.has_live("wheel") or speed<.99*Spin.rpm_to_rad(RPM):return "Run the wheel at 1.92 rpm"
	if not s.has_live("farm"):return "Start a hydroponic farm"
	if crew>=6 and not s.has_live("gallery"):return "Open an observation gallery"
	if crew>=9 and not s.has_live("workshop"):return "Power the vacuum workshop"
	return ""

func invite()->String:
	if call:
		if onboard():return "The transfer is already in flight"
		M.add(s.o.dry(),TRANSFER)
		call=0
		return ""
	var issue:=need()
	if issue:return issue
	if not M.take(s.o.dry(),TRANSFER):return "Stage three meals and a crew kit at Cairn"
	call=1+floori(crew/3.)
	return ""

func booked(r:Dictionary)->int:
	# Three independent residents use one transport cabin. Keep the
	# pilot's headset seat free and do not cut into the guaranteed cargo
	# of an earlier freight or tanker reservation.
	if not call or r.core or r.request or need() or onboard():return 0
	return call

func arrive(team:int)->void:
	if not call or team!=call:return
	crew+=3
	call=0
	food=minf(pantry,food+1350.)
	water=minf(air_cap,water+1800.)
	if crew==12:s.o.w.channel.offer("tess_watch")
	s.signal_event(TEAMS[team-1][0]+" watch aboard","%d of 12 residents settled"%crew)

func _rebuild(modules:Dictionary)->void:
	_rev=s.revision
	_by_priority.clear()
	for k in P.ORDER:
		for id in modules:
			if modules[id].kind==k:_by_priority.append(id)
	air_cap=minf(28800.,1800.+P.count(modules,"habitat")*5400.)
	pantry=minf(14400.,1800.+P.count(modules,"farm")*1800.)
	capacity=.5+1.4*P.count(modules,"wing")
	charge=minf(charge,capacity)
	water=minf(water,air_cap)
	food=minf(food,pantry)

func update_grid(dt:float)->void:
	var modules:Dictionary=s.modules
	if _rev!=s.revision:_rebuild(modules)
	var t:=fposmod(s.o.age(),PERIOD)
	sunlit=t<SUN
	until=(SUN if sunlit else PERIOD)-t
	var wings:=0
	for id in _by_priority:
		var node:Dictionary=modules[id]
		if not node.enabled:continue
		if node.kind=="wing":wings+=1
	max_kw=3.4+22.*wings
	# Cabin service and return capsule ride an independent emergency bus.
	produced=max_kw if sunlit else 2.35
	var head:=produced+minf(8.+23.*wings,charge*3600./maxf(.1,dt))
	demand=0.
	load_kw=0.
	rejected=4.
	heat=0.
	ok.clear()
	fault.clear()
	reasons.clear()
	for id in _by_priority:
		var m:Dictionary=modules[id]
		if not m.enabled:
			fault[id]="Breaker open"
			continue
		var duty:Array=P.DEMAND[m.kind]
		var kw:float=duty[0]
		if m.kind=="wheel" and speed<.200:kw+=2.
		demand+=kw
		var reason:=""
		if load_kw+kw>head+.0001:reason="Insufficient power"
		elif heat+duty[1]>rejected+.0001:reason="Radiator limit"
		if not reason.is_empty():
			fault[id]=reason
			reasons[reason]=true
			continue
		ok[id]=true
		load_kw+=kw
		heat+=duty[1]
		if m.kind=="radiator":rejected+=18.
	charge=clampf(charge+(produced-load_kw)*dt*(.92 if produced>load_kw else 1.)/3600.,0.,capacity)
	# Flywheel inertia gives time for a safe transfer during an eclipse.
	var top:=Spin.rpm_to_rad(RPM)
	var drive:bool=s.has_live("wheel")
	var target:=top if drive else 0.
	var previous:=speed
	speed=move_toward(speed,target,dt*top/(18. if drive else 135.))
	phase=fposmod(phase+(previous+speed)*dt*.5,TAU)

func stable()->bool:
	return crew>0 and water>0. and food>0. and speed>=Spin.rpm_to_rad(1.91) and s.has_live("wheel") and s.has_live("habitat")

func _draw(key:String,n:int)->bool:
	var o=s.o
	var available:Dictionary=o.free_dry() if o.has_method("free_dry") else o.dry()
	return available.get(key,0)>=n and M.take(o.dry(),{key:n})

func refill()->void:
	var o=s.o
	if food<=pantry-450.:
		if _draw("meal",1):food+=450.
		elif _draw("produce",2):food+=450.
	if water<=air_cap-1800.:
		if M.take(o.bulk,{"air":1}) or M.take(o.bulk,{"oxygen":1}):water+=1800.
		elif s.has_live("habitat") and M.take(o.bulk,{"water":1}):water+=1800.
		elif _draw("oxygen_pack",1):water+=1800.

func shortage()->String:
	if not crew:return ""
	if not food:return "Serve meals or fresh leaves"
	if not water:return "Pipe water or air to Cairn"
	if not s.has_live("habitat"):return "Restore watch quarters"
	if speed<Spin.rpm_to_rad(1.91) or not s.has_live("wheel"):return "Restore wheel power and cooling"
	return ""

func tick(dt:float)->void:
	# Recompute at a short fixed cadence, carrying the intervening
	# energy, impulse and person-seconds across save boundaries.
	service+=dt
	if service<.249999:return
	var step:=service
	service=0.
	var prior:=stable()
	update_grid(step)
	if not crew:return
	refill()
	if stable():
		supplied+=step
		record=maxf(supplied,record)
		water=maxf(0.,water-step*crew/3.)
		food=maxf(0.,food-step*crew/3.)
	else:
		supplied=0.
		if prior:s.signal_event("Watch in shelter",shortage())
