extends "res://tests/frontier/interface.gd"
## The first decision in the field. Use a fresh profile and real navigation.
## LF_ORDERS_CAPTURE=kit stops the Low capture after the completed bill.
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var b=w.book
	b.capturing=true
	var kit_capture:=OS.get_environment("LF_ORDERS_CAPTURE")=="kit"
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:
		w.visor.interface_scale=scale
		b.interface_scale=scale
	if kit_capture and images:
		print("ORDERS VIEW ",DisplayServer.window_get_size()," quality ",w.quality," UI scale ",b.interface_scale)
		verify(w.quality==0,"Kit capture uses Low quality")
	await wait(24)
	await tap(KEY_TAB)
	await wait(4)
	if not verify(b.current().id=="part/frame" and b.current().readout=="0 / 1","Start with the smaller oxygen station bill"):finish();return
	await tap(KEY_UP)
	if not verify(b.current().id=="project/hearth","Hearth can be selected immediately"):finish();return
	await tap(KEY_ENTER)
	await wait(4)
	await _capture_kit("01-order",3,["ASSEMBLE KIT","Iron breccia"])
	if not verify(b.page=="desk" and b.current().id=="part/frame","Tab leads to the active job"):finish();return
	verify(b.current().readout=="0 / 4" and b.current().note==w.item("ore"),"The opening count appears alongside the actual ingredient")
	if images and not frames.is_empty():
		if not await move_to("row/part/plate"):finish();return
		verify(b.current().id=="part/frame","Hover keeps the keyboard focus and its recipe")
		await _capture_kit("01a-hover",3,["Structural frame"])
	await tap(KEY_ENTER)
	await wait(5)
	verify(b.page=="craft" and b.current().id=="field_frame","Open exact frame")
	await capture("02-frame")
	await tap(KEY_ESCAPE)
	verify(b.page=="desk" and b.current().id=="part/frame","Back to part")
	var initial:Dictionary=w.pilot.cargo.duplicate()
	await look(0.,-.22)
	var marker_row:int=b.rows.find_custom(func(e):return e.id=="mark")
	for i in range(b.selected,marker_row):await tap(KEY_DOWN)
	if not verify(b.current().id=="mark" and b.current().verb=="Free preview","Reach the free site preview"):finish();return
	await _capture_kit("01b-site-choice",3,["Choose a site"])
	await tap(KEY_ENTER)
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
	await tap(KEY_TAB)
	verify(b.current().id=="part/frame" and b.current().readout=="0 / 4" and Sheet.Job.pending(w,"frame")==1,"The paid frame is coming and is not counted ready")
	await _capture_kit("03b-frame-coming",3,["Suit making","0 carried","1 coming"])
	await tap(KEY_DOWN)
	verify(b.current().id=="part/plate","Browse another part while the suit is making a frame")
	await _capture_kit("03c-other-part",3,["Suit making","Structural frame",w.item("plate")])
	await tap(KEY_ESCAPE)
	await wait(590)
	await capture("04-next")
	verify(w.pilot.cargo.get("frame",0)==1 and w.career.objective(w)=="Frame ready","Continue with incomplete bill")
	await tap(KEY_TAB)
	await wait(4)
	verify(b.current().id=="part/frame" and b.current().readout=="1 / 4","The finished frame is ready and the bill is still partial")
	await _capture_kit("04a-partial-kit",3,["1 carried","Structural frame"])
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
	var full_kit:=Sheet.Job.hearth(w)
	w.pilot.cargo=full_kit.duplicate()
	w.pilot.cargo.erase("cartridge")
	await wait(24)
	await tap(KEY_TAB)
	verify(b.current().id=="part/cartridge" and b.current().verb=="Recipe","Focus the missing replacement")
	verify(not b.rows.any(func(e):return e.id=="install"),"Missing cartridge keeps placement out of Orders")
	var cartridge_brief:=Sheet.part_brief(w,"cartridge")
	verify(cartridge_brief[1].contains(w.item("ore")) and cartridge_brief[1].contains(w.item("seal")),"Replacement uses the real cartridge inputs")
	await _capture_kit("06a-missing-cartridge",2,["Gas cartridge","0 carried"])
	await pad(JOY_BUTTON_A)
	verify(b.page=="craft" and b.current().id=="field_cartridge","A opens the exact replacement recipe")
	await pad(JOY_BUTTON_B)
	verify(b.page=="desk" and b.current().id=="part/cartridge","B restores the missing cartridge row")

	# Pay for the last unit. Confirm it cannot authorise placement mid-run.
	b.close()
	w.job_part=""
	w.pilot.cargo.ore=2
	w.pilot.cargo.seal+=1
	verify(w.ops.craft("field_cartridge",1).begins_with("Fabricating"),"Start the replacement with paid ingredients")
	await tap(KEY_TAB)
	verify(b.current().id=="part/cartridge" and b.current().readout=="0 / 1" and not Sheet.Job.ready(w),"Focus the last part while it is still coming")
	await _capture_kit("06b-cartridge-coming",2,["Suit making","1 coming"])
	b.close()
	w.ops.step(w.net.recipes.field_cartridge.seconds)
	await wait(24)
	await tap(KEY_TAB)
	verify(b.current().id=="install" and b.current().verb=="Place" and Sheet.Job.ready(w),"Placement is offered after the whole bill is ready")
	await _capture_kit("07-ready",3,["Ready to place","PLACE SHELTER"])
	await tap(KEY_DOWN)
	verify(b.current().id=="mark" and b.current().verb=="Move site","The free mark is still available with a complete kit")
	await _capture_kit("07a-ready-site",3,["Choose a site"])
	b.close()
	if kit_capture:finish();return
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
	w.pilot.cargo={}
	await wait(20)
	verify(w.career.objective(w)==w.works.cards.press.name and w.career.advice(w).contains("Craft"),"Selected machine guides part gathering")
	await tap(KEY_C)
	verify(b.page=="craft" and b.current().id=="field_frame","Craft shows the press inputs first")
	b.close()
	w.pilot.cargo=w.works.cards.press.cost.duplicate()
	await wait(20)
	verify(w.career.objective(w)=="Parts ready","Ready for the actual selected machine")
	w.job_design=""
	w.job_part=""
	var temporary:int=w.next_id
	verify(w.net.add(temporary,"digger",Vector3(50.,0.,10.),0.,"ore"),"Commission an iron miner")
	w.career.refresh(w)
	verify(w.career.objective(w)=="Power the iron miner","No seam search after placing an iron miner")
	w.net.remove(temporary)
	w.pilot.preferred="ore"
	w.wheel.seam=true
	w.scan()
	if not verify(not w.focus.is_empty(),"Survey an industrial seam"):finish();return
	var seam:Dictionary=w.focus
	var site:Vector3=seam.pos
	w.actor.warp(surface(site+Vector3.RIGHT*12.)+Vector3.UP*.15)
	await wait(20)
	await face(site+Vector3.UP*.42)
	await wait(45)
	verify(w._outlined_id==seam.id and w._outline_left>0.,"Reveal a nearby seam")
	await capture("10-sample")
	if images:
		for i in w.visor._windows.size():
			var box:Rect2=w.visor._windows[i]
			if box.position.y>200.:continue
			for previous in range(i):
				verify(not box.intersects(w.visor._windows[previous]),"Guide and scan hints do not overlap")
	await wait(225)
	await capture("11-approach")
	w._contact_step(7.)
	verify(w._outline_left==0. and w.focus.id==seam.id,"Light fades, bearing persists")
	w.focus={}
	await wait(20)
	verify(w.career.objective(w)=="Build on the seam","No scan loop after arrival")
	var pin:={"name":"Camp","pos":w.home_site.pos,"id":-1}
	w.pilot.pin=pin.duplicate()
	w.scan()
	await wait(10)
	await tap(KEY_BRACKETRIGHT)
	verify(w.focus.id!=seam.id and w.pilot.pin==pin,"Cycle contact without replacing pin")
	await tap(KEY_BRACKETLEFT)
	verify(w.focus.id==seam.id,"Cycle back")
	w.cycle_contact(0)
	await wait(5)
	verify(w.focus.is_empty() and w._outline_left==0. and w.pilot.pin==pin,"Clear the contact only")
	w.pilot.pin={}
	w.wheel.seam=false
	w.career.era=0
	w.job_part="seal"
	w.resume_recipe="field_seal"
	w.pilot.preferred="silica"
	w.scan()
	var selected:String=w.focus.id
	var marker:Dictionary=w.home_site.duplicate()
	if not await reload():finish();return
	verify(not w.home_site.is_empty() and w.home_site.pos.is_equal_approx(marker.pos) and w.home_site.yaw==marker.yaw,"Keep the unpaid site through save and reload")
	verify(w.job_part=="seal" and w.resume_recipe=="field_seal" and w.focus.get("id")==selected,"Retain recipe and independent survey")
	await tap(KEY_C)
	verify(w.book.current().id=="field_seal","Resume exact recipe after reload")
	w.book.close()
	finish()

func _capture_kit(label:String,ready:int,words:PackedStringArray):
	await capture(label)
	if not images or frames.is_empty():return
	var b=w.book
	var texts:Array=b.cap_texts
	var foots:=texts.filter(func(t):return t.s.begins_with("Pressure kit"))
	if not verify(foots.size()==1,"Visible pressure kit count in "+label):return
	var f:Dictionary=foots[0]
	verify(f.s.contains("%d / 3 ready"%ready),"Correct pressure kit count in "+label)
	var detail:=texts.filter(func(t):return absf(t.x-f.x)<1. and t!=f)
	for word in words:
		verify(detail.any(func(t):return t.s.contains(word)),"Visible %s in %s"%[word,label])
	var footer_top:float=f.y-b.strong.get_ascent(f.px)
	var detail_right:=find_box("back").end.x
	verify(detail.size()>=3 and detail.all(func(t):return t.y+b.typeface.get_descent(t.px)+12.<=footer_top and t.x+t.w<=detail_right-20.),"Wrapped guidance clears the kit and pane edge in "+label)
	var canvas:=Rect2(Vector2.ZERO,b.span).grow(1.)
	verify(texts.all(func(t):return not t.s.ends_with("…") and canvas.encloses(Rect2(t.x,t.y-b.strong.get_ascent(t.px),t.w,b.strong.get_height(t.px)))),"No clipped text in "+label)
	var clear:=true
	for i in b.areas.size():
		var hit:Rect2=b.areas[i].rect
		clear=clear and canvas.encloses(hit)
		for j in range(i):clear=clear and not hit.intersects(b.areas[j].rect)
	verify(clear,"All targets are on screen and clear in "+label)
	var selected:Dictionary=b.current()
	var row:=find_box("row/"+selected.id)
	var actions:=texts.filter(func(t):return t.s==selected.verb and row.has_point(Vector2(t.x,t.y)))
	verify(actions.size()==1,"One visible action in the selected row in "+label)
