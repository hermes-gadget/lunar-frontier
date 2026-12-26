extends RefCounted
## Optional engineering work after the transfer ship leaves. Evidence comes
## from completed receipts and live installations. No inventory is reserved.
const LEADS := ["inez", "sam", "noor"]
const TITLES := {"inez":"Return Freight", "sam":"Night Garden", "noor":"Twin Apertures"}
const REWARDS := {"inez":"Rapid return", "sam":"Efficient grow lights", "noor":"Balanced optics"}
const MINERALS := ["ore", "ice", "basalt", "silica", "ilmenite"]
const MIN_ROAD := 600.0
const PALLETS := 3
const NIGHT := 60.0
const RESERVE := 1.5
const LAMP_SAVING := 0.6
const SEPARATION := 1000.0
const CONCURRENT := 20.0
const EMPTY_ARC := 0.22

var _active := {}
var _using := {}
var _stations := {}
var _receipts := {}
var _returned := 0
var _night := 0.0
var _joint := 0.0
var _notices: Array[Dictionary] = []


func done(key: String) -> bool:
	match key:
		"inez": return _returned >= PALLETS
		"sam": return _night >= NIGHT
		"noor": return _joint >= CONCURRENT
	return false


func count() -> int:
	return int(done("inez")) + int(done("sam")) + int(done("noor"))


func enabled(key: String) -> bool:
	return _using.has(key)


func active(key: String) -> bool:
	return _active.has(key)


func toggle(key: String) -> void:
	if key not in LEADS:
		return
	var switches := _using if done(key) else _active
	if switches.has(key):
		switches.erase(key)
	else:
		switches[key] = true


func _finish(key: String) -> void:
	_active.erase(key)
	_notices.append({"title":TITLES[key], "key":key,
		"detail":REWARDS[key] + " ready. Fit the upgrade in Engineering commissions."})


func progress(key: String) -> float:
	match key:
		"inez": return (_returned + int(not _stations.is_empty())) / float(PALLETS + 1)
		"sam": return _night / NIGHT
		"noor": return _joint / CONCURRENT
	return 0.0


func label(key: String) -> String:
	match key:
		"inez": return "%d / %d returned" % [_returned, PALLETS]
		"sam": return "%d / %d s" % [floori(_night), int(NIGHT)]
		"noor": return "%d / %d s" % [floori(_joint), int(CONCURRENT)]
	return ""


static func eligible(task: Dictionary) -> bool:
	return task.paid and task.road.ok and task.road.distance >= MIN_ROAD


func serviced(id: int) -> bool:
	return _stations.has(id)


func receive(task: Dictionary, station: int, loads: Dictionary) -> void:
	if not active("inez") or not eligible(task) or station not in [task.a, task.b]:
		return
	if task.journeys <= _receipts.get(task.id, 0):
		return
	_receipts[task.id] = task.journeys
	if station == task.b:
		if loads.get("breaker", 0) > 0 or loads.get("toolkit", 0) > 0:
			# Hardware stays at the outpost. Replacing the vehicle does
			# not invalidate work the player already finished at this stop.
			_stations[station] = true
	elif serviced(task.b):
		for item in MINERALS:
			_returned = mini(PALLETS, _returned + maxi(0, loads.get(item, 0)))
		if done("inez"):
			_finish("inez")


func freight(yard) -> Array:
	var routes := []
	for task: Dictionary in yard.fleet.lines.values():
		if eligible(task):
			routes.append({"id":task.id, "home":task.a, "outpost":task.b,
				"distance":task.road.distance, "serviced":serviced(task.b)})
	return routes


static func garden(yard, pantry) -> Dictionary:
	var lab: int = pantry.lab
	var live: bool = pantry.operational and pantry.supplied and pantry.enrolled >= 3 \
		and pantry.lamps and yard.units.has(lab) and yard.units[lab].powered
	var bank := 0
	var reserve := 0.0
	if yard.units.has(lab):
		var bus: Dictionary = yard.grid.nets.get(yard.units[lab].bus, {})
		for u: Dictionary in bus.get("banks", []):
			if u.kind != "thermal" or not u.powered:
				continue
			if not bank:
				bank = u.id
			reserve += u.energy
	var depot := 0
	var water: int = pantry.stock.water
	var oxygen: int = pantry.stock.oxygen
	var nutrient: bool = pantry.stock.nutrient > 0 or pantry.growing
	for id: int in pantry.stores:
		if not pantry.in_reach(id):
			continue
		var store: Dictionary = yard.units[id]
		# Ignore the ingredients of a live order, just like the pantry.
		if not store.powered or store.has("owner") or (yard.jobs.has(id) and not yard.jobs[id].completed):
			continue
		if not depot:
			depot = id
		water += store.stock.get("water", 0)
		oxygen += store.stock.get("oxygen", 0)
		nutrient = nutrient or store.stock.get("nutrient", 0) > 0
	var ready := live and reserve >= RESERVE and depot > 0 and nutrient and water >= 2 and oxygen >= 2
	return {"ready":ready, "live":live, "lab":lab, "bank":bank, "kwh":reserve, "store":depot,
		"water":water, "oxygen":oxygen, "nutrient":nutrient}


static func optics(yard) -> Dictionary:
	var heads: Array = yard.grid.receivers
	var useful := []
	var blocked := 0
	var extra := 0.0
	for u: Dictionary in heads:
		if u.get("blind", "") != "":
			blocked = u.id
		if not u.powered or u.get("optical_kw", 0.0) <= 0.05:
			continue
		extra += u.get("recovered_kw", 0.0)
		var net: Dictionary = yard.grid.nets.get(u.bus, {})
		# A pair dumping all of its output cannot commission a live link.
		if not net.is_empty() and net.orbital - net.waste > 0.05 and (net.served > 0.05 or net.storage_flow < -0.05):
			useful.append(u)
	var coupled := useful.size() >= 2
	var pool: Array = useful if coupled else heads
	var a: int = pool[0].id if not pool.is_empty() else 0
	var b := 0
	var widest := 0.0
	for i in pool.size():
		for j in range(i + 1, pool.size()):
			var span: Vector3 = pool[i].position - pool[j].position
			var d := Vector2(span.x, span.z).length()
			if d > widest:
				widest = d
				a = pool[i].id
				b = pool[j].id
	return {"ready":coupled and widest >= SEPARATION, "a":a, "b":b, "spacing":widest,
		"blocked":blocked, "count":heads.size(), "working":useful.size(), "extra":extra}


func advance(yard, pantry, dt: float) -> Array:
	if dt > 0.0 and is_finite(dt):
		if active("sam") and garden(yard, pantry).ready:
			_night = minf(NIGHT, _night + dt)
			if done("sam"):
				_finish("sam")
		if active("noor") and optics(yard).ready:
			_joint = minf(CONCURRENT, _joint + dt)
			if done("noor"):
				_finish("noor")
	if _notices.is_empty():
		return []
	var notices := _notices
	_notices = []
	return notices


func lamp_kw(standard: float) -> float:
	return maxf(0.0, standard - LAMP_SAVING) if enabled("sam") else standard


func lift_clock(timer: float, dt: float, span: float, unloading: bool) -> float:
	# Store progress in animation seconds so switching modes never jumps
	# the lift. Accelerate its unladen return or approach only. Split any
	# step that straddles the edge of this interval, even during fast time.
	if not enabled("inez") or dt <= 0.0:
		return timer + dt
	var arc := EMPTY_ARC * span
	var extra := maxf(0.0, dt - maxf(0.0, span - arc - timer)) if unloading else \
		minf(dt, maxf(0.0, arc - timer) * 0.5)
	return minf(span, timer + dt + extra)


func rebalance(active_links: Dictionary, head_kw: float) -> void:
	if not enabled("noor") or active_links.size() < 2:
		return
	# Each limit is the power that particular head would receive if it
	# owned the entire pass. Conserve relay time across unequal ranges.
	var available := 1.0
	var weight := 0.0
	for data: Dictionary in active_links.values():
		if data.limit <= 0.0:
			return
		available -= data.kw / data.limit
		if data.kw < head_kw:
			weight += data.weight
	while available > 0.000001 and weight > 0.0:
		var before := available
		var shares := weight
		for data: Dictionary in active_links.values():
			if data.kw >= head_kw:
				continue
			var addition := minf(head_kw - data.kw, data.limit * before * data.weight / shares)
			data.kw += addition
			data.extra = data.get("extra", 0.0) + addition
			available -= addition / data.limit
			if data.kw >= head_kw:
				weight -= data.weight
		if before - available < 0.000001:
			break


func snapshot() -> Dictionary:
	return {"active":_active.duplicate(), "using":_using.duplicate(), "stations":_stations.duplicate(),
		"receipts":_receipts.duplicate(), "returned":_returned, "garden":_night, "optics":_joint}


func restore(data: Dictionary) -> void:
	_notices.clear()
	_active = data.get("active", {}).duplicate()
	_using = data.get("using", {}).duplicate()
	_stations = data.get("stations", {}).duplicate()
	_receipts = data.get("receipts", {}).duplicate()
	_returned = data.get("returned", 0)
	_night = data.get("garden", 0.0)
	_joint = data.get("optics", 0.0)


static func valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	for name in ["active", "using", "stations", "receipts"]:
		if not data.get(name) is Dictionary:
			return false
	for field in ["garden", "optics"]:
		var value = data.get(field)
		if not value is float or not is_finite(value) or value < 0.0 or value > (NIGHT if field == "garden" else CONCURRENT):
			return false
	if not data.get("returned") is int or data.returned < 0 or data.returned > PALLETS:
		return false
	if data.returned and data.stations.is_empty():
		return false
	for id in data.stations:
		if not id is int or id < 1 or not data.stations[id] is bool or not data.stations[id]:
			return false
	for id in data.receipts:
		if not id is int or id < 1 or not data.receipts[id] is int or data.receipts[id] < 1:
			return false
	var earned := {"inez":data.returned == PALLETS, "sam":data.garden == NIGHT, "noor":data.optics == CONCURRENT}
	for group in ["active", "using"]:
		for key in data[group]:
			if not key is String or key not in LEADS or not data[group][key] is bool:
				return false
			if not data[group][key] or earned[key] != (group == "using"):
				return false
	return true
