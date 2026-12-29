extends "res://tests/frontier/turnaround.gd"
## Return to the workshop after departure. Use the optional surface
## shipment, leave the flight record alone and check the next contract.
func surface_order()->bool:
	rig()
	if w.actor.comfortable and not await out_to_work():return false
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("surface"):return false
	if not verify(w.book.tab==1 and w.book.current().details.quote.near,"Use the handover at the workshop"):return false
	await capture("146-offer")
	if not await pick("shipment") or not await pick("bill"):return false
	await close_pages()
	if not verify(w.pilot.checklist.get("shipment")==9,"Track the full contract after departure"):return false
	var due:Dictionary=w.career.outstanding()
	var plan:Dictionary=w.net.plan_bundle(due,w.era(),w.works.workshop_stock(w.actor.position).total)
	print("SURFACE  ",due,"   ",plan.runs,"   missing ",plan.missing)
	if not await queue_at(furnace,"147-billets"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"148-extrusion"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(10,-11) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if w.career.surface_slot==1:
		if not await order_batch(mill,"blade",plan.runs.blade,"149-blades"):return false
	elif not await queue_at(mill,"149-chassis"):return false
	return await reload()

func move_blocks()->bool:
	# The press serves two decks but the furnace only has a belt from the
	# lower one. Use the real upstairs aisle to carry the split output.
	for i in 12:
		if w.net.machines[press_id].jobs.is_empty() and w.ops.stock(storehouse).get("block",0)>0:break
		if not await rest("5"):return false
	if not await out_to_work():return false
	if not await inspect_station(furnace) or not await pick("config"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await capture("152-firebrick")
	await close_pages()
	var qty:int=w.ops.stock(storehouse).get("block",0)
	if qty:
		if not await deck_stock({"block":qty}):return false
		if not await stroll(6,-10) or not await cargo(store,"block",qty,false):return false
	for i in 5:
		if w.career.handover(w).missing.is_empty():return true
		if not await rest("1"):return false
	return verify(w.career.handover(w).missing.is_empty(),"Receive the last factory parts on the right floor")

func file()->bool:
	rig()
	var history:Array=w.port.history.duplicate(true)
	var due:Dictionary=w.career.outstanding()
	var current:int=w.career.contract
	if not await back_to_air():return false
	if w.career.surface_slot==1:
		if not await move_blocks():return false
	else:
		if not await work_shift("SURFACE",24,true):return false
		if not await out_to_work():return false
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("surface"):return false
	var quote:Dictionary=w.book.current().details.quote
	print("READY  ",quote.id,"   ",quote.giving,"    ",quote.missing)
	if not verify(quote.giving==due and quote.missing.is_empty(),"Only the requested parts will be taken"):return false
	await capture("150-contract")
	var carried:Dictionary=w.pilot.cargo.duplicate()
	var sent:Dictionary=w.career.deliveries.duplicate()
	var depot:Dictionary=w.net.machines[store].stock.duplicate()
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="handover" and w.book.current().id=="send","Review the offered shipment"):return false
	if not verify(w.book.context.offer.receipt.paid==due and w.career.contract==current,"Show the exact order before accepting"):return false
	if not verify(w.career.deliveries==sent and w.pilot.cargo==carried,"No early handover from the pack"):return false
	for item in due:
		if not verify(w.net.machines[store].stock.get(item,0)>=depot.get(item,0),"Depot keeps "+item+" until confirmation"):return false
	await capture("150-dispatch")
	await pad(JOY_BUTTON_A)
	await wait(14)
	if not verify(w.career.contract==current+1 and w.career.deliveries.is_empty() and w.pilot.checklist.is_empty(),"Close the contract and clear its pin"):return false
	await capture("151-next")
	await close_pages()
	if not await reload():return false
	return verify(w.career.era==9 and w.career.contract==current+1 and w.career.outstanding()!=due and w.port.history==history,"New order and undisturbed orbital record after reload")

func exercise()->void:
	if not await join_campaign():finish();return
	if not verify(w.career.era==9 and w.port.flights==3 and not w.sandbox,"Independent surface service"):finish();return
	if "--hand-in" in OS.get_cmdline_user_args():await close_leg(await file())
	else:await close_leg(await surface_order())
