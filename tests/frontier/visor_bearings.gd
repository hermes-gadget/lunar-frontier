extends "res://tests/frontier/field_run.gd"
## Measure the actual CanvasItem draw path with the render loop disabled.
var visor:Control

func frame()->String:
	visor.cap_texts.clear()
	visor.queue_redraw()
	await wait(3)
	var words:=PackedStringArray()
	for text in visor.cap_texts:
		var line:String=text.s.strip_edges()
		if not words.has(line):words.append(line)
	return " ".join(words)

func resize_view(resolution:Vector2i)->void:
	root.content_scale_size=resolution
	root.size=resolution
	await wait(3)
	visor.size=Vector2(resolution)

func clear_layout(label:String)->void:
	var bounds:=Rect2(Vector2.ZERO,visor.span).grow(1.)
	var windows:Array=visor._windows.filter(func(box):return box.has_area())
	for i in windows.size():
		verify(bounds.encloses(windows[i]),label+" panel within canvas "+str(windows[i]))
		for j in i:
			verify(not windows[i].intersects(windows[j]),label+" panels clear "+str(windows[i])+" and "+str(windows[j]))
	verify(visor.cap_texts.all(func(t):return t.x>=-1. and t.x+t.w<=bounds.end.x and t.y>=0. and t.y<=bounds.end.y),label+" text within canvas")

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(602286)
	if not await fresh():finish();return
	w=shell.world
	visor=w.visor
	await resize_view(Vector2i(960,540))
	visor.interface_scale=1.25
	visor.capturing=true
	var words:=await frame()
	verify("Oxygen station" in words and "Scan for iron" in words and "Straight ahead" not in words,"Fresh landing retains the opening action · "+words)
	var keys:Array=visor.cap_texts.filter(func(t):return t.s==w.controls.hint("survey"))
	var scans:Array=visor.cap_texts.filter(func(t):return t.s=="Scan for iron")
	verify(keys.size()==1 and scans.size()==1 and absf(keys[0].y-scans[0].y)<5. and keys[0].x+keys[0].w<scans[0].x,"One survey key beside the complete scan action")
	verify("Suggested start" in words and "Choose your first build" not in words and "Tab Orders" in words and visor._windows[0].size.y<=204.,"Landing retains context and Orders within two advice rows")
	clear_layout("Landing")
	w.controls.rebind("survey",KEY_F8,false)
	words=await frame()
	verify("F8 Scan for iron" in words,"Landing follows the current survey binding")
	w.controls.rebind("survey",KEY_G,false)
	var pin:={"name":"Future home","pos":w.actor.position+Vector3.RIGHT*31.,"id":-1}
	w.pilot.pin=pin.duplicate()
	w.scan_for_recipe("basalt","field_tiles")
	if not verify(w.focus.get("item")=="basalt","Recipe scan selects a genuine basalt contact"):finish();return
	verify(w.pilot.pin==pin,"Launching a recipe scan preserves the manual pin")
	var contact:Dictionary=w.focus
	await face(contact.pos+Vector3.UP*.55)
	pin.pos=w.actor.position-w.camera.global_basis.x*31.
	w.pilot.pin=pin.duplicate()
	for resolution in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1280,960),Vector2i(2560,1440)]:
		await resize_view(resolution)
		words=await frame()
		verify(words.contains(w.item("basalt")) and "Straight ahead" in words and "Hand mining" in words,"Selected material, turn, and extraction at %s · %s"%[resolution,words])
		verify("Future home" in words and "Turn left" in words and "Follow the bearing" not in words,"Manual pin remains legible alongside the survey")
		verify(words.contains(w.controls.hint("craft")+" Resume "),"The resumable recipe uses the live shortcut · "+words)
		clear_layout(str(resolution))
	await resize_view(Vector2i(960,540))
	visor.duration=0.
	words=await frame()
	verify("Straight ahead" in words and "Survey map" not in words,"Bearing survives expiry of scan controls")
	verify(visor._used_markers.any(func(box):return box.size==Vector2(30,30) and box.get_center().distance_to(visor.center)<38.),"An aligned contact has a world mark near the sight")
	await pad(JOY_BUTTON_LEFT_STICK)
	words=await frame()
	verify(words.contains(w.controls.hint("wheel")+" Field kit → Craft"),"Controller shows the available Craft route · "+words)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	verify(w.book.visible and w.book.current().id=="field_tiles","Field kit opens the selected recipe on controller")
	w.book.close()
	w.controls.rebind("craft",KEY_K,false)
	await tap(KEY_Z)
	words=await frame()
	verify("K Resume " in words,"The display follows the remapped Craft key")
	await tap(KEY_K)
	verify(w.book.visible and w.book.current().id=="field_tiles","The remapped shortcut opens the selected recipe")
	w.book.close()

	visor.notify("Blocked","Wait for clearance",5.)
	w.scan()
	await tap(KEY_M)
	verify(w.map.visible,"Open actual survey map while scan is queued behind a warning")
	await tap(KEY_ESCAPE)
	visor.duration=0.
	words=await frame()
	verify("Survey map" not in words and "Future home" in words and w.pilot.pin==pin,"Map read dismisses queued scan controls and preserves the pin")
	w.pilot.pin={"id":contact.id,"pos":contact.pos,"name":contact.name}
	words=await frame()
	verify("Pinned" in words and words.count(w.item("basalt"))==1,"A pinned survey contact has one readout")
	w.pilot.pin=pin.duplicate()

	# A nearby target uses the real action offer. Large captions share the visor
	# with the hazard, target action and manual pin at the compact canvas size.
	var away:Vector3=w.actor.position-contact.pos
	away.y=0.
	w.actor.warp(contact.pos+away.normalized()*3.4+Vector3.UP*.2)
	await face(contact.pos+Vector3.UP*.48)
	await wait(18)
	if not verify(w._resource.get("id")==contact.id and "Mine" in w.prompt,"Aim at the focused surface deposit"):finish();return
	visor.caption_scale=1.45
	visor.radio("Keep the seam in sight. The next supply crate is ready at the construction depot.")
	visor.notify("Blocked","Wait for clearance",5.)
	words=await frame()
	verify("Hold to mine" in words and "s per unit" in words,"The real mining offer gives the hold and timing in the draw path")
	verify("Keep the seam in sight" in words and "Wait for clearance" in words,"Hazard and enlarged caption stay visible with the active offer")
	clear_layout("Mining with hazard and large captions")
	visor.duration=0.
	visor.radio_t=0.
	w.advance(300)
	words=await frame()
	verify(w.fast>0 and "Return to real time" in words,"Auto-advance shows the stop action")
	verify("Hold to mine" not in words and "Future home" not in words,"Auto-advance removes inactive world actions and bearings")
	await tap(KEY_E)
	words=await frame()
	verify(w.fast==0 and "Future home" in words and "Hold to mine" in words,"Stopping advance restores the manual bearing and current action")
	verify(w.pilot.pin==pin and w.ops.forge.is_empty(),"HUD transitions leave navigation and fabrication state intact")
	finish()
