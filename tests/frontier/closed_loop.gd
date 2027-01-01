extends "res://tests/frontier/spaceway.gd"
## A single repeat booking. Only raw materials, machine setup, launch hardware,
## propellants and removable ore ballast are staged. Every payload changes hands
## through normal machinery, shuttle and station simulation.
const Layout := preload("res://tests/frontier/attachment.gd")
const Plans := preload("res://scripts/frontier/orbit/plans.gd")
const FEED := {"glass":1,"salts":1}
const GAS := {"argon":1}
const GOODS := {"apex_glass":3,"mineral_fines":1}
const RACKS := {"ore":900}
var glass_line := 0
var feed_line := 0
var paid_id := 0


func exercise() -> void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core() and _prepare_lab():
			await _circuit()
	finish()


func _circuit() -> void:
	if not _manufacture() or not _outbound():return
	run_clock(8.)
	if not await reload_crossing("mixed ascent"):return
	if not _blocked_arrival() or not _float_blanks():return
	run_clock(6.)
	if not await reload_crossing("Apex blanks descending"):return
	if not _touchdown():return
	if not await reload_crossing("returned stock awaiting local collection"):return
	_next_window()


func _prepare_lab() -> bool:
	var station = carrier.station
	for row: Array in Layout.layout().slice(0,6):
		var anchor: Dictionary = station.modules[row[1]]
		station.modules[station.serial] = Plans.offer(row[1],anchor,row[2],row[0])
		station.serial += 1
		station.builds.crane += 1
	station._index()
	run_clock(1.)
	return verify(station.has_live("lab"),"Powered uncrewed optical lab") and account("lab")


func _connect(source: int, product: String) -> int:
	var id: int = w.allocate()
	var issue: String = w.net.wire(id,"belt",source,uid,product,2)
	if not verify(issue == "","Direct pad belt   "+issue):return 0
	works.bills[id] = {}
	return id


func _manufacture() -> bool:
	var net = w.net
	glass_line = _connect(factory,"glass")
	feed_line = _connect(bay,"")
	if not glass_line or not feed_line:return false
	var jobs := {"shard":1,"method_glass_anneal":1}
	var issue: String = net.enqueue_list(factory,jobs,8,true)
	if not verify(issue == "","Press frit and anneal glass   "+issue):return false
	if not verify(net.deposit(factory,"silica",1) == 1 and net.deposit(bay,"salts",1) == 1
			and net.deposit(installations.water,"argon",1) == 1,"Raw feed and gas"):return false
	var moving := false
	for tick in 900:
		run_clock(.1)
		if net.incoming(uid).get("glass",0) == 1:moving = true
		if net.machines[uid].stock == FEED:break
	verify(net.produced.get("shard",0) == 3 and net.produced.get("glass",0) == 1,
			"One silica batch, three frit, one pane")
	verify(moving and net.links[glass_line].delivered == 1 and net.links[feed_line].delivered == 1,
			"Observed travelling glass and two belt deliveries")
	return verify(order().stand == uid and net.machines[uid].stock == FEED
			and net.machines[bay].stock.is_empty(),"Both stacks at the actual launch pad")


func _outbound() -> bool:
	var r := order()
	r.up.fluid = "argon"
	r.up.amount = 1
	r.back.filter = GOODS.duplicate()
	r.back.minimum = 4
	w.book.open("orbit",{"id":uid})
	var scheduled := choose("repeat") and choose("commit")
	w.book.close()
	if not verify(scheduled and r.mode == "repeat","Start Repeat from Spaceway"):return false
	if not leg("climb"):return false
	paid_id = r.ticket.id
	verify(r.ticket.regular and r.ticket.fuel == 9 and r.ticket.up == FEED
			and r.ticket.bulk == GAS,"Paid mixed flight")
	return verify(r.load.loose == FEED and r.load.bulk == GAS
			and w.net.machines[uid].stock.is_empty()
			and w.net.machines[installations.water].stock.is_empty(),"Lift whole manifest")


func _blocked_arrival() -> bool:
	var r := order()
	# An independent fill after takeoff must block the gas as well as the solids.
	M.add(carrier.dry(),RACKS)
	if not leg("approach",30.):return false
	run_clock(2.2)
	if not verify(line.alerts.get(uid,"").begins_with("Orbital racks full")
			and r.phase == "approach" and r.ticket.id == paid_id
			and r.load.loose == FEED and r.load.bulk == GAS,"Same paid cargo waits"):return false
	verify(carrier.dry() == RACKS and carrier.bulk.is_empty() and line.deliveries == 0
			and line.receipts.is_empty(),"No partial transfer or early receipt")
	if not account("full orbital racks"):return false
	# Free one ore unit (8 kg). The glass and salts need only 4.2 kg.
	if not verify(M.take(carrier.dry(),{"ore":1}),"Open one gap at Cairn"):return false
	if not leg("berth",3.):return false
	verify(M.take(carrier.dry(),{"ore":899}),"Remaining rack contents preserved")
	return verify(line.deliveries == 1 and carrier.dry() == FEED and carrier.bulk == GAS
			and line.receipts == {"glass":1,"salts":1,"argon":1}
			and M.count(r.load) == 0,"One mixed receipt on the same approach")


func _float_blanks() -> bool:
	var r := order()
	if not _fill_pad():return false
	var issue: String = carrier.trade.start(carrier.station.first("lab"),"float")
	if not verify(issue == "" and carrier.dry().is_empty() and carrier.bulk.is_empty(),
			"Optical job debits the whole lift   "+issue):return false
	run_clock(60.)
	if not verify(carrier.trade.completed.get("float",0) == 1 and carrier.dry() == GOODS
			and carrier.bulk.is_empty(),"Real orbital output from the shipment"):return false
	verify(r.phase == "berth" and line.alerts.get(uid,"").begins_with("Awaiting return minimum")
			and line.claims().is_empty(),"Stay docked until the full return order fits")
	if not _clear_pad() or not leg("fall",3.):return false
	return verify(r.load.loose == GOODS and r.ticket.returned == GOODS and carrier.dry().is_empty()
			and line.claims().get(uid) == GOODS,"Single reserved descent manifest")


func _fill_pad() -> bool:
	return verify(w.net.deposit(uid,"ore",300) == 300,"Fill 2400 kg at the pad")


func _clear_pad() -> bool:
	return verify(w.net.withdraw(uid,"ore",300) == 300,"Remove only test ballast")


func _touchdown() -> bool:
	var r := order()
	var pad: Dictionary = w.net.machines[uid]
	verify(w.net.freight_reserved(uid) == GOODS and w.net.manual_space(uid,"ore") == 299,
			"Restored descent claim protects space for both products")
	# Force late contention at the physical stock layer, below the ordinary
	# intake reservation check. Leave the claim and route completely intact.
	if not _fill_pad() or not leg("apron",24.):return false
	run_clock(2.2)
	if not verify(line.alerts.get(uid) == "Clear the return hold" and r.phase == "apron"
			and pad.stock == {"ore":300} and r.load.loose == GOODS and r.ticket.id == paid_id
			and line.claims().get(uid) == GOODS and r.returned == 1 and carrier.runs == 0,
			"Still aboard after repeated blocked touchdown polls"):return false
	if not verify(w.net.withdraw(uid,"ore",1) == 1,"Open one gap at touchdown"):return false
	if not leg("stand",3.):return false
	verify(w.net.withdraw(uid,"ore",299) == 299,"Remaining pad stock preserved")
	verify(line.logbook[0].id == paid_id and line.logbook[0].returned == GOODS
			and line.claims().is_empty() and carrier.runs == 1 and line.turns == 2,
			"One paid return, one released claim")
	return _retained()


func _retained() -> bool:
	var pad: Dictionary = w.net.machines[uid]
	return verify(pad.stock == GOODS and pad.dispatch == GOODS
			and w.net.dispatchable(uid,"apex_glass") == 3
			and w.net.dispatchable(uid,"mineral_fines") == 1,
			"Returned goods protected from auto-fill and available locally")


func _next_window() -> void:
	var r := order()
	var missed: int = r.skipped
	var serial: int = line.serial
	verify(r.mode == "repeat" and r.up.fill and r.up.filter.is_empty()
			and not line.quote(r).ready,"Unfiltered Repeat has no outbound cargo")
	for tick in 2100:
		run_clock(.1)
		if r.skipped > missed or r.phase != "stand":break
	if not verify(r.skipped > missed and line.serial == serial and r.phase == "stand"
			and r.returned == 2,"Skip an empty window without relaunch"):return
	if not _retained():return
	if not verify(w.net.enqueue(factory,"press",1,8,true) == ""
			and w.net.deposit(factory,"ore",2) == 2,"Press one fresh frame"):return
	if not leg("climb",260.):return
	verify(r.ticket.regular and r.ticket.id == serial and r.load.loose == {"frame":1}
			and r.load.bulk.is_empty() and w.net.produced.get("frame",0) == 1
			and w.net.links[belt].delivered == 1 and w.net.links[feed_line].delivered >= 1,
			"Next Repeat lift takes only the new frame through the bay")
	if not _retained():return
	verify(line.queue(r,"off") == "","End the service after this lift")
	if not leg("stand",70.):return
	verify(carrier.dry() == {"frame":1} and line.deliveries == 2 and r.returned == 3
			and carrier.runs == 2 and carrier.trade.completed.get("float",0) == 1,
			"Two commercial turns, one optical batch, no duplication")
	_retained()
	account("closed loop")
