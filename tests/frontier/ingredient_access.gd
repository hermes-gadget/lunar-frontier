extends "res://tests/frontier/interface.gd"
## Controlled, disposable inventory. Use the real Build card, production
## bill, hand tool, pack, scanner and transfer path. This is not a campaign.
const Sheet:=preload("res://scripts/frontier/ui/assembly_sheet.gd")

func _select_stock(key:String)->bool:
	var b=w.book
	var at:int=b.rows.find_custom(func(row):return row.id==key)
	if not verify(at>=0,"Find "+key+" in "+b.page):return false
	b.choose(at)
	b._reveal()
	return true

func _activate_stock(id:String)->bool:
	if images:return await click(id)
	w.book.accept(id)
	return true

func _opening(box:int)->bool:
	var b=w.book
	w.survival.select_project("hearth")
	w.pilot.preferred="basalt"
	w.wheel.seam=true
	var marker:={"id":-1,"name":"Planned home","pos":w.actor.position+Vector3.BACK*20.}
	w.pilot.pin=marker.duplicate()
	var supplies:Dictionary=w.pilot.cargo.duplicate()
	await tap(KEY_TAB)
	if not verify(b.current().id=="part/frame","First Breath orders focus the first unpaid frame"):return false
	await tap(KEY_ENTER)
	if not verify(b.page=="craft" and b.current().id=="field_frame" and b.current().verb=="Find stock","Opening order leads to available iron"):return false
	await capture("10-recipe")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="sources" and b.context.item=="ore" and b.current().id==str(box),"Controller opens the exact ore source"):return false
	verify(b.current().name=="Lost pack" and b.current().details.qty==2 and b.current().details.need==2,"Source name and both quantities")
	verify(b.current().verb=="Mark on visor" and b.current().note.contains("%03d"%box),"Outside pickup range, only mark the numbered case")
	verify(w.pilot.preferred=="basalt" and w.wheel.seam and not w.pulse and w.pilot.pin==marker,"Finding ingredients does not reset the scan or the home pin")
	await capture("11-iron-source")
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="craft" and b.current().id=="field_frame","Back restores the chosen process"):return false
	await capture("12-recipe-return")
	if not await _activate_stock("ingredient/field_frame/ore"):return false
	if not verify(b.page=="sources","Ingredient button and controller agree"):return false
	if not await pick("alternative"):return false
	verify(not b.visible and w.pilot.preferred=="ore" and w.focus.get("item")=="ore" and not w.wheel.seam,"Deliberate geological scan still searches deposits")
	await tap(KEY_C)
	if not verify(b.page=="craft" and b.current().id=="field_frame","Scan resumes the correct recipe"):return false
	await tap(KEY_ESCAPE)
	if not verify(b.page=="desk" and b.current().id=="part/frame","No phantom source page in the saved recipe path"):return false
	b.close()
	verify(w.pilot.cargo==supplies and w.pilot.pin==marker and not w.ops.forge,"No cargo, order or waypoint changes while inspecting")
	return true

func _build(box:int)->bool:
	var b=w.book
	var spare:int=w.next_id
	w.make_cache({"frame":1},w.actor.position+Vector3.BACK*16.)
	b.open("build")
	b._filter("hearth")
	if not verify(b.current().id=="hearth" and Sheet.part_action(b,"frame")=="Find","Offer a finished frame before making another"):return false
	await tap(KEY_RIGHT)
	if not verify(b.context.get("cost_item")=="frame","Select the actual construction cost"):return false
	await capture("20-build")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="sources" and b.current().id==str(spare),"Find the finished frame from Build"):return false
	if not await pick("alternative"):return false
	if not verify(b.page=="craft" and b.current().id=="field_frame","Keep the manual recipe alongside a stocked part"):return false
	b.close()
	w.remove_cache(spare)
	b.open("build")
	b._filter("hearth")
	if not verify(Sheet.part_action(b,"frame")=="Recipe","Removing the finished stock restores the recipe"):return false
	b.accept("cost/frame")
	if not verify(b.page=="craft" and b.current().id=="field_frame","Open the original Hearth recipe"):return false
	await tap(KEY_ENTER)
	if not verify(b.page=="sources" and b.current().id==str(box),"Build → Recipe leads to the lost pack"):return false
	b.close()
	return true

func _bill(box:int)->bool:
	var b=w.book
	b.open("plan",{"item":"frame","n":2,"portable":true})
	# As in bill_scanner, settle the X11 pointer warp from closing the
	# previous page before testing real hover and clicks on the next one.
	await wait(6)
	var data:Dictionary=b.current().details
	if not verify(data.plan.missing=={"ore":4} and data.offers.get("ore",{}).get("id")==box,"A distant case never reduces the quoted bill"):return false
	verify(data.pickups.is_empty() and data.offers.ore.available==2,"Two available of four needed, never a finished-part pickup")
	var scans:int=w.career.counts.get("surveys",0)
	b.accept("bill_scan/ore")
	verify(b.page=="plan" and b.visible and w.career.counts.get("surveys",0)==scans,"An old scan target cannot override Find")
	await capture("30-bill")
	if not await _activate_stock("bill_find/ore"):return false
	if not verify(b.page=="sources" and b.current().details.need==4 and b.current().details.free==2,"Bill opens the correct partial supply"):return false
	await capture("31-partial")
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="plan" and b.current().id=="bill" and b.quantity()==2,"Back restores the same bill quantity"):return false
	if not _select_stock("scan/ore"):return false
	verify(b.current().verb=="Find stock" and b.current().aux=="Scan","Keep the explicit survey on the keyboard row")
	await tap(KEY_ENTER)
	if not verify(b.page=="sources" and b.current().id==str(box),"Keyboard and pointer agree on the mineral"):return false
	await tap(KEY_ESCAPE)
	b.change_tab(1)
	if not _select_stock("chain/ore/frame/ore"):return false
	verify(b.current().verb=="Find stock" and b.current().aux=="Scan","Expanded production branch gives the same choice")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="sources" and b.current().id==str(box),"Component branch opens the same place"):return false
	await pad(JOY_BUTTON_B)
	if not verify(b.current().id=="chain/ore/frame/ore","Restore the exact branch"):return false
	await pad(JOY_BUTTON_X)
	return verify(not b.visible and w.career.counts.get("surveys",0)==scans+1 and w.focus.get("item")=="ore","Only an explicit branch scan records a survey")

func _gates()->bool:
	var b=w.book
	var count:int=w.career.counts.get("surveys",0)
	var chosen:String=w.pilot.preferred
	var pinned:Dictionary=w.pilot.pin.duplicate(true)
	b.open("plan",{"item":"ice","n":1})
	await wait(6)
	if not verify(b.current().id=="bill" and b.current().details.plan.missing.has("ice"),"Quote a gated extraction order"):return false
	b.accept("bill_scan/ice")
	if not verify(b.visible and b.page=="plan","A blocked survey link cannot start a scan"):return false
	await capture("32-locked")
	if not await _activate_stock("bill_era/ice"):return false
	if not verify(b.page=="orders" and b.tab==2 and b.current().id=="2","The locked bill links to the first survey era"):return false
	await tap(KEY_ESCAPE)
	if not _select_stock("scan/ice"):return false
	var e:Dictionary=b.current()
	verify(e.verb=="See unlock" and e.description.contains("Heavy Industry") and e.description.contains("Water and Air"),"Distinguish a geological survey from the later extraction unlock")
	await capture("33-ice")
	await pad(JOY_BUTTON_A)
	verify(b.page=="orders" and b.current().id=="2","Pad uses the same era as the pointer")
	b.close()
	w.career.era=2
	b.open("plan",{"item":"ice","n":1})
	if not _select_stock("scan/ice"):return false
	e=b.current()
	verify(e.verb=="Scan" and e.description.contains("Water and Air"),"A survey can be available before a powered miner")
	b.close()
	return verify(w.career.counts.get("surveys",0)==count and w.pilot.preferred==chosen and w.pilot.pin==pinned,"Reviewing unlocks preserves the pilot’s scanner and pin")

func _bench(box:int)->bool:
	# The R18 stall was an Analysis bench, not the initial field kit.
	# Isolate the current game's era-four bill without importing that save.
	var b=w.book
	w.career.era=4
	w.pilot.cargo={"silica":2,"filter":1}
	w.pilot.checklist={}
	b.open("build")
	b._filter("lab")
	if not verify(b.current().id=="lab","Analysis bench from the physical Build catalogue"):return false
	b.accept("design_plan")
	if not verify(b.page=="plan" and b.current().id=="bill","Open the Analysis bench bill"):return false
	var plan:Dictionary=b.current().details.plan
	if not verify(plan.missing.get("ore",0)>0 and b.current().details.offers.has("ore"),"Bench has a real ore shortfall   "+str(plan.missing)):return false
	b.accept()
	var tracked:Dictionary=w.pilot.checklist.duplicate(true)
	if not verify(tracked.get("design")=="lab","Track the actual design without spending"):return false
	await capture("40-analysis-bench")
	var before:Dictionary=w.pilot.cargo.duplicate()
	var marker:Dictionary=w.pilot.pin.duplicate()
	var scans:int=w.career.counts.get("surveys",0)
	b.accept("bill_find/ore")
	if not verify(b.page=="sources" and b.current().id==str(box) and b.current().details.need==plan.missing.ore,"Bench uses the nearest available case and exact raw shortfall"):return false
	verify(w.pilot.pin==marker and w.pilot.checklist==tracked and w.career.counts.get("surveys",0)==scans,"No silent pin, new scan or checklist replacement")
	await capture("41-bench-stock")
	await tap(KEY_ENTER)
	verify(not b.visible and w.pilot.pin.get("id")==box and w.pilot.pin.name.contains(w.item("ore")),"Explicit mark names the requested material")
	verify(w.pilot.cargo==before and w.caches[box].stock=={"ore":2} and not w.ops.forge,"A mark neither spends nor pays for a run")
	await tap(KEY_I)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(b.current().id=="collect" and b.current().verb=="Find inputs" and b.current().details.wanted.has("ore"),"Pack → Nearby distinguishes ingredients from unmade components"):return false
	await capture("42-pack-inputs")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="sources" and b.current().id==str(box),"Pack reopens the same source"):return false
	verify(w.pilot.cargo==before and w.pilot.checklist==tracked and w.career.counts.get("surveys",0)==scans,"Finding supplies keeps the tracked bench intact")
	b.close()
	return true

func _walk_up(old:int)->bool:
	var b=w.book
	w.remove_cache(old)
	w.pilot.cargo={}
	w.pilot.checklist={"item":"frame","n":2,"portable":true}
	var box:int=w.next_id
	w.make_cache({"ore":2},w.actor.position+Vector3.RIGHT*3.6,true)
	var original:Vector3=w.caches[box].pos
	b.open("inventory")
	b.change_tab(-1)
	if not verify(b.current().id=="collect" and b.current().verb=="Find inputs","Offer the raw stack even when the plan already credits the case"):return false
	b.accept()
	if not verify(b.page=="sources" and b.current().id==str(box) and b.current().verb=="Open cargo","An in-reach source opens in person"):return false
	w.caches[box].pos+=Vector3.RIGHT*25.
	b.accept()
	verify(b.page=="sources" and not w.pilot.cargo and w.caches[box].stock=={"ore":2},"Moving the stack before activation cannot turn Open into a mark or transfer")
	w.caches[box].pos=original
	b.rebuild()
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="transfer" and b.current().id=="stack/ore" and not w.pilot.cargo,"Focus exactly the requested stack before spending"):return false
	await capture("50-pickup")
	await tap(KEY_ENTER)
	verify(w.pilot.cargo=={"ore":1} and w.caches[box].stock=={"ore":1},"Only a separate local Take moves a single unit")
	b.close()
	b.open("plan",w.pilot.checklist.duplicate())
	var data:Dictionary=b.current().details
	verify(data.plan.missing=={"ore":2} and not data.offers.has("ore"),"Do not count the nearby case twice")
	b.accept("bill_find/ore")
	verify(b.page=="plan","An obsolete Find click cannot trigger a scan")
	b.close()
	var second:int=w.next_id
	w.make_cache({"basalt":1},w.actor.position+Vector3.BACK*14.)
	w.pilot.packing={"item/frame":2,"item/tiles":2}
	b.open("packing")
	if not _select_stock("collect"):return false
	b.accept()
	if not verify(b.page=="locator" and b.rows.size()==2 and b.current().id=="ore","Narrow multi-item packing search to useful inputs, nearest first"):return false
	var tally:Dictionary=b.current().details
	verify(tally.required==4 and tally.carried==1 and tally.stored==1 and tally.short==2,"Four ore required across carried, free and still short")
	await capture("51-order-stock")
	if not await pick("basalt"):return false
	if not verify(b.page=="sources" and b.current().id==str(second),"A different packing-list input selects its own location"):return false
	b.close()
	# Reopen with one finished article. Price only the unmade frame.
	w.pilot.cargo.frame=1
	b.open("packing")
	if not _select_stock("collect"):return false
	b.accept()
	if not verify(b.page=="locator" and b.current().id=="ore","One finished frame leaves both raw ingredients on the bill"):return false
	tally=b.current().details
	verify(tally.required==2 and tally.carried==1 and tally.stored==1 and tally.short==0,"Do not charge the ore in an already finished frame")
	if not await pick("ore"):return false
	verify(b.page=="sources" and b.current().details.need==1,"The location receives just the outstanding quantity")
	b.close()
	w.pilot.cargo.erase("frame")
	var hit:Dictionary=await survey("ore")
	return verify(not hit.is_empty() and w.focus.get("item")=="ore" and w.pilot.cargo=={"ore":1},"The manual scanner still targets geology independently")

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(846685)
	if not await fresh():finish();return
	w=shell.world
	w.book.interface_scale=1.25
	await wait(12)
	var box:int=w.next_id
	w.make_cache({"ore":2},w.actor.position+Vector3.RIGHT*18.,true)
	if not await _opening(box):finish();return
	if not await _build(box):finish();return
	if not await _bill(box):finish();return
	if not await _gates():finish();return
	if not await _bench(box):finish();return
	await _walk_up(box)
	finish()
