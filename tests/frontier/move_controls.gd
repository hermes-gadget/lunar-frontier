extends "res://tests/frontier/relocation.gd"
## The real Confirm and Back paths must still honour the estimate the
## player saw, even with simulation running behind the review.
const Review:=preload("res://scripts/frontier/ui/change_review.gd")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:
		w.visor.interface_scale=scale
		w.book.interface_scale=scale
	works=w.works
	w.pilot.load_limit=600.
	at(42,15)
	var run:={"kind":"belt","a":0,"b":1,"filter":"frame","tier":1,"via":[],"priority":3}
	var id:=_build([piece("press"),piece("depot",Vector3.RIGHT*12.)],[run])
	if not id:finish();return
	w.actor.warp(foundation+Vector3.BACK*13.+Vector3.UP*.4)
	w.pilot.cargo={"plate":3}
	var m:Dictionary=w.net.machines[id]
	m.stock={"ore":1}
	await wait(18)
	w.work.move_machine(id)
	await tap(KEY_R)
	await wait(9)
	if not verify(w.work.moving==id and w.work.problem=="","Rotate in place · "+w.work.problem):finish();return
	if images:
		w.visor.cap_texts.clear()
		w.visor.capturing=true
	await capture("00-rotate")
	if images:
		w.visor.capturing=false
		verify(w.visor.cap_texts.any(func(t):return t.s.begins_with("Move") and t.s.contains(w.works.cards.press.name)),"The moving press is named on screen")
		w.visor.caption_scale=1.45
		w.visor.radio("Survey team, the next cargo transfer is ready at the construction depot.")
		await capture("00b-captions")
		var panels:Array=w.visor._windows
		var subtitle:Rect2=panels.back()
		for i in panels.size()-1:
			verify(not subtitle.intersects(panels[i]),"Large radio captions clear the quote and equipment")
		w.visor.radio_t=0.
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.page=="change" and w.book.current().id=="confirm","Itemise move before spending"):finish();return
	await capture("01-connected")
	await tap(KEY_ESCAPE)
	verify(not w.book.visible and w.work.moving==id and works.sites[id].yaw==0,"Back keeps the ghost, world unchanged")
	await tap(KEY_E)
	await tap(KEY_ENTER)
	verify(not w.book.visible and not w.work.moving and works.sites[id].yaw==1,"Confirm rotation, return to interaction")
	verify(m.stock=={"ore":1} and is_same(m,w.net.machines[id]) and w.net.links.has(id+2),"Original machine, stock and belt survive")
	if not verify(Review.open_remove(w,[id]),"Occupied, connected equipment needs confirmation"):finish();return
	await wait(4)
	await capture("02-remove")
	verify(w.book.current().id=="cancel","Occupied dismantling starts on Back")
	await tap(KEY_ENTER)
	verify(not w.book.visible and id in works.sites,"Repeated Confirm is safe")
	Review.open_remove(w,[id])
	await tap(KEY_RIGHT)
	m.stock.ore=2
	await tap(KEY_ENTER)
	verify(w.book.page=="change" and w.book.current().id=="cancel","A new quote disarms dismantling")
	verify(id in works.sites and m.stock.ore==2,"Stock changes invalidate dismantling estimate")
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	verify(not id in works.sites and not w.net.links.has(id+2),"Confirm dismantle against fresh estimate")
	verify(not Review.open_remove(w,[id+1]),"Isolated empty equipment needs one click")
	verify(Review.needs_review({"parts":[1,2],"links":[],"stock":{},"hearth_vent":0.}),"Group is always reviewed")
	w.work.select("place","press")
	verify(w.work._active.is_empty() and w.work._proposal.is_empty() and w.work.shortage().is_empty(),"New tool cannot draw the last transaction")
	finish()
