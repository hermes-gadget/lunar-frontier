extends "res://tests/frontier/settler.gd"
## Test clicks, hover, scroll and keyboard/pad navigation in a live campaign.
## Every hit goes through the normal menu and global input handlers.

func capture(label:String):
	# Existing slice replays use the first_light _measure_dump hook. For these
	# and opt-in captures, replace that Book-only dump at the capture boundary.
	var measure_panels:=has_method("_measure_dump") or OS.get_environment("LF_PANEL_METRICS")=="1"
	if not images or frames=="" or not measure_panels or not is_instance_valid(shell) or not is_instance_valid(shell.world):
		await super.capture(label)
		return
	print("CHECKPOINT ",label,"   ",(Time.get_ticks_msec()-start_time)/1000.0)
	DirAccess.make_dir_recursive_absolute(frames)
	await process_frame
	var sample:=_begin_panel_sample(_panel_world())
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	var record:=_end_panel_sample(_panel_world(),sample,label)
	var image:=root.get_texture().get_image()
	RenderingServer.render_loop_enabled=false
	if not verify(image!=null and image.save_png(frames.path_join(label+".png"))==OK,"Save review image"):return
	record.image_size=[image.get_width(),image.get_height()]
	var path:=frames.path_join("measure.jsonl")
	var mode:=FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	var file:=FileAccess.open(path,mode)
	if not verify(file!=null,"Open panel measurement log"):return
	file.seek_end()
	verify(file.store_line(JSON.stringify(record)),"Write panel measurement")
	file.close()

func _panel_world()->Node:
	if not is_instance_valid(shell) or shell.menu.visible or shell.settings.visible:return null
	return shell.world

func _panel_scope(world:Node)->Dictionary:
	# Recovery pauses (and on permanent loss retires) the world. Sample the
	# actual foreground menu before consulting the stale book and visor.
	if is_instance_valid(shell) and shell.menu.is_visible_in_tree() and not shell.settings.visible and shell.menu.page=="incident":
		return {"surface":"incident","canvas":shell.menu,"page":"incident","tab":null,"fatal":shell.menu.incident.fatal}
	if not is_instance_valid(world) or not world.live:return {"surface":"unavailable"}
	if world.book.is_visible_in_tree():
		return {"surface":"book","canvas":world.book,"page":world.book.page,"tab":world.book.tab}
	if world.map.is_visible_in_tree():return {"surface":"atlas"}
	if world.wheel.is_visible_in_tree():return {"surface":"wheel"}
	if world.visor.is_visible_in_tree():return {"surface":"visor","canvas":world.visor,"page":"visor","tab":null}
	return {"surface":"unavailable"}

func _begin_panel_sample(world:Node)->Dictionary:
	var drawn:=[false]
	var sample:={"scope":_panel_scope(world),"drawn":drawn}
	var canvas:FlightCanvas=sample.scope.get("canvas")
	if canvas==null:return sample
	sample.was_capturing=canvas.capturing
	canvas.capturing=true
	canvas.cap_texts.clear()
	# Book hit areas are live input data. Its own draw refreshes them.
	var mark_drawn:=func():drawn[0]=true
	sample.mark_drawn=mark_drawn
	canvas.draw.connect(mark_drawn,CONNECT_ONE_SHOT)
	canvas.queue_redraw()
	return sample

func _end_panel_sample(world:Node,sample:Dictionary,label:String)->Dictionary:
	var scope:=_panel_scope(world)
	var canvas:FlightCanvas=sample.scope.get("canvas")
	if is_instance_valid(canvas):
		canvas.capturing=sample.was_capturing
		if canvas.draw.is_connected(sample.mark_drawn):canvas.draw.disconnect(sample.mark_drawn)
	var physical:=DisplayServer.window_get_size()
	var rec:={"schema":2,"frame":label,"surface":scope.surface,"window":[physical.x,physical.y],
		"page":scope.get("page"),"tab":scope.get("tab"),"canvas":null,"ui_scale":null,"units":null,
		"coverage":{"texts":null,"targets":null},"areas":[],"texts":[],"min_target_px":null,
		"min_gap_px":null,"texts_past_right":null,"targets_offscreen":null}
	if scope!=sample.scope:
		rec.reason="Surface changed during capture"
		return rec
	if not is_instance_valid(canvas) or not sample.drawn[0]:
		rec.reason="No supported surface drawn for this capture"
		return rec
	# Convert draw coordinates through the canvas transform and viewport stretch.
	var xf:=root.get_final_transform()*canvas.get_global_transform_with_canvas()
	xf=xf.scaled_local(Vector2.ONE*canvas.units)
	var sy:=xf.y.length()
	var sx:=xf.x.length()
	rec.canvas=[int(canvas.size.x),int(canvas.size.y)]
	rec.ui_scale=canvas.interface_scale
	rec.units=sx
	rec.coverage.texts="copy_calls"
	rec.texts_past_right=0
	# y records the baseline and h derives from the nominal font size.
	for t in canvas.cap_texts:
		var pos:=xf*Vector2(float(t.x),float(t.y))
		var width:=float(t.w)*sx
		var px:=float(t.px)*sy
		if pos.x+width>physical.x+.5:rec.texts_past_right+=1
		rec.texts.append({"s":str(t.s).substr(0,120),"size":int(t.px),"px":snappedf(px,.1),
			"x":snappedf(pos.x,.1),"y":snappedf(pos.y,.1),"w":snappedf(width,.1),"h":snappedf(px*1.25,.1)})
	if scope.surface in ["book","incident"]:
		_measure_panel_targets(rec,canvas as FlightPanel,xf,Vector2(physical))
	else:
		rec.reason="Visor hit targets have no measurement hook"
	return rec

func _measure_panel_targets(rec:Dictionary,book:FlightPanel,xf:Transform2D,physical:Vector2)->void:
	rec.coverage.targets="incident_hit_areas" if rec.surface=="incident" else "book_hit_areas"
	rec.targets_offscreen=0
	var screen:=Rect2(Vector2.ZERO,physical).grow(.5)
	var rects:Array[Rect2]=[]
	var min_dim:=INF
	var min_gap:=INF
	for area in book.areas:
		var r:Rect2=xf*area.rect
		if not screen.encloses(r):rec.targets_offscreen+=1
		rec.areas.append({"id":area.id,"x":snappedf(r.position.x,.1),"y":snappedf(r.position.y,.1),
			"w":snappedf(r.size.x,.1),"h":snappedf(r.size.y,.1)})
		min_dim=minf(min_dim,minf(r.size.x,r.size.y))
		for prev in rects:
			var dx:=maxf(r.position.x-prev.end.x,prev.position.x-r.end.x)
			var dy:=maxf(r.position.y-prev.end.y,prev.position.y-r.end.y)
			min_gap=minf(min_gap,maxf(dx,dy))
		rects.append(r)
	if min_dim<INF:rec.min_target_px=snappedf(min_dim,.1)
	if min_gap<INF:rec.min_gap_px=snappedf(min_gap,.1)

func find_box(key:String)->Rect2:
	for rect in w.book.areas:
		if rect.id==key:return rect.rect
	return Rect2()

func move_to(key:String)->bool:
	var zone:=find_box(key)
	if not verify(zone.has_area(),"On-screen control "+key):return false
	var e:=InputEventMouseMotion.new()
	e.position=root.get_final_transform()*(zone.get_center()*w.book.units)
	e.global_position=e.position
	e.relative=e.position-w.book.pointer*w.book.units
	e.screen_relative=e.relative
	event(e)
	await wait()
	if w.book.hovered!=key:
		print("POINT ",key," expected ",zone.get_center()," moved to ",w.book.pointer," found ",w.book.hovered," resolution ",root.size,"  screen ",root.get_visible_rect()," units ",w.book.units)
		return verify(false,"Hover "+key)
	return true

func click(key:String,double:=false)->bool:
	if not await move_to(key):return false
	for state in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=root.get_final_transform()*(w.book.pointer*w.book.units)
		e.global_position=e.position
		e.pressed=state
		e.double_click=state and double
		event(e)
		await wait(2)
	return true

func type_query(text:String):
	await tap(KEY_SLASH)
	for letter in text:
		var e:=InputEventKey.new()
		e.keycode=OS.find_keycode_from_string(letter)
		e.physical_keycode=e.keycode
		e.unicode=letter.unicode_at(0)
		e.pressed=true
		event(e)
		await wait()
		key(e.keycode,false)
	await tap(KEY_ENTER)
	await wait(6)

func menu_checks()->bool:
	w.survival.select_project("hearth")
	await tap(KEY_B)
	await wait(9)
	await capture("30-construction")
	if not verify(w.book.current().id=="hearth" and not find_box("scroll-thumb").has_area(),"Short list needs no scrollbar"):return false
	if images and not verify(w.book.thumbnail("hearth")!=null,"Hearth showroom art"):return false
	if not await click("turn_right"):return false
	await capture("31-turned")
	if not await click("tab/3"):return false
	await wait(9)
	await capture("32-factories")
	if not await click("row/press"):return false
	if not verify(w.book.current().id=="press" and w.book.visible,"Click to select the press"):return false
	await tap(KEY_ESCAPE)
	await tap(KEY_B)
	await wait(7)
	if not verify(w.book.tab==3 and w.book.current().id=="press","Remember selection and category"):return false
	await type_query("hearth")
	if not verify(w.book.current().get("id")=="hearth","Search across categories"):return false
	await tap(KEY_ESCAPE)
	await type_query("zzzzzzz")
	await capture("33-empty")
	if not verify(w.book.rows.is_empty() and not find_box("scroll-thumb").has_area(),"No matches"):return false
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	await tap(KEY_C)
	await wait(8)
	if not await click("row/field_plate"):return false
	if not await move_to("row/field_seal"):return false
	await wait(18)
	if not verify(w.book.current().id=="field_plate","Hover cannot change active transaction"):return false
	if not await click("next") or not await click("next"):return false
	if not verify(w.book.quantity()==3,"Precise unit steps"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.book.quantity()==4,"Controller quantity"):return false
	if not await click("ten_more") or not await click("ten_less"):return false
	if not verify(w.book.quantity()==4,"Coarse steps"):return false
	await tap(KEY_ESCAPE)
	return true

func full_pack()->bool:
	var original_cases:Dictionary=w.caches.duplicate(true)
	if not await mine("ore",8):return false
	if not await mine("basalt",7):return false
	if not verify(w.pilot.load_kg()>130.,"Near capacity"):return false
	await tap(KEY_C)
	await wait(6)
	# Eight iron against the four-frame Hearth job already quotes four runs.
	if not verify(w.book.quantity()==4,"Affordable runs are the opening quote"):return false
	if not await click("row/field_frame"):return false
	if not verify(w.ops.forge.is_empty() and w.pilot.cargo.ore==8,"Row selection cannot spend stock"):return false
	if not await click("apply"):return false
	await wait(45)
	if not verify(w.pilot.reserved_kg==64 and w.pilot.room("basalt")==0,"No phantom space during fabrication"):return false
	if not verify(" short" not in w.book.current().description and "Reserved" in w.book.current().description,"Paid materials no longer shown as missing"):return false
	await capture("34-reservation")
	await tap(KEY_ESCAPE)
	if not await reload():return false
	if not verify(w.pilot.reserved_kg==64,"Reserved mass on load"):return false
	await face(w.geo.nearest("basalt",w.actor.position,1)[0].pos+Vector3.UP*.5)
	key(KEY_E,true)
	await wait(2120)
	key(KEY_E,false)
	await wait(60)
	if not verify(w.pilot.cargo.get("frame")==4 and w.caches==original_cases and w.pilot.load_kg()<=w.pilot.MAX_KG,"Four frames retained under concurrent mining without changing any cache"):return false
	await tap(KEY_I)
	await wait(6)
	await capture("35-inventory")
	if not await click("all"):return false
	await tap(KEY_ESCAPE)
	return true

func _control_symbols()->void:
	var transit:FontFile=preload("res://assets/identity/transit.ttf")
	for face:FontFile in [transit,preload("res://assets/identity/apogee.ttf"),preload("res://assets/identity/meridian.ttf")]:
		# Inspect the actual font instead of letting the desktop silently
		# substitute its own arrows on the test machine.
		var supported:=face.get_supported_chars()
		for mark in "←↑→↓↔·×°±−–…":
			verify(mark in supported,face.get_font_name()+" includes "+mark)
	for face:Font in [w.book.typeface,w.book.strong]:
		verify(transit in face.fallbacks,"Body text and keycaps include the local control symbols")

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	_control_symbols()
	if not await menu_checks():
		await close_leg(false)
		return
	await close_leg(await full_pack(),false)
