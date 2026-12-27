extends "res://tests/frontier/field_dial.gd"
## Ten numbered shortcuts stay editable from both the field kit and the
## direction pad. An unassigned sector always opens the design picker.
func kit()->bool:
	var wheel=w.wheel
	press_button(JOY_BUTTON_DPAD_LEFT,true)
	await wait(7)
	if not verify(wheel.visible and wheel.quick and wheel.options.size()==10,"Open the empty quick-build dial"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	press_button(JOY_BUTTON_DPAD_LEFT,false)
	await wait(4)
	if not verify(w.book.page=="build" and w.book.context.get("assign_slot")==2,"Bind the second slot directly"):return false
	var name:String=w.book.current().id
	await pad(JOY_BUTTON_A)
	if not verify(w.work.kind==name and w.pilot.hotbar.get(2)==name,"Choosing a design also equips it"):return false
	await pad(JOY_BUTTON_B)
	await tap(KEY_B)
	for i in 10:
		if i!=1:await tap(KEY_0+((i+1)%10))
		await tap(KEY_DOWN)
	if not verify(w.pilot.hotbar.size()==10,"Assign all ten slots from the catalogue"):return false
	await close_pages()
	if not await reload():return false
	wheel=w.wheel
	press_button(JOY_BUTTON_LEFT_SHOULDER,true)
	await wait(5)
	await pad(JOY_BUTTON_Y)
	if not verify(wheel.quick and wheel.visible and w.pilot.hotbar.size()==10,"Open via kit after reload"):return false
	await stick(0.,1.)
	if not verify(wheel.index==5,"Aim at the sixth slot"):return false
	await capture("08-grid")
	await stick(0.,0.)
	press_button(JOY_BUTTON_LEFT_SHOULDER,false)
	await wait(8)
	if not verify(w.work.kind==w.pilot.hotbar[6],"Release to equip slot six"):return false
	await pad(JOY_BUTTON_B)
	key(KEY_Q,true)
	await wait(5)
	await tap(KEY_F)
	await tap(KEY_0)
	if not verify(wheel.index==9 and wheel.quick,"Keyboard zero selects the last shortcut"):return false
	var sites:int=w.works.sites.size()
	await tap(KEY_DELETE)
	if not verify(not w.pilot.hotbar.has(0) and w.works.sites.size()==sites,"Clear slot without dismantling"):return false
	await capture("09-removed")
	await click_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	await click_mouse(MOUSE_BUTTON_LEFT)
	key(KEY_Q,false)
	await wait(6)
	if not verify(w.work.kind==w.pilot.hotbar[1] and not w.book.visible,"Mouse selection wraps to first design"):return false
	await tap(KEY_ESCAPE)
	press_button(JOY_BUTTON_DPAD_LEFT,true)
	await pad(JOY_BUTTON_X)
	press_button(JOY_BUTTON_DPAD_LEFT,false)
	await wait(5)
	if not verify(not wheel.visible and not w.book.visible and not w.pilot.hotbar.has(1),"A cleared slot stays empty on release"):return false
	return await sample_dial()

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	await close_leg(await kit(),false)
