extends "res://tests/frontier/outline_controls.gd"
## Opening a branch never reassigns the rest of the shared bill.
func quote()->void:
	at(42.,15.)
	w.actor.warp(foundation+Vector3.BACK*12.)
	w.pilot.cargo={"ore":1,"wire":1}
	var b=w.book
	var uid:int=w.next_id
	var original:Dictionary=w.pilot.cargo.duplicate()
	b.open("plan",{"design":"press"})
	await wait(7)
	if not verify(b.current().id=="bill" and b.rows[1].id.begins_with("chain/"),"Show finished parts before raw shortfalls"):return
	await capture("01-bill")
	var label:="chain/frame/frame"
	if not await choose_row(label):return
	if not verify(b.current().verb=="Collapse" and b.current().details.node.recipe=="field_frame","Prefer the usable suit"):return
	await capture("02-frame")
	await tap(KEY_DOWN)
	if not verify(b.current().id=="chain/ore/frame/ore" and b.current().details.node.required==3,"One allocated and three ore still to collect"):return
	await capture("03-iron")
	await tap(KEY_UP)
	await pad(JOY_BUTTON_X)
	verify(b.page=="craft" and b.current().id=="field_frame","Inspect the matching suit method")
	await tap(KEY_ESCAPE)
	verify(b.page=="plan" and b.current().id==label,"Back to the selected component")
	await tap(KEY_ENTER)
	verify(b.current().verb=="Expand","Collapse in place")
	b.close()
	b.open("plan",{"design":"kestrel"})
	await wait(5)
	var part:Dictionary=b.rows[1]
	if not await choose_row(part.id):return
	await capture("04-vehicle")
	await tap(KEY_DOWN)
	if not verify(b.current().details.get("level",0)==1,"Reveal the next stage of an industrial chain"):return
	await tap(KEY_ENTER)
	await capture("05-deeper")
	b.close()
	verify(w.next_id==uid and w.net.machines.is_empty() and w.pilot.cargo==original and w.pilot.checklist.is_empty() and not w.ops.forge,"Advisory planning neither spends nor queues")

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
	await quote()
	finish()
