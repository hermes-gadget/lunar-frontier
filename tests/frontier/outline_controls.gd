extends "res://tests/frontier/relocation.gd"
## Traverse both the ordinary ghost to drawing path and the subsequent
## partial installation, paying for the equipment and belt independently.
func choose_row(id:String)->bool:
	var b=w.book
	if not b.visible:return verify(false,"Closed before "+id)
	for i in b.rows.size()+1:
		if b.current().id==id:
			await tap(KEY_ENTER)
			return true
		await tap(KEY_DOWN)
	return verify(false,"Row "+id+" in "+b.page+" · "+str(b.current()))

func project_piece(kind:String,pos:Vector3)->bool:
	w.work.select("place",kind)
	w.work.yaw=0
	w.work.locked=true
	w.work.fixed=pos
	await wait(12)
	await tap(KEY_Q)
	if not await choose_row("trace"):return false
	return verify(w.book.page=="outlines" and w.book.context.mode=="trace","Open a field drawing from the projection")

func visit()->void:
	at(42,15)
	w.actor.warp(foundation+Vector3.BACK*13.+Vector3.UP*.32)
	w.pilot.cargo={}
	var uid:int=w.next_id
	if not await project_piece("press",foundation):return
	await capture("01-trace")
	if not await choose_row("save/0"):return
	if not verify(works.plans.size()==1 and w.next_id==uid,"Save without stock or a live machine · "+w.book.message):return
	var key:int=works.plans.keys()[0]
	await tap(KEY_ESCAPE)
	await wait(5)
	verify(w.work.outlines.mesh.get_surface_count()==1,"An unloaded site still has a visible outline")
	if not await project_piece("depot",foundation+Vector3.RIGHT*12.):return
	if not await choose_row("save/%d"%key):return
	if not await choose_row("link"):return
	await capture("02-belt")
	if not await choose_row("route"):return
	if not verify(works.plans[key].links.size()==1,"Trace from press to depot · "+w.book.message):return
	if not await choose_row("parts"):return
	if not await choose_row("part/0"):return
	await capture("03-one-section")
	if not await choose_row("done"):return
	if not await choose_row("build"):return
	verify(w.next_id==uid and not w.book.context.has("armed"),"Reject missing materials")
	w.pilot.cargo=w.book.context.quote.cost.duplicate()
	if not await choose_row("refresh"):return
	if not await choose_row("bill"):return
	if not verify(w.book.page=="change","Inspect the source and exact bill"):return
	await capture("04-bill")
	await tap(KEY_ESCAPE)
	if not await choose_row("build"):return
	if not verify(w.next_id==uid and w.book.context.get("armed")=="build","Review before installing"):return
	await tap(KEY_ENTER)
	if not verify(w.next_id==uid+1 and w.net.links.is_empty() and w.pilot.cargo.is_empty(),"Pay once for the press · "+w.book.message):return
	await capture("05-remains")
	await tap(KEY_ESCAPE)
	w.book.open("blueprints")
	if not await choose_row("draft/%d"%key):return
	w.pilot.cargo=w.book.context.quote.cost.duplicate()
	if not await choose_row("refresh"):return
	if not await choose_row("build"):return
	await tap(KEY_ENTER)
	await wait(6)
	verify(not w.book.visible and works.plans.is_empty() and w.next_id==uid+3,"Finish the depot and remaining line")
	verify(w.work.outlines.mesh.get_surface_count()==0 and w.net.links.size()==1 and w.pilot.cargo.is_empty(),"Remove the completed outline without double spending")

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
	await visit()
	finish()
