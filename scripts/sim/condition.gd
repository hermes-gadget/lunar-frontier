extends RefCounted
## A finite set of operating incidents. Each remedy corrects a recurring
## cause across the colony. This monitor never transfers or consumes stock.
const AUTO := 75.0
const REMOTE := 15.0
const QUIET := 240.0
const CASES := {
	"digger":{"case":"screen", "code":"M01", "phase":2, "warn":90.0, "stop":180.0,
		"label":"Cutter screen", "action":"Reverse cutter", "voice":"inez_screen",
		"warning":"Reverse the cutter within %d s of mining to clear the dust.",
		"hold":"Screen clogged. Reverse the cutter here or start a remote cycle.",
		"clear":"Screen clear. Cutters now reverse between loads."},
	"purifier":{"case":"frost", "code":"P05", "phase":3, "warn":75.0, "stop":150.0,
		"label":"Intake frost", "action":"Purge inlet", "voice":"sam_frost",
		"warning":"Ice is coating the inlet. Purge it within %d s of ice processing.",
		"hold":"Inlet iced over. Purge it here or start a remote cycle.",
		"clear":"Inlet clear. Purifiers now vent between ice batches."},
	"smelter":{"case":"voltage", "code":"F01", "phase":3, "warn":2.0, "stop":8.0,
		"label":"Furnace voltage", "action":"Reset contactor", "voice":"inez_voltage",
		"warning":"The grid shed the furnace. Free capacity or add reserve power within %d s.",
		"hold":"Low voltage tripped the contactor. Reset it here or start a remote cycle.",
		"clear":"Contactor reset. Furnace restart protection updated. Check grid capacity."}
}

var target := 0
var _status := ""
var _remaining := 0.0
var _idle := 0.0
var _cooldown := 0.0
var _records := {}
var _cleared := {}


func _retire(kind: String) -> void:
	_cleared[kind] = target
	for id: int in _records.keys():
		# A voltage warning needs fresh, continuous supply evidence after
		# this call. An earlier partial outage must not outlive the pause.
		if _records[id].kind in [kind, "smelter"]:
			_records.erase(id)
	target = 0
	_status = ""
	_remaining = 0.0
	_idle = 0.0
	_cooldown = QUIET


func reconcile(units: Dictionary) -> void:
	# A warning follows one specific tool, even in a commissioned row.
	# Reclaiming it must leave the next tool and its current batch alone.
	if target and not units.has(target):
		_retire(_records[target].kind)
	for id: int in _records.keys():
		if not units.has(id):
			_records.erase(id)


static func _supply(u: Dictionary, net: Dictionary) -> int:
	# An isolated machine, an open breaker or a deliberate source switch
	# cannot masquerade as loss of generation on a previously live feed.
	var sources := PackedInt32Array()
	for family: String in ["arrays", "banks", "cells", "landers", "receivers"]:
		for site: Dictionary in net.get(family, []):
			if site.enabled and not site.fault and site.deploy <= 0.0:
				sources.append(site.id)
	if sources.is_empty():
		return 0
	return 1 + hash([u.bus, net.get("leads", 0), sources])


func _loss(u: Dictionary, record: Dictionary, nets: Dictionary) -> bool:
	var net: Dictionary = nets.get(u.get("bus", 0), {})
	if not u.in_process or not u.get("working", true) or net.is_empty():
		record.supply = 0
		return false
	var signature := _supply(u, net)
	if u.powered:
		record.supply = signature if u.running else 0
		return false
	var shortfall := float(net.get("request", 0.0)) - float(net.get("generation", 0.0))
	if signature and record.supply == signature and shortfall > 0.01 and u.draw > 0.0 \
			and u.id in net.get("shed", []) and net.get("absent", 0.0) > 0.01:
		return true
	record.supply = 0
	return false


func _active(u: Dictionary, row: Dictionary, nets: Dictionary) -> bool:
	if not u.enabled or u.fault or u.deploy > 0.0:
		row.supply = 0
		return false
	if u.kind == "smelter":
		return _loss(u, row, nets)
	if not u.powered or not u.running:
		return false
	if u.kind == "purifier":
		# Completion consumes the last quarter-second before clearing the
		# batch. Count that final interval only when the actual feed was ice.
		if u.in_process:
			row.ice = u.batch.has("ice")
		var ice: bool = row.ice
		if not u.in_process:
			row.ice = false
		return ice
	return true


func advance(units: Dictionary, phase: int, dt: float, nets: Dictionary = {}) -> Array:
	if dt <= 0.0 or not is_finite(dt) or _cleared.size() == CASES.size():
		return []
	if target:
		if not units.has(target):
			reconcile(units)
			return []
		var u: Dictionary = units[target]
		if _status in ["test", "hold"]:
			_remaining = maxf(0.0, _remaining - dt)
			if _remaining == 0.0:
				return [_finish(u)]
			return []
		var row: Dictionary = _records[target]
		if not _active(u, row, nets):
			if u.kind == "smelter":
				return [_finish(u, "Supply restored. Charge retained." if u.powered else
					"Charge secured. Check the supply before restarting.")]
			_idle += dt
			if _idle >= AUTO:
				return [_finish(u)]
			return []
		_idle = 0.0
		var limit: float = CASES[u.kind].stop
		row.time = minf(limit, row.time + dt)
		if row.time >= limit:
			_hold(u, "hold", AUTO)
			return [_notice(u, true)]
		return []
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - dt)
		return []
	if phase < 2:
		return []
	for u: Dictionary in units.values():
		if not CASES.has(u.kind) or _cleared.has(u.kind):
			continue
		var rule: Dictionary = CASES[u.kind]
		if phase < rule.phase:
			continue
		if not _records.has(u.id):
			_records[u.id] = {"kind":u.kind, "time":0.0, "supply":0, "ice":false}
		var row: Dictionary = _records[u.id]
		if not _active(u, row, nets):
			if u.kind == "smelter":
				row.time = 0.0
			continue
		row.time = minf(rule.warn, row.time + dt)
		if row.time >= rule.warn:
			target = u.id
			_status = "warning"
			return [_notice(u, false)]
	return []


func read(u: Dictionary) -> Dictionary:
	var id: int = u.id
	var cleared: bool = _cleared.get(u.kind, 0) == id
	if not cleared and (not _records.has(id) or (target != id and (target or _cooldown > 0.0))):
		return {}
	var spec: Dictionary = CASES[u.kind]
	var state := "cleared" if cleared else (_status if id == target else "watch")
	var elapsed: float = 0.0 if cleared else _records[id].time
	var progress: float = elapsed / spec.stop
	var seconds := 0
	var detail := ""
	match state:
		"watch":
			seconds = ceili(spec.warn - elapsed)
			detail = "Contactor protected. A sustained power loss triggers a check." if u.kind == "smelter" else \
				"%d s of operation to the next inspection." % seconds
		"warning":
			seconds = ceili(spec.stop - elapsed)
			detail = spec.warning % seconds
			if _idle > 0.0:
				detail += " Idle service in %d s." % ceili(AUTO - _idle)
		"hold", "test":
			seconds = ceili(_remaining)
			var remote := state == "test"
			progress = 1.0 - _remaining / (REMOTE if remote else AUTO)
			detail = "Remote check in progress. %d s left." % seconds if remote else \
				"%s Automatic retry in %d s." % [spec.hold, seconds]
		"cleared":
			detail = spec.clear
	return {"id":id, "kind":u.kind, "case":spec.case, "status":state, "seconds":seconds,
		"title":"%s %02d  %s" % [spec.code, id, spec.label], "detail":detail, "action":spec.action,
		"progress":progress, "can_service":id == target and not cleared}


func _notice(u: Dictionary, changed: bool) -> Dictionary:
	var notice := read(u)
	notice.ok = true
	notice.changed = changed
	notice.voice = CASES[u.kind].voice if notice.status == "warning" else ""
	return notice


func _hold(u: Dictionary, state: String, duration: float) -> void:
	_status = state
	_remaining = duration
	_idle = 0.0
	u.fault = true


func _finish(u: Dictionary, note := "") -> Dictionary:
	var held := _status in ["hold", "test"]
	if held:
		u.fault = false
	_retire(u.kind)
	var notice := _notice(u, held)
	if note != "":
		notice.detail = note
	return notice


func service(u: Dictionary, remote := false) -> Dictionary:
	var refused := {"ok":false, "id":u.get("id", 0), "kind":u.get("kind", ""),
		"case":"", "status":"", "title":"Service", "detail":"No service due.", "voice":"", "changed":false}
	if not target or u.get("id", 0) != target or u.get("kind", "") != _records[target].kind:
		return refused
	if remote:
		if _status == "test" or (_status == "hold" and _remaining <= REMOTE):
			refused.detail = "Check already in progress. %d s remaining." % ceili(_remaining)
			return refused
		var changed := _status == "warning"
		_hold(u, "test", REMOTE)
		return _notice(u, changed)
	return _finish(u)


func snapshot() -> Dictionary:
	return {"target":target, "status":_status, "remaining":_remaining, "idle":_idle,
		"cooldown":_cooldown, "records":_records.duplicate(true), "cleared":_cleared.duplicate()}


func restore(data: Dictionary) -> void:
	target = data.get("target", 0)
	_status = data.get("status", "")
	_remaining = data.get("remaining", 0.0)
	_idle = data.get("idle", 0.0)
	_cooldown = data.get("cooldown", 0.0)
	_records = data.get("records", {}).duplicate(true)
	_cleared = data.get("cleared", {}).duplicate()


static func _timer(value: Variant, limit: float) -> bool:
	return value is float and is_finite(value) and value >= 0.0 and value <= limit


static func valid(data: Variant, units: Dictionary) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("records") is Dictionary or not data.get("cleared") is Dictionary:
		return false
	if not data.get("target") is int or data.target < 0 or data.get("status") not in ["", "warning", "hold", "test"]:
		return false
	if not _timer(data.get("idle"), AUTO) or not _timer(data.get("cooldown"), QUIET):
		return false
	if not _timer(data.get("remaining"), REMOTE if data.status == "test" else AUTO):
		return false
	for kind in data.cleared:
		if not CASES.has(kind) or not data.cleared[kind] is int or data.cleared[kind] <= 0:
			return false
	for id in data.records:
		var row = data.records[id]
		if not id is int or not units.get(id) is Dictionary or not row is Dictionary:
			return false
		if not CASES.has(row.get("kind")) or row.kind != units[id].get("kind") or data.cleared.has(row.kind):
			return false
		if not _timer(row.get("time"), CASES[row.kind].stop) or not row.get("supply") is int or not row.get("ice") is bool:
			return false
		if id != data.target and row.time >= CASES[row.kind].warn:
			return false
	if not data.target:
		return data.status == "" and data.remaining == 0.0 and data.idle == 0.0
	if not data.records.has(data.target) or data.status == "" or data.cooldown > 0.0:
		return false
	var selected: Dictionary = data.records[data.target]
	var rule: Dictionary = CASES[selected.kind]
	var held: bool = data.status in ["hold", "test"]
	if units[data.target].get("fault") != held or selected.time < rule.warn:
		return false
	if held:
		return data.remaining > 0.0 and data.idle == 0.0 and (data.status == "test" or selected.time == rule.stop)
	return data.remaining == 0.0 and selected.time < rule.stop and data.idle < AUTO
