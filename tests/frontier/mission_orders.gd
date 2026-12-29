extends "res://tests/frontier/panel_metrics.gd"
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
	var desk:Dictionary=await sample_panel("%02d-order"%era)
	verify(not desk.texts.any(func(t):return t.s.ends_with("…")),"All desk instructions fit at era %d"%era)
	if era==7:
		verify(desk.texts.any(func(t):return t.s==b.current().note and "%d m"%int(w.port.RANGE) in t.s),"Visible service radius on the active order")
	var last:=Mission.manifest(w,era)
	verify(not desk.texts.any(func(t):return t.s==last),"Desk excludes the previous shipment "+last)
	if era<=6:
		var task:=Mission._task(b,w.career.current_topic,w.career.advice(w))
		verify(not task.is_empty() and desk.texts.any(func(t):return t.s==task.category),"Draw current task "+w.career.current_topic)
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
		if era==3:
			var water:=await sample_panel("03-parts")
			verify(water.texts.any(func(t):return "Inez" in t.s) and water.texts.any(func(t):return "Crew" in t.s),"Price the extra kit from Crew before committing sterile water")
			verify(not water.texts.any(func(t):return t.s.ends_with("…")),"Show the complete kit destination on the parts preview")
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

# Watch the running desk update without another Tab. Only this fixture
# seeds the survey and shipped parts. Live handovers are tested separately.
func partial_stock()->void:
	var b=w.book
	w.career.era=2
	w.career.receipts=[{"era":1,"time":w.elapsed,"delivered":w.career.SHIPMENTS[1].duplicate()}]
	w.net.produced.iron=10
	w.career.refresh(w)
	await tap(KEY_TAB)
	if not verify(b.page=="desk" and b.current().id=="current","Return to the next open job"):return
	await focus_screen("rover","kestrel","ASSEMBLY")
	w.works._install({"kind":"kestrel","pos":w.geo.ground(Vector2(-15,-10)),"yaw":0,"color":0})
	await focus_screen("survey","drive","FIELD SURVEY")
	w.career.counts.drive=350
	for n in [2,8]:
		w.career.deliveries={"steel":n,"gear":1}
		var page:=await focus_screen("partial-"+str(n),"shipment","SHIPPED   /   REQUIRED")
		for item in w.career.demand():
			var amount:="%d / %d"%[w.career.deliveries.get(item,0),w.career.demand()[item]]
			verify(page.texts.any(func(t):return t.s==amount),"Amount sent   "+item+"   "+amount)
		verify(b.current().note.begins_with("%d / 12 shipped"%(n+1)),"Active shipment summary")
	verify(Mission.manifest(w,2,true)=="12 frames · 8 tiles","Historical receipt unchanged")
	b.close()

func focus_screen(label:String,topic:String,heading:String)->Dictionary:
	w.career.refresh(w)
	await wait(60)
	var page:=await sample_panel(label)
	verify(w.book.current().details.get("topic")==topic,"Keep active row on "+topic)
	verify(page.texts.any(func(t):return t.s==heading),"Visible "+heading)
	verify(not page.texts.any(func(t):return t.s.ends_with("…")),"Complete parts list on "+label)
	verify(not page.texts.any(func(t):return "Foundations" in t.s or "12 frames" in t.s or "8 tiles" in t.s),"No previous totals on "+label)
	await capture(label)
	return page

# The field has a different caption path from the flight downlink.
# Pause the radio with the same panels that hide the visor, then reconnect
# near the end of the real clip. A restore must not reset the reading time.
func shipment_replies()->void:
	var tx=w.channel
	var v=w.visor
	tx.clear_channel()
	for era in [1,4,5]:
		var id:String=w.career.SHIPMENT_CALLS[era]
		w.book.open("desk")
		verify(tx.offer(id) and not tx.offer(id),"One queued acknowledgement "+id)
		await wait(4)
		verify(tx.current.is_empty() and tx.pending==[id],"Wait until the book closes "+id)
		w.book.close()
		await wait(6)
		if not verify(tx.current==id and v.caption.contains(tx.LINES[id]) and v.radio_t>0.,"Show the spoken reply "+id):return
		if era==4:w.map.open()
		else:w.book.open("desk")
		await wait(3)
		var held:Dictionary=tx.snapshot()
		var left:float=v.radio_t
		await wait(12)
		verify(tx.stream_paused and tx.snapshot()==held and v.radio_t==left,"Panel pauses speech and its caption "+id)
		if w.map.visible:w.map.back()
		else:w.book.close()
		await wait(3)
		verify(not tx.stream_paused and v.radio_t<left and v.radio_t>0.,"Resume the same caption "+id)
		var duration:float=tx.stream.get_length()
		tx.tick(duration-tx.ago-.25,true)
		tx.restore(tx.snapshot())
		await wait(4)
		var remaining:float=maxf(5.,duration)-tx.ago
		verify(tx.current==id and v.radio_t>0. and absf(v.radio_t-remaining)<.04,"Caption follows the restored word position "+id)
		await wait(60)
		verify(tx.current.is_empty() and tx.played.has(id) and not tx.offer(id),"One completed call "+id)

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
	if not failures:await shipment_replies()
	if not failures:await partial_stock()
	finish()
