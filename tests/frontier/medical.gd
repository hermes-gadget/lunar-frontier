extends "res://tests/frontier/shields.gd"
## Build a staffed recovery room from a field cartridge and machine-made
## parts. The purifier shares the same water supply as the oxygen line.

func price_recovery()->bool:
	if not await cargo(store,"ore",2) or not await craft("cartridge",1):return false
	if not await cargo(store,"basalt",1) or not await craft("seal",1):return false
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("crew/2"):return false
	if not verify(w.book.current().id=="infirmary","Noor's missing room on the crew page"):return false
	await pad(JOY_BUTTON_A)
	if not await pick("bill"):return false
	await close_pages()
	if not verify(w.pilot.checklist.get("suite")=="infirmary","Track the room and recovery cot together"):return false
	var estimate:=price_lab()
	if not verify(estimate.missing.is_empty(),"Production inputs for the infirmary"):return false
	if not await stroll(5,-10) or not await queue_at(furnace,"01-smelt"):return false
	if not await stroll(5,-6) or not await queue_at(press_id,"02-fabric"):return false
	if not await stroll(6,-10) or not await stroll(18,-10) or not await stroll(18,-21):return false
	wash=w.works.nearest("purifier",origin)
	if not await queue_at(wash,"03-gauze"):return false
	if not await stroll(24,-21.5) or not await order_batch(mill,"medical",1,"04-medical"):return false
	return await reload()

func pack_list(label:String)->bool:
	await tap(KEY_I)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(w.book.tab==2 and w.book.current().get("id")=="collect","Tracked parts at the top of Nearby"):return false
	var receipt:Dictionary=w.book.current().quote
	if not verify(not receipt.parts.is_empty(),"Matching stock within reach"):return false
	print("LOCAL PACKING  ",receipt)
	await capture(label)
	var previous:float=w.pilot.load_kg()
	await pad(JOY_BUTTON_A)
	if not verify(is_equal_approx(w.pilot.load_kg(),previous+receipt.kg),"Pack only the quoted load"):return false
	await close_pages()
	return true

func fill_order()->bool:
	wash=w.works.nearest("purifier",origin)
	if not await stroll(18,-21) or not await stroll(18,-10) or not await stroll(6,-10):return false
	if w.pilot.reserve<1200.:
		if not await stroll(-9,-11) or not await stroll(-31,-10):return false
		if not await pit_stop(true,true):return false
	for i in 6:
		var due:Dictionary=w.career.Supply.shortfall(w.works.target_items(w.pilot.checklist),w.works.available(w.actor.position))
		print("ROOM  ",due,"  wash ",w.net.machines[wash].status,"  press ",w.net.machines[press_id].status,"  assembler ",w.net.machines[mill].status,"  suit ",w.pilot.reserve)
		if due.is_empty():break
		if not await rest("ready"):return false
		if w.pilot.reserve<400.:break
	account("RECOVERY")
	var kit:Dictionary=w.works.target_items(w.pilot.checklist)
	if not await pack_list("04-packing"):return false
	var remaining:Dictionary=w.career.Supply.shortfall(kit,w.pilot.cargo)
	if not remaining.is_empty():
		# Without the reclaimed stock the final frame is still upstairs.
		if not verify(remaining=={"frame":1},"Only the reserve frame is upstairs"):return false
		if not await stroll(-10,-10) or not await stroll(-10,6):return false
		if not await stroll(5,6) or not await stroll(15,6) or not await stroll(15,17) or not await stroll(23,17):return false
		var deck:Vector3=w.works.sites[storehouse].pos
		if not await walk(deck+Vector3.BACK*3.5,.37,false) or not await pack_list("04-upstairs"):return false
		if not await stroll(23,17) or not await stroll(15,17) or not await stroll(15,6):return false
		if not await stroll(5,6) or not await stroll(-10,6) or not await stroll(-10,-10):return false
	print("HABITAT KIT  ",w.pilot.cargo,"   ",w.pilot.load_kg()," kg  air ",w.pilot.reserve)
	if not verify(w.career.Supply.shortfall(w.works.target_items(w.pilot.checklist),w.pilot.cargo).is_empty(),"All pieces in pack"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if not "--wait" in args and not await price_recovery():await close_leg(false);return
	if "--order" in args:await close_leg(true)
	else:await close_leg(await fill_order())
