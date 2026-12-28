extends "res://tests/frontier/interface.gd"
const Mission:=preload("res://scripts/frontier/ui/mission_plate.gd")
## Seed programme milestones only. Visit the real controls on both sides
## of the flight transition without supplying stock or skipping a hold.
func check_page(era:int)->void:
	var b=w.book
	var prior:int=era-1
	w.career.receipts.append({"era":prior,"time":w.elapsed,"delivered":w.career.SHIPMENTS[prior].duplicate()})
	w.career.era=era
	w.career.refresh(w)
	w.milestone.emit("era_"+str(era))
	await wait(8)
	verify(w.visor.showing_receipt(),"Visible receipt "+str(era))
	if images:
		w.visor.cap_texts.clear()
		w.visor.capturing=true
		await capture("%02d-receipt"%era)
		w.visor.capturing=false
		var receipt:=Mission.manifest(w,era,true)
		verify(w.visor.cap_texts.any(func(t):return t.s==receipt),"Uncut receipt   "+receipt)
	await tap(KEY_ESCAPE)
	if not verify(not w.visor.showing_receipt() and not paused,"Dismiss without pause"):return
	await tap(KEY_TAB)
	await wait(4)
	if not verify(b.page=="desk" and b.current().id=="current","Open current job "+str(era)):return
	var has_flight:bool=b.rows.any(func(e):return e.id=="flight")
	var has_bill:bool=b.rows.any(func(e):return e.id=="plan_due")
	var has_receipt:bool=b.rows.any(func(e):return e.id=="handover")
	verify(has_flight==(era in [7,8]) and has_flight!=has_bill and has_bill==has_receipt,"Shipment or flight, never both")
	var saved:Dictionary=w.pilot.cargo.duplicate()
	await capture("%02d-order"%era)
	if images:
		for e in b.rows:verify(find_box("row/"+e.id).has_area(),"Displayed action "+e.id)
	if has_flight:
		if not await pick("flight"):return
		verify(b.page=="port" and b.context.get("checklist",false) and not w.port.in_flight(),"Review missing pad without issuing launch")
		await capture("%02d-hold"%era)
		await tap(KEY_ESCAPE)
		verify(b.page=="desk" and b.current().id=="flight","Return to flight action")
	else:
		await tap(KEY_DOWN)
		verify(b.current().id=="plan_due","Quantities available before opening plan")
		if era in [2,9]:await capture("%02d-dispatch"%era)
		await tap(KEY_ENTER)
		await wait(6)
		verify(b.page=="plan" and b.context.get("shipment")==era,"Trace actual order")
		if era==2:await capture("02-parts")
		await tap(KEY_ESCAPE)
		verify(b.page=="desk" and b.current().id=="plan_due","Restore plan action")
	verify(w.pilot.cargo==saved and w.career.deliveries.is_empty(),"Advice withdraws nothing")
	if era==4:
		var pin:Dictionary=w.pilot.pin.duplicate()
		w.map._received("survey_settle")
		if not await pick("journal"):return
		verify(not b.visible and w.map.visible and w.map.journal.active,"Journal from Orders")
		await wait(5)
		await capture("04-journal")
		verify(w.pilot.pin==pin,"Reading does not move a pin")
		await tap(KEY_ESCAPE)
		await tap(KEY_ESCAPE)
		verify(not w.map.visible,"Back through journal and atlas")
	else:b.close()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:
		w.book.interface_scale=scale
		w.visor.interface_scale=scale
	await wait(30)
	for era in range(2,10):
		await check_page(era)
		if failures:break
	finish()
