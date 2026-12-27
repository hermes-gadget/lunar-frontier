extends "res://tests/frontier/foundry.gd"

func review()->bool:
	if not verify(furnace>0 and mill>0,"Player-built smelter and assembler"):return false
	await tap(KEY_TAB)
	if not await pick("pinned"):return false
	var before:Dictionary=w.pilot.checklist.duplicate(true)
	await pad(JOY_BUTTON_X)
	if not verify(w.book.context.get("portable",false) and before==w.pilot.checklist,"Preview field substitutions without replacing the pinned list"):return false
	await capture("54-substitutions")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.context==before,"Round trip to factory plan"):return false
	await close_pages()
	if not await inspect_station(mill):return false
	if not await pick("config"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 2:await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.book.tab==1 and w.book.quantity()==3,"Choose three cycles on a controller"):return false
	await capture("55-batch")
	if not await pick("gear"):return verify(false,"Gear recipe available")
	var m:Dictionary=w.net.machines[mill]
	if not verify(m.jobs.size()==1 and m.jobs[0].recipe=="gear" and m.jobs[0].remaining==3,"Place order"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.tab==2 and w.book.rows.size()>4,"Suitable tracked recipes"):return false
	await capture("56-tracked")
	if not await pick("chassis"):return false
	if not verify(m.jobs.size()==2 and m.jobs[1].recipe=="chassis","Append suggested process"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.tab==3 and w.book.rows.size()==2,"Both orders present"):return false
	await capture("57-queued")
	await close_pages()
	if not await reload():return false
	m=w.net.machines[mill]
	if not verify(m.jobs.size()==2 and m.jobs[1].recipe=="chassis","Saved both orders"):return false
	if not await inspect_station(mill) or not await pick("config"):return false
	await tap(KEY_Q)
	if not verify(w.book.tab==3,"Cycle back to queue"):return false
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	if not verify(m.jobs.size()==2,"Cancellation requires confirmation"):return false
	await capture("58-cancel")
	await tap(KEY_ENTER)
	if not verify(m.jobs.size()==1 and m.jobs[0].remaining==3,"Cancel only the selected process"):return false
	await tap(KEY_E)
	await tap(KEY_SLASH)
	for c in "motor":
		var e:=InputEventKey.new()
		e.pressed=true
		e.keycode=c.unicode_at(0)
		e.unicode=c.unicode_at(0)
		event(e)
		await wait(2)
		e.pressed=false
		event(e)
	await tap(KEY_ENTER)
	if not verify(w.book.current().get("id")=="motor","Filter from keyboard"):return false
	await tap(KEY_ENTER)
	if not verify(m.jobs.size()==1 and w.book.page=="configure","Choosing continuous work warns before clearing the queue"):return false
	await capture("59-replace")
	await tap(KEY_ENTER)
	if not verify(m.jobs.is_empty() and not m.limited and m.recipe=="motor" and w.book.page=="station","Replace queue and return to station after filter"):return false
	await close_pages()
	return await reload()

func exercise():
	if not await join_campaign():
		finish()
		return
	if not await foundry():
		await close_leg(false)
		return
	await close_leg(await review())
