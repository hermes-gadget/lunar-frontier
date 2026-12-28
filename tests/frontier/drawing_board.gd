extends "res://tests/frontier/interface.gd"
## Exercise actual binder controls in an isolated Sandbox. Proposals are
## placed with the field tool. No installation, material or tool state writes.

func picture(label:String):
	await wait(7)
	await capture(label)
	var b=w.book
	if not b.visible:return
	var bounds:=Rect2(Vector2.ZERO,b.span)
	for area in b.areas:
		if not bounds.encloses(area.rect):
			verify(false,label+" clipped control "+area.id)
			return
	verify(true,label+" controls fit")
	for id in ["apply","aux","design_plan","back"]:
		if find_box(id).has_area():verify(find_box(id).size.y>=49.,label+" reachable "+id)

func _row(id:String)->bool:
	var b=w.book
	for i in b.rows.size():
		if b.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Cannot select "+id)

func _floor()->bool:
	var b=w.book
	var kit=w.work
	await look(0.,-.15)
	await tap(KEY_B)
	await picture("10-catalogue")
	await type_query("press")
	if not verify(b.current().get("id")=="press","Exact code before partial results"):return false
	await tap(KEY_ESCAPE)
	await type_query("factory plate")
	if not verify(b.current().get("id")=="deck","Find the factory plate"):return false
	await picture("11-plate")
	if not await click("turn_right") or not await click("slot/3"):return false
	if not verify(w.pilot.hotbar.get(3)=="deck","Remember selected plate"):return false
	if not await click("apply"):return false
	await picture("12-preview")
	if not verify(kit.kind=="deck" and not b.visible,"Preview without placing"):return false
	await tap(KEY_Q)
	if not verify(b.page=="tools" and b.current().id=="style","Tool options"):return false
	await picture("13-pattern")
	if not await click("tool/style/2"):return false
	if not verify(kit.style=="rectangle","Choose rectangle directly"):return false
	await picture("14-rectangle")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await picture("15-perimeter")
	if not verify(kit.style=="perimeter","Perimeter adjacent to rectangle"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not await click("tool/paint/2"):return false
	if not verify(kit.paint==2 and kit.style=="perimeter","Choose blue directly"):return false
	await picture("16-paint")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not await click("next"):return false
	await picture("17-position")
	if not await click("tool/elevation"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await picture("18-offset")
	if not verify(kit.nudge.x==.25 and kit._offset==.25,"Offsets independently adjustable"):return false
	await pad(JOY_BUTTON_X)
	if not verify(kit.nudge.x==.25 and kit._offset==0. and kit.style=="perimeter" and kit.paint==2,"Reset elevation only"):return false
	if not await click("tool/isolate"):return false
	if not await click("prev"):return false
	await picture("19-cut")
	if not verify(not is_inf(w.hab_view._cut),"Isolate a floor"):return false
	if not await _row("reset"):return false
	await pad(JOY_BUTTON_A)
	if not verify(is_inf(w.hab_view._cut) and kit.paint==0 and kit.style=="single" and kit.nudge==Vector3.ZERO,"Explicit reset restores the tool"):return false
	if not await _row("style"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(b.page=="plan" and b.context.get("design")=="deck","Open parts from tool options"):return false
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="tools" and b.current().id=="style" and kit.style=="line","Keep projection after planning"):return false
	await pad(JOY_BUTTON_B)
	await wait(9)
	await tap(KEY_E)
	if not verify(not kit.anchor.is_empty() and not w.works.count("deck"),"First click sets an anchor"):return false
	await look(-.85,-.18)
	await picture("20-line")
	var n:int=kit._active.size()
	if not verify(n>=2 and kit.problem=="","Line can be placed"):return false
	if not verify(kit._repeats.size()>=n-1 and kit._repeats[0].visible,"Ghost shows repeated plates"):return false
	await tap(KEY_Q)
	if not await click("design_plan"):return false
	if not verify(b.context.get("n")==n,"Plan the whole line"):return false
	await close_pages()
	await wait(8)
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="outlines" and w.works.count("deck")==0,"Check row dimensions and price before spending"):return false
	await pad(JOY_BUTTON_A)
	await picture("21-built")
	if not verify(w.works.count("deck")==n,"Install the projected row once"):return false
	for part in kit._repeats:
		if not verify(not part.visible,"Spare ghosts hidden after build"):return false
	await pad(JOY_BUTTON_B)
	return true

func _library()->bool:
	await tap(KEY_TAB)
	await wait(5)
	if not verify(w.book.page=="desk" and not w.book.view.map.visible,"Tab opens Orders"):return false
	if not await pick("instruments"):return false
	await wait(4)
	if not verify(w.book.page=="desk" and w.book.view.map.visible,"Tools shows its locator"):return false
	if not await pick("blueprints"):return false
	await picture("24-library")
	if not verify(w.book.page=="blueprints" and not w.book.view.map.visible,"Blueprint has the full drawing surface"):return false
	await pad(JOY_BUTTON_B)
	await wait(4)
	if not verify(w.book.page=="desk" and w.book.view.map.visible,"Return to the active launcher"):return false
	await close_pages()
	return true

func _excavation()->bool:
	await tap(KEY_B)
	if not await click("tab/"+str(w.book.tabs.size()-1)):return false
	if not await pick("earth"):return false
	await picture("30-cutter")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await picture("31-fill")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await picture("32-grade")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await picture("33-tunnel")
	await tap(KEY_Q)
	if not await click("next"):return false
	if not await click("tool/length"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not await click("tool/grade"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_DPAD_LEFT)
	await picture("34-gradient")
	await pad(JOY_BUTTON_X)
	if not verify(w.work.slope==0. and w.work.size_m==Vector3(7.,5.,9.) and w.work._offset==-.5,"Only grade reset"):return false
	if not await click("tool/width") or not await click("aux"):return false
	if not verify(w.work.size_m==Vector3(6.,5.,9.),"Only width reset"):return false
	if not await _row("reset"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.work.size_m==Vector3(6.,5.,8.) and w.work._offset==-.5,"Default tunnel restored"):return false
	await close_pages()
	await pad(JOY_BUTTON_B)
	await tap(KEY_T)
	for i in 4:
		await picture("40-link-"+str(i))
		await pad(JOY_BUTTON_DPAD_DOWN)
	return true

func exercise():
	if not images or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Run with a disposable LF_PROFILE and LF_FRAMES.")
		quit(2)
		return
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	await wait(116)
	if await _floor() and await _library():await _excavation()
	finish()
