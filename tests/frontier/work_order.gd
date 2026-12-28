extends "res://tests/frontier/interface.gd"
## The first decision in the field. Use a fresh profile and real navigation.
func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var b=w.book
	b.capturing=true
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:
		w.visor.interface_scale=scale
		b.interface_scale=scale
	await wait(24)
	await tap(KEY_TAB)
	await wait(4)
	await capture("01-order")
	_kit_clearance()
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
	_kit_clearance()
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

func _kit_clearance()->void:
	if not images:return
	var texts:Array=w.book.cap_texts
	var foots:=texts.filter(func(t):return t.s.begins_with("Pressure kit"))
	if not verify(foots.size()==1,"Visible pressure kit count"):return
	var f:Dictionary=foots[0]
	var met:=0
	for t in texts:
		if t.s==f.s or absf(t.x-f.x)>1. or t.y<f.y-170.:continue
		verify(f.y-t.y>=t.px*1.25,"Pressure kit clear of "+t.s)
		met+=1
	verify(met>0,"Measured the wrapped guidance")
