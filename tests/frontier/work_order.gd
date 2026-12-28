extends "res://tests/frontier/interface.gd"
## The first decision in the field. Use a fresh profile and real navigation.
func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var b=w.book
	await wait(24)
	await tap(KEY_TAB)
	await wait(4)
	await capture("01-order")
	if not verify(b.page=="desk" and b.current().id=="part/frame","Tab leads to the active job"):finish();return
	await tap(KEY_ENTER)
	await wait(5)
	verify(b.page=="craft" and b.current().id=="field_frame","Open exact frame")
	await capture("02-frame")
	await tap(KEY_ESCAPE)
	verify(b.page=="desk" and b.current().id=="part/frame","Back to part")
	var initial:Dictionary=w.pilot.cargo.duplicate()
	await look(0.,-.22)
	if not await pick("mark"):verify(false,"Site preview");finish();return
	await wait(30)
	await capture("03-preview")
	await tap(KEY_E)
	await wait(20)
	verify(not w.home_site.is_empty() and w.works.sites.is_empty() and w.pilot.cargo==initial,"Unpaid mark")
	w.pilot.cargo.ore=2
	await wait(25)
	verify(w.career.objective(w)=="You can craft a frame","Prompt for the first frame")
	await tap(KEY_C)
	await tap(KEY_ENTER)
	await tap(KEY_ESCAPE)
	await wait(590)
	await capture("04-next")
	verify(w.pilot.cargo.get("frame",0)==1 and w.career.objective(w)=="Frame ready","Continue with incomplete bill")
	await tap(KEY_TAB)
	await wait(4)
	if not await pick("part/seal"):verify(false,"Select seals");finish();return
	await wait(6)
	await capture("05-seals")
	verify(b.current().id=="field_seal","Selection survives frame receipt")
	b.accept("ingredient/field_seal/basalt")
	await wait(25)
	await capture("06-scan")
	verify(not b.visible and w.pilot.preferred=="basalt","Select basalt")
	await tap(KEY_C)
	verify(b.page=="craft" and b.current().id=="field_seal","Resume")
	await tap(KEY_ESCAPE)
	verify(b.page=="desk" and b.current().id=="part/seal","Return to order after scan")
	b.close()
	w.pilot.cargo={"liner":1,"regulator":1,"cartridge":1,"frame":4,"plate":4,"tiles":4,"seal":4}
	await wait(24)
	await tap(KEY_TAB)
	await capture("07-ready")
	b.close()
	w.career.era=1
	w.career.refresh(w)
	await tap(KEY_TAB)
	await capture("08-foundations")
	if images:
		if not await click("diagram/press"):finish();return
	else:b.accept("diagram/press")
	verify(b.page=="build" and b.current().id=="press","Diagram opens the selected machine")
	await capture("09-press")
	b.close()
	finish()
