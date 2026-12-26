extends SceneTree
## Direct regression checks for opt-in evidence and physically bounded upgrades.
const Board := preload("res://scripts/sim/commissions.gd")
var board := Board.new()
var checks := 0
var errors := 0
var field := {"jobs":{}, "units":{}, "fleet":{"lines":{}}, "grid":{"nets":{}, "receivers":[]}}
var pantry := Pantry.new()


class Pantry:
	var lab := 10
	var enrolled := 3
	var operational := true
	var supplied := true
	var lamps := true
	var growing := false
	var stock := {"water":2, "oxygen":2, "nutrient":0, "meals":16}
	var stores := {11:true}

	func in_reach(id: int) -> bool:
		return id == 11


func expect(ok: bool, issue: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 8:
			push_error(issue)


func checkpoint() -> void:
	var state: Dictionary = bytes_to_var(var_to_bytes(board.snapshot()))
	expect(Board.valid(state), "Invalid campaign data")
	board.restore(state)
	expect(board.snapshot() == state, "Progress changed across load")
	var restored := state.duplicate(true)
	state.stations.clear()
	state.receipts.clear()
	state.active.clear()
	state.using.clear()
	expect(board.snapshot() == restored, "Mutable state leaked")


func setup_field() -> void:
	field.units = {
		10:{"id":10,"powered":true,"bus":6},
		11:{"id":11,"powered":true,"stock":{"nutrient":1}},
		12:{"id":12,"kind":"thermal","powered":true,"energy":1.5}
	}
	field.grid.nets = {6:{"banks":[field.units[12]],"orbital":16.0,"waste":0.0,"served":2.0,"storage_flow":0.0},
		7:{"banks":[],"orbital":12.0,"waste":0.0,"served":0.0,"storage_flow":-2.7}}
	field.grid.receivers = [
		{"id":23,"powered":true,"bus":6,"optical_kw":16.0,"position":Vector3(0, 0, 0)},
		{"id":24,"powered":true,"bus":7,"optical_kw":12.0,"position":Vector3(600, 50, 800)}
	]


func freight() -> void:
	var task := {"a":2, "b":3, "id":4, "journeys":1, "paid":true, "road":{"ok":true, "distance":600.0}}
	field.fleet.lines[task.id] = task
	var out := {"breaker":1, "motor":1}
	var inbound := {"basalt":1, "water":4}
	board.receive(task, 3, out)
	expect(not board.serviced(3), "Pre-award stop")
	board.toggle("inez")
	task.road.distance = 599.9
	board.receive(task, 3, out)
	expect(board.freight(field).is_empty() and not board.serviced(3), "Short local shuttle")
	task.road.distance = 600.0
	task.road.ok = false
	board.receive(task, 3, out)
	task.road.ok = true
	task.paid = false
	board.receive(task, 3, out)
	task.paid = true
	board.receive(task, 3, {"camera":1})
	expect(not board.serviced(3), "Unqualified receipt")
	task.journeys += 1
	board.receive(task, 2, {"ice":6})
	expect(not board.done("inez"), "Minerals before delivery")
	task.journeys += 1
	board.receive(task, 3, out)
	expect(board.serviced(3) and board.freight(field)[0].serviced, "Remote stop uncredited")
	expect(out == {"breaker":1,"motor":1}, "Consumed outgoing kit")
	task.journeys += 1
	board.receive(task, 2, inbound)
	checkpoint()
	board.receive(task, 2, inbound)
	expect(inbound == {"basalt":1, "water":4} and board.progress("inez") == 0.5, "Duplicate receipt on reload")
	var other := task.duplicate(true)
	other.id = 5
	other.b = 6
	board.receive(other, 2, {"ore":9})
	expect(board.progress("inez") == 0.5, "Wrong delivery stop")
	board.toggle("inez")
	task.journeys += 1
	board.receive(task, 2, {"silica":7})
	expect(board.progress("inez") == 0.5, "Progress during pause")
	board.toggle("inez")
	other.b = 3
	other.journeys += 1
	board.receive(other, 2, {"ice":1, "ilmenite":1})
	expect(board.done("inez") and not board.enabled("inez"), "Replacement vehicle credit")
	expect(board.advance(field, pantry, 0.25).size() == 1, "Delivery announcement")
	expect(board.advance(field, pantry, 1.0).is_empty(), "Duplicate announcement")
	checkpoint()


func garden() -> void:
	board.toggle("sam")
	expect(Board.garden(field, pantry).ready, "Full pantry must qualify")
	field.jobs[11] = {"completed":false}
	expect(not Board.garden(field, pantry).ready, "Took stock from active row")
	field.jobs.clear()
	field.units[11].stock.clear()
	expect(not Board.garden(field, pantry).ready, "Missing tray ignored")
	pantry.growing = true
	expect(Board.garden(field, pantry).ready, "Existing tray omitted")
	field.units[12].energy = 1.49
	board.advance(field, pantry, 60.0)
	expect(not board.done("sam"), "Insufficient heat reserve")
	field.units[12].energy = 1.50
	field.units[12].powered = false
	expect(not Board.garden(field, pantry).ready, "Isolated reserve")
	field.units[12].powered = true
	field.units[10].bus = 7
	expect(not Board.garden(field, pantry).ready, "Wrong bus")
	field.units[10].bus = 6
	board.advance(field, pantry, 30.0)
	pantry.lamps = false
	board.advance(field, pantry, 60.0)
	pantry.lamps = true
	pantry.operational = false
	board.advance(field, pantry, 60.0)
	pantry.operational = true
	expect(board.progress("sam") == 0.5, "Outage changed credit")
	checkpoint()
	board.advance(field, pantry, 29.75)
	expect(not board.done("sam"), "Premature completion")
	expect(board.advance(field, pantry, 0.25).size() == 1 and board.done("sam"), "Missed final interval")
	expect(board.lamp_kw(1.86) == 1.86, "Involuntary retrofit")
	board.toggle("sam")
	expect(is_equal_approx(board.lamp_kw(1.86), 1.26), "Grow lamp savings")
	expect(board.lamp_kw(0.0) == 0.0, "Off lamp generated power")


func optics() -> void:
	board.toggle("noor")
	var east: Dictionary = field.grid.receivers[1]
	east.position = Vector3(598,200,800)
	expect(not Board.optics(field).ready, "Counted altitude as separation")
	east.position = Vector3(600,0,800)
	east.optical_kw = 0.0
	east.blind = "Terrain shadow"
	var trial := Board.optics(field)
	expect(not trial.ready and trial.blocked == east.id, "Occluded link")
	east.blind = ""
	east.optical_kw = 12.0
	field.grid.nets[7].waste = 12.0
	expect(not Board.optics(field).ready, "Loads dumping all light")
	field.grid.nets[7].waste = 0.0
	expect(Board.optics(field).ready, "Charging storage did not count")
	board.advance(field, pantry, 5.0)
	east.powered = false
	board.advance(field, pantry, 50.0)
	east.powered = true
	expect(board.progress("noor") == 0.25, "Disjoint intervals")
	board.toggle("noor")
	checkpoint()
	board.advance(field, pantry, 50.0)
	expect(board.progress("noor") == 0.25, "Paused proof advanced")
	board.toggle("noor")
	expect(board.advance(field, pantry, 15.0).size() == 1, "Final optical interval")
	expect(board.count() == 3, "Three concurrent projects not earned")
	var pair := {23:{"kw":16.0, "weight":2.0, "limit":28.0},
		24:{"kw":28.0/3, "weight":1.0, "limit":28.0}}
	board.rebalance(pair, 16.0)
	expect(pair[24].kw == 28.0/3, "Involuntary time sharing")
	board.toggle("noor")
	board.rebalance(pair, 16.0)
	expect(pair[23].kw == 16.0 and is_equal_approx(pair[24].kw, 12.0), "Peak optical sharing")
	expect(is_equal_approx(pair[24].extra, 8.0/3.0), "Recovered optical power")
	var before := pair.duplicate(true)
	board.rebalance(pair, 16.0)
	expect(pair == before, "Repeated forecast increased energy")
	for n in range(2, 17):
		for peak in range(11, 29):
			var constellation := {}
			for j in n:
				var request := 2.0 if j == 0 else 1.0
				var limit := float(peak) - j * 0.1
				constellation[j] = {"kw":minf(16., limit*request/(n+1)), "weight":request, "limit":limit}
			var original := constellation.duplicate(true)
			board.rebalance(constellation,16.)
			var used := 0.
			for j in n:
				var v:Dictionary = constellation[j]
				expect(v.kw <= 16.0 and v.kw >= original[j].kw, "Receiver capped or reduced")
				used += v.kw / v.limit
			expect(absf(used-1.) < 0.00001, "Relay not conserving time")
	checkpoint()


func lifts() -> void:
	board.toggle("inez")
	for span:float in [6.5, 9.5]:
		for out:bool in [false, true]:
			var timer := 0.0
			var elapsed := 0.0
			while timer < span:
				var next := board.lift_clock(timer, 0.25, span, out)
				expect(next > timer and next <= span, "Non-monotonic crane clock")
				var first := board.lift_clock(timer, 0.125, span, out)
				expect(is_equal_approx(next, board.lift_clock(first, 0.125, span, out)), "Interpolation drift")
				if timer >= 0.25*span and timer <= 0.7*span:
					expect(is_equal_approx(next-timer, 0.25), "Accelerated a loaded lift")
				timer = next
				elapsed += 0.25
			expect(elapsed <= span - 0.5 and elapsed >= span*0.89, "Wrong gain from empty traverse")
			expect(board.lift_clock(span*0.4, 0.0, span, out) == span*0.4, "Pause advanced lift")
	board.toggle("inez")
	expect(board.lift_clock(2., 0.25, 6.5, false) == 2.25 and board.done("inez"), "Removal changed history")


func invalid() -> void:
	expect(Board.valid({}) and not Board.valid([]), "Migration")
	var saved := board.snapshot()
	for key in ["garden", "optics"]:
		for n:float in [NAN, INF, -0.25, 20000.]:
			var data := saved.duplicate(true)
			data[key] = n
			expect(not Board.valid(data), "Bad commission interval")
	for key in ["active", "using", "stations", "receipts", "returned"]:
		var data := saved.duplicate(true)
		data[key] = "?"
		expect(not Board.valid(data), "Missing data type guard")
	for value in [0, "true", 1.0, Vector2.ONE, true, null, false]:
		var data := saved.duplicate(true)
		data.stations[3] = value
		expect(Board.valid(data) == (value is bool and value), "Wrong serviced flag")
		data = saved.duplicate(true)
		data.using.sam = value
		expect(Board.valid(data) == (value is bool and value), "Wrong enabled flag")
	var bad := saved.duplicate(true)
	bad.returned = 1
	bad.using.inez = true
	expect(not Board.valid(bad), "Unpaid bonus")
	bad = saved.duplicate(true)
	bad.active.sam = true
	expect(not Board.valid(bad), "Reactivated completed commission")
	board.restore({})
	expect(board.count() == 0 and not board.active("sam") and not board.enabled("noor"), "Old save inherited progress")


func _initialize() -> void:
	setup_field()
	freight()
	garden()
	optics()
	lifts()
	invalid()
	if not errors:
		print("Commission checks passed ", checks, " on receipts, reserves, downlink and handling")
	quit(int(errors > 0))
