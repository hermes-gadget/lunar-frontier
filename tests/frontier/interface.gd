extends "res://tests/frontier/settler.gd"
## Test clicks, hover, scroll and keyboard/pad navigation in a live campaign.
## Every hit goes through the normal menu and global input handlers.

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
	if not verify(w.pilot.cargo.get("frame")==4 and w.caches.is_empty() and w.pilot.load_kg()<=135.,"Four frames retained under concurrent mining"):return false
	await tap(KEY_I)
	await wait(6)
	await capture("35-inventory")
	if not await click("all"):return false
	await tap(KEY_ESCAPE)
	return true

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	if not await menu_checks():
		await close_leg(false)
		return
	await close_leg(await full_pack(),false)
