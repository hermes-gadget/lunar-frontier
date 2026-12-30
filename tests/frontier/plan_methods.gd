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

func _batch_totals()->void:
	var b=w.book
	w.sandbox=false
	w.career.era=3
	for have in [0,2]:
		w.pilot.cargo={"filter":have} if have else {}
		b.open("plan",{"design":"purifier","n":1,"portable":true})
		if not _select("chain/filter/filter"):return
		var entry:Dictionary=b.current()
		var count:=1 if have else 2
		var expected:="1 batch makes 2" if have else "2 batches make 4"
		verify(entry.details.node.runs==count and entry.details.node.n==3,"Filter batches round up after local stock")
		verify(entry.readout=="%d short"%(3-have) and expected in entry.note and "Suit" in entry.note,"Bill separates shortfall, batches and output")
		await _report("purifier-%d"%have)
		b.change_tab(2)
		if not _select("field_filter"):return
		verify(b.current().readout==("1 batch" if have else "2 batches"),"Processes counts suit batches explicitly")
		b.close()
	w.pilot.cargo={}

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

func _without_workshop()->void:
	var b=w.book
	var stay:Dictionary=w.pilot.checklist.duplicate(true)
	var marker:Dictionary=w.pilot.pin.duplicate(true)
	var focus:String=w.job_design
	b.open("plan",{"item":"frame","n":3,"preferred":{"frame":"press"}})
	b.change_tab(2)
	if not _select("press"):return
	verify(b.current().aux=="View design" and b.current().verb=="Compare methods","An unbuilt maker offers its design without replacing method comparison")
	await _report("process-design")
	await tap(KEY_X)
	verify(b.page=="build" and b.current().id=="press","View the actual press and its construction cost")
	await tap(KEY_ESCAPE)
	verify(b.page=="plan" and b.tab==2 and b.current().id=="press","Back restores the same process and tab")
	verify(not w.net.machines and w.pilot.checklist==stay and w.pilot.pin==marker and w.job_design==focus,"Looking up a machine cannot build, spend, redirect or change the current job")
	b.close()


func _away_from_workshop(id:int)->void:
	var b=w.book
	var m:Dictionary=w.net.machines[id]
	var stay:Dictionary=w.pilot.checklist.duplicate(true)
	var stock:Dictionary=w.pilot.cargo.duplicate(true)
	var jobs:Array=m.jobs.duplicate(true)
	w.actor.warp(foundation+Vector3.FORWARD*63.+Vector3.UP*.2)
	b.open("plan",{"item":"frame","n":12,"preferred":{"frame":"press"}})
	b.change_tab(2)
	if not _select("press"):return
	var row:Dictionary=b.current().details.staging
	verify(row.reason=="no_maker" and not row.site and not row.runs and row.nearest.id==id,"Distant unit is a direction only")
	verify(b.current().aux=="Pin machine" and b.current().verb=="Compare methods","Guide beside the process")
	await _report("process-distant")
	var labels:=PackedStringArray()
	for line in b.cap_texts:labels.append(line.s)
	var text:=" ".join(labels)
	verify("Nearest machine %03d"%id in text and "within 22 m" in text,"Name the matching machine and the planning radius at 125 percent")
	var label:String=preload("res://scripts/frontier/geo/sounding.gd").distance(w.actor.position.distance_to(m.pos))
	verify(label+" away" in text,"Use the visor range for this exact machine")
	var sheet=preload("res://scripts/frontier/ui/process_sheet.gd")
	var reading:Dictionary=row.duplicate(true)
	reading.nearest.metres=22.1
	verify("Step closer" in sheet.summary(w,reading),"Avoid suggesting a rounded 22 m is inside")
	reading.nearest.metres=294.26
	verify("294 m away" in sheet.summary(w,reading),"Round once for nearby sites")
	reading.nearest.metres=1264.8
	verify("1.26 km away" in sheet.summary(w,reading),"Use visor kilometres at remote sites")
	await tap(KEY_X)
	verify(not b.visible and w.pilot.pin.get("site")==id and w.pilot.pin.pos==m.pos,"Pin only by explicit field control")
	verify(w.pilot.checklist==stay and w.pilot.cargo==stock and m.jobs==jobs,"Directions cannot assign a job or draw remote supplies")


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
	# Two runs of the press need four of the pilot's five pieces of ore.
	# The current stock estimate must neither reserve them nor count the
	# promised output of either run as a second source.
	await tap(KEY_ESCAPE)
	w.net.step(2.,1.)
	w.pilot.cargo={"ore":5}
	var pin:Dictionary=w.pilot.checklist.duplicate(true)
	b.rebuild(false)
	if not _select("press"):return
	var row:Dictionary=b.current().details.staging
	verify(row.site==id and row.runs==2 and row.planned==11,"Only two additional runs fit the shared stock")
	verify(row.missing==1 and row.item=="ore" and row.available==5 and row.transfer=={"ore":4},"Show the next shortfall and the actual transfer")
	verify(b.current().aux=="Find stock" and b.current().verb=="Compare methods","Keep comparisons next to the shortage")
	await _report("process-stock")
	var labels:=PackedStringArray()
	for line in b.cap_texts:labels.append(line.s)
	var shown:=" ".join(labels)
	verify("2 of 11 covered" in shown and "Bring 4 × Iron breccia to machine %03d"%id in shown,"Visible diagram names the funded share and destination")
	verify("5 × Iron breccia available" in shown and "1 more for run 3" in shown,"Printed shortage explains the next run on the compact page")
	await tap(KEY_X)
	verify(b.page=="sources" and b.context.item=="ore","Find stock opens the matching ingredient")
	await tap(KEY_ESCAPE)
	verify(b.page=="plan" and b.tab==2 and b.current().id=="press","Back keeps the original process")
	verify(m.jobs.is_empty() and w.pilot.cargo=={"ore":5} and pin==w.pilot.checklist,"Review leaves queue, stock and pinned plan alone")
	b.close()
	await _away_from_workshop(id)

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
	await _batch_totals()
	await _alternatives()
	await _without_workshop()
	await _meter()
	finish()
