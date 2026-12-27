extends "res://tests/frontier/rail_parts.gd"
## Paid Robotics detour from rail_parts, 41,969 s. The queued batches use
## the regular workshop. Copy the resulting quick.lfc into a fresh profile
## after each leg. Run in order with no flag, --collect, then --research.
const OPTICS:={"controller":1,"camera":1}

func record_mast()->bool:
	await tap(KEY_TAB)
	if not await pick("blueprints") or not await pick("new"):return false
	if not await target(82):return false
	await tap(KEY_E)
	await wait(12)
	if not verify(w.work.selection==[82],"Select the existing outpost mast"):return false
	await tap(KEY_G)
	if not await pick("save"):return false
	await close_pages()
	return verify(w.works.templates.size()==1 and w.works.template_bill(0)=={"frame":1,"wire":2},"One real design for the second watch")

func work_order()->bool:
	if not await stroll(-27,-22) or not await stroll(-16,-13):return false
	if not await stroll(-4,-14) or not await record_mast():return false
	if not await stroll(-2,-10) or not await pipe_walk(3,-12) or not await stroll(8,-12):return false
	for item in ["cable","frame","wire"]:
		if not await cargo(store,item,6 if item=="wire" else 1,false):return false
	await tap(KEY_TAB)
	if not await pick("research") or not await pick("tech/robotics"):return false
	if not verify(w.book.page=="plan","Plan the Analysis bench upgrade"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.works.target_items(w.pilot.checklist)==OPTICS,"Pin the Robotics bill"):return false
	await close_pages()
	var stock:Dictionary=w.works.workshop_stock(w.actor.position).total
	var plan:Dictionary=w.net.plan_bundle(OPTICS,w.era(),stock)
	print("PLAN  ",plan.runs,"    MISSING ",plan.missing)
	if not verify(plan.missing.is_empty(),"Workshop has all raw inputs"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	for process in ["ceramic","filter","plate"]:
		if not await order_batch(press_id,process,1,"01-structural" if process=="plate" else ""):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await order_batch(w.works.nearest("purifier",origin),"clean_water",1):return false
	if not await queue_at(mill,"02-optics"):return false
	machine_report()
	return true

func take_delivery()->bool:
	for i in 8:
		if w.career.Supply.shortfall(OPTICS,w.ops.stock(store)).is_empty():break
		if not await rest("1"):return false
		machine_report()
	if not verify(w.career.Supply.shortfall(OPTICS,w.ops.stock(store)).is_empty(),"One drive controller and one set of Survey optics reached the depot"):return false
	if not await walk(yard(Vector3(9,0,-21)),1.25,false) or not await walk(yard(Vector3(8,0,-13)),1.25,false):return false
	if not await collect_lot(store,OPTICS):return false
	return verify(w.ops.stock(store).get("frame",0)>0 and w.ops.stock(store).get("wire",0)>=2,"Leave a paid copy of the mast in the powered depot")

func research_shift()->bool:
	if not await stroll(3,-12) or not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-14,-13) or not await walk(yard(Vector3(-22,0,-12)),1.):return false
	var centre:Vector3=w.works.sites[home].pos
	if not await walk(surface(centre+Vector3(27,0,16)),.9) or not await enter_home(true):return false
	var room:Vector3=w.works.sites[w.career.rooms.lab].pos
	if not await walk(room+Vector3.BACK*1.65,.33,false):return false
	if not verify(w.career.room_here(w,"lab") and w.actor.comfortable,"Return to the staffed lab"):return false
	await tap(KEY_TAB)
	if not await pick("research") or not await pick("tech/robotics"):return false
	if not verify(w.career.has("robotics") and w.pilot.checklist.is_empty(),"Install Robotics"):return false
	if not verify(not w.pilot.cargo.has("controller") and not w.pilot.cargo.has("camera"),"Pay exactly the parts brought back"):return false
	await capture("03-installed")
	await close_pages()
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if "--collect" in args:await close_leg(await take_delivery())
	elif "--research" in args:await close_leg(await research_shift())
	else:await close_leg(await work_order())
