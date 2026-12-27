extends "res://tests/frontier/workcell.gd"

func queue_at(id:int,tag:String)->bool:
	if not await inspect_station(id):return false
	if not await pick("config"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	var m:Dictionary=w.net.machines[id]
	var previous:int=m.jobs.size()
	var steps:int=w.book.rows.size()
	print("ORDERS  ",m.kind,"  ",steps,"  ",w.book.rows.map(func(entry):return entry.id))
	if not verify(steps>1 and w.book.tab==2,"Multiple proposed steps for "+m.kind):return false
	await pad(JOY_BUTTON_X)
	if not verify(m.jobs.size()==previous,"Preview before ordering"):return false
	await capture(tag+"-plan")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.tab==3 and m.jobs.size()>=previous+steps,"Local queue placed for "+m.kind+"  "+w.book.message):return false
	await capture(tag+"-queue")
	await close_pages()
	return true

func account(label:String)->void:
	print(label,"  ",w.elapsed," oxygen ",w.pilot.reserve," bank ",w.net.machines[bank].charge)
	for i in [store,storehouse,miner,furnace,press_id,mill]:
		var m:Dictionary=w.net.machines[i]
		print("   ",m.kind," ",m.status,"  ",m.recipe," ",m.jobs.size()," ",m.stock," ",m.batch)
	for line in w.net.links.values():
		if line.get("full",false):print("    BLOCKED ",line.id,"  ",line.a,"->",line.b," ",line.packets)

func dispatch()->bool:
	account("START")
	var lift:=0
	for l in w.net.links.values():
		if l.kind=="lift" and l.a==press_id and l.b==storehouse:lift=l.id
	if not await stroll(4,-3.5):return false
	if not await toggle_line(press_id,lift):return false
	if not await queue_at(press_id,"65-press"):return false
	if not await stroll(6,-11):return false
	if not await queue_at(furnace,"66-furnace"):return false
	if not await stroll(18,-9):return false
	if not await queue_at(mill,"67-mill"):return false
	for k in ["plate","wire"]:
		if w.pilot.cargo.has(k) and not await cargo(store,k,w.pilot.cargo[k],false):return false
	account("ORDERED")
	if not await reload():return false
	return verify(w.net.machines[mill].jobs.size()>1,"Restore a full assembly queue")

func enter_home(from_east:=false)->bool:
	var entry:Vector3=w.hab.entry(home)
	var center:Vector3=w.works.sites[home].pos
	if not await walk(surface(entry+Vector3(10 if from_east else -10,0,2)),.7):return false
	if not await walk(surface(entry+Vector3.BACK*1.2),.4,false):return false
	await look(0.,.032)
	await wait(12)
	if not verify(w._dock==home,"Reached the ramp with the samples"):return false
	await tap(KEY_E)
	await wait(345)
	if not await walk(center+Vector3.BACK*6.8,.5,false):return false
	if not verify(w.hab.chamber_at(w.actor.position)==home,"Return to lock before running low"):return false
	await tap(KEY_E)
	await wait(350)
	if not await walk(center+Vector3.BACK*2,.5,false):return false
	return verify(w.actor.comfortable,"Suit stows on the second visit")

func pit_stop(refill_only:=false,shore:=false)->bool:
	var center:Vector3=w.works.sites[home].pos
	if not await enter_home(refill_only):return false
	if refill_only:
		await capture("92-recharge")
		# Weather advisories end a shift early. Acknowledge the stop and
		# check the suit gauge before leaving through the airlock.
		for shift in 3:
			if not await rest("1"):return false
			if w.pilot.reserve>=2399.:break
		if not verify(w.pilot.reserve>=2399.,"H01 restored the suit"):return false
		if not await exit_hearth():return false
		if shore:
			if not await walk(surface(center+Vector3(27,0,16)),.65):return false
			if not await walk(yard(Vector3(-22,0,-8)),.85):return false
		if not await walk(yard(Vector3(-9,0,-10)),.85):return false
		return await stroll(6,-10)
	await capture("68-night")
	if w.pilot.lamp:await tap(KEY_F)
	if not await rest("sunrise"):return false
	if not verify(w.net.event_in()<=120. and w.net.event_in()>100.,"Storm warning interrupts an unattended shift"):return false
	await capture("68-warning")
	if not await rest("sunrise"):return false
	var f:Dictionary=w.daylight.forecast(w,furnace)
	var grid:Dictionary=w.net.forecast(furnace,0.,w.sunlight)
	print("DAWN  ",f.lit,"/",f.panels,"  ",grid.generation," kW")
	if not verify(w.pilot.reserve>=2399. and f.lit*2>=f.panels and grid.generation>0.,"Sunrise with full EVA reserve"):return false
	account("LIGHT")
	await capture("69-sunrise")
	return await reload()

func minerals()->bool:
	if not await stroll(18,-24):return false
	if not await harvest("basalt",6):return false
	if not await harvest("silica",1):return false
	return await pit_stop()

func feed()->bool:
	if not await exit_hearth():return false
	if not await walk(yard(Vector3(-9,0,-10)),.85):return false
	if not await stroll(6,-10):return false
	if not await cargo(store,"basalt",6,false):return false
	if not await cargo(store,"silica",1,false):return false
	account("FEED")
	return true

func assembly()->bool:
	if not await foundry():return false
	rig()
	if store==0 and not await workshop():return false
	var args:=OS.get_cmdline_user_args()
	if "--from-home" not in args and "--from-orders" not in args and not await dispatch():return false
	if "--through-orders" in args:return true
	if "--from-home" not in args and not await minerals():return false
	if "--through-home" in args:return true
	return await feed()

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await assembly())
