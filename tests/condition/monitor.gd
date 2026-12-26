extends SceneTree
## Exercise the service clock without rendering, project imports or a fleet.
const Condition := preload("res://scripts/sim/condition.gd")
var cases := Condition.new()
var units := {}
var nets := {}
var checks := 0
var errors := 0


func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 8:
			push_error(label)


func install(kind: String, id := 8) -> Dictionary:
	var u := {"id":id, "kind":kind, "enabled":true, "deploy":0.0, "powered":true,
		"fault":false, "running":true, "in_process":true, "batch":{"ice":1}, "phase":0.6,
		"stock":{"ore":2}, "draw":5.8, "bus":2, "owner":11, "working":true}
	units[id] = u
	return u


func reset(kind: String) -> Dictionary:
	units.clear()
	nets = {2:{"request":6.1, "absent":0.0, "generation":6.3, "shed":[], "leads":2,
		"arrays":[{"id":2, "enabled":true, "fault":false, "deploy":0.0}]}}
	cases.restore({})
	return install(kind)


func advance(seconds: float, phase := 3) -> Array:
	var result := []
	for i in roundi(seconds * 4):
		result.append_array(cases.advance(units, phase, 0.25, nets))
	verify(Condition.valid(cases.snapshot(), units), "Invalid monitor state after " + str(seconds))
	return result


func checkpoint(u: Dictionary) -> void:
	var saved: Dictionary = bytes_to_var(var_to_bytes(cases.snapshot()))
	var note := cases.read(u)
	cases.restore(saved)
	verify(note == cases.read(u), "Service report changed across restore")
	verify(cases.snapshot() == saved, "Restore changed saved progress")
	var copy := cases.snapshot()
	copy.records.clear()
	verify(cases.snapshot() == saved, "Snapshot shares mutable dictionaries")


func mechanical() -> void:
	var u := reset("digger")
	verify(advance(1200, 1).is_empty() and cases.read(u).is_empty(), "Premature wear")
	u.running = false
	verify(advance(500).is_empty(), "Idle miner triggered incident")
	u.running = true
	u.powered = false
	verify(advance(500).is_empty(), "Unpowered miner triggered incident")
	u.powered = true
	verify(advance(89.75, 2).is_empty(), "Premature cutter warning")
	checkpoint(u)
	var warning := advance(0.25, 2)
	verify(warning.size() == 1 and warning[0].voice == "inez_screen", "One cutter notice")
	verify(cases.read(u).seconds == 90 and not u.fault, "Missing warning lead")
	checkpoint(u)
	verify(not cases.service({}).ok, "Accepted stale selection")
	u.running = false
	advance(20)
	verify(cases.read(u).seconds == 90 and not u.fault, "Idle interval consumed wear budget")
	u.running = true
	advance(89.75)
	verify(not u.fault, "Early stop")
	var trip := advance(0.25)
	verify(u.fault and trip.size() == 1 and trip[0].status == "hold" and trip[0].changed, "Failed to trip")
	checkpoint(u)
	verify(cases.service(u, true).ok and u.fault and cases.read(u).seconds == 15, "Remote self-test")
	advance(5.5)
	verify(not cases.service(u, true).ok and cases.read(u).seconds == 10, "Repeated test reset clock")
	checkpoint(u)
	var repaired := advance(9.5)
	verify(repaired.size() == 1 and repaired[0].changed and not u.fault, "Recovery timer")
	verify(u.batch == {"ice":1} and u.stock == {"ore":2} and u.phase == 0.6, "Inventory or progress lost")
	verify(u.working and u.owner == 11 and u.in_process, "Workshop ownership lost")
	verify(cases.read(u).status == "cleared", "Missing permanent remedy")
	install("digger", 35)
	verify(advance(10000).is_empty(), "Repeated colony-wide incident")


func environmental() -> void:
	var u := reset("purifier")
	advance(400, 2)
	u.batch = {"water":1, "filter":1}
	verify(advance(400).is_empty(), "An ice-free batch accumulated frost")
	u.batch = {"ice":1}
	advance(74.75)
	u.in_process = false
	u.batch.clear()
	var warning := advance(0.25)
	verify(warning.size() == 1 and warning[0].voice == "sam_frost", "Missed final interval of ice batch")
	u.running = false
	verify(advance(75).size() == 1 and not u.fault, "Idle inlet did not clear")
	u = reset("purifier")
	advance(75)
	verify(cases.service(u, false).ok and not u.fault and not cases.target, "Preventive panel action")
	u = reset("purifier")
	advance(150)
	checkpoint(u)
	verify(u.fault, "No hold at trip threshold")
	var saved := cases.snapshot()
	for key in ["remaining", "idle", "cooldown"]:
		var broken := saved.duplicate(true)
		broken[key] = INF
		verify(not Condition.valid(broken, units), "Invalid time accepted")
	var bad := saved.duplicate(true)
	bad.records[u.id].time = NAN
	verify(not Condition.valid(bad, units), "Nonfinite elapsed time accepted")
	var stale := saved.duplicate(true)
	stale.target = 22
	verify(not Condition.valid(stale, units), "Stale target accepted")
	verify(not Condition.valid([], units) and Condition.valid({}, units), "Legacy migration")
	u.enabled = false
	advance(64)
	verify(not cases.service(u, true).ok, "Automatic recovery extended")
	advance(11)
	verify(not u.fault and not u.enabled, "Automatic recovery changed switch")
	u = reset("purifier")
	advance(90)
	var other := install("digger", 9)
	units.erase(u.id)
	cases.reconcile(units)
	verify(cases.target == 0 and not other.fault, "Dismantle retained lock")
	verify(advance(240).is_empty() and cases.read(other).is_empty(), "Quiet period ignored")
	verify(advance(90).size() == 1 and cases.target == other.id, "Next case skipped")


func blackout(u: Dictionary) -> void:
	u.running = false
	u.powered = false
	nets[2].generation = 0.0
	nets[2].absent = 5.8
	nets[2].shed = [u.id]


func supply() -> void:
	for cause in ["off", "switch", "wire", "standby", "no_batch", "served", "low_draw", "missing", "external"]:
		var u := reset("smelter")
		advance(10)
		blackout(u)
		match cause:
			"off": u.enabled = false
			"switch": nets[2].arrays[0].enabled = false
			"wire": nets[2].leads -= 1
			"standby": u.working = false
			"no_batch": u.in_process = false
			"served": nets[2].shed.clear()
			"low_draw": nets[2].generation = 6.1
			"missing": nets.clear()
			"external": u.fault = true
		verify(advance(25).is_empty() and not cases.target, "False voltage trip " + cause)
		verify(u.fault == (cause == "external"), "Unrelated service flag changed")
	var u := reset("smelter")
	blackout(u)
	verify(advance(50).is_empty(), "Cold start counted as outage")
	u = reset("smelter")
	advance(5)
	blackout(u)
	verify(advance(1.75).is_empty(), "Premature voltage alert")
	checkpoint(u)
	var warning := advance(0.25)
	verify(warning.size() == 1 and warning[0].voice == "inez_voltage", "Missing voltage voice key")
	verify(cases.read(u).seconds == 6, "Voltage grace period")
	u.powered = true
	u.running = true
	verify(advance(0.25).size() == 1 and not u.fault and not cases.target, "Supply recovery failed")
	u = reset("smelter")
	advance(3)
	blackout(u)
	advance(8)
	verify(u.fault and cases.read(u).status == "hold", "Sustained loss did not stop contactor")
	verify(cases.service(u, false).changed and not u.fault, "Unpowered panel repair")
	verify(advance(1200).is_empty(), "Spurious repeated outage")
	u = reset("digger")
	advance(90)
	verify(cases.service(u, true).changed and u.fault, "Preventive test did not pause")
	verify(cases.service(u).changed and not u.fault, "Local reset could not finish a running test")


func _initialize() -> void:
	mechanical()
	environmental()
	supply()
	if not errors:
		print("Condition checks passed ", checks)
	quit(int(errors > 0))
