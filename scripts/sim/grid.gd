class_name StationPower
extends RefCounted
## DC islands share power and telemetry. Stores keep kWh, demand and supply
## are kW. The clock scales the Sun, not electrical accounting.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Generators := preload("res://scripts/sim/generators.gd")
const Region := preload("res://scripts/world/region.gd")
const Lighting := preload("res://scripts/world/lighting.gd")
const Inverter := preload("res://scripts/sim/shore.gd")
const CYCLE := 2160.
const WIRE_LIMIT := 185.
const RECHECK := 3.
const SOLAR_PEAK := 4.6
const CELLS := {
	"battery":{"capacity":.94,"input":3.8,"output":4.2,"efficiency":.945},
	"thermal":{"capacity":4.35,"input":4.4,"output":5.9,"efficiency":.66}
}
const ARRAY_CENTER := Vector3(0,3.10,.325)
var field: Region
var nets := {}
var parent := {}
var _next_sun := -1.
var _revision := 0
var _forecast: Dictionary = {}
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
	if not units.has(service.station):service.unplug()
	nets.clear()
	parent.clear()
	_forecast.clear()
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
				"cells":[],"landers":[],"trunk":0.,"backup":0.,"reserve_kj":0.,"solar":0.,"firm":0.,"rover":0.,
				"length":0.,"loss":0.,"generation":0.,"request":0.,"served":0.,"absent":0.,
				"charge":0.,"capacity":0.,"balance":0.,"storage_flow":0.,"waste":0.,"shed":[]}
		var bus: Dictionary = nets[head]
		bus.members.append(u.id)
		if u.kind=="solar": bus.arrays.append(u)
		elif u.kind=="cell": bus.cells.append(u)
		elif u.kind=="fission": bus.landers.append(u)
		elif u.kind in CELLS: bus.banks.append(u)
		else: bus.loads.append(u)
	for wire: Dictionary in leads.values():
		if not conducts(wire): continue
		var bus: Dictionary = nets[parent[wire.a]]
		bus.leads+=1
		var span: float = units[wire.a].position.distance_to(units[wire.b].position)
		bus.length+=span
		if wire.get("mode","")=="trunk": bus.trunk+=span
	for bus: Dictionary in nets.values():
		bus.loss=minf(.22,(bus.length-bus.trunk)*.00019+bus.trunk*.000028)
		bus.loads.sort_custom(_earlier)
		bus.banks.sort_custom(_earlier)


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


func refresh_panels(now: float, force := false) -> void:
	if not force and now<_next_sun: return
	_next_sun=now+RECHECK
	_forecast.clear()
	for net: Dictionary in nets.values():
		for u: Dictionary in net.arrays:
			var read := panel_at(u.position,u.yaw,now,u.id)
			u.sun_kw=read.kw*u.get("multiplier",1.)
			u.light_note=read.reason


static func available(u: Dictionary) -> bool:
	return u.enabled and not u.get("fault",false) and u.get("deploy",0.)<=0.


func dispatch(now: float, dt: float) -> void:
	refresh_panels(now)
	service.flow=0.
	var vector := sun(now)
	for net: Dictionary in nets.values():
		_supply(net,dt,vector)


func _supply(net: Dictionary, dt: float, vector: Vector3) -> void:
	var total := 0.
	var dt_h := maxf(dt,.0001)/3600.
	var discharge := 0.
	var cap := 0.
	var level := 0.
	for p: Dictionary in net.arrays:
		p.powered=available(p)
		p.flow=p.sun_kw if p.powered else 0.
		total+=p.flow
	total*=1.-net.loss
	net.solar=total
	var firm := 0.
	var charge_rate := 0.
	var connected:bool=service.mode!=Inverter.OPEN and parent.get(service.station,-1)==net.id
	net.rover=0.
	if connected:firm+=service.limit(dt)*(1.-net.loss)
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
		discharge+=minf(rate,b.energy/dt_h)
		level+=b.energy
		cap+=charge_limit(b)
	var possible := total+firm+discharge+backup
	var requested := 0.
	var served := 0.
	net.shed.clear()
	for u: Dictionary in net.loads:
		u.flow=0.
		if not available(u):
			u.powered=false
			continue
		var draw: float = u.draw
		requested+=draw
		# An idle line that has just shed an industrial load must rebuild
		# enough reserve for two complete press cycles instead of rapidly cycling the relay.
		var shortfall := maxf(0.,draw+served-total-firm)
		var restart: bool = not u.powered and u.priority>=2 and shortfall>0. and level*3600.+reserve*(1.-net.loss)<shortfall*51.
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
	if connected and service.mode==Inverter.SOURCE:
		var kw:=service.supply((served+charge_rate-total)/(1.-net.loss),dt)
		net.rover=kw*(1.-net.loss)
		total+=net.rover
	var residual := total-served
	var flow := 0.
	for b: Dictionary in net.banks:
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
	if connected and service.mode==Inverter.SINK:
		var take:=service.absorb(residual,dt)
		net.rover=-take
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


func forecast(bus: Dictionary, now: float, count := 12, spacing := 90.) -> Array:
	if bus.is_empty(): return []
	var key := "%d/%d/%.3f/%.3f/%d" % [bus.id,count,spacing,bus.request,service.serial]
	if _forecast.has(key): return _forecast[key]
	var values: Array = []
	var level: float = bus.charge
	var demand: float = bus.request+minf(0.,bus.rover)
	var mobile:float=service.available_kwh()*3600.*(1.-bus.loss) if parent.get(service.station,-1)==bus.id else 0.
	var fuel: float = bus.reserve_kj*(1.-bus.loss)
	var heat := {}
	for lander: Dictionary in bus.landers: heat[lander.id]=lander.get("heat",0.)
	for n in count+1:
		var s := now+n*spacing
		var power := 0.
		for panel: Dictionary in bus.arrays:
			if not available(panel): continue
			var measurement := panel_at(panel.position,panel.yaw,s,panel.id)
			power+=measurement.kw*panel.get("multiplier",1.)
		power*=1.-bus.loss
		var direct := power
		for u: Dictionary in bus.landers:
			if not available(u): continue
			var peak := Generators.thermal_rating(heat[u.id])
			var load := minf(maxf(0.,demand-power)/(1.-bus.loss),peak)
			if n>0:
				heat[u.id]=Generators.thermal_step(heat[u.id],load,Generators.cooling_capacity(u,sun(s)),spacing)
			power+=load*(1.-bus.loss)
		if mobile>0.:
			var take:=minf(maxf(0.,demand-power),minf(Inverter.OUTPUT*(1.-bus.loss),mobile/spacing))
			power+=take
			if n>0:mobile-=take*spacing
		var remaining := power-demand
		if n>0:
			# Integrate rate limits in priority order, including the useful
			# conversion loss of each class of store.
			var bank_rate := 0.
			var intake_loss := 0.
			for bank: Dictionary in bus.banks:
				if not available(bank): continue
				var spec: Dictionary=CELLS[bank.kind]
				var rate: float=(spec.input if remaining>0. else spec.output)*bank.get("multiplier",1.)
				bank_rate+=rate
				intake_loss+=rate*(1.-spec.efficiency)
			if remaining>0.:
				var gain := minf(remaining,bank_rate)*(1.-intake_loss/maxf(.00001,bank_rate))
				level=minf(bus.capacity,level+gain*spacing/3600.)
			elif remaining<0.:
				var used := minf(-remaining,minf(level*3600./spacing,bank_rate))
				level=maxf(0.,level-used*spacing/3600.)
				remaining+=used
				for c: Dictionary in bus.cells:
					if not available(c) or fuel<=0. or remaining>=0.: continue
					var out := minf(-remaining,minf(fuel/spacing,Generators.CELL_KW*(1.-bus.loss)))
					fuel-=out*spacing
					remaining+=out
					power+=out
		values.append({"time":s,"power":power,"reserve":level,"demand":demand,
			"sun":direct,"fuel":fuel,"shed":bus.absent>.01 if n==0 else remaining<-.01})
	_forecast[key]=values
	return values
