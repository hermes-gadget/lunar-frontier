extends "res://tests/frontier/upper_deck.gd"

func inspect_rover()->bool:
	if not verify(w.career.era==2,"Heavy Industry already active"):return false
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	if not await pick("design/kestrel"):return false
	if not verify(w.book.page=="plan","Open rover plan from objectives"):return false
	var goals:Dictionary=w.works.target_items(w.book.context)
	if not verify(goals=={"chassis":1,"motor":2,"traction":1},"Complete rover parts"):return false
	var stock:Dictionary=w.works.available(w.actor.position)
	var plan:Dictionary=w.net.plan_bundle(goals,w.era(),stock)
	print("FIELD BILL  ",goals," in stock ",stock," to collect ",plan.missing,"  energy ",plan.kw_seconds/3600.," kWh")
	print("METHODS ",plan.runs)
	if not verify(plan.unavailable.is_empty(),"All required fabrication is unlocked · "+str(plan.unavailable)):return false
	await capture("43-bill")
	await tap(KEY_ENTER)
	if not verify(w.pilot.checklist.get("design")=="kestrel","Track rover parts"):return false
	for label in ["44-parts","45-steps","46-factory","47-stock"]:
		await tap(KEY_E)
		await capture(label)
	if not verify(w.works.available(w.actor.position)==stock,"Estimate spends nothing"):return false
	await close_pages()
	await wait(39)
	await capture("48-field-list")
	if not await reload():return false
	if not verify(w.pilot.checklist.get("design")=="kestrel","Save tracked order"):return false
	await tap(KEY_TAB)
	if not await pick("pinned"):return false
	if not verify(w.book.page=="plan","Reopen tracked list"):return false
	await close_pages()
	await tap(KEY_B)
	for i in w.book.tabs.size():
		if w.book.tabs[w.book.tab]=="Vehicles":break
		await tap(KEY_E)
	if not verify(w.book.current().get("id")=="kestrel","Rover catalogue entry"):return false
	await wait(15)
	await capture("49-rover")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(w.book.page=="plan","Controller opens parts list from construction"):return false
	await pad(JOY_BUTTON_B)
	await tap(KEY_P)
	if not verify(w.book.page=="plan","Keyboard opens parts list from construction"):return false
	await close_pages()
	return true

func exercise():
	if not await join_campaign():
		finish()
		return
	if w.career.era<2 and not await in_field():
		await close_leg(false)
		return
	await close_leg(await inspect_rover())
