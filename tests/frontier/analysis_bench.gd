extends "res://tests/frontier/lab_remodel.gd"
## Carry the same G2 instrument through storage, analysis and a real job.
const COMPACT:="method_compacted_beam"

func science_page(index:int)->bool:
	await tap(KEY_TAB)
	if not await pick("research"):return false
	for i in 5:
		if w.book.tab==index:break
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	return verify(w.book.tab==index,"Research tab %d"%index)

func study()->bool:
	var lab:int=w.works.nearest("lab",w.actor.position)
	var serial:String=w.ops.fragments.find_key("instrument")
	if not verify(w.ops.collection.benches(w).has(lab),"Safe staffed lab "+str(lab)):return false
	if not await science_page(2):return false
	if not await pick("carry/"+serial):return false
	if not verify(w.ops.collection.drawers.get(lab,{}).has(serial) and serial not in w.ops.fragments and not w.pilot.cargo.get("instrument",0),"Move the instrument out of the pack"):return false
	if not verify(w.works.can_remove(lab).contains("drawer"),"Empty drawer before moving the lab"):return false
	await capture("01-bench-storage")
	await close_pages()
	if not await reload():return false
	if not verify(w.ops.collection.drawers.get(lab,{}).has(serial),"Instrument still at the lab after reload"):return false
	if not await science_page(1):return false
	if not await pick("method/"+COMPACT):return false
	if not verify(w.book.context.get("sample")==serial and not w.net.learned.has(COMPACT) and w.ops.collection.drawers.has(lab),"Review a method before spending its instrument"):return false
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(not w.book.context.has("sample") and w.book.current().id=="method/"+COMPACT,"Moving the selection cancels the previous confirmation"):return false
	await pad(JOY_BUTTON_A)
	if not verify(not w.net.learned.has(COMPACT) and w.book.context.get("sample")==serial,"Require a new confirmation after browsing"):return false
	await capture("02-comparison")
	await pad(JOY_BUTTON_A)
	if not verify(w.net.learned.has(COMPACT) and w.ops.collection.studies.get(serial)==COMPACT and not w.ops.collection.drawers.has(lab),"One study for one serial"):return false
	await capture("03-learned")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.context.get("preferred",{}).get("frame")==COMPACT,"Plan a frame with the learned method"):return false
	await capture("04-output")
	await close_pages()
	if not await science_page(3):return false
	if not verify(w.book.current().id=="proof/"+serial,"Retain the laboratory record"):return false
	await capture("05-record")
	await close_pages()
	if not await reload():return false
	return verify(w.net.learned.has(COMPACT) and w.ops.collection.studies.get(serial)==COMPACT,"Method and provenance persist")

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	await close_leg(await study())
