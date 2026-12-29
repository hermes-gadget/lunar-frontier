extends "res://tests/frontier/settler.gd"
## Use the public input path for both the small opening dial and full kit.
func press_button(code:JoyButton,down:bool)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=code
	e.pressed=down
	event(e)

func stick(x:float,y:float)->void:
	for i in 2:
		var e:=InputEventJoypadMotion.new()
		e.axis=JOY_AXIS_RIGHT_X if i==0 else JOY_AXIS_RIGHT_Y
		e.axis_value=x if i==0 else y
		event(e)
	await wait(4)

func click_mouse(button:MouseButton)->void:
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=pressed
		event(e)
		await wait(2)

func point(delta:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	# Input.parse_input_event accepts window motion. A 64 px headless
	# window still presents the game in a full-size logical viewport.
	e.relative=root.get_final_transform().basis_xform(delta*maxf(.5,w.wheel.units))
	e.screen_relative=e.relative
	event(e)
	await wait(3)

func sample_dial()->bool:
	var wheel=w.wheel
	var previous:String=w.pilot.preferred
	await tap(KEY_G)
	if not verify(not wheel.visible and w.pulse>0. and w.pilot.preferred==previous,"Tap rescans immediately"):return false
	key(KEY_G,true)
	await wait(23)
	if not verify(wheel.visible and wheel.options.size()==(9 if w.sandbox or w.era()>=4 else 4) and "frost" in wheel.options,"Only discovered mineral types and shallow ice"):return false
	await tap(KEY_1)
	await capture("03-iron")
	# A small tremor near a sector boundary should not swap the return.
	var angle:float=PI/wheel.options.size()
	await point(Vector2.UP*62.)
	await point((Vector2.UP.rotated(angle+.018)-Vector2.UP)*62.)
	if not verify(wheel.index==0,"Stay in the chosen sector at its edge"):return false
	await point((Vector2.UP.rotated(angle+.11)-Vector2.UP.rotated(angle+.018))*62.)
	if not verify(wheel.index==1,"Cross the boundary deliberately"):return false
	await tap(KEY_1)
	await click_mouse(MOUSE_BUTTON_WHEEL_UP)
	if not verify(wheel.index==wheel.options.size()-1,"Scroll up wraps to last resource"):return false
	await capture("04-last")
	await click_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	if not verify(wheel.index==0,"Scroll down to first resource"):return false
	await point(Vector2.RIGHT.rotated(TAU/wheel.options.size()-PI*.5)*77.)
	if not verify(wheel.index==1,"Aim mouse at basalt"):return false
	await click_mouse(MOUSE_BUTTON_LEFT)
	key(KEY_G,false)
	await wait(6)
	if not verify(not wheel.visible and w.pilot.preferred=="basalt" and w.pulse>0.,"Confirm with left click"):return false
	press_button(JOY_BUTTON_RIGHT_SHOULDER,true)
	await wait(20)
	await stick(0.,-.89)
	if not verify(wheel.index==0 and w.controls.pad,"Aim stick at first mineral"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await wait(6)
	if not verify(wheel.index==1,"D-pad wins while stick is still deflected"):return false
	await stick(0.,0.)
	await stick(.0,-.84)
	if not verify(wheel.index==0,"Stick re-engages after release"):return false
	await stick(0.,0.)
	var started:bool=wheel.seam
	await pad(JOY_BUTTON_X)
	if not verify(wheel.seam!=started,"Seam selector"):return false
	await capture("05-industrial")
	await pad(JOY_BUTTON_B)
	press_button(JOY_BUTTON_RIGHT_SHOULDER,false)
	await wait(5)
	if not verify(not wheel.visible and w.pilot.preferred=="basalt","Cancel keeps last scan"):return false
	press_button(JOY_BUTTON_LEFT_SHOULDER,true)
	await wait(8)
	for i in 2:await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(wheel.visible and wheel.options[wheel.index]=="links","Connect on field kit"):return false
	await capture("06-kit")
	await pad(JOY_BUTTON_A)
	press_button(JOY_BUTTON_LEFT_SHOULDER,false)
	await wait(8)
	if not verify(w.book.visible and w.book.page=="links" and not wheel.visible,"Open connector list with A"):return false
	await close_pages()
	key(KEY_Q,true)
	await wait(8)
	await tap(KEY_4)
	await capture("07-salvage")
	await click_mouse(MOUSE_BUTTON_RIGHT)
	key(KEY_Q,false)
	await wait(6)
	if not verify(not wheel.visible and w.work.tool=="","Cancel tool without starting it"):return false
	var saved:Dictionary=w.pilot.pin.duplicate(true)
	key(KEY_G,true)
	await wait(23)
	await tap(KEY_1)
	await click_mouse(MOUSE_BUTTON_WHEEL_UP)
	var previous_filter:bool=wheel.seam
	await pad(JOY_BUTTON_X)
	if not verify(wheel.seam==previous_filter,"Hidden industrial filter does not alter shallow ice"):return false
	key(KEY_G,false)
	await wait(6)
	if not verify(w.pilot.preferred=="frost" and not wheel.seam and not w.returns.is_empty() and w.returns[0].kind=="frost","Shallow ice survives an industrial seam filter"):return false
	await tap(KEY_M)
	await wait(4)
	if not verify(w.map.visible and w.map.survey_item()=="frost","Shallow ice in Survey readout"):return false
	await capture("08-ice-readout")
	await tap(KEY_K)
	await wait(4)
	if not verify(w.book.visible and w.book.page=="seam" and w.book.current().get("id")=="intake","Open Oxygen kit from the atlas"):return false
	await capture("09-station")
	await tap(KEY_ENTER)
	await wait(4)
	if not verify(w.work.kind=="oxy_station" and w.work.tool=="place","Kit enters station placement"):return false
	await tap(KEY_ESCAPE)
	return verify(w.pilot.pin==saved,"Independent scan and placement preserve the map pin")

func exercise()->void:
	if "--resume" in OS.get_cmdline_user_args():
		if not await join_campaign():finish();return
	else:
		await cold()
		seed(48211)
		if not await fresh(0 if "--first" in OS.get_cmdline_user_args() else 2):finish();return
		w=shell.world
	await close_leg(await sample_dial(),false)
