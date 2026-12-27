extends "res://tests/frontier/separation.gd"
## An alternative to the pilot's all-solar trial. This yard makes and
## installs its own pair of 40 kW cores using existing manufacturing lines.
const CORES:={"design/fission":2,"design/radiator":2,"item/tube":1}

func yard_order(lines:Dictionary,shot:String,feeds:Array=[])->bool:
	await tap(KEY_TAB)
	if not await pick("packing"):return false
	if not w.pilot.packing.is_empty():
		if not await pick("clear") or not await pick("clear"):return false
	for page in [1,2]:
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		for line:String in lines:
			if line.begins_with("design/")!=(page==1):continue
			if not await highlight(line):return false
			for i in lines[line]:await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(w.pilot.packing==lines,"Prepare parts for the yard"):return false
	if not await pick("price"):return false
	await capture(shot)
	if not await pick("bill"):return false
	await close_pages()
	var targets:Dictionary=w.works.target_items(w.pilot.checklist)
	var plan:Dictionary=w.net.plan_bundle(targets,w.era(),w.works.workshop_stock(w.actor.position).total)
	print("ORDERS  ",targets,"   ",plan.runs,"   missing ",plan.missing)
	for key in plan.missing:
		if not verify(key in feeds,"Unexpected shortage of "+key):return false
		var ready:=false
		for source in w.net.machines.values():
			if source.kind=="digger" and source.ore==key and source.enabled and w.works.power(source.id):
				ready=true
		if not verify(ready,"Powered upstream supply of "+key):return false
	return verify(w.pilot.checklist.has("packing"),"Track the construction bill")

func pipe_walk(x:float,z:float)->bool:
	key(KEY_CTRL,true)
	await wait(25)
	var reached:=await stroll(x,z)
	key(KEY_CTRL,false)
	await wait(26)
	return reached

func intake(key:String,n:int)->bool:
	if not await inspect_station(store) or not await pick("limits"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick(key):return verify(false,"Find "+key+" under all solids")
	var count:int=w.book.quantity()
	for i in absi(n-count):await tap(KEY_RIGHT if n>count else KEY_LEFT)
	if not await pick("set"):return false
	await close_pages()
	return verify(w.net.machines[store].limits.get(key)==n,"Meter "+key+" at the depot")

func power_parts()->bool:
	rig()
	if not await stroll(6,-10):return false
	# Leave enough space for press output while the automatic mine runs.
	if not await intake("ore",24):return false
	if not await cargo(store,"wire",4,false):return false
	if not await yard_order(CORES,"35-reactors"):return false
	if not await queue_at(furnace,"36-shields"):return false
	if not await stroll(3,-12):return false
	if not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"37-frames"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	var wash_id:int=w.works.nearest("purifier",origin)
	if not await order_batch(wash_id,"purifier",1):return false
	if not await queue_at(mill,"38-radiators"):return false
	return await reload()

func machine_report()->void:
	for id in [furnace,press_id,mill,w.works.nearest("purifier",origin)]:
		var m:Dictionary=w.net.machines[id]
		print("STATUS ",id,"  ",m.recipe," ",m.jobs.size()," ",m.stock," ",m.batch,"   ",m.status)
	var s:Dictionary=w.ops.stock(store)
	var menu:Dictionary=w.works.target_items(w.pilot.checklist)
	print("AWAITING ",w.career.Supply.shortfall(menu,s),"   ",w.actor.position-origin)

func watch_air()->bool:
	if w.pilot.reserve>730. or not w.pilot.cargo.get("cartridge",0):return true
	await tap(KEY_I)
	await tap(KEY_E)
	if not await pick("gas"):return false
	await close_pages()
	return verify(w.pilot.reserve>2300.,"Use the spare EVA cartridge before resuming the shift")

func shop_pipe()->bool:
	rig()
	# The standard shield recipe needs another run at the press.
	# A tube at the press still has to travel to the construction depot.
	for i in 16:
		machine_report()
		if w.ops.stock(store).get("tube",0)>=1:break
		if not await watch_air() or not await rest("1"):return false
	if not verify(w.ops.stock(store).get("tube",0)>=1,"Cooling tube reached the depot"):return false
	var wash_id:int=w.works.nearest("purifier",origin)
	if not await wire("pipe",wash_id,mill,"39-cooling"):return false
	await tap(KEY_ESCAPE)
	for i in 12:
		machine_report()
		var s:Dictionary=w.ops.stock(store)
		if s.get("shield",0)>=2 and s.get("breaker",0)>=2 and s.get("radiator",0)>=6 and s.get("frame",0)>=14:break
		if not await watch_air():return false
		if not await rest("5" if i==0 else "1"):return false
	machine_report()
	var built:Dictionary=w.works.target_items(w.pilot.checklist)
	built.erase("tube")
	if not verify(w.career.Supply.shortfall(built,w.ops.stock(store)).is_empty(),"Both core sets and radiators ready"):return false
	return await reload()

func collect_core(tag:String)->bool:
	if not await yard_order({"design/fission":1},tag):return false
	await tap(KEY_TAB)
	if not await pick("packing") or not await highlight("collect"):return false
	print("CARRY  ",w.book.current().get("quote",{}).get("parts",{}))
	await pad(JOY_BUTTON_A)
	await close_pages()
	return verify(w.career.Supply.shortfall(w.works.cards.fission.cost,w.pilot.cargo).is_empty(),"Carry one complete core beyond depot range")

func first_core()->bool:
	rig()
	if w.pilot.reserve<1600. and w.pilot.cargo.get("cartridge",0)>0:
		await tap(KEY_I)
		await tap(KEY_E)
		if not await pick("gas"):return false
		await close_pages()
	if not verify(w.pilot.reserve>900.,"Sufficient breathing gas before the lift"):return false
	if not await collect_core("40-carry"):return false
	if not await pipe_walk(30,-21):return false
	if not await place("fission",yard(Vector3(41,0,-23)),0,"41-first"):return false
	var reactor:int=last_id
	if not verify(reactor in w.works.timers and not w.works.power(reactor),"Reactor starts in commissioning"):return false
	if not await wire("power",reactor,mill,"42-delivery"):return false
	await tap(KEY_ESCAPE)
	await wait(1020)
	var machine:Dictionary=w.net.machines[reactor]
	print("LOAD ",machine.generation," kW   ",machine.heat," deg   ",w.net.grid.networks[machine.bus].generation," total")
	if not verify(is_equal_approx(machine.generation,40.) and w.works.power(reactor),"Reactor online after testing"):return false
	return await reload()

func cool_and_expand()->bool:
	rig()
	var existing:int=w.works.nearest("fission",w.actor.position)
	if not await stroll(31,-13):return false
	if not await place("radiator",yard(Vector3(27,0,-9)),0,"43-radiator"):return false
	var cooler:int=last_id
	if not await wire("power",mill,cooler):return false
	await tap(KEY_ESCAPE)
	if not await stroll(32,-9):return false
	if not await place("radiator",yard(Vector3(30,0,-4)),0,"44-twin"):return false
	if not await wire("power",cooler,last_id):return false
	await tap(KEY_ESCAPE)
	if not await stroll(30,-21) or not await pipe_walk(18,-21):return false
	if not await collect_core("45-repeat"):return false
	if not await cargo(store,"wire",1):return false
	if not await pipe_walk(30,-21) or not await stroll(32,-12):return false
	if not await place("fission",yard(Vector3(41,0,-7)),0,"46-second"):return false
	var second:int=last_id
	if not await wire("power",second,cooler):return false
	await tap(KEY_ESCAPE)
	await wait(1200)
	var grid:Dictionary=w.net.grid.networks[w.net.machines[mill].bus]
	print("BUS  ",grid.generation,"  ",grid.shed,"   ",grid.cooling,"   ",grid.dissipation)
	for id in [existing,second]:
		var m:Dictionary=w.net.machines[id]
		if not verify(is_equal_approx(m.generation,40.) and m.heat<70.,"Heat rejection online"):return false
	if not verify(grid.generation>=80. and grid.cooling>=36. and grid.shed.is_empty(),"Both cores serve this yard"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	if "--second" in OS.get_cmdline_user_args():await close_leg(await cool_and_expand());return
	if "--first" in OS.get_cmdline_user_args():await close_leg(await first_core());return
	if "--pipe" in OS.get_cmdline_user_args():await close_leg(await shop_pipe());return
	await close_leg(await power_parts())
