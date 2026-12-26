extends SceneTree
## End-to-end check of real production rows and dispatched energy. A paid
## yard receives enough frames for the fixture, and a finite bank charge.
const Condition := preload("res://scripts/sim/condition.gd")
const Field := preload("res://scripts/world/region.gd")
const Yard := preload("res://scripts/sim/yard.gd")
const Work := preload("res://scripts/sim/work_orders.gd")
var terrain := Field.new()
var yard: Yard
var cases: Condition
var notices := []
var reports := []
var checks := 0
var errors := 0
var tool := 0
var hub := 0
var link := 0
var batteries: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func verify(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 8:
			push_error(label)
	return ok


func _tick() -> void:
	yard.tick(0.25)


func _until(status: String, seconds: int) -> bool:
	for tick in 4 * seconds:
		_tick()
		if cases.read(yard.units[tool]).get("status", "") == status:
			return true
	return false


func _service(remote: bool) -> void:
	var before := notices.size()
	var note := yard.service_station(tool, remote)
	verify(note.ok, "Service refused")
	verify(notices.size() == before + 1 and notices.back() == note.status, "No inspection notice")
	verify([note.title, note.detail] in reports, "No station report")
	verify(not yard.service_station(tool, remote).ok and notices.size() == before + 1, "Duplicate station operation")


func _reload() -> void:
	var state: Dictionary = bytes_to_var(var_to_bytes(yard.snapshot()))
	var monitor := cases.snapshot()
	verify(Work.valid(state), "Workshop archive rejected")
	verify(state.condition == monitor, "Yard omitted active condition data")
	verify(Condition.valid(monitor, state.units), "Monitor archive rejected")
	yard.restore(state)
	verify(cases.snapshot() == monitor, "Load changed an active ticket")
	verify(Work.valid(yard.snapshot()), "Reloaded workshop invalid")


func _row(kind: String, supply: Dictionary, order: Dictionary) -> bool:
	terrain.restore_terrain()
	yard = Yard.new()
	yard.setup(terrain, null)
	yard.frames = 30
	yard.phase = 3
	cases = yard.condition
	notices.clear()
	reports.clear()
	yard.inspection.connect(func(note: Dictionary) -> void: notices.append(note.status))
	yard.event.connect(func(title: String, detail: String) -> void: reports.append([title,detail]))
	var at := terrain.site("Departure Terrace")
	hub = yard.construct("depot", at - Vector3.RIGHT * 9.0, 0.0)
	tool = yard.construct(kind, at, 0.0)
	if not verify(hub > 0 and tool > 0, "Installation " + yard.last_error):
		return false
	batteries.clear()
	for dz: float in [-8.0, 8.0]:
		var bank := yard.construct("battery", at + Vector3(-8, 0, dz), 0.0)
		if not verify(bank > 0, "Battery " + yard.last_error):
			return false
		batteries.append(bank)
		yard.units[bank].energy = 0.80
		verify(yard.wire(hub, bank) > 0, "Battery service")
	link = yard.wire(hub, tool)
	verify(link > 0, "Machine feed")
	verify(yard.rail(hub, tool) > 0, "Workshop shuttle " + yard.last_error)
	yard.tick(8.0)
	yard.units[hub].stock = supply.duplicate()
	if not verify(Work.start(yard, hub, order, "Service trial"), "Work order " + yard.last_error):
		return false
	# A pre-monitor save can already contain an active row and material
	# between stations. Loading that save must quietly start a clean clock.
	for tick in 120:
		_tick()
		if yard.units[tool].in_process:
			break
	var legacy := yard.snapshot()
	legacy.erase("condition")
	verify(legacy.units[tool].in_process and Work.valid(legacy), "Invalid legacy fixture")
	yard.restore(legacy)
	verify(cases.snapshot() == Condition.new().snapshot(), "Condition survived legacy restore")
	verify(yard.units[tool].batch == legacy.units[tool].batch and not yard.units[tool].fault, "Legacy batch changed")
	verify(not yard.service_station(999999, false).ok and notices.is_empty(), "Service on missing station")
	return true


func _finish(product: String, count: int) -> void:
	for tick in 1800:
		_tick()
		if yard.jobs[hub].completed:
			break
	verify(yard.jobs[hub].completed, "Order did not complete after service")
	verify(yard.units[hub].stock.get(product, -1) == count, "Wrong completed quantity")
	verify(yard.printed.get(product, -1) == count, "Repeated or skipped completed batch")
	verify(yard.units[tool].stock.is_empty() and yard.units[tool].batch.is_empty(), "Stranded material")
	verify(yard.units[tool].owner == hub, "Ownership changed")
	verify(not yard.units[tool].fault, "Uncleared interlock")
	verify(Condition.valid(cases.snapshot(), yard.units), "Invalid completed condition state")


func _ice() -> void:
	if not _row("purifier", {"ice":8}, {"water":16}):
		return
	if not verify(_until("warning", 170), "Commissioned P05 never warned"):
		return
	_reload()
	if not verify(_until("hold", 160), "P05 never reached protective limit"):
		return
	var frozen: Dictionary = yard.units[tool].batch.duplicate()
	var phase: float = yard.units[tool].phase
	verify(frozen == {"ice":1} and phase > 0.0 and phase < 1.0, "Expected retained frozen charge")
	_reload()
	_service(true)
	for tick in 59:
		_tick()
	verify(yard.units[tool].batch == frozen and yard.units[tool].phase == phase, "Paused batch advanced")
	verify(cases.read(yard.units[tool]).seconds == 1, "Remote check timer drift")
	_reload()
	_tick()
	verify(cases.read(yard.units[tool]).status == "cleared", "Remote check failed")
	_finish("water", 16)
	verify(notices == ["warning", "hold", "test", "cleared"], "P05 inspection sequence")
	print("P05 frozen intake, 8 ice to 16 water in ", yard.jobs[hub].turns, " completed batches")


func _voltage() -> void:
	if not _row("smelter", {"ore":6}, {"iron":3}):
		return
	for tick in 200:
		_tick()
		if yard.units[tool].phase > 0.12:
			break
	if not verify(yard.units[tool].in_process, "No active charge"):
		return
	var charge: Dictionary = yard.units[tool].batch.duplicate()
	var phase: float = yard.units[tool].phase
	yard.toggle(link)
	for tick in 60:
		_tick()
	verify(not cases.target and not yard.units[tool].fault, "An open breaker triggered a trip")
	yard.toggle(link)
	_tick()
	verify(yard.units[tool].powered, "Breaker failed to restore voltage")
	for bank in batteries:
		yard.units[bank].energy = 0.0
	if not verify(_until("warning", 3), "No warning under genuine load shedding"):
		return
	_reload()
	if not verify(_until("hold", 7), "Missing automatic contactor hold"):
		return
	verify(yard.units[tool].batch == charge and absf(yard.units[tool].phase - phase) < 0.04,
		"Furnace charge changed during trip")
	for bank in batteries:
		yard.units[bank].energy = 0.80
	_reload()
	_service(false)
	_finish("iron", 3)
	verify(notices == ["warning", "hold", "cleared"], "F01 inspection sequence")
	print("F01 isolation and real grid exhaustion, 6 ore to 3 iron in ", yard.jobs[hub].turns, " completed batches")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	_ice()
	_voltage()
	if not errors:
		print("Condition checks passed ", checks, " on integrated yard")
	quit(int(errors > 0))
