extends "res://tests/frontier/order_routes.gd"
## Exercise the construction totals independently of route deployment.
## All temporary quotes and flight scenarios leave the pilot's cargo alone.
const Bill:=preload("res://scripts/frontier/orbit/construction_bill.gd")

func receipts()->void:
	var o=w.orbit
	var before:Dictionary=o.snapshot().duplicate(true)
	var initial:=Bill.quote(o)
	verify(initial.sections==5 and initial.modules.size()==11,"Minimum modules and all five sections")
	verify(initial.lunar.flight_ribs==68 and initial.lunar.water==88 and initial.lunar.air==40,"Ribs and tank cells across two sites")
	verify(initial.items.flight_ribs.station==54 and initial.items.flight_ribs.ship==14,"Split shared parts")
	verify(initial.batches=={"float":3,"draw":3,"spindle":4,"drift":1},"Pool intermediate products before rounding batches")
	verify(initial.items.apex_glass.spare==2 and initial.items.hollow_fibre.spare==2,"Keep the lab yield")
	verify(initial.lunar.helium==9 and initial.lunar.resin==3 and initial.lunar.argon==3,"Supply the laboratory and engine tests")
	for key in Bill.PRODUCTS:verify(key not in initial.lunar,"Make "+key+" at Cairn")
	verify(o.snapshot()==before and w.port.freight.stock.is_empty(),"A preview cannot manifest a product")
	var manifest:Dictionary=o.dry()
	manifest.flight_ribs=4
	manifest.apex_glass=1
	o.bulk.water=8
	var shuttle:={"phase":"climb","recall":false,"load":{"loose":{"flight_ribs":2},"boxed":{"flight_ribs":3},"bulk":{"water":18}}}
	o.routes.fleet[2001]=shuttle
	var moving:=Bill.quote(o)
	verify(moving.lunar.flight_ribs==59 and moving.lunar.water==62,"Count racks, boxes, loose goods and liquid exactly once")
	verify(moving.items.flight_ribs.flight==5 and moving.batches.float==2,"Inbound and saved laboratory work")
	shuttle.phase="approach"
	verify(Bill.quote(o)==moving,"Approach still owns the same load")
	shuttle.recall=true
	verify(Bill.quote(o).lunar.flight_ribs==64,"A recall removes its cargo from the estimate")
	shuttle.recall=false
	shuttle.phase="lower"
	verify(Bill.quote(o).lunar.water==80,"A return trip cannot supply Cairn")
	o.routes.fleet.clear()
	manifest.clear()
	o.bulk.clear()
	o.trade.jobs[10]={"key":"draw","stage":"waiting","repeat":true}
	verify(Bill.quote(o)==initial,"An unfunded repeating job grants no discount")
	o.trade.jobs[10].stage="working"
	var running:=Bill.quote(o)
	verify(running.items.hollow_fibre.work==3 and running.batches.draw==2 and running.lunar.helium==8,"Only one paid cycle is expected")
	o.trade.jobs[10].stage="ready"
	verify(Bill.quote(o)==running,"Do not count a blocked order twice")
	o.trade.jobs.clear()
	o.station.project={"piece":{"kind":"gantry"}}
	o.voyage.job={"section":0}
	var paid:=Bill.quote(o)
	verify(paid.sections==4 and paid.modules.size()==10 and paid.lunar.flight_ribs==42,"Exclude both escrowed builds")
	verify(not paid.items.has("drift_meter") and paid.batches.spindle==2,"Skip their nested orders too")
	o.station.project={}
	o.voyage.job={}
	o.voyage.sections=1
	verify(Bill.quote(o).items.flight_ribs.ship==0,"A mounted keel stays mounted")
	o.voyage.sections=0
	manifest.flight_ribs=100
	verify(not Bill.quote(o).lunar.has("flight_ribs"),"Surplus does not create negative freight")
	manifest.clear()
	verify(o.snapshot()==before and Bill.quote(o)==initial,"Cancellation restores original estimate")

func row_select(id:String)->bool:
	var b=w.book
	for i in b.rows.size():
		if b.rows[i].id==id:
			b.choose(i)
			b._reveal()
			await wait(4)
			return true
	return verify(false,"Find "+id+" on "+b.page)

func display_bill()->void:
	var b=w.book
	var inventory:Dictionary=w.pilot.cargo.duplicate()
	var before:Dictionary=w.orbit.snapshot().duplicate(true)
	w.career.era=4
	b.open("haul")
	verify(not b.tabs.has("Orbital cargo"),"Keep the earlier orders simple")
	b.close()
	w.career.era=5
	w.career.refresh(w)
	b.open("orders")
	if not await row_select("haul"):return
	await tap(KEY_ENTER)
	await wait(6)
	if not verify(b.page=="haul" and b.tabs.has("Orbital cargo"),"Surface estimate offers a separate construction manifest"):return
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await wait(5)
	if not verify(b.current().id=="cargo/overview","Open by gamepad"):return
	await read_goal("01-balance")
	if not await row_select("cargo/flight_ribs"):return
	var info:=await read_goal("02-frames")
	verify(info.contains("68 due") and info.contains("Cairn modules") and info.contains("Halcyon sections"),"Both destinations on one illustrated page")
	if not await click("apply"):return
	await wait(6)
	verify(b.page=="plan" and b.context.get("item")=="flight_ribs" and b.quantity()==68,"Plan the displayed shortage")
	b.back()
	await wait(5)
	verify(b.page=="haul" and b.current().id=="cargo/flight_ribs","Return to the reviewed part")
	if not await click("aux"):return
	await wait(4)
	verify(b.page=="sources" and b.context.get("item")=="flight_ribs","Find existing parts")
	b.back()
	await wait(5)
	if not await row_select("cargo/hollow_fibre"):return
	await read_goal("03-laboratory")
	if not await row_select("cargo/water"):return
	w.orbit.bulk.water=16
	b.invoke("cargo/water",false)
	verify(b.page=="haul" and b.current().details.orbital.due==72,"Requote an altered tank before opening the plan")
	await wait(5)
	await read_goal("04-tanks")
	w.orbit.bulk.clear()
	b.close()
	w.career.era=8
	b.open("orders")
	b.change_tab(1)
	if not verify(b.tabs[b.tab]=="Flight","Find the Mars flight plan"):return
	if not await row_select("haul"):return
	if not await click("next/compare"):return
	await wait(5)
	if not verify(b.page=="haul","Reach the construction estimate from Flight"):return
	b.change_tab(1)
	verify(b.current().id=="cargo/overview","The construction list remains available during Mars")
	b.close()
	verify(before==w.orbit.snapshot() and inventory==w.pilot.cargo,"No flights, transfers or work orders from inspection")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	w.set_physics_process(false)
	w.book.interface_scale=1. if "--standard" in OS.get_cmdline_user_args() else 1.25
	receipts()
	await display_bill()
	finish()
