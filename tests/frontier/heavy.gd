extends "res://tests/frontier/survey_drive.gd"
## Final Heavy Industry delivery in the original roller yard.
func plan_shipment()->bool:
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("shipment"):return false
	await capture("84-manifest")
	if not await pick("bill"):return false
	await close_pages()
	if not verify(w.pilot.checklist.has("shipment"),"Shipment tracked"):return false
	var goals:Dictionary=w.works.target_items(w.pilot.checklist)
	var bill:Dictionary=w.net.plan_bundle(goals,w.era(),w.works.workshop_stock(w.actor.position).total)
	print("PROGRAMME  ",goals,"   missing ",bill.missing,"   process ",bill.runs)
	return true

func control_intake()->bool:
	account("ROLLOUT")
	if not await stroll(-6,-9):return false
	if not await stroll(6,-10):return false
	if not await inspect_station(store) or not await pick("limits"):return false
	if not await pick("ore"):return false
	await capture("82-limits")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	var m:Dictionary=w.net.machines[store]
	print("LIMIT  ",m.limits,"  ",m.stock)
	if not verify(w.book.page=="limits" and m.limits.get("ore")==60,"Limit ore to one-quarter of depot"):return false
	await capture("83-intake")
	var current_ore:int=m.stock.ore
	await close_pages()
	if not await reload():return false
	m=w.net.machines[store]
	if not verify(m.limits.get("ore")==60 and m.stock.ore>=current_ore and w.net.available_space(store,"ore")==0,"Limit restored without deleting surplus"):return false
	return await plan_shipment()

func heavy_lines()->bool:
	account("STORES")
	if not await stroll(5,-4):return false
	if not await queue_at(press_id,"85-parts"):return false
	if not await stroll(6,-11):return false
	if not await queue_at(furnace,"86-metal"):return false
	if not await stroll(18,-9):return false
	if not await queue_at(mill,"87-motors"):return false
	account("PAID")
	return true

func bring_basalt()->bool:
	if not await stroll(18,-24):return false
	if not await harvest("basalt",5):return false
	print("PICKUP  ",w.actor.position,"  ",w.pilot.cargo)
	await capture("88-pickup")
	if not await walk(yard(Vector3(-7,0,-15)),.8):return false
	if not await stroll(6,-10):return false
	if not await cargo(store,"basalt",5,false):return false
	account("DELIVERY")
	return true

func checkout()->bool:
	account("START SHIFT")
	print("OUTPUT  ",w.net.machines[press_id].dispatch,"  ",w.net.machines[mill].jobs)
	await tap(KEY_TAB)
	if not await pick("grid"):return false
	await tap(KEY_DOWN)
	await capture("89-load")
	await close_pages()
	if not await rest("ready"):return false
	account("WAIT")
	print("NETWORK  ",w.net.forecast(store,180.,w.sunlight))
	return true

func dual_bank()->bool:
	if not await cargo(store,"ore",3):return false
	if not await craft("plate",1) or not await craft("wire",2):return false
	if not await stroll(5,-24):return false
	if not await harvest("silica",1):return false
	print("BANK KIT  ",w.actor.position,"  ",w.pilot.cargo)
	if not await walk(yard(Vector3(-6,0,-15)),.8):return false
	if not await stroll(-3,-11):return false
	if not await place("battery",yard(Vector3(-6,0,-8)),0,"90-bank"):return false
	var extra:=last_id
	if not await wire("power",extra,bank,"91-bridge"):return false
	await tap(KEY_ESCAPE)
	if not await inspect_station(extra) or not await pick("prime"):return false
	await capture("92-start")
	await close_pages()
	await wait(65)
	account("TWO BANKS")
	var f:Dictionary=w.net.forecast(furnace,0.,w.sunlight)
	print("BALANCE  ",f)
	return verify(f.discharge>6. and f.shed.is_empty() and w.works.power(furnace),"Both banks carry the furnace and auxiliaries through shadow")

func handover()->bool:
	account("BEFORE DELIVERY")
	if not await stroll(6,-10):return false
	if not await inspect_station(store):return false
	await capture("94-supplied")
	if not await pick("hand"):return false
	await wait(50)
	print("HANDOVER  ",w.career.era,"  ",w.career.receipts,"  ",w.book.message)
	await close_pages()
	await wait(34)
	await capture("95-water")
	if not verify(w.career.era==3 and w.career.counts.get("drive",0)>=350,"Enter Water and Air"):return false
	if not await reload():return false
	return verify(w.career.era==3 and w.career.objective(w)=="Extract lunar ice","Reopen onto the next programme")

func finish_parts()->bool:
	for i in 7:
		var m:Dictionary=w.net.machines[store]
		# An EVA warning can interrupt the last belt crossing. Walk over
		# to collect in real time once the final machine has stopped.
		if w.net.machines[mill].jobs.is_empty() and not w.net.incoming(store).is_empty():
			await face_cell()
			for j in 36:
				if w.net.incoming(store).is_empty():break
				await wait(30)
		if m.stock.get("steel",0)>=8 and m.stock.get("gear",0)>=2 and m.stock.get("motor",0)>=2:
			await capture("93-finished")
			return await handover()
		if w.pilot.reserve<=720.:
			if not await stroll(-8,-11):return false
			if not await pit_stop(true):return false
			continue
		if not await rest("ready"):return false
		account("PROGRESS")
	return verify(false,"Factory unable to deliver requested parts")

func finish_heavy()->bool:
	var args:=OS.get_cmdline_user_args()
	if "--from-bill" not in args:
		if not await control_intake():return false
		if "--through-bill" in args:return true
	if not await heavy_lines():return false
	if not await bring_basalt():return false
	if not await checkout():return false
	var f:Dictionary=w.net.forecast(store,0.,w.sunlight)
	if not verify(not f.shed.is_empty() and f.charge>1. and f.discharge==6.,"Stop a shift when the charged bank reaches its limit"):return false
	if not await dual_bank():return false
	return await finish_parts()

func exercise():
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if "--handover" in args:await close_leg(await handover());return
	if "--parts" in args:await close_leg(await finish_parts());return
	await close_leg(await finish_heavy())
