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
	await _component_inputs()
	verify(w.next_id==uid and w.net.machines.is_empty() and w.pilot.cargo==original and w.pilot.checklist.is_empty() and not w.ops.forge,"Advisory planning neither spends nor queues")

func _component_inputs()->void:
	var b=w.book
	var root:="chain/chassis/chassis"
	b.open("plan",{"item":"chassis","n":1})
	b.change_tab(1)
	if not verify(b.rows.size()==5 and b.current().id==root,"An individual chassis opens straight to the four inputs"):return
	var node:Dictionary=b.current().details.node
	var amounts:={}
	for child in node.children:amounts[child.item]=child.n
	verify(amounts=={"suspension":2,"rim":2,"axle":1,"truss":1} and w.net.recipes[node.recipe].maker=="assembler","Quote the exact assembler bill")
	verify(b.current().verb=="Compare methods" and b.current().aux=="Find stock","Replace a recursive order with method and stock controls")
	await capture("06-chassis")
	await tap(KEY_ENTER)
	if not verify(b.page=="method_review" and b.history.size()==1,"The primary button opens methods once"):return
	await tap(KEY_ESCAPE)
	if not verify(b.page=="plan" and b.tab==1 and b.current().id==root,"Back restores the selected component"):return
	await pad(JOY_BUTTON_X)
	verify(b.page=="sources" and b.context.item=="chassis","Find finished chassis instead of changing production")
	b.back()
	var branch:="chain/suspension/chassis/suspension"
	if not await choose_row(branch):return
	verify(b.current().verb=="Collapse" and b.rows.size()==8,"Show the bogie's three ingredients")
	await capture("07-bogies")
	b.change_tab(-1)
	verify(b.rows[1].id==root and b.rows[1].verb=="Expand","The bill retains an independent disclosure state")
	b.change_tab(1)
	verify(b.rows.size()==8,"Components retains the open bogie")
	w.pilot.cargo.chassis=1
	b.rebuild()
	verify(b.rows.size()==1 and b.current().id=="part/chassis" and b.current().verb=="Find stock","An acquired chassis no longer quotes its inputs")
	await tap(KEY_ENTER)
	verify(b.page=="sources" and b.context.item=="chassis","A complete component opens the stock finder")
	b.back()
	w.pilot.cargo.erase("chassis")
	b.rebuild()
	verify(b.current().id==root and b.current().verb=="Compare methods","The live shortage restores the method")
	b.close()
	b.open("plan",{"design":"kestrel","n":1})
	b.change_tab(1)
	if not await choose_row("part/chassis"):return
	verify(b.page=="plan" and b.tab==1 and b.current().id==root and b.history.size()==1,"From the rover go straight to the required chassis inputs")
	await tap(KEY_ESCAPE)
	verify(b.context.get("design")=="kestrel" and b.tab==1 and b.current().id=="part/chassis","Back to the rover and the original part")
	b.close()
	b.open("plan",{"item":"frame","n":2,"portable":true})
	b.change_tab(1)
	if not verify(b.current().verb=="View recipe" and b.rows.size()==2 and b.rows[1].details.node.required==3,"Two field frames use the one free ore exactly once"):return
	await tap(KEY_ENTER)
	verify(b.page=="craft" and b.current().id=="field_frame","Open the matching portable recipe directly")
	await tap(KEY_ESCAPE)
	verify(b.page=="plan" and b.tab==1 and b.quantity()==2 and b.context.portable,"Keep quantity and method through Craft")
	b.close()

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
