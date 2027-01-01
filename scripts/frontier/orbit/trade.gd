extends RefCounted
## Each occupied bench owns exactly one paid batch. The loading arm and
## flight reservations use the same space budget, never the same stock.
const M := preload("res://scripts/frontier/orbit/manifest.gd")
const PRODUCTS := {
	"apex_glass":["Apex optical glass",1.15,"refractory"],
	"hollow_fibre":["Hollow-core fibre",.40,"electronics"],
	"drift_meter":["Free-drift gauge",1.50,"electronics"],
	"vacuum_spindle":["Vacuum spindle",4.80,"cast"],
}
# Paid ingredients, outputs and times are part of the save contract.
# Give a changed process a new ID so a loaded bench keeps its original yield.
const LINES := {
	"float":{
		"kind":"lab","title":"Float an optical blank","seconds":56.,
		"stock":{"glass":1,"salts":1},"bulk":{"argon":1},
		"goods":{"apex_glass":3,"mineral_fines":1},"fluid":{},
		"note":"The furnace suspends a clear bead between two gas jets. "
			+"Ship the blanks down for kiln sights or draw the glass into fibre."
	},
	"draw":{
		"kind":"lab","title":"Draw hollow-core fibre","seconds":42.,
		"stock":{"apex_glass":1,"resin":1},"bulk":{"helium":1},
		"goods":{"hollow_fibre":3,"mineral_fines":1},"fluid":{},
		"note":"A capillary stays open as the take-up reel draws the jacket. "
			+"Use the spools in gauges, spindles or lunar process monitors."
	},
	"drift":{
		"kind":"lab","title":"Balance a free-drift gauge","seconds":75.,
		"stock":{"hollow_fibre":1,"sensor":1,"board":1,"oscillator":1,"housing":1},
		"bulk":{},"goods":{"drift_meter":1,"mineral_fines":1},"fluid":{},
		"note":"Two test masses coast inside a shielded case. Their relative motion "
			+"calibrates a vibration pickup for surface miners and gallery borers."
	},
	"spindle":{
		"kind":"workshop","title":"True a vacuum spindle","seconds":82.,
		"stock":{"steel":1,"bearing":2,"vacuum_foil":1,"encoder_disc":1,"hollow_fibre":1},
		"bulk":{},"goods":{"vacuum_spindle":1,"mineral_fines":2},"fluid":{},
		"note":"The jig runs up to speed outside the hull. Trim the rotating sleeve "
			+"for a press or precision cell, or use it to build a batch of servos."
	},
	"split":{
		"kind":"workshop","title":"Cut matched guidance lenses","seconds":38.,
		"stock":{"apex_glass":1,"vacuum_foil":1},"bulk":{},
		"goods":{"lenses":3},"fluid":{},
		"note":"Slice three matched optics from one blank. The coating drum "
			+"works in hard vacuum, saving sterile water for the crew."
	},
	"gang":{
		"kind":"workshop","title":"Match three servos","seconds":68.,
		"stock":{"vacuum_spindle":1,"motor":1,"controller":1},"bulk":{},
		"goods":{"servo":3,"mineral_fines":1},"fluid":{},
		"note":"The trim jig partitions a common rotor into three drives. "
			+"Deliver the set to the yard or return it to the Moon."
	},
	"cycle":{
		"kind":"workshop","title":"Repack life-support kits","seconds":44.,
		"stock":{"spent_kit":2,"seal":2},"bulk":{"water":1},
		"goods":{"life_kit":2},"fluid":{"distillate":1},
		"note":"The service cage reconditions two used packs at once. "
			+"Recovered condensate goes back into the station tanks."
	},
	"green":{
		"kind":"farm","title":"Harvest the leaf racks","seconds":96.,
		"stock":{"biomat":1,"gel":1,"salts":1},"bulk":{"water":1},
		"goods":{"produce":16},"fluid":{"distillate":1},
		"note":"Sealed root cassettes catch stray droplets. A full cut yields "
			+"sixteen portions of fresh produce and one tank unit of condensate."
	},
	"pantry":{
		"kind":"farm","title":"Pack the watch meals","seconds":24.,
		"stock":{"produce":8,"salts":1},"bulk":{},
		"goods":{"meal":8},"fluid":{},
		"note":"Eight sealed trays fit a watch locker. Supply the ring or send "
			+"the prepared meals to a lunar settlement."
	},
	"relay":{
		"kind":"dock","title":"Market   /   Relay optics","seconds":120.,
		"stock":{"apex_glass":2},"bulk":{},
		"goods":{"sensor":2,"board":1},"fluid":{},
		"note":"The relay tender needs two clean blanks for its star tracker. "
			+"It offers range sensors and a spare logic board at the cargo collar."
	},
	"field":{
		"kind":"dock","title":"Market   /   Field stores","seconds":144.,
		"stock":{"vacuum_spindle":1},"bulk":{},
		"goods":{"life_kit":1,"oxygen_pack":1,"cell":1},"fluid":{},
		"note":"A survey tender trades sealed EVA supplies for a balanced spindle. "
			+"The tender collects the spindle at your cargo collar."
	},
	"flywheel":{
		"kind":"dock","title":"Market   /   Flywheel service","seconds":156.,
		"stock":{"drift_meter":2},"bulk":{},
		"goods":{"motor":1,"capacitor":1},"fluid":{},
		"note":"The courier crew needs a pair of calibrated gauges. Their return "
			+"parcel contains a hub motor and a ceramic capacitor."
	},
}
const STAGES := ["waiting","working","ready"]
var o
var jobs := {}
var completed := {}


static func populate(c) -> void:
	# Payload only. None is a prerequisite for a lunar process or technology.
	for k: String in PRODUCTS:
		var p: Array = PRODUCTS[k]
		c.item(k,p[0],p[1],p[2])


func snapshot() -> Dictionary:
	return {"version":1,"jobs":jobs.duplicate(true),"completed":completed.duplicate()}


static func _valid_job(j: Variant, module: Variant) -> bool:
	if not j is Dictionary or not module is Dictionary or j.size() != 4:return false
	if not j.get("key") is String or not LINES.has(j.key) or not j.get("repeat") is bool:
		return false
	var r: Dictionary = LINES[j.key]
	if module.get("kind") != r.kind or not j.get("stage") is String or j.stage not in STAGES:
		return false
	if not j.get("remaining") is float or not is_finite(j.remaining):return false
	if j.stage == "working":return j.remaining > 0. and j.remaining <= r.seconds
	return j.remaining == 0. and (j.stage != "waiting" or j.repeat)


static func valid(s: Variant, modules: Dictionary) -> bool:
	if not s is Dictionary:return false
	if s.is_empty():return true # Legacy station
	if (not s.get("version") is int or s.version != 1
			or not s.get("completed") is Dictionary or not s.get("jobs") is Dictionary):
		return false
	for id in s.jobs:
		if not id is int or not _valid_job(s.jobs[id],modules.get(id)):return false
	for k in s.completed:
		if (not k is String or not LINES.has(k) or not s.completed[k] is int
				or s.completed[k] < 1 or s.completed[k] > 2147483647):
			return false
	return true


func restore(s: Dictionary) -> bool:
	if not valid(s,o.station.modules):return false
	jobs = s.get("jobs",{}).duplicate(true)
	completed = s.get("completed",{}).duplicate()
	return true


func release_reason(id: int) -> String:
	if not jobs.has(id):return ""
	if jobs[id].stage == "ready":return "Clear storage for the finished batch first."
	return "Stop the order and return its ingredients before removing this module."


func _powered(id: int) -> bool:
	return o.online() and o.w.era() >= 6 and o.station.modules.has(id) and o.station.online(id)


static func _missing(source: Dictionary, cost: Dictionary) -> Dictionary:
	var short := {}
	for k: String in cost:
		var n: int = cost[k] - source.get(k,0)
		if n > 0:short[k] = n
	return short


func shortage(key: String) -> Dictionary:
	var line: Dictionary = LINES[key]
	var short := _missing(o.free_dry() if o.has_method("free_dry") else o.dry(),line.stock)
	M.add(short,_missing(o.bulk,line.bulk))
	return short


func _room(stock: Dictionary, fluid: Dictionary) -> String:
	var due: Dictionary = o.routes.inbound()
	if stock:
		var rack: Dictionary = o.dry().duplicate()
		M.add(rack,due.stock)
		M.add(rack,stock)
		var fits: bool = o.rack_fits(rack) if o.has_method("rack_fits") else M.Holds.fits(o.w.net.items,rack,o.cells(),o.limit())
		if not fits:
			return "Clear a cargo slot and check the mass limit. Inbound freight has priority."
	if fluid and M.sum(o.bulk) + M.sum(due.bulk) + M.sum(fluid) > o.bulk_capacity():
		return "Free space in the station tanks. Inbound liquids have priority."
	return ""


func _fund(job: Dictionary) -> bool:
	var r: Dictionary = LINES[job.key]
	if shortage(job.key):return false
	M.take(o.dry(),r.stock)
	M.take(o.bulk,r.bulk)
	job.stage = "working"
	job.remaining = r.seconds
	return true


func start(id: int, key: String, repeat := false) -> String:
	if jobs.has(id):return "This module already has an order."
	if not LINES.has(key) or o.station.modules.get(id,{}).get("kind") != LINES[key].kind:
		return "Select the matching module."
	if o.w.era() < 6:return "Reach orbital industry first."
	if not _powered(id):return "Restore power, cooling and station services first."
	var job := {"key":key,"repeat":repeat,"stage":"waiting","remaining":0.}
	if not _fund(job):return "Deliver to Cairn   /   " + o.w.goods(shortage(key))
	jobs[id] = job
	return ""


func set_repeat(id: int, enabled: bool) -> String:
	if not jobs.has(id):return "This module has no order."
	if not enabled and jobs[id].stage == "waiting":jobs.erase(id)
	else:jobs[id].repeat = enabled
	return ""


func cancel(id: int) -> String:
	if not jobs.has(id):return "This module has no order."
	var job: Dictionary = jobs[id]
	if job.stage == "ready":return "Batch complete. Clear receiving space to collect it."
	if job.stage == "working":
		var r: Dictionary = LINES[job.key]
		var reason := _room(r.stock,r.bulk)
		if reason:return reason
		M.add(o.dry(),r.stock)
		M.add(o.bulk,r.bulk)
	jobs.erase(id)
	return ""


func status(id: int) -> String:
	if not jobs.has(id):return "Available" if _powered(id) else "Station services offline"
	if not _powered(id):return "Paused   /   Check station services"
	var j: Dictionary = jobs[id]
	var r: Dictionary = LINES[j.key]
	if j.stage == "ready":
		var reason := _room(r.goods,r.fluid)
		return reason if reason else "Unloading"
	if j.stage == "waiting":
		var short := shortage(j.key)
		return "Awaiting   /   " + o.w.goods(short) if short else "Loading"
	return "%.0f s left   /   %.0f%%"%[ceilf(j.remaining),100. * (1. - j.remaining / r.seconds)]


func _collect(id: int, j: Dictionary) -> bool:
	var r: Dictionary = LINES[j.key]
	if _room(r.goods,r.fluid):return false
	M.add(o.dry(),r.goods)
	M.add(o.bulk,r.fluid)
	completed[j.key] = mini(2147483647,completed.get(j.key,0) + 1)
	if j.repeat:j.stage = "waiting"
	else:jobs.erase(id)
	return true


func _transfer(ids: Array) -> void:
	# Deliver finished parcels before taking materials for another cycle.
	# An intake can open a slot for a blocked outlet at this same instant.
	var changed := true
	while changed:
		changed = false
		for id: int in ids:
			if jobs.has(id) and jobs[id].stage == "ready" and _collect(id,jobs[id]):
				changed = true
		for id: int in ids:
			if jobs.has(id) and jobs[id].stage == "waiting" and _fund(jobs[id]):
				changed = true


func step(dt: float) -> void:
	if jobs.is_empty() or not is_finite(dt) or dt <= 0.:return
	var ids := []
	for id: int in jobs:
		if _powered(id):ids.append(id)
	if ids.is_empty():return
	ids.sort()
	# Go to the next actual completion. An order funded halfway through an
	# accelerated wait only gets the time after its inputs were delivered.
	_transfer(ids)
	while dt > 0.:
		var slice := dt
		var active := []
		for id: int in ids:
			if jobs.has(id) and jobs[id].stage == "working":
				slice = minf(slice,jobs[id].remaining)
				active.append(id)
		if active.is_empty():return
		var finished := false
		for id: int in active:
			var j: Dictionary = jobs[id]
			j.remaining = maxf(0.,j.remaining - slice)
			if j.remaining <= .0000001:
				j.stage = "ready"
				j.remaining = 0.
				finished = true
		dt -= slice
		if finished:_transfer(ids)
