extends "res://tests/frontier/interface.gd"
## Sample the real controls through deferred CanvasItem draws. No PNG is needed.

func sample_panel(label:String)->Dictionary:
	await process_frame
	var sample:=_begin_panel_sample(w)
	await process_frame
	if sample.scope.surface in ["visor","incident"]:
		# A single capture can span more than one redraw during input.
		# Measure only what the last frame actually contains.
		var canvas:FlightCanvas=sample.scope.canvas
		var previous:=canvas.cap_texts.size()
		canvas.queue_redraw()
		await process_frame
		if sample.scope.surface=="incident":
			verify(previous>0 and canvas.cap_texts.size()==previous,"Repeated recovery redraws keep a single set of labels")
	return _end_panel_sample(w,sample,label)

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	var landing:=await sample_panel("visor-100")
	verify(landing.surface=="visor" and landing.coverage.texts=="copy_calls" and not landing.texts.is_empty(),"Landing samples the visor")
	if not landing.texts.is_empty():
		verify(landing.texts.count(landing.texts[0])==1,"Consecutive visor redraws measure just the last visible frame")
	await tap(KEY_I)
	var pack:=await sample_panel("pack-100")
	verify(pack.surface=="book" and pack.page=="inventory" and pack.coverage.targets=="book_hit_areas" and not pack.areas.is_empty(),"Open Pack supplies its live targets")
	verify(pack.texts.any(func(t):return t.s=="Suit charge"),"An emergency cell shows live suit charge")
	# The landing pack has no station parts. Add a shared part to expose
	# the real flag, then make sure it follows the selected project.
	w.pilot.cargo.frame=1
	w.book.rebuild()
	var station:=await sample_panel("pack-station")
	verify(station.texts.any(func(t):return t.s=="Oxygen station"),"Stack flags identify the suggested station")
	w.survival.select_project("hearth")
	w.book.rebuild()
	var hearth:=await sample_panel("pack-hearth")
	verify(hearth.texts.any(func(t):return t.s=="Hearth") and not hearth.texts.any(func(t):return t.s=="Oxygen station"),"Stack flags follow a different construction job")
	await tap(KEY_ESCAPE)
	verify(not w.book.visible and w.book.page=="inventory" and not w.book.areas.is_empty(),"Closing Pack leaves the stale cache used by the old sampler")
	w.visor.interface_scale=1.25
	w.visor.cap_texts.append({"s":"Stale visor text","px":24,"x":20,"y":40,"w":120})
	var visor:=await sample_panel("visor-125")
	verify(visor.surface=="visor" and visor.page=="visor" and visor.tab==null and visor.ui_scale==1.25,"Reopened visor uses its own scale and identity")
	verify(visor.coverage.texts=="copy_calls" and not visor.texts.is_empty() and not visor.texts.any(func(t):return t.s=="Stale visor text"),"Only the current visor draw supplies text")
	verify(visor.coverage.targets==null and visor.areas.is_empty() and visor.min_target_px==null and visor.targets_offscreen==null,"Visor targets are explicitly unmeasured")
	var pending:=_begin_panel_sample(w)
	var undrawn:=_end_panel_sample(w,pending,"undrawn")
	verify(undrawn.coverage.texts==null and undrawn.texts.is_empty() and not w.visor.capturing,"A queued redraw alone cannot supply geometry")
	pending=_begin_panel_sample(w)
	w.book.open("inventory")
	var changed:=_end_panel_sample(w,pending,"changed")
	verify(changed.surface=="book" and changed.coverage.texts==null and changed.coverage.targets==null and changed.areas.is_empty(),"A surface change invalidates the sample")
	w.book.close()
	await tap(KEY_M)
	var atlas:=await sample_panel("atlas")
	verify(atlas.surface=="atlas" and atlas.coverage.texts==null and atlas.coverage.targets==null,"Atlas coverage is explicit")
	await tap(KEY_ESCAPE)
	# Exercise the two real landing-view layouts. All actions here are hit
	# probes. The recovery and retirement drills handle the world changes.
	var menu:ExpeditionMenu=shell.menu
	for fatal in [false,true]:
		menu.show_incident({"district":0,"seed":48211,"fatal":fatal,"stored":true,"count":1,
			"cause":"Hard landing","sector":"Landing Bench","destination":"Hearth 002",
			"case":3,"seconds":240.,"travel":114.})
		var recovery:=await sample_panel("loss" if fatal else "recovery")
		var keys:=["restart","title"] if fatal else ["resume"]
		verify(recovery.surface=="incident" and recovery.tab==null and recovery.coverage.targets=="incident_hit_areas","Use the foreground incident menu")
		verify(recovery.coverage.texts=="copy_calls" and not recovery.texts.is_empty(),"Measure the incident text")
		verify(recovery.areas.size()==keys.size(),"Only visible recovery actions are offered")
		for area in menu.areas:
			var rect:Rect2=area.rect
			verify(area.id in keys and menu.hit(rect.get_center()).get("id")==area.id,"The centre of each recovery action resolves to itself")
			keys.erase(area.id)
		verify(keys.is_empty(),"No recovery option is missing")
	menu.hide()
	finish()
