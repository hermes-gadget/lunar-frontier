extends "res://tests/frontier/spaceway.gd"
## A paid Harrier and a hungry station share a nearly full rack.
## Stage the station layout, assembly inputs, raw materials and ballast.
## The watch, transfer vessel, tanker, laboratory and flight use live clocks.
const Layout := preload("res://tests/frontier/attachment.gd")
const Plans := preload("res://scripts/frontier/orbit/plans.gd")
const Ship := preload("res://scripts/frontier/orbit/voyage_record.gd")
const UPLOAD := {"frame":1,"glass":1}
const MEAL := {"meal":1}
const RACK := {"ore":1198,"meal":1}
const BLANKS := {"apex_glass":3,"mineral_fines":1}
var food_before := 0.


func exercise() -> void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core() and _staff() and _assemble():
			if _stage_tanker() and _launch_with_lab():await _handoff()
	finish()


func _staff() -> bool:
	var station = carrier.station
	for row: Array in Layout.layout():
		var parent: Dictionary = station.modules[row[1]]
		station.modules[station.serial] = Plans.offer(row[1],parent,row[2],row[0])
		station.serial += 1
		station.builds.crane += 1
	station._index()
	run_clock(20.)
	M.add(carrier.dry(),station.Life.TRANSFER)
	var reason: String = station.life.invite()
	if not verify(reason == "" and station.life.call == 1,"Invite Garden   "+reason):return false
	if not verify(line.queue(order(),"once") == "","Schedule Garden"):return false
	if not leg("climb") or not leg("stand",70.):return false
	run_clock(125.)
	return verify(station.life.crew == 3 and station.life.supplied >= 120.
			and station.has_live("gantry") and station.has_live("lab"),
			"Three residents at a working yard   "+str(station.life.fault))


func _assemble() -> bool:
	var vessel = carrier.voyage
	for bill: Dictionary in Ship.S:
		M.add(carrier.dry(),bill.stock)
		M.add(carrier.bulk,bill.bulk)
		var why: String = vessel.begin()
		if not verify(why == "","Commit section "+bill.code+"   "+why):return false
		run_clock(bill.seconds+.2)
		if not verify(vessel.job.is_empty(),"Fit "+bill.code+"   "+vessel.delay()):return false
	return verify(vessel.sections == 5 and vessel.fills() == 0 and carrier.dry().is_empty()
			and carrier.bulk.is_empty(),"All five sections paid, no remaining ingredients")


func _stage_tanker() -> bool:
	var p = w.port
	if not verify(line.attach(order(),false) == "","Release the launch pad"):return false
	if not verify(w.net.withdraw(uid,M.SHIP,1) == 1 and w.net.deposit(bay,M.SHIP,1) == 1,
			"Store Oriole in the cargo bay"):return false
	if not verify(w.net.deposit(installations.depot,"tanker",1) == 1,"One tanker"):return false
	var m: Dictionary = p.manifests[uid]
	m.loading = true
	run_clock(26.)
	if not verify(p.loaded(uid) and m.paid == p.PARTS and not w.unlimited,
			"Ground service charged hull and both cryogens   "+str(m)):return false
	for k: String in UPLOAD:
		verify(w.net.deposit(uid,k,UPLOAD[k]) == UPLOAD[k],"Stage "+k)
	return verify(w.net.machines[uid].stock == UPLOAD,"Exact sealed pad inventory")


func _launch_with_lab() -> bool:
	var p = w.port
	var bench = carrier.trade
	var life = carrier.station.life
	M.add(carrier.dry(),{"glass":1,"salts":1})
	M.add(carrier.bulk,{"argon":1})
	var reason: String = bench.start(7,"float")
	if not verify(reason == "","Start optical batch   "+reason):return false
	# 9,584 kg ore + 0.25 kg meal in a 9,600 kg rack. A 4.45 kg
	# optical batch fits now, but would crowd out the 12 kg delivery.
	M.add(carrier.dry(),RACK)
	var trial := RACK.duplicate()
	M.add(trial,BLANKS)
	verify(M.Holds.fits(w.net.items,trial,carrier.cells(),carrier.limit()),"Batch fits alone")
	M.take(trial,MEAL)
	M.add(trial,UPLOAD)
	verify(not M.Holds.fits(w.net.items,trial,carrier.cells(),carrier.limit()),
			"Batch would invalidate the booked exchange")
	food_before = life.food
	if not verify(life.stable() and food_before > 80. and food_before <= life.pantry-450.,
			"Watch needs the next meal   "+str(food_before)):return false
	var m: Dictionary = p.manifests[uid]
	m.ship = true
	m.collect = MEAL.duplicate()
	reason = p.launch(uid)
	return verify(reason == "" and p.live_voyage() and p._film.ticket == 1,
			"Launch the first paid Halcyon delivery   "+reason)


func _sealed() -> bool:
	var p = w.port
	var bill: Dictionary = p._voyage.get("freight",{})
	verify(p.live_voyage() and p.flights == 0 and carrier.voyage.fills() == 0,
			"No early receipt or propellant")
	verify(w.net.machines[uid].get("lashed",false) and w.net.machines[uid].stock == UPLOAD
			and bill.get("send") == UPLOAD and bill.get("collect") == MEAL,
			"The original mixed exchange remains sealed")
	return verify(carrier.dry() == RACK and carrier.station.life.food < food_before-10.,
			"Watch clock runs without consuming the last booked meal   "+str(carrier.dry()))


func _handoff() -> void:
	run_clock(12.)
	w.port.step(12.)
	if not _sealed():return
	if not await reload_crossing("Harrier meal and receiving room"):return
	if not _sealed():return
	var p = w.port
	verify(p._voyage.seconds >= 12. and p._voyage.seconds < 13.,"Flight resumes at checkpoint")
	run_clock(47.)
	p.step(47.)
	# Allow the job to finish, but leave its product at the bench.
	if not _sealed() or not _waiting() or not account("full rack mid-flight"):return
	p.skip()
	if not verify(not p.in_flight() and p.flights == 1 and carrier.voyage.tickets == [1]
			and p.history.size() == 1,"One paid docking after reload and skip"):return
	var receipt: Dictionary = p.history[0]
	verify(receipt.spent == p.PARTS and receipt.get("sent") == UPLOAD
			and receipt.get("received") == MEAL,"Receipt matches the original seal")
	var pad: Dictionary = w.net.machines[uid]
	verify(not pad.get("lashed",false) and pad.stock == MEAL and pad.dispatch == MEAL,
			"Last meal delivered once and released on the Moon")
	run_clock(.6)
	if not _waiting() or not verify(carrier.dry() == {"ore":1198,"glass":1,"frame":1},
			"Full rack received the exact launch cargo"):return
	_release()


func _waiting() -> bool:
	var bench = carrier.trade
	return verify(bench.jobs.get(7,{}).get("stage") == "ready" and not bench.completed,
			"Glass paid and finished, awaiting rack space   "+str(bench.jobs))


func _release() -> void:
	var life = carrier.station.life
	var prior: float = life.food
	if not verify(M.take(carrier.dry(),{"ore":1}),"Clear 8 kg of ballast"):return
	M.add(carrier.dry(),MEAL)
	run_clock(2.)
	var expected := {"ore":1197,"glass":1,"frame":1}
	M.add(expected,BLANKS)
	verify(carrier.dry() == expected and carrier.trade.completed == {"float":1}
			and carrier.trade.jobs.is_empty(),"One batch releases once room becomes available")
	verify(life.food > prior+440. and w.net.machines[uid].stock == MEAL,
			"Watch consumes a fresh meal while the landed one stays on the Moon")
	account("Harrier settlement")
