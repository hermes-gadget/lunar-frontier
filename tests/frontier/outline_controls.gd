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

func _reverse_pair()->void:
	at(42.,15.)
	w.actor.warp(foundation+Vector3.BACK*13.+Vector3.UP*.32)
	var draft:Dictionary=works.stage([piece("depot",Vector3.RIGHT*12.),piece("press")])
	if not verify(not draft.error,"Start with the depot, then add the press to its west"):return
	var b=w.book
	b.open("blueprints")
	if not await choose_row("draft/%d"%draft.id) or not await choose_row("link"):return
	await tap(KEY_DOWN)
	if not verify(b.current().id=="from" and b.context.a==0 and b.context.b==1,"Focus the depot output row"):return
	await tap(KEY_LEFT)
	verify(b.context.a==1 and b.context.b==0,"Left reverses a two-machine line")
	await tap(KEY_RIGHT)
	verify(b.context.a==0 and b.context.b==1,"Right restores the pair")
	await tap(KEY_ENTER)
	verify(b.context.a==1 and b.context.b==0,"Enter selects the press output")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(b.current().id=="to" and b.context.a==0 and b.context.b==1,"Pad left selects the press input")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(b.context.a==1 and b.context.b==0,"Pad right selects the depot input")
	await pad(JOY_BUTTON_A)
	verify(b.context.a==0 and b.context.b==1,"Pad A swaps distinct endpoints")
	await pad(JOY_BUTTON_A)
	verify(b.context.a==1 and b.context.b==0 and "depot" in b.current().note.to_lower(),"Pad A restores the depot and its row label")
	if not await choose_row("route"):return
	if not verify(works.plans[draft.id].links.size()==1,"Add a collection belt"):return
	var quote:Dictionary=works.plan_quote(draft.id)
	w.pilot.cargo=quote.cost.duplicate()
	var depot:int=w.next_id
	if not await choose_row("refresh") or not await choose_row("build"):return
	await tap(KEY_ENTER)
	var link:Dictionary=w.net.links.get(depot+2,{})
	verify(link.get("a")==depot+1 and link.get("b")==depot and not w.pilot.cargo,"Install the paid press-to-depot route")
	b.close()
	verify(works.undo()=="" and not works.sites,"Clear the reversed line")

func _fixed_wires()->void:
	at(42.,15.)
	var first:=_build([piece("solar"),piece("press",Vector3.RIGHT*12.)])
	if not first:return
	var kit=w.work
	kit.select("link","belt")
	kit.tier=2
	kit.select("link","power")
	kit.start=first
	kit.target=first+1
	w.pilot.cargo={"wire":1}
	kit._wire_preview()
	var route:Dictionary=kit._route.duplicate(true)
	verify(not kit.problem and route.get("tier")==1 and kit.tier==2,"The power lead uses its fixed rating and keeps the belt setting · "+kit.problem)
	kit.cancel()
	if not verify(not works.connect_line(route),"Install the reviewed power lead"):return
	var live:Dictionary=w.net.links[first+2]
	verify(live.tier==1 and not w.pilot.cargo,"The live power lead has its fixed rating and normal price")
	# Older saves may contain a lead recorded with the previous freight tier.
	live.tier=2
	var index:int=works.templates.size()
	if not verify(not works.record([first+1]),"Copy only the connected press"):return
	var edge:Dictionary=works.templates[index].outside[0]
	verify(edge.tier==1 and live.tier==2,"Normalise old lead sockets without editing the installed link")
	edge.tier=2
	var stamp:Dictionary=works.stamp(index,foundation+Vector3.LEFT*12.,0)
	var outline:Dictionary=works.stage(stamp.parts,stamp.links)
	verify(not outline.error and stamp.parts[0].services[0].tier==1 and edge.tier==2,"Stage a legacy blueprint with a fixed grid socket · "+outline.error)
	if not outline.error:works.discard_plan(outline.id)
	works.discard_template(index)
	verify(not works.salvage([first,first+1]),"Clear the powered pair")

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
	await _reverse_pair()
	_fixed_wires()
	await visit()
	finish()
