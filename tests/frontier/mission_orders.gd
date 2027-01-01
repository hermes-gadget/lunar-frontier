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
	if era==4:
		verify(w.item("oxygen_pack")=="Oxygen cartridge" and w.item("cartridge")=="Gas cartridge","Separate suit and cabin cartridges")
		verify(Mission.manifest(w,era,true)=="6 water · 3 O₂ cartridges","Identify the delivered suit cartridges on the compact receipt")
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
	var link:="gateway" if era==7 else "voyage"
	var has_flight:bool=b.rows.any(func(e):return e.id==link)
	verify(not b.rows.any(func(e):return e.id in ["flight","flight_receipt"]),"Only current programme controls")
	var has_bill:bool=b.rows.any(func(e):return e.id=="plan_due")
	var has_receipt:bool=b.rows.any(func(e):return e.id=="handover")
	verify(has_flight==(era in [7,8]) and has_flight!=has_bill and has_bill==has_receipt,"Shipment or flight, never both")
	var saved:Dictionary=w.pilot.cargo.duplicate()
	var desk:Dictionary=await sample_panel("%02d-order"%era)
	verify(not desk.texts.any(func(t):return t.s.ends_with("…")),"All desk instructions fit at era %d"%era)
	if era in [3,5]:
		var mineral:="ice" if era==3 else "nickel"
		var marker:Dictionary=w.pilot.pin.duplicate(true)
		verify(b.current().verb=="Mining kits" and b.current().details.get("deposit")==mineral,"The active extraction order names its kit")
		if era==3:verify(desk.texts.any(func(t):return "Shallow ice" in t.s or "shallow ice" in t.s),"Distinguish the oxygen station supply")
		await tap(KEY_ENTER)
		await wait(6)
		if not verify(b.page=="seam" and b.context.get("item")==mineral and b.rows.any(func(e):return e.id=="pulse"),"Correct industrial survey one action away"):return
		verify(w.pilot.pin==marker and w.pilot.cargo==saved,"Advisory until the player chooses a survey or a packing list")
		await capture("%02d-kits"%era)
		await tap(KEY_ESCAPE)
		await wait(6)
		if not verify(b.page=="desk" and b.current().id=="current","Back restores the active order"):return
	if era==7:
		verify(b.current().details.topic=="cairn/spine" and desk.texts.any(func(t):return t.s=="GATEWAY   /   CAIRN"),"First station job on Gateway desk")
		verify(desk.texts.any(func(t):return "nested frames" in t.s),"Display pressure spine materials")
	if era==8:
		verify(b.current().details.topic=="voyage/0" and desk.texts.any(func(t):return t.s=="HALCYON   /   MARS TRANSFER"),"Start with Halcyon assembly")
		verify(desk.texts.any(func(t):return "Assemble the next section" in t.s),"Shipyard comes before fuel")
		verify(not desk.texts.any(func(t):return t.s in ["Qualification","Liquid oxygen","Tanker flight set"]),"The shipyard does not show qualification cargo")
	var last:=Mission.manifest(w,era)
	verify(not desk.texts.any(func(t):return t.s==last),"Desk excludes the previous shipment "+last)
	if era<=6:
		var task:=Mission._task(b,w.career.current_topic,w.career.advice(w))
		verify(not task.is_empty() and desk.texts.any(func(t):return t.s==task.category),"Draw current task "+w.career.current_topic)
	await capture("%02d-order"%era)
	if images:
		for e in b.rows:verify(find_box("row/"+e.id).has_area(),"Displayed action "+e.id)
	if has_flight:
		if not await pick(link):return
		var mode:="programme" if era==7 else "voyage"
		var first:="cairn/spine" if era==7 else "overview"
		if not verify(b.page=="orbit" and b.context.get("mode")==mode and b.current().get("id")==first,"Open "+mode+" from Orders"):return
		await capture("%02d-hold"%era)
		if not await pick("cairn/spine" if era==7 else "section/0"):return
		verify(b.current().get("id")==("plan/spine" if era==7 else "supply"),"Review the first bill before spending")
		await tap(KEY_ESCAPE)
		await tap(KEY_ESCAPE)
		if not verify(b.page=="desk" and b.current().id==link,"Restore the orbital shortcut"):return
		if not await pick("port"):return
		verify(b.page=="port" and b.rows.any(func(e):return e.id=="info"),"Missing pad explained from the desk")
		if not await pick("voyage"):return
		verify(b.page=="orbit" and b.context.get("mode")=="voyage","Reach the shipyard through Spaceport")
		await tap(KEY_ESCAPE)
		await tap(KEY_ESCAPE)
		verify(b.page=="desk" and b.current().id=="port" and not w.port.in_flight() and not w.orbit.voyage.job,"Inspecting orders neither launches nor builds")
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

# Test the actual Mars desk after the third receipt. Seed readings on
# this disposable, frozen colony. mars_ship exercises the real deliveries.
func watch_panels()->void:
	var b=w.book
	w.set_physics_process(false)
	shell.set_process(false)
	w.career.era=8
	w.career.deliveries.clear()
	var v=w.orbit.voyage
	v.sections=5
	v.tickets.assign([1,2,3])
	v.auto=true
	w.port.flights=3
	w.orbit.station.life.supplied=129.95
	w.career.refresh(w)
	b.open("desk")
	var status:=await sample_panel("cairn-hold")
	verify(b.current().details.get("topic")=="voyage/3" and status.texts.any(func(t):return "129 / 300 s" in t.s),"Both watches still matter after the third receipt")
	b.choose(1)
	verify(b.current().id=="voyage" and "5 / 5" in b.current().note and "3 / 3" in b.current().note,"The yard retains all paid work")
	b.accept("apply")
	b.change_tab(1-b.tab)
	var ready:Dictionary=b.current()
	verify(ready.id=="ready" and ready.readout=="Hold","Dispatch requires a separate clearance")
	var check:int=b.rows.find_custom(func(e):return e.id=="check/3")
	if verify(check>=0,"Crew readiness row"):
		b.choose(check)
		verify("129 / 300 s" in b.current().description and b.current().readout=="Open","Show the incomplete watch")
		w.orbit.station.life.supplied=0.
		b.rebuild()
		verify(b.current().id=="check/3" and "0 / 300 s" in b.current().description,"An interruption resets the watch clock")
		b.accept("apply")
		verify(b.page=="orbit" and b.context.get("mode")=="utilities","Watch check opens operating controls")
	verify(v.fills()==3 and not v.departed and not w.port.in_flight(),"A watch fault costs no fourth tanker")
	b.close()
	# Keep the previous desk coverage for worlds without the shipyard.
	# No world or shell ticks run while its controller is absent.
	w.visor.hide()
	w.orbit.voyage=null
	await _legacy_watch()
	w.orbit.voyage=v
	w.visor.show()

func _legacy_watch()->void:
	var b=w.book
	w.career.era=8
	w.career.crew=3
	w.career.stable=129.95
	w.port.flights=1
	w.career.refresh(w)
	b.open("desk")
	b.choose(0)
	var watch:=await sample_panel("watch-progress")
	verify(watch.texts.any(func(t):return t.s=="Crew watch   ·   129 / 300 s"),"Show elapsed whole seconds even when a posting fault replaces the row timer")
	verify(watch.texts.any(func(t):return "Check specialist postings" in t.s),"Report the actual roster fault")
	b.choose(1)
	var flight:=await sample_panel("watch-checklist")
	verify(b.current().id=="flight" and flight.texts.any(func(t):return t.s=="Repeat service") and flight.texts.any(func(t):return t.s=="Liquid oxygen"),"Selecting Flight 02 still shows its cargo")
	w.port.flights=2
	w.career.stable=300.
	w.career.refresh(w)
	b.choose(0)
	b.rebuild()
	var ready:=await sample_panel("watch-complete")
	verify(b.current().details.get("topic")=="flight/mars" and ready.texts.any(func(t):return t.s=="Mars departure"),"A finished watch returns the current task to Flight 03")
	w.port.flights=3
	w.career.stable=0.
	w.career.refresh(w)
	b.rebuild()
	for i in 2:
		b.choose(i)
		var paid:=await sample_panel("watch-delivered-"+str(i))
		verify(paid.texts.any(func(t):return t.s=="FLIGHT 03   /   DELIVERED") and paid.texts.any(func(t):return t.s=="Crew watch   ·   0 / 300 s"),"A break after delivery leaves the watch on both rows")
		verify(not b.note_count and not paid.texts.any(func(t):return t.s.ends_with("…") or t.s=="Supply contract"),"No clipped instructions or fourth payload")
	verify(w.port.flights==3 and not w.port.in_flight() and w.career.stable==0.,"Reading the watch never advances time or launches")
	b.close()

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
	if not failures:await watch_panels()
	finish()
