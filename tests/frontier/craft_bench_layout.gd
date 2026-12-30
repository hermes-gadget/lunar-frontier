extends "res://tests/frontier/interface.gd"
## Inspect the Craft book's deferred draw data in the headless engine.

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	w.survival.select_project("hearth")
	var b=w.book
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	b.size=Vector2(1920.,1080.)
	w.pilot.cargo={"ore":2}
	w.open_recipe("field_seal")
	b.capturing=true
	for ui_scale in [1.,1.25]:
		b.interface_scale=ui_scale
		b.queue_redraw()
		await wait(4)
		var case:="960×540 at %d%%"%roundi(ui_scale*100.)
		var screen_scale:float=540./b.span.y
		for id in ["ten_less","ten_more"]:
			var hit:=find_box(id)
			verify(hit.size.x*screen_scale>=40. and hit.size.y*screen_scale>=35.9,case+" bulk target "+id)
		_check_scan_controls(case)
		var texts:Array=b.cap_texts
		var hearth:Array=texts.filter(func(t):return str(t.s).begins_with("Hearth") and str(t.s).ends_with("available"))
		verify(hearth.size()==1 and hearth[0].px*screen_scale>=12.,case+" readable Hearth progress beside output")
		verify(texts.any(func(t):return str(t.s).contains("→") and str(t.s).ends_with(" s"))
			and not texts.any(func(t):return str(t.s).ends_with("per run")),case+" one idle yield and time readout")
		var bounds:=Rect2(Vector2.ZERO,b.span)
		var clear:=true
		for i in b.areas.size():
			var box:Rect2=b.areas[i].rect
			clear=clear and bounds.encloses(box)
			for j in range(i):
				clear=clear and not box.intersects(b.areas[j].rect)
		verify(clear,case+" distinct on-screen hit targets")

	# The same missing inputs stay visible and clickable during a different recipe.
	w.ops.craft("field_frame",1)
	b.rebuild()
	await wait(4)
	verify(w.ops.forge.get("key")=="field_frame","Frame job is active")
	_check_scan_controls("Concurrent frame batch")

	w.ops.step(30.)
	# A previously selected batch size must not contaminate the one-run
	# preview after the suit pays out a different recipe.
	b.context.n=7
	b.rebuild()
	await wait(4)
	var receipt:="1 %s added to Pack"%w.item("frame").to_lower()
	verify(b.cap_texts.any(func(t):return t.s==receipt),"Actual payout appears in the receipt")
	var terms:PackedStringArray=[]
	var recipe:Dictionary=w.net.recipes.field_seal
	for item in recipe.inputs:terms.append("%d %s"%[recipe.inputs[item],w.item(item)])
	var heading:=" + ".join(terms)+"  →  %d "%recipe.outputs.seal
	verify(b.current().details.n==1 and b.cap_texts.any(func(t):return str(t.s).begins_with(heading)),"Keep the inspected recipe price and yield visible above Review")
	for item in recipe.inputs:
		var cost:="0 / %d in pack"%recipe.inputs[item]
		verify(b.cap_texts.any(func(t):return t.s==cost),"Receipt preserves the new ingredient count for "+item)
	verify(find_box("apply").has_area() and not find_box("ingredient/field_seal/basalt").has_area()
		and not find_box("ten_more").has_area(),"Pending receipt owns the action lane")
	w.ops.receipt.completed=w.elapsed-131.
	b.rebuild()
	await wait(4)
	verify(b.cap_texts.any(func(t):return t.s.contains("Last batch") and t.s.contains("2 min ago")),"Old payouts are distinct from new pack arrivals")
	var before:Dictionary=w.pilot.cargo.duplicate()
	await tap(KEY_ENTER)
	await wait(4)
	verify(w.ops.receipt.is_empty() and w.ops.forge.is_empty() and w.pilot.cargo==before,"Review does not begin or pay for a batch")
	verify(b.current().id=="field_seal" and b.quantity()==1,"Review restores the displayed run")
	_check_scan_controls("After receipt")
	finish()

func _check_scan_controls(label:String)->void:
	var b=w.book
	for item in ["basalt","silica"]:
		var id:String="ingredient/field_seal/"+item
		var hit:=find_box(id)
		verify(hit.has_area() and b.hit(hit.get_center()).get("id")==id,label+" ingredient hit "+item)
	var apply:=find_box("apply")
	verify(apply.has_area() and b.hit(apply.get_center()).get("id")=="apply",label+" primary action hit")
	var texts:Array=b.cap_texts
	verify(texts.filter(func(t):return t.s=="Scan").size()==2,label+" two direct Scan buttons")
	var main:Array=texts.filter(func(t):return str(t.s).begins_with("Scan for"))
	verify(main.size()==1 and main[0].s=="Scan for dense basalt",label+" single full Scan command")
