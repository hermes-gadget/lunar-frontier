extends SceneTree
## Real fixed-step simulations with paid fixture stock. The road fixture
## supplies a measured-shape trace, not physical driver input.
const Yard := preload("res://scripts/sim/yard.gd")
const Field := preload("res://scripts/world/region.gd")
const Pantry := preload("res://scripts/sim/provisions.gd")
const Archive := preload("res://scripts/storage/archive.gd")
const Board := preload("res://scripts/sim/commissions.gd")
const QUARTER := 0.25
var terrain := Field.new()
var yard: Yard
var board: Board
var crew: Pantry
var events := []
var delivered := []
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, issue: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		if errors < 12:
			push_error(issue)
	return ok


func reset() -> void:
	terrain.restore_terrain()
	yard = Yard.new()
	yard.setup(terrain, null)
	yard.frames = 62
	yard.phase = 5
	board = yard.commissions
	crew = Pantry.new()
	crew.setup(yard)
	events.clear()
	delivered.clear()
	yard.fleet.unloaded.connect(_receive)


func _receive(id: int, station: int, cargo: Dictionary) -> void:
	delivered.append([station,cargo.duplicate()])
	board.receive(yard.fleet.lines[id], station, cargo)


func install(kind: String, x: float, z: float, yaw := 0.0) -> int:
	var parts: Dictionary = Yard.Catalog.CARDS[kind].get("parts", {})
	yard.pack = parts.duplicate()
	var id := yard.construct(kind, Vector3(x, 0.0, z), yaw)
	expect(id > 0, kind + "    " + yard.last_error)
	return id


func next_tick() -> void:
	yard.tick(QUARTER)
	if crew.enrolled:
		crew.advance(QUARTER)
	events.append_array(board.advance(yard, crew, QUARTER))


func reload_yard() -> void:
	var saved: Dictionary = bytes_to_var(var_to_bytes(yard.snapshot()))
	var before := board.snapshot()
	expect(Archive._yard(saved), "Archive rejected a live commission")
	expect(saved.commissions == before, "Yard lost commission snapshot")
	yard.restore(saved)
	expect(board.snapshot() == before, "Restore changed commission progress")
	expect(Archive._yard(yard.snapshot()), "Invalid restored yard")
	saved.commissions.garden = NAN
	expect(not Archive._yard(saved), "Archive accepted a broken commission timer")


func crop() -> void:
	reset()
	var home := install("hearth", 17., -8.)
	var wing := install("crew_wing", 17., 2.)
	var lab := install("workshop", 17., 12.)
	var depot := install("depot", 26., 2.)
	var heat_a := install("thermal", 32., -8.)
	var heat_b := install("thermal", 32., 12.)
	if mini(home, mini(wing, mini(lab, mini(depot, mini(heat_a, heat_b))))) <= 0:
		return
	for id: int in [heat_a, heat_b]:
		yard.units[id].energy = 4.0
		expect(yard.wire(home,id) > 0, "Thermal storage wiring")
	expect(yard.wire(home,depot) > 0, "Supply store wiring")
	yard.tick(30.0)
	crew.attach(wing,lab,3,3)
	yard.units[depot].stock.nutrient = 2
	expect(crew.toggle_store(depot), "Restocking assignment")
	for i in 20:
		next_tick()
	if not expect(Board.garden(yard,crew).ready, "No working loop " + str(Board.garden(yard,crew))):
		return
	board.toggle("sam")
	for i in 120:
		next_tick()
	var elapsed := board.progress("sam")
	crew.set_lights(false)
	for i in 8:
		next_tick()
	expect(elapsed == 0.5 and board.progress("sam") == elapsed, "Light switch changed evidence")
	reload_yard()
	crew.set_lights(true)
	for i in 120:
		next_tick()
	expect(events.size() == 1 and board.done("sam") and not board.enabled("sam"), "Night Garden credit")
	var demand: float = yard.units[lab].draw
	var food := crew.stock.duplicate()
	var tray: float = crew.garden
	board.toggle("sam")
	crew.set_lights(true)
	var updated: float = yard.units[lab].draw
	expect(is_equal_approx(updated, demand - 0.6), "Missing reduction in Grid request")
	expect(crew.stock == food and is_equal_approx(tray,crew.garden), "Retrofit spent a tray or altered supplies")
	reload_yard()
	expect(is_equal_approx(yard.units[lab].draw, updated), "Lost lamp savings on reload")
	crew.set_lights(false)
	expect(is_equal_approx(yard.units[lab].draw, demand - Pantry.LAMPS), "Savings while lamps are off")
	print("Night Garden  W03 %.2f to %.2f kW  tray %.2f s" % [demand, updated, tray])


func satellites() -> void:
	reset()
	var x := install("receiver", -578., -702.)
	var y := install("receiver", 1370., 850.)
	var left := install("battery", -585., -702.)
	var right := install("battery", 1362., 850.)
	if mini(x, mini(y, mini(left,right))) <= 0:
		return
	expect(yard.wire(x,left)>0 and yard.wire(y,right)>0, "Two live receiver islands")
	board.toggle("noor")
	yard.tick(16.0)
	expect(yard.assign_beam(x), "Assign priority to first receiver")
	for i in 416:
		next_tick()
		if i == 352:
			reload_yard()
	var a: Dictionary = yard.units[x]
	var b: Dictionary = yard.units[y]
	if not expect(board.done("noor") and events.size() == 1, "Optical pass " + str(Board.optics(yard))):
		return
	var old: float = a.optical_kw+b.optical_kw
	var before := yard.grid.forecast(yard.grid.bus_for(y),yard.time,4,4.)
	board.toggle("noor")
	yard.grid.invalidate_forecast()
	yard._balance(0.0)
	var combined: float = a.optical_kw+b.optical_kw
	var after := yard.grid.forecast(yard.grid.bus_for(y),yard.time,4,4.)
	expect(combined > old + 2.0 and combined <= 28.0001, "Live transmitter cap and recovery")
	expect(a.optical_kw <= 16.0 and b.optical_kw <= 16.0, "Receiver cap")
	expect(after[0].orbital > before[0].orbital, "Forecast omitted reclaimed time")
	reload_yard()
	expect(is_equal_approx(yard.units[x].flow+yard.units[y].flow,combined), "Lost balanced optics on load")
	print("Twin Apertures  %.2f to %.2f kW  %d m separation" % [old,combined,roundi(Board.optics(yard).spacing)])


func lane(a:int,b:int) -> Dictionary:
	var planner = yard.fleet.planner
	var point: Vector3 = planner.dock(a)
	var end: Vector3 = planner.dock(b)
	var samples := PackedVector2Array([
		Vector2(point.x,point.z), Vector2(-24,-23), Vector2(-34,-35), Vector2(-47,-44),
		Vector2(-108,-98), Vector2(-123,-120), Vector2(-146,-134), Vector2(-365,-334),
		Vector2(-375,-347), Vector2(-483,-531), Vector2(-495,-562), Vector2(-509,-578),
		Vector2(-523,-602), Vector2(-543,-628), Vector2(-552,-651), Vector2(-564,-678),
		Vector2(-576,-690), Vector2(end.x,end.z)])
	for i in range(1,samples.size()):
		var previous := samples[i-1]
		var across := ceili(samples[i].distance_to(previous)/2.3)
		for n in across:
			yard.fleet.history.record(terrain.ground(previous.lerp(samples[i], float(n)/across)))
	yard.fleet.history.record(end)
	return yard.fleet.planned(a,b)


func freight() -> void:
	reset()
	var base := install("dispatch", -17., -14., PI/6.)
	var remote := install("depot", -578., -702.)
	var bank_a := install("thermal", -6., -24.)
	var bank_b := install("battery", -592., -702.)
	if mini(base,mini(remote,mini(bank_a,bank_b))) <= 0:
		return
	yard.units[bank_a].energy = 4.0
	yard.units[bank_b].energy = 0.91
	expect(yard.wire(base,bank_a)>0 and yard.wire(remote,bank_b)>0, "End station power")
	yard.tick(12.0)
	var road := lane(base,remote)
	if not expect(road.ok,"Unable to validate road " + road.get("message","") + " " + str(road.get("at",""))):
		return
	yard.units[base].stock = {"hauler":1, "breaker":1}
	yard.units[remote].stock = {"ice":3}
	var id := yard.fleet.sign_route(base,remote,road,"breaker","ice",1)
	if not expect(id>0, "No freight route " + yard.fleet.error):
		return
	board.toggle("inez")
	for i in 4000:
		next_tick()
		if board.serviced(remote) and delivered.size()==1 and yard.fleet.lines[id].stage == "moving":
			reload_yard()
			break
	for i in 3000:
		next_tick()
		if board.done("inez"):
			break
	if not expect(board.done("inez") and events.size()==1,"Freight not credited " + yard.fleet.lines[id].status):
		return
	expect(delivered == [[remote,{"breaker":1}], [base,{"ice":3}]], "Unexpected receipt sequence")
	expect(yard.units[base].stock == {"ice":3} and yard.units[remote].stock == {"breaker":1}, "Lost working cargo")
	board.toggle("inez")
	yard.units[base].stock.breaker = 1
	next_tick()
	var truck: Dictionary = yard.fleet.lines[id]
	if not expect(truck.stage == "transfer", "New load did not start " + truck.status):
		return
	next_tick()
	expect(is_equal_approx(truck.timer, 0.5), "Normal approach speed with fitted upgrade")
	yard.fleet.boots = yard.units[base].position + Vector3.RIGHT.rotated(Vector3.UP,yard.units[base].yaw)
	next_tick()
	expect(is_equal_approx(truck.timer, 0.5), "Override bypassed a physical interlock")
	yard.fleet.boots = Vector3.INF
	reload_yard()
	truck = yard.fleet.lines[id]
	var duration := 0.25
	while truck.stage == "transfer" and duration < 9.0:
		next_tick()
		duration += 0.25
	expect(duration < 6.5 and truck.cargo.get("breaker",0) == 1, "Failed lift recovery")
	print("Return Freight  %.1f m two-way route  %.2f s upgraded A04 load" % [road.distance,duration])


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	crop()
	satellites()
	freight()
	if not errors:
		print("Commission checks passed ",checks," on actual fixed-step systems")
	quit(int(errors > 0))
