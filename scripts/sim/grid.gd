class_name StationPower
extends RefCounted
## DC islands share power and telemetry. Stores keep kWh, demand and supply
## are kW. The clock scales the Sun, not electrical accounting.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Generators := preload("res://scripts/sim/generators.gd")
const Region := preload("res://scripts/world/region.gd")
const Lighting := preload("res://scripts/world/lighting.gd")
const Inverter := preload("res://scripts/sim/shore.gd")
const Meridian:=preload("res://scripts/sim/meridian.gd")
const Iris:=preload("res://scripts/sim/concentrator.gd")
const HELIOS_KW:=preload("res://scripts/sim/polar_archive.gd").POWER
const CYCLE := 2160.
const WIRE_LIMIT := 185.
const RECHECK := 3.
const SOLAR_PEAK := 4.6
const ALIGN_THRESHOLD := 1.0
const MIN_STACK_FRACTION:=.10
const CELLS := {
	"battery":{"capacity":.94,"input":3.8,"output":4.2,"efficiency":.945},
	"thermal":{"capacity":4.35,"input":4.4,"output":5.9,"efficiency":.66}
}
const ARRAY_CENTER := Vector3(0,3.10,.325)
var commissions
var receivers:Array=[]
var field: Region
var nets := {}
var parent := {}
var _next_sun := -1.
var _revision := 0
var _forecast: Dictionary = {}
var _alignment: Dictionary = {}
var _field_units := {}
var service:=Inverter.new()


static func cycle(s: float) -> float:
	return fposmod(s/CYCLE,1.)


static func sun(s: float) -> Vector3:
	return Lighting.solar_direction(cycle(s))


static func face_sun(s: float) -> float:
	var v := sun(s)
	return atan2(-v.x,-v.z)


static func charge_limit(machine: Dictionary) -> float:
	var storage: Dictionary = CELLS.get(machine.kind,{})
	return storage.get("capacity",0.)*machine.get("multiplier",1.)


static func _earlier(a: Dictionary,b: Dictionary) -> bool:
	if a.priority!=b.priority: return a.priority<b.priority
	return a.id<b.id


func _head(i: int) -> int:
	var j := i
	while j!=parent[j]: j=parent[j]
	while i!=j:
		var n: int = parent[i]
		parent[i]=j
		i=n
	return j


func rebuild(units: Dictionary, leads: Dictionary) -> void:
	_field_units=units
	receivers.clear()
	if not units.has(service.station):service.unplug()
	nets.clear()
	parent.clear()
	_forecast.clear()
	_alignment.clear()
	_revision+=1
	_next_sun=-1.
	for i: int in units: parent[i]=i
	for wire: Dictionary in leads.values():
		if not conducts(wire): continue
		var a := _head(wire.a)
		var b := _head(wire.b)
		if a!=b: parent[maxi(a,b)]=mini(a,b)
	for u: Dictionary in units.values():
		var head := _head(u.id)
		u.bus=head
		if not nets.has(head):
			nets[head]={"id":head,"members":[],"loads":[],"arrays":[],"banks":[],"leads":0,
				"dishes":[],"dynamic":0.,"hot_kwh":0.,"bridge":0.,
				"fields":[],"isotope":0.,"cells":[],"landers":[],"receivers":[],"orbital":0.,"trunk":0.,"backup":0.,"reserve_kj":0.,"solar":0.,"firm":0.,"rover":0.,
				"length":0.,"loss":0.,"generation":0.,"request":0.,"served":0.,"absent":0.,
				"charge":0.,"capacity":0.,"balance":0.,"storage_flow":0.,"waste":0.,"electrolysis":0.,"shed":[]}
		var bus: Dictionary = nets[head]
		bus.members.append(u.id)
		if u.kind=="solar": bus.arrays.append(u)
		elif u.kind=="receiver":
			bus.receivers.append(u)
			receivers.append(u)
		elif u.kind=="helios":bus.fields.append(u)
		elif u.kind=="iris":bus.dishes.append(u)
		elif u.kind=="cell": bus.cells.append(u)
		elif u.kind=="fission": bus.landers.append(u)
		elif u.kind in CELLS: bus.banks.append(u)
		else: bus.loads.append(u)
	for wire: Dictionary in leads.values():
		if not conducts(wire): continue
		var bus: Dictionary = nets[parent[wire.a]]
		bus.leads+=1
		var span: float = Catalog.span(units[wire.a],units[wire.b])
		bus.length+=span
		if wire.get("mode","")=="trunk": bus.trunk+=span
	for bus: Dictionary in nets.values():
		bus.loss=minf(.22,(bus.length-bus.trunk)*.00019+bus.trunk*.000028)
		bus.loads.sort_custom(_earlier)
		bus.banks.sort_custom(_first_charge)
		bus.draw_order=range(bus.banks.size())
		bus.draw_order.sort_custom(func(a:int,b:int)->bool:
			var x:Dictionary=bus.banks[a]
			var y:Dictionary=bus.banks[b]
			if x.get("protected",false)!=y.get("protected",false):return not x.get("protected",false)
			return x.id<y.id)


static func _first_charge(x:Dictionary,y:Dictionary) -> bool:
	if x.get("protected",false)!=y.get("protected",false):return x.get("protected",false)
	return x.id<y.id


static func queue_at(bus:Dictionary,bank_id:int,drain:=false) -> int:
	var n:=0
	for i in bus.banks.size():
		var unit:Dictionary=bus.banks[bus.draw_order[i] if drain else i]
		if not available(unit):continue
		n+=1
		if unit.id==bank_id:return n
	return 0


func bus_for(id: int) -> Dictionary:
	return nets.get(parent.get(id,-1),{})


func conducts(wire:Dictionary) -> bool:
	if not wire.get("closed",true):return false
	if wire.get("mode","")!="trunk":return true
	# A pylon's local contacts remain linked. Opening its isolator pulls
	# both high voltage taps without changing any manual breaker setting.
	return available(_field_units[wire.a]) and available(_field_units[wire.b])


func _blocker(target: Vector3, heading: Vector3, subject: int) -> String:
	var plan_direction := Vector2(heading.x,heading.z).normalized()
	var grade := heading.y/sqrt(maxf(.0001,1.-heading.y*heading.y))
	# Terrain uses the same elevation field as navigation. Nearby tall
	# equipment gets a second, conservative projected silhouette.
	if not field.sun_visible(target,heading): return "Terrain shadow"
	for u: Dictionary in _field_units.values():
		if u.id==subject or u.kind=="mast": continue
		var span: Vector3 = u.position-target
		if absf(span.x)>82. or absf(span.z)>82.: continue
		var card: Dictionary = Catalog.CARDS[u.kind]
		var flat := Vector2(span.x,span.z)
		var along := flat.dot(plan_direction)
		if along<=.3 or span.y+card.height<along*grade: continue
		var lateral := absf(flat.cross(plan_direction))
		var size: Vector2 = card.size
		if u.kind=="hearth": size.y=10.
		var normal: Vector2 = Vector2.RIGHT.rotated(-u.yaw)
		var extent := .47*(size.x*absf(normal.cross(plan_direction))+size.y*absf(normal.dot(plan_direction)))
		if lateral<extent:
			return "%s %02d shadow" % [card.name,u.id]
	var vessel := Vector2(-target.x,-target.z)
	var depth := vessel.dot(plan_direction)
	if depth>0. and target.y+depth*grade<7.6 and absf(vessel.cross(plan_direction))<4.:
		return "Lander shadow"
	return ""


func panel_at(point: Vector3, yaw: float, time: float, id := -1) -> Dictionary:
	var target := point+ARRAY_CENTER.rotated(Vector3.UP,yaw)
	var vector := sun(time)
	var blocker := _blocker(target,vector,id)
	var normal := Vector3.FORWARD.rotated(Vector3.RIGHT,deg_to_rad(17.)).rotated(Vector3.UP,yaw)
	var cosine := normal.dot(vector)
	# Bifacial array with a lightly obstructed rear face.
	var face := maxf(cosine,-cosine*.68)
	var kw := SOLAR_PEAK*face if blocker.is_empty() else 0.
	if blocker.is_empty() and face<.18: blocker="Grazing light"
	return {"kw":kw,"reason":blocker,"facing":cosine,"sun":vector}


func dish_at(point:Vector3,time:float,id:=-1) -> Dictionary:
	return Iris.inspect(point,sun(time),id,_blocker)


func refresh_panels(now: float, force := false) -> void:
	if not force and now<_next_sun: return
	_next_sun=now+RECHECK
	_forecast.clear()
	_alignment.clear()
	var ray:=sun(now)
	for net: Dictionary in nets.values():
		for u:Dictionary in net.dishes:Iris.illuminate(u,ray,_blocker)
		for u: Dictionary in net.arrays:
			var read := panel_at(u.position,u.yaw,now,u.id)
			u.sun_kw=read.kw*u.get("multiplier",1.)
			u.light_note=read.reason


func alignment(bus: Dictionary, now: float, survey: Callable) -> Dictionary:
	# Compare both bearings at the current site. A nominal peak can be
	# misleading on a ridge or behind another array. Like the forecast,
	# this is an estimate, with the other installations held in place.
	if _alignment.has(bus.id):return _alignment[bus.id]
	var options:={"gain":0.,"id":0,"count":0,"panels":{}}
	var heading:=face_sun(now)
	var best:=0.
	for u:Dictionary in bus.arrays:
		if not available(u):continue
		var aim:=panel_at(u.position,heading,now,u.id)
		var gain:float=(aim.kw*u.get("multiplier",1.)-u.sun_kw)*(1.-bus.loss)
		var note:String=aim.reason
		if gain>.01:
			var plan:Dictionary=survey.call(u.id,heading)
			if not plan.ok:
				note=plan.message
				gain=0.
		options.panels[u.id]={"gain":gain,"note":note}
		if gain<=.01:continue
		options.gain+=gain
		options.count+=1
		if gain>best+.001:
			options.id=u.id
			best=gain
	_alignment[bus.id]=options
	return options


static func available(u: Dictionary) -> bool:
	return u.enabled and not u.get("fault",false) and u.get("deploy",0.)<=0.


func invalidate_forecast() -> void:
	_forecast.clear()


func dispatch(now: float, dt: float) -> void:
	refresh_panels(now)
	if not receivers.is_empty():
		for u:Dictionary in receivers:
			if available(u):u.acquire=maxf(0.,u.get("acquire",0.)-dt)
		Meridian.distribute(receivers,now,_blocker,0.,true,commissions)
	service.flow=0.
	var vector := sun(now)
	for net: Dictionary in nets.values():
		_supply(net,dt,vector,service)


func _supply(net: Dictionary, dt: float, vector: Vector3, lead: Inverter) -> void:
	var total := 0.
	var dt_h := maxf(dt,.0001)/3600.
	var discharge := 0.
	var rated_discharge:=0.
	var cap := 0.
	var level := 0.
	for p: Dictionary in net.arrays:
		p.powered=available(p)
		p.flow=p.sun_kw if p.powered else 0.
		total+=p.flow
	total*=1.-net.loss
	net.solar=total
	net.dynamic=0.
	net.bridge=0.
	net.hot_kwh=0.
	var heat_limit:=0.
	var sunlight_held:=0.
	var usable:=0.
	for u:Dictionary in net.dishes:
		net.dynamic+=Iris.start(u,available(u),dt)*(1.-net.loss)
		heat_limit+=u.limit*(1.-net.loss)
		sunlight_held+=u.flex_kw*(1.-net.loss)
		if u.powered and u.limit>0.:usable+=u.hot_kwh*(1.-net.loss)
	total+=net.dynamic
	# R04 contributes a continuous trickle before load-following sources.
	# It can keep a quiet bay online but cannot qualify as a crew backup.
	net.isotope=0.
	for u:Dictionary in net.fields:
		u.powered=available(u)
		u.flow=HELIOS_KW if u.powered else 0.
		net.isotope+=u.flow*(1.-net.loss)
	total+=net.isotope
	net.orbital=0.
	for u:Dictionary in net.receivers:
		u.powered=available(u)
		u.flow=u.optical_kw if u.powered else 0.
		net.orbital+=u.flow*(1.-net.loss)
	total+=net.orbital
	var firm := 0.
	var charge_rate := 0.
	var connected:bool=lead.mode!=Inverter.OPEN and parent.get(lead.station,-1)==net.id
	net.rover=0.
	if connected:firm+=lead.limit(dt)*(1.-net.loss)
	for u: Dictionary in net.landers:
		u.powered=available(u)
		u.limit=Generators.thermal_rating(u.get("heat",0.)) if u.powered else 0.
		firm+=u.limit*(1.-net.loss)
	var backup := 0.
	var reserve := 0.
	for u: Dictionary in net.cells:
		u.powered=available(u)
		var fuel := Generators.reserve_kj(u) if u.powered else 0.
		u.limit=minf(Generators.CELL_KW,fuel/maxf(dt,.0001))
		reserve+=fuel
		backup+=u.limit*(1.-net.loss)
	for b: Dictionary in net.banks:
		b.powered=available(b)
		b.flow=0.
		if not b.powered: continue
		var spec: Dictionary = CELLS[b.kind]
		var rate: float = spec.output*b.get("multiplier",1.)
		charge_rate+=minf(spec.input*b.get("multiplier",1.),(charge_limit(b)-b.energy)/(dt_h*spec.efficiency))
		rated_discharge+=rate
		discharge+=minf(rate,b.energy/dt_h)
		level+=b.energy
		cap+=charge_limit(b)
	var possible := total+firm+discharge+backup+heat_limit+sunlight_held
	# A bank can run dry or hit its inverter rating. Record both limits
	# before dispatch so the engineer can distinguish the two at a cut.
	net.available_kw=possible
	net.charged_kw=possible+maxf(0.,rated_discharge-discharge)
	var requested := 0.
	var served := 0.
	var flexible:=false
	net.shed.clear()
	for u: Dictionary in net.loads:
		u.flow=0.
		if not available(u):
			u.powered=false
			continue
		if u.kind=="electrolyser" and u.get("stack_kw",0.)>0.:flexible=true
		var draw: float = u.draw
		requested+=draw
		# Keep pressure and crew circulation on any available joule.
		# Other contactors require enough reserve for two press cycles.
		# A few watts of surplus must not pulse the trunk every few steps.
		var shortfall := maxf(0.,draw+served-total-firm-sunlight_held)
		var restart: bool = not u.powered and u.kind not in ["hearth","crew_wing"] and shortfall>0. and (level+usable)*3600.+reserve*(1.-net.loss)<shortfall*51.
		if not net.landers.is_empty():
			# Give a throttled supply time to shed heat before restarting
			# heavy gear. An emergency load can always take available power.
			if u.powered and u.priority>=2 and served+draw>possible+.000001:
				u.retry=6.
			elif u.get("retry",0.)>0.:
				u.retry=maxf(0.,u.retry-dt)
				if u.priority>=2 and served+draw>total: restart=true
		u.powered=not restart and served+draw<=possible+.000001
		if u.powered:
			served+=draw
			u.flow=-draw
		else: net.shed.append(u.id)
	# Limit the radiator load to energy the settlement can actually use.
	net.firm=0.
	for u: Dictionary in net.landers:
		var kw := clampf((served+charge_rate-total)/(1.-net.loss),0.,u.limit)
		Generators.update_lander(u,kw,vector,dt)
		net.firm+=kw*(1.-net.loss)
		total+=kw*(1.-net.loss)
	# When explicitly in supply mode the rover can also fill local reserves.
	# Solar and fixed generation always get first call on this demand.
	if connected and lead.mode==Inverter.SOURCE:
		var kw:=lead.supply((served+charge_rate-total)/(1.-net.loss),dt)
		net.rover=kw*(1.-net.loss)
		total+=net.rover
	# Give all dishes a chance to cover the load with available light
	# before any of them spend stored heat.
	for u:Dictionary in net.dishes:
		var extra:float=Iris.direct(u,(served-total)/(1.-net.loss))*(1.-net.loss)
		total+=extra
		net.dynamic+=extra
	# Feed real shortfalls with stored heat before drawing electric
	# batteries. A heat engine does not dump its tank into an idle bus.
	for u:Dictionary in net.dishes:
		var thermal:float=Iris.discharge(u,(served-total)/(1.-net.loss),dt)*(1.-net.loss)
		total+=thermal
		net.bridge+=thermal
	var residual := total-served
	var flow := 0.
	var drain:=residual<0.
	for i in net.banks.size():
		var b:Dictionary=net.banks[net.draw_order[i] if drain else i]
		if not b.powered: continue
		var spec: Dictionary = CELLS[b.kind]
		var before: float = b.energy
		var multiplier: float = b.get("multiplier",1.)
		if residual>.000001:
			var space := maxf(0.,charge_limit(b)-before)
			var input := minf(spec.input*multiplier,minf(residual,space/(dt_h*spec.efficiency)))
			b.energy=before+input*dt_h*spec.efficiency
			b.flow=-input
		elif residual<-.000001:
			var output := minf(spec.output*multiplier,minf(-residual,before/dt_h))
			b.energy=maxf(0.,before-output*dt_h)
			b.flow=output
		level+=b.energy-before
		residual+=b.flow
		flow+=b.flow
	# Stored gas has the highest replacement cost and is dispatched last.
	net.backup=0.
	net.reserve_kj=0.
	for u: Dictionary in net.cells:
		var kw := clampf(-residual/(1.-net.loss),0.,u.limit)
		# A final fraction of a reaction may be too short for one whole
		# load step. Close it into the dump resistor and credit its water.
		# Only a shortage can trigger the resistor, never a disconnected load.
		if dt>0. and requested>served+.000001 and u.limit>0. and u.get("work_kj",0.)>0.:
			if u.work_kj<=u.limit*dt+.000001 and Generators.pairs(u)==0:
				kw=u.limit
		Generators.dispense(u,kw,dt)
		net.backup+=kw*(1.-net.loss)
		if u.powered: net.reserve_kj+=Generators.reserve_kj(u)
		residual+=kw*(1.-net.loss)
		total+=kw*(1.-net.loss)
	# Charging Kestrel is interruptible. Never consume reserve cells or
	# hydrogen for this optional load, even when no sunlight is forecast.
	if connected and lead.mode==Inverter.SINK:
		var take:=lead.absorb(residual,dt)
		net.rover=-take
		requested+=take
		served+=take
		residual-=take
	for u:Dictionary in net.dishes:
		var diverted:float=Iris.finish(u,residual/(1.-net.loss),dt)*(1.-net.loss)
		total-=diverted
		residual-=diverted
		net.dynamic-=diverted
		if u.powered:net.hot_kwh+=u.hot_kwh
	# A controllable P06 competes only for power the grid would discard.
	# Never recruit fission, discharge a store, or recycle a dump pulse.
	# Unlike draw, this rate is recomputed on every forecast substep.
	net.electrolysis=0.
	if flexible:
		var accept:bool=net.shed.is_empty() and net.firm<=0. and net.rover<=0. \
				and net.backup<=0. and net.bridge<=0. and flow<=0.
		for u:Dictionary in net.loads:
			if u.kind!="electrolyser" or u.get("stack_kw",0.)<=0.:continue
			u.stack_rate=0.
			if not u.powered:continue
			u.duty="surplus"
			if not accept or residual<u.stack_kw*MIN_STACK_FRACTION:continue
			var take:=minf(u.stack_kw,residual)
			u.stack_rate=take/u.stack_kw
			u.duty="making"
			u.flow-=take
			net.electrolysis+=take
			requested+=take
			served+=take
			residual-=take
	net.generation=total
	net.request=requested
	net.served=served
	net.absent=maxf(0.,requested-served)
	net.charge=level
	net.capacity=cap
	net.balance=total-requested
	net.storage_flow=flow
	net.waste=maxf(0.,residual)


func _project_receivers(net:Dictionary,now:float,elapsed:float) -> void:
	# A receiver on another bus still takes a share of the utility.
	if net.receivers.is_empty():return
	var table:=Meridian.distribute(receivers,now+elapsed,_blocker,elapsed,false,commissions)
	for u:Dictionary in net.receivers:
		u.optical_kw=table[u.id].kw if table.has(u.id) else 0.


func forecast(bus: Dictionary, now: float, count := 12, spacing := 90.) -> Array:
	if bus.is_empty() or spacing<=0.:return []
	var demand:float=bus.request+minf(0.,bus.rover)-bus.electrolysis
	var key := "%d/%d/%.3f/%.3f/%d" % [bus.id,count,spacing,demand,service.serial]
	if _forecast.has(key):return _forecast[key]
	# Use the same dispatch, intake limits, thermal model and priority order
	# as the live district. A copy protects real stores and reaction feed.
	var net:=bus.duplicate(true)
	var lead:=Inverter.new()
	lead.attach(service.station,service.mode)
	lead.charge=service.charge
	var values: Array = [{"time":now,"power":net.generation,"reserve":net.charge,"demand":demand,
		"dynamic":net.dynamic,"bridge":net.bridge,"hot_kwh":net.hot_kwh,
		"sun":net.solar,"orbital":net.orbital,"fuel":net.reserve_kj*(1.-net.loss),"shed":net.absent>.01}]
	var steps:=maxi(1,ceili(spacing/(1.5 if net.receivers.size() else 7.5)))
	var dt:=spacing/steps
	for n in range(1,count+1):
		var s:=now+n*spacing
		var outage:=false
		var power:=0.
		var beam:=0.
		var direct:=0.
		var heat:=0.
		# Terrain rays dominate forecasting time. Sample the slow Sun at
		# each graph point, then integrate faster passes within each bin.
		for panel:Dictionary in net.arrays:
			if not available(panel):continue
			panel.sun_kw=panel_at(panel.position,panel.yaw,s,panel.id).kw*panel.get("multiplier",1.)
		for step in steps:
			var elapsed:=n*spacing-(steps-step-.5)*dt
			_project_receivers(net,now,elapsed)
			var ray:=sun(now+elapsed)
			if step%maxi(1,roundi(7.5/dt))==0:
				for u:Dictionary in net.dishes:
					if available(u):Iris.illuminate(u,ray,_blocker)
			_supply(net,dt,ray,lead)
			direct+=net.dynamic
			heat+=net.bridge
			power+=net.generation
			beam+=net.orbital
			if net.absent>.01:outage=true
		values.append({"time":s,"power":power/steps,"reserve":net.charge,"demand":demand,
			"dynamic":direct/steps,"bridge":heat/steps,"hot_kwh":net.hot_kwh,
			"sun":net.solar,"orbital":beam/steps,"fuel":net.reserve_kj*(1.-net.loss),"shed":outage})
	_forecast[key]=values
	return values
