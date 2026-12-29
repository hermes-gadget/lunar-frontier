extends "res://tests/frontier/outline_controls.gd"
## Exercise one full order with several production methods, then compare an
## actual press running on a metered local grid against its nameplate.
const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")

func _select(id:String)->bool:
	var b=w.book
	var index:int=b.rows.find_custom(func(e):return e.id==id)
	if not verify(index>=0,b.page+" offers "+id):return false
	b.choose(index)
	b._reveal()
	return true

func _row(id:String)->bool:
	if not _select(id):return false
	await tap(KEY_ENTER)
	return true

func _report(label:String)->void:
	var b=w.book
	b.queue_redraw()
	await wait(4)
	await capture(label)
	var canvas:=Rect2(Vector2.ZERO,b.span).grow(1.)
	for t in b.cap_texts:
		if not canvas.encloses(Rect2(t.x,t.y-b.strong.get_ascent(t.px),t.w,b.strong.get_height(t.px))):
			verify(false,label+" offscreen "+t.s)
	verify(find_action(b).has_area(),label+" has a visible decision")

func find_action(b)->Rect2:
	for area in b.areas:
		if area.id=="apply":return area.rect
	return Rect2()

func _alternatives()->void:
	var b=w.book
	w.sandbox=false
	w.career.era=0
	verify(Forecast.choices(w,"tiles")==["field_tiles"],"Before Foundations the only tile method is the suit")
	w.career.era=1
	verify("reinforced" not in Forecast.choices(w,"frame"),"Locked alternatives stay out of comparisons")
	var order:={"design":"press","n":1}
	b.open("plan",order)
	if not verify(b.current().details.plan.missing=={"ore":5,"basalt":1},"A new press needs five iron and one basalt by hand"):return
	var baseline:Dictionary=b.current().details.plan
	await tap(KEY_ENTER)
	var pinned:Dictionary=w.pilot.checklist.duplicate(true)
	b.change_tab(2)
	if not await _row("field_tiles"):return
	if not verify(b.page=="method_review" and b.current().id=="auto","Compare within the original order"):return
	if not _select("tiles"):return
	var candidate:Dictionary=b.current().details.plan
	verify(candidate.runs.get("tiles")==1 and candidate.runs.get("field_frame")==2 and candidate.runs.get("field_wire")==1,"Reprice the whole bill including the other suit branches")
	verify(not candidate.missing.has("basalt") and candidate.missing.ore>baseline.missing.ore,"Industrial iron tiles change the mineral bill")
	verify(b.current().details.rates.ready==0 and b.current().details.rates.meters==0,"Missing plant cannot claim capacity or observed output")
	await _report("01-iron")
	await tap(KEY_ESCAPE)
	verify(b.page=="plan" and b.tab==2 and b.current().id=="field_tiles" and b.context==order,"Back preserves the original quote and process")
	await tap(KEY_ENTER)
	if not await _row("basalt_tiles"):return
	if not verify(b.page=="plan" and b.tab==0 and b.context.get("preferred")=={"tiles":"basalt_tiles"},"Apply to the open plan only"):return
	verify(b.current().details.plan.runs.get("basalt_tiles")==1 and w.pilot.checklist==pinned,"A comparison cannot replace the pinned plan")
	await tap(KEY_ENTER)
	verify(w.pilot.checklist==b.context and not w.net.machines and not w.ops.forge and not w.pilot.cargo,"Pinning the estimate sets no jobs and spends nothing")
	var path:Array=w.RecipePath.clean(w,[b.location()])
	verify(path.size()==1 and path[0][1].get("preferred")=={"tiles":"basalt_tiles"},"Retain chosen methods through scan and save")
	b.change_tab(2)
	if not await _row("basalt_tiles"):return
	if not await _row("auto"):return
	verify(b.page=="plan" and not b.context.has("preferred") and b.current().details.plan.runs==baseline.runs,"Automatic restores the usable field chain")
	b.close()

func _meter()->void:
	w.sandbox=true
	var uid:=_build([piece("solar",Vector3.BACK*12.),piece("press")],[{"kind":"power","a":0,"b":1,"filter":"","tier":1,"via":[]}])
	if not uid:return
	var id:=uid+1
	var m:Dictionary=w.net.machines[id]
	verify(w.net.configure(id,"press")=="","Install the frame die")
	w.net.step(10.)
	verify(w.net.deposit(id,"ore",2)==2,"Supply one actual batch")
	w.net.step(18.)
	w.net.step(8.,0.)
	var rates:=Forecast.rates(w,"press","frame")
	verify(is_equal_approx(rates.nominal,60./18.) and is_equal_approx(rates.rated,60./18.),"One local press is rated for 3.33 frames/min")
	verify(is_equal_approx(rates.actual,60./36.) and rates.seconds==36. and rates.meters==1,"Meter records a single completed run in 36 s")
	verify(rates.short=="ore" and is_equal_approx(rates.need.ore,120./18.) and not rates.feed.get("ore",0),"Hand loading cannot count as steady conveyor supply")
	var b=w.book
	b.open("plan",{"item":"frame","n":12,"preferred":{"frame":"press"}})
	b.change_tab(3)
	if not _select("press"):return
	verify(b.current().details.rates.press.actual==rates.actual,"Capacity reads the physical meter")
	await capture("02-capacity")
	b.change_tab(-1)
	if not await _row("press"):return
	if not _select("press"):return
	await _report("03-rate")
	verify(m.jobs.is_empty() and m.recipe=="press","Reading the meter does not alter the press")
	b.close()

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.cargo={}
	w.pilot.load_limit=600.
	at(42.,15.)
	w.actor.warp(foundation+Vector3.FORWARD*8.+Vector3.UP*.2)
	w.book.interface_scale=1.25
	w.book.capturing=true
	w.book.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	w.book.size=Vector2(1920.,1080.)
	await _alternatives()
	await _meter()
	finish()
