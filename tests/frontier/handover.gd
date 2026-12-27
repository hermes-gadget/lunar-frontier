extends "res://tests/frontier/settler.gd"
## Use disposable copies of the pilot's two Era 05 saves. Start on foot
## at the mine with --remote or at the handover with the full shipment.

func review(remote:bool)->bool:
	if not verify(w.career.era==4,"Connected Settlements"):return false
	if w.freight.driving:
		await tap(KEY_E)
		await wait(50)
	var before:Dictionary=w.pilot.cargo.duplicate()
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(9)
	var offer:Dictionary=w.career.handover(w)
	print("DESK  ",offer.id,"  distance ",offer.distance," pack ",before,"  ready ",offer.giving)
	var rows:Dictionary={}
	for entry in w.book.rows:rows[entry.id]=entry
	if not verify(rows.has("deliver") and rows.has("plan/shield") and rows.has("plan/controller"),"Manifest and both order lines"):return false
	for item in offer.due:
		var row:Dictionary=rows["plan/"+item]
		verify(row.note.contains("Carried   %d"%before.get(item,0)),"Each item shows the real carried count")
		verify(row.readout=="0 / %d sent"%offer.due[item],"Nothing charged on inspection")
	await capture("01-remote" if remote else "02-ready")
	if remote:
		if not verify(rows.deliver.verb=="Pin handover" and offer.giving.is_empty(),"Travel before delivery"):return false
		await pad(JOY_BUTTON_A)
		return verify(w.pilot.pin.get("site")==offer.id and w.pilot.cargo==before and w.career.deliveries.is_empty(),"Tracking a desk leaves the shipment untouched")
	if not verify(rows.deliver.readout=="READY" and offer.giving=={"shield":2,"controller":4},"Correct exact receipt"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await capture("03-counts")
	if not await pick("deliver"):return false
	await wait(130)
	await close_pages()
	if not verify(w.career.era==5 and w.career.receipts.back().delivered==offer.giving,"Deliver the two lines exactly once"):return false
	for key in offer.giving:
		verify(w.pilot.cargo.get(key,0)==before[key]-offer.giving[key],"Deduct carried items first")
	await capture("04-delivered")
	return await reload()

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	verify(await review("--remote" in OS.get_cmdline_user_args()),"Programme handover")
	finish()
