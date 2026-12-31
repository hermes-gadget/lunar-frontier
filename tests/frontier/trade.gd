extends SceneTree
## Direct station transactions with the real catalogue, machine rates,
## inventory limits, pilot, service sockets, pressure shell and cargo rules.
const Trade := preload("res://scripts/frontier/orbit/trade.gd")
const TradePanel := preload("res://scripts/frontier/orbit/trade_panel.gd")
const Socket := preload("res://scripts/frontier/orbit/trade_service.gd")
const Farm := preload("res://scripts/frontier/orbit/trade_farm.gd")
const Assembly := preload("res://scripts/frontier/orbit/structure_module.gd")
const Network := preload("res://scripts/frontier/industry/network.gd")
const Pilot := preload("res://scripts/frontier/sim/pilot_record.gd")
const M := Trade.M
const SLOT := {"lab":1,"workshop":3,"farm":4,"dock":5}


class Station:
	var modules := {
		1:{"kind":"lab"},2:{"kind":"lab"},3:{"kind":"workshop"},
		4:{"kind":"farm"},5:{"kind":"dock"},6:{"kind":"core"},
	}
	var dark := 0

	func online(id: int) -> bool:return modules.has(id) and id != dark


class Routes:
	var due := {"stock":{},"bulk":{}}

	func inbound() -> Dictionary:return due


var station := Station.new()
var routes := Routes.new()
var trade := Trade.new()
var net := Network.new()
var pilot := Pilot.new(net.items)
var where := "moon"
var rack := {}
var bulk := {}
var level := 6
var bays := 24
var kg := 300.
var tanks := 20
var nearby := true
var passed := 0
var defects := 0
var buttons := {}
var w
var ops
var orbit


func _init() -> void:
	w = self
	ops = self
	orbit = self
	trade.o = self
	expect(net.items.has_all(Trade.PRODUCTS.keys()),"register trade cargo")
	if not net.items.has_all(Trade.PRODUCTS.keys()):Trade.populate(net.book)
	_audit()
	for key: String in Trade.LINES:
		_line(key)
	_capacity()
	_repeat()
	_service()
	_farm()
	print("Cairn industry   /   %d passed, %d failed"%[passed,defects])
	quit(int(defects > 0))


func online() -> bool:return true
func dry() -> Dictionary:return rack
func cells() -> int:return bays
func limit() -> float:return kg
func bulk_capacity() -> int:return tanks
func era() -> int:return level
func goods(stock: Dictionary) -> String:return str(stock)
func item(key: String) -> String:return net.items[key].name
func within_reach(_id: int) -> bool:return nearby


func row(key: String, title: String, note: String, detail: String, verb: String,
		aux := "", badge := "", tint := Color.WHITE) -> void:
	buttons[key] = [title,note,detail,verb,aux,badge,tint]


func expect(ok: bool, message: String) -> void:
	if ok:passed += 1
	else:
		defects += 1
		print("FAIL   ",message)


func _audit() -> void:
	var reachable := {"ore":1,"basalt":1,"silica":1,"spent_kit":1}
	for _pass in net.recipes.size():
		var before := reachable.size()
		for r: Dictionary in net.recipes.values():
			if r.era <= 6 and not r.alternate and reachable.has_all(r.inputs.keys()):
				reachable.merge(r.outputs)
		if before == reachable.size():break
	for _pass in Trade.LINES.size():
		for r: Dictionary in Trade.LINES.values():
			if reachable.has_all(r.stock.keys()) and reachable.has_all(r.bulk.keys()):
				reachable.merge(r.goods)
				reachable.merge(r.fluid)
	for key: String in Trade.LINES:
		var r: Dictionary = Trade.LINES[key]
		var ins: Dictionary = r.stock.duplicate()
		var outs: Dictionary = r.goods.duplicate()
		M.add(ins,r.bulk)
		M.add(outs,r.fluid)
		expect(reachable.has_all(ins.keys()) and r.seconds > 0.,key+" upstream")
		expect(net.book.mass(ins) >= net.book.mass(outs)-.0001,key+" mass")
		for k: String in ins.keys()+outs.keys():
			var fluid: bool = r.bulk.has(k) or r.fluid.has(k)
			var permitted: bool = k in M.PERMITTED if fluid else M.Holds.valid_solid(net.items,k)
			expect(permitted and net.items[k].fluid == fluid,key+" transfer "+k)
	for key: String in Trade.PRODUCTS:
		expect(reachable.has(key) and Socket.SOCKET.values().has(key),key+" surface route")


func _load(key: String, count := 1) -> void:
	var r: Dictionary = Trade.LINES[key]
	trade.restore({})
	rack.clear()
	bulk.clear()
	routes.due = {"stock":{},"bulk":{}}
	bays = 24
	tanks = 20
	kg = 300.
	station.dark = 0
	for _n in count:
		M.add(rack,r.stock)
		M.add(bulk,r.bulk)


func _line(key: String) -> void:
	_load(key)
	var r: Dictionary = Trade.LINES[key]
	var id: int = SLOT[r.kind]
	expect(trade.start(6,key) != "",key+" wrong fixture")
	level = 5
	expect(trade.start(id,key) != "",key+" locked")
	level = 6
	station.dark = id
	expect(trade.start(id,key) != "",key+" offline")
	station.dark = 0
	buttons.clear()
	TradePanel.rows(self)
	var action := "trade/order/%d/%s"%[id,key]
	expect(buttons.has(action) and buttons[action][3] != "",key+" control")
	expect(TradePanel.act(self,action,false) == "" and trade.jobs.has(id),key+" starts")
	if not trade.jobs.has(id):return
	expect(rack.is_empty() and bulk.is_empty(),key+" paid")
	expect(trade.release_reason(id) != "" and trade.start(id,key) != "",key+" owned")
	trade.step(2.)
	station.dark = id
	var keep := trade.snapshot()
	trade.step(600.)
	expect(keep == trade.snapshot(),key+" pause")
	station.dark = 0
	expect(trade.cancel(id) == "" and rack == r.stock and bulk == r.bulk,key+" refund")
	rack.clear()
	bulk.clear()
	expect(trade.restore(keep),key+" resume")
	keep.jobs[id].remaining = NAN
	expect(not trade.restore(keep),key+" reject NaN")
	keep.jobs[id].remaining = r.seconds
	keep.jobs[id].stage = "ready"
	expect(not trade.restore(keep),key+" reject premature yield")
	keep.jobs[id].stage = "working"
	keep.jobs[id].key = "unknown"
	expect(not trade.restore(keep),key+" reject unknown")
	trade.step(r.seconds-2.)
	trade.step(240.)
	expect(rack == r.goods and bulk == r.fluid and trade.jobs.is_empty(),key+" one yield")
	expect(trade.completed.get(key) == 1 and trade.release_reason(id) == "",key+" release")


func _capacity() -> void:
	_load("green")
	bulk.clear()
	routes.due.bulk.water = 1
	expect(trade.start(4,"green") != "" and rack == Trade.LINES.green.stock,
		"inbound water is reserved space only")
	routes.due.bulk.clear()
	bulk.water = 1
	expect(trade.start(4,"green") == "","harvest starts")
	tanks = 1
	routes.due.bulk.oxygen = 1
	expect(trade.cancel(4) != "" and not rack,"no partial refund")
	trade.step(121.)
	expect(trade.jobs[4].stage == "ready" and not rack and not bulk,"blocked condensate")
	expect(trade.cancel(4) != "","cannot refund a harvest")
	routes.due.bulk.clear()
	bays = 1
	routes.due.stock.plate = 1
	trade.step(1.)
	expect(not rack and not bulk,"inbound stack blocks delivery")
	bays = 3
	kg = 6.
	trade.step(1.)
	expect(not rack and not bulk,"inbound mass blocks delivery")
	var save := trade.snapshot()
	expect(trade.restore(save) and not rack,"blocked save")
	routes.due.stock.clear()
	trade.step(1.)
	expect(rack == {"produce":16} and bulk == {"distillate":1},"both outlets clear")
	expect(save.jobs[4].stage == "ready","independent snapshot")


func _repeat() -> void:
	_load("float",3)
	expect(trade.start(2,"float",true) == "" and trade.start(1,"float",true) == "",
		"two lab orders")
	trade.step(66.)
	expect(trade.jobs[1].remaining == 46. and trade.jobs[2].stage == "waiting",
		"simultaneous finish uses module order")
	expect(trade.completed.get("float") == 2 and rack.apex_glass == 6,"first pair")
	expect(TradePanel.act(self,"trade/live/2/float",false) == "" and not trade.jobs.has(2),
		"stop unfunded queue")
	expect(trade.set_repeat(1,false) == "","finish last paid order")
	trade.step(900.)
	expect(trade.jobs.is_empty() and rack.apex_glass == 9 and rack.mineral_fines == 3,
		"no free repeat")
	_load("drift",1)
	M.add(rack,Trade.LINES.draw.stock)
	M.add(bulk,Trade.LINES.draw.bulk)
	expect(trade.start(1,"drift",true) == "" and trade.start(2,"draw") == "","two processes")
	trade.step(75.)
	expect(trade.jobs[1].stage == "waiting" and rack.hollow_fibre == 3,"missing electronics")
	M.add(rack,{"sensor":1,"board":1,"oscillator":1,"housing":1})
	trade.step(3.)
	expect(trade.jobs[1].remaining == 72. and rack.hollow_fibre == 2,"new funding")
	_load("green",5)
	expect(trade.start(4,"green",true) == "","repeat harvest")
	trade.step(96.*5.+1.)
	var once := trade.snapshot()
	_load("green",5)
	trade.start(4,"green",true)
	for _i in 481:trade.step(1.)
	expect(trade.snapshot() == once and rack.produce == 80,"accelerated wait matches ticks")


func _service() -> void:
	_load("float")
	var id := 30
	for kind: String in Socket.SOCKET:
		id += 1
		var ore := "ore" if kind == "digger" else "nickel" if kind == "bore" else ""
		expect(net.add(id,kind,Vector3.RIGHT*id*10.,0.,ore),kind+" added")
		var m: Dictionary = net.machines[id]
		expect(m.recipe != "",kind+" process")
		if not m.recipe:continue
		var key: String = Socket.SOCKET[kind]
		var seconds := net.cycle_seconds(m)
		var draw := net.nominal_kw(m)
		rack[key] = 1
		pilot.cargo.clear()
		expect(Socket.install(self,id) != "" and rack[key] == 1,kind+" cannot fit from orbit")
		rack.erase(key)
		pilot.retain(key,1)
		where = "orbit"
		expect(Socket.install(self,id) != "",kind+" no remote service")
		where = "moon"
		nearby = false
		expect(Socket.install(self,id) != "",kind+" out of reach")
		nearby = true
		expect(Socket.install(self,id) == "" and not pilot.cargo,kind+" fitted")
		expect(Socket.install(self,id) != "" and Socket.valid(m),kind+" single socket")
		var cycle := net.cycle_seconds(m)
		var kw := net.nominal_kw(m)
		expect(is_equal_approx(kw,draw*Socket.BENEFITS[key].draw),kind+" power linked")
		expect(cycle <= seconds and (cycle < seconds or kw < draw),kind+" real benefit")
		var invalid := m.duplicate()
		invalid.orbit_fit = "plate"
		expect(not Socket.valid(invalid) and not Network.valid_recovery(invalid),
			kind+" reject bogus socket")
		var restored := Network.new()
		expect(restored.restore(net.snapshot()) and restored.machines[id].get("orbit_fit") == key,
			kind+" socket survives reload")
		pilot.load_limit = .1
		expect(Socket.recover(self,id) != "" and m.has("orbit_fit"),kind+" pack limit")
		pilot.load_limit = Pilot.MAX_KG
		expect(Socket.recover(self,id) == "" and pilot.cargo.get(key) == 1,
			kind+" part transferred")
		expect(Socket.recover(self,id) != "" and net.cycle_seconds(m) == seconds,
			kind+" no duplication")


func _farm() -> void:
	for solid in [false,true]:
		var room := Farm.make(1,solid)
		var module := room as Assembly
		expect((module.body != null) == solid,"farm pressure hull and preview")
		var scan: Node3D = room.get_node("Scanner1")
		var initial := scan.position
		Farm.animate(room,3.,false)
		expect(initial == scan.position,"unpowered water reader")
		Farm.animate(room,3.,true)
		expect(initial != scan.position,"working water reader")
		room.free()
