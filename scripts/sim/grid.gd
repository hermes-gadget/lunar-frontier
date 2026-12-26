class_name StationPower
extends RefCounted
## DC islands share power and telemetry. Stores keep kWh, demand and supply
## are kW. The clock scales the Sun, not electrical accounting.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Region := preload("res://scripts/world/region.gd")
const Lighting := preload("res://scripts/world/lighting.gd")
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
	nets.clear()
	parent.clear()
	_forecast.clear()
	_revision+=1
	_next_sun=-1.
	for i: int in units: parent[i]=i
	for wire: Dictionary in leads.values():
		if not wire.get("closed",true): continue
		var a := _head(wire.a)
		var b := _head(wire.b)
		if a!=b: parent[maxi(a,b)]=mini(a,b)
	for u: Dictionary in units.values():
		var head := _head(u.id)
		u.bus=head
		if not nets.has(head):
			nets[head]={"id":head,"members":[],"loads":[],"arrays":[],"banks":[],"leads":0,
				"length":0.,"loss":0.,"generation":0.,"request":0.,"served":0.,"absent":0.,
				"charge":0.,"capacity":0.,"balance":0.,"storage_flow":0.,"waste":0.,"shed":[]}
		var bus: Dictionary = nets[head]
		bus.members.append(u.id)
		if u.kind=="solar": bus.arrays.append(u)
		elif u.kind in CELLS: bus.banks.append(u)
		else: bus.loads.append(u)
	for wire: Dictionary in leads.values():
		if not wire.get("closed",true): continue
		var bus: Dictionary = nets[parent[wire.a]]
		bus.leads+=1
		bus.length += units[wire.a].position.distance_to(units[wire.b].position)
	for bus: Dictionary in nets.values():
		bus.loss=minf(.095,bus.length*.00019)
		bus.loads.sort_custom(_earlier)
		bus.banks.sort_custom(_earlier)


func bus_for(id: int) -> Dictionary:
	return nets.get(parent.get(id,-1),{})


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
	for net: Dictionary in nets.values():
		_supply(net,dt)


func _supply(net: Dictionary, dt: float) -> void:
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
	for b: Dictionary in net.banks:
		b.powered=available(b)
		b.flow=0.
		if not b.powered: continue
		var spec: Dictionary = CELLS[b.kind]
		var rate: float = spec.output*b.get("multiplier",1.)
		discharge+=minf(rate,b.energy/dt_h)
		level+=b.energy
		cap+=charge_limit(b)
	var possible := total+discharge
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
		var shortfall := maxf(0.,draw+served-total)
		var restart: bool = not u.powered and u.priority>=2 and shortfall>0. and level*3600.<shortfall*51.
		u.powered=not restart and served+draw<=possible+.000001
		if u.powered:
			served+=draw
			u.flow=-draw
		else: net.shed.append(u.id)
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
	var key := "%d/%d/%.3f/%.3f" % [bus.id,count,spacing,bus.request]
	if _forecast.has(key): return _forecast[key]
	var values: Array = []
	var level: float = bus.charge
	var demand: float = bus.request
	for n in count+1:
		var s := now+n*spacing
		var power := 0.
		for panel: Dictionary in bus.arrays:
			if not available(panel): continue
			var measurement := panel_at(panel.position,panel.yaw,s,panel.id)
			power+=measurement.kw*panel.get("multiplier",1.)
		power*=1.-bus.loss
		var remaining := power-demand
		if n>0:
			var delta := (remaining*spacing/3600.)*(.89 if remaining>0. else 1.)
			level=clampf(level+delta,0.,bus.capacity)
		values.append({"time":s,"power":power,"reserve":level,"demand":demand,
			"shed":level<.00001 and remaining<-.01})
	_forecast[key]=values
	return values
