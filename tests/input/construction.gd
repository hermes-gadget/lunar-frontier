extends "res://tests/visual/finish_line.gd"
## Real Main and input path. A level Glass Flats setup isolates construction
## and UI from the campaign. Pad buttons and axes are synthetic.
func motion(axis: JoyAxis, value: float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	e.device=0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func hold(button: JoyButton, down: bool) -> void:
	var e:=InputEventJoypadButton.new()
	e.button_index=button
	e.pressed=down
	e.device=0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func pointer(button: MouseButton) -> void:
	for value: bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=value
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func has_hint(key_text: String, text: String) -> bool:
	for group: Array in game.overlay.hint_groups():
		if [key_text,text] in group: return true
	return false


func check_rows() -> void:
	for actions: Array in game.overlay.hint_rows(1064.):
		var used: float=0.
		for item: Array in actions:
			if used>0.:used+=30.
			used+=item[2]
		check(used<=1064., "Action keys and captions fit on narrow screens")


func book_focus() -> void:
	var book=game.build_book
	pad(JOY_BUTTON_Y)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 5:pad(JOY_BUTTON_DPAD_DOWN)
	motion(JOY_AXIS_LEFT_Y,.95)
	check(game.panel==book and book.page[book.selected]=="receiver","Navigate to the receiver by stick")
	pad(JOY_BUTTON_X)
	motion(JOY_AXIS_LEFT_Y,0.)
	check(game.panel==game.processes,"Read parts while releasing left stick")
	pad(JOY_BUTTON_B)
	await tick(50)
	check(game.panel==book and book.page[book.selected]=="receiver","No invisible repeat after closing parts")
	motion(JOY_AXIS_LEFT_Y,-.94)
	var selected: int=book.selected
	await tick(34)
	check(book.selected!=selected,"Held stick still scrolls the visible book")
	game.inputs.pad_connection(0,false)
	selected=book.selected
	await tick(36)
	check(book.selected==selected,"Disconnect stops menu scrolling")
	motion(JOY_AXIS_LEFT_Y,0.)
	motion(JOY_AXIS_LEFT_Y,.98)
	selected=book.selected
	pad(JOY_BUTTON_START)
	check(root_app.menu.visible,"Pause with a stick held")
	motion(JOY_AXIS_LEFT_Y,0.)
	pad(JOY_BUTTON_START)
	await tick(41)
	check(book.visible and not root_app.menu.visible and book.selected==selected,"Pause released input stays released")
	pad(JOY_BUTTON_B)
	check(game.free_look,"Back to the suit")
	pad(JOY_BUTTON_DPAD_UP)
	key(KEY_W,true)
	motion(JOY_AXIS_RIGHT_X,.93)
	motion(JOY_AXIS_TRIGGER_LEFT,.95)
	await tick(6)
	var chart=game.atlas
	check(game.panel==chart and chart._zoom.x>.9 and chart._stick_pan.x>.9,"Map responds to continuous inputs")
	pad(JOY_BUTTON_START)
	key(KEY_W,false)
	motion(JOY_AXIS_RIGHT_X,0.)
	motion(JOY_AXIS_TRIGGER_LEFT,0.)
	pad(JOY_BUTTON_START)
	var center: Vector2=chart.focus
	var height: float=chart.height
	await tick(24)
	check(chart.focus.is_equal_approx(center) and is_equal_approx(chart.height,height),"No stray map pan or zoom after pause")
	pad(JOY_BUTTON_B)


func rebound_menus() -> void:
	var controls=game.inputs
	controls.rebind("build",JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	check(game.fabricator.mode!="","Accept wins over a rebound Build shortcut")
	pad(JOY_BUTTON_B)
	controls.reset()
	controls.rebind("build",KEY_ENTER,false)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(game.fabricator.mode!="","Enter still accepts when it opens the field kit")
	tap(KEY_ESCAPE)
	controls.reset()
	controls.rebind("wheel",JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	check(game.panel==game.build_book,"Wheel accept wins over rebound A")
	pad(JOY_BUTTON_B)
	controls.reset()
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(game.free_look,"Default LB closes an idle wheel on second tap")
	tap(KEY_Q)
	tap(KEY_Q)
	check(game.free_look,"Default Q closes an idle wheel on second tap")
	controls.rebind("map",KEY_W,false)
	tap(KEY_W)
	tap(KEY_W)
	check(game.panel==game.atlas,"Rebound map shortcut leaves WASD available for panning")
	tap(KEY_ESCAPE)
	controls.reset()


func reach() -> void:
	var f=game.fabricator
	game.equip("solar")
	await tick(4)
	var start: Vector3=f.floor_point()
	pointer(MOUSE_BUTTON_WHEEL_UP)
	var mouse_reach: Vector3=f.floor_point()
	check(is_equal_approx(f.reach_offset,.8) and start.distance_to(mouse_reach)>.76,"Wheel moves reach by 0.8 m")
	pointer(MOUSE_BUTTON_WHEEL_DOWN)
	motion(JOY_AXIS_TRIGGER_LEFT,.91)
	pad(JOY_BUTTON_DPAD_UP)
	check(f.floor_point().is_equal_approx(mouse_reach) and game.free_look,"LT plus up matches the wheel")
	check(has_hint("LT + D-Up / LT + D-Down","Reach +0.8 m"),"Both reach directions require the trigger")
	check(has_hint("D-Down","Relay view"),"Relay view needs no modifier")
	check_rows()
	await tick(5)
	capture("reach")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(is_zero_approx(f.reach_offset) and f.aerial==0,"LT plus down shortens instead of using mast")
	hold(JOY_BUTTON_DPAD_UP,true)
	await tick(41)
	check(f.reach_offset>=2.39,"Held D-pad repeats the reach adjustment")
	hold(JOY_BUTTON_DPAD_UP,false)
	var final_zoom: float=f.reach_offset
	await tick(25)
	check(is_equal_approx(f.reach_offset,final_zoom),"Release stops reach changes")
	var angle: float=f.yaw
	pad(JOY_BUTTON_DPAD_LEFT)
	check(absf(angle_difference(angle,f.yaw)-deg_to_rad(2.))<.0001,"Two degree fine turn")
	hold(JOY_BUTTON_DPAD_RIGHT,true)
	await tick(40)
	hold(JOY_BUTTON_DPAD_RIGHT,false)
	check(angle_difference(angle,f.yaw)<-.057,"Held pad repeats fine turn")
	motion(JOY_AXIS_TRIGGER_LEFT,0.)
	game.inputs.rebind("run",JOY_BUTTON_RIGHT_STICK,true)
	hold(JOY_BUTTON_RIGHT_STICK,true)
	check(has_hint("RS click","Repeat on") and not game.inputs.sprint(),"Repeat follows the remapped run control")
	hold(JOY_BUTTON_RIGHT_STICK,false)
	game.inputs.reset()
	pad(JOY_BUTTON_B)
	check(not f.operating(),"Leave placement")
	game.equip("hearth")
	check(not f.can_repeat() and not has_hint("LS click","Hold to repeat"),"No Repeat hint on the original habitat")
	pad(JOY_BUTTON_B)


func placement() -> void:
	var f=game.fabricator
	var controls=game.inputs
	var count: int=game.yard.units.size()
	await eye(0.,10.,Vector3.ZERO)
	game.equip("solar")
	await tick(5)
	check(f.valid and is_zero_approx(f.reach_offset),"Fresh field placement "+f.note)
	motion(JOY_AXIS_TRIGGER_RIGHT,.95)
	await tick(5)
	check(not f.operating() and game.yard.units.size()==count+1,"RT places exactly one array")
	motion(JOY_AXIS_TRIGGER_RIGHT,0.)
	await eye(-9.,10.,Vector3(-9.,0.,0.))
	game.equip("solar")
	await tick(5)
	hold(JOY_BUTTON_LEFT_STICK,true)
	await tick(3)
	check(f.valid and not controls.sprint() and has_hint("LS click","Repeat on"),"Repeat is held without sprint")
	capture("repeat")
	motion(JOY_AXIS_TRIGGER_RIGHT,.95)
	hold(JOY_BUTTON_LEFT_STICK,false)
	await tick(5)
	check(game.yard.units.size()==count+2 and f.mode=="solar","Neutral between tools rearms first RT press")
	check(not controls.sprint() and has_hint("LS click","Hold to repeat"),"Release leaves no sprint latch")
	await eye(9.,10.,Vector3(9.,0.,0.))
	check(f.valid,"Another valid target "+f.note)
	for v in [.93,.7,.52,.97,.77]:
		motion(JOY_AXIS_TRIGGER_RIGHT,v)
		await tick(1)
	check(game.yard.units.size()==count+2,"No extra build on trigger noise")
	motion(JOY_AXIS_TRIGGER_RIGHT,.15)
	motion(JOY_AXIS_TRIGGER_RIGHT,.95)
	await tick(4)
	motion(JOY_AXIS_TRIGGER_RIGHT,0.)
	check(game.yard.units.size()==count+3 and not f.operating(),"Release re-arms an ordinary single placement")
	check(not controls.sprint(),"Run stays off when leaving repeat")
	pad(JOY_BUTTON_LEFT_STICK)
	check(controls.sprint(),"LS click remains the ordinary sprint toggle in the suit")
	pad(JOY_BUTTON_LEFT_STICK)
	controls.run_toggle=true
	await eye(-9.,10.,Vector3(-9.,0.,-9.))
	game.equip("battery")
	await tick(5)
	key(KEY_SHIFT,true)
	await tick(3)
	check(not controls.sprint() and has_hint("Shift","Repeat on"),"Toggle sprint cannot conflict with keyboard repeat")
	capture("keyboard")
	pointer(MOUSE_BUTTON_LEFT)
	key(KEY_SHIFT,false)
	await tick(4)
	check(game.yard.units.size()==count+4 and f.mode=="battery","Hold Shift while clicking keeps the battery tool")
	tap(KEY_ESCAPE)
	check(not controls.sprint(),"No hidden keyboard sprint after cancel")
	controls.run_toggle=false


func relay() -> void:
	var mast:=place("mast",0.,-8.)
	if not mast:return
	game.equip("battery")
	pad(JOY_BUTTON_DPAD_DOWN)
	check(not game.fabricator.aerial and game.visor.messages[-1].title=="Survey view","Explain an unpowered relay")
	await tick(3)
	capture("relay_off")
	var source: int=game.yard.closest("solar",base)
	check(source!=0 and game.yard.wire(source,mast)>0,"Wire mast into the array circuit")
	await tick(252)
	check(game.yard.units[mast].powered,"Powered mast in range")
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(7)
	var f=game.fabricator
	check(f.aerial==mast,"Plain D-Down still enters aerial mode")
	if f.aerial!=mast:return
	check(has_hint("LT + A","Lower") and has_hint("A","Raise"),"Aerial controls remain visible in placement")
	check_rows()
	capture("relay")
	var h: float=f.height
	hold(JOY_BUTTON_A,true)
	await tick(10)
	hold(JOY_BUTTON_A,false)
	check(f.height>h+3.,"Raise the camera")
	pad(JOY_BUTTON_B)
	check(f.mode=="" and f.aerial==mast and has_hint("LT + A","Lower"),"Cancel returns to relay with height hints")
	await tick(3)
	capture("relay_idle")
	motion(JOY_AXIS_TRIGGER_LEFT,.94)
	hold(JOY_BUTTON_A,true)
	await tick(19)
	hold(JOY_BUTTON_A,false)
	motion(JOY_AXIS_TRIGGER_LEFT,0.)
	check(f.height<h-2.,"LT+A lowers the camera")
	pad(JOY_BUTTON_B)
	check(not f.operating(),"Cancel returns to surface")
	await dismantle(mast)


func dismantle(mast: int) -> void:
	await eye(0.,-3.,Vector3(0.,1.34,-8.))
	var f=game.fabricator
	game.equip("reclaim")
	await tick(5)
	check(f.valid and f.target==mast,"Aim at a working survey relay")
	motion(JOY_AXIS_TRIGGER_RIGHT,.29)
	await tick(52)
	check(f.hold==0. and game.yard.units.has(mast),"A resting finger cannot dismantle")
	motion(JOY_AXIS_TRIGGER_RIGHT,.96)
	await tick(13)
	check(f.hold>.1,"Deliberate trigger engages the hold")
	motion(JOY_AXIS_TRIGGER_RIGHT,.29)
	await tick(44)
	check(f.hold==0. and game.yard.units.has(mast),"Easing below the release threshold cancels")
	motion(JOY_AXIS_TRIGGER_RIGHT,.96)
	await tick(13)
	pad(JOY_BUTTON_START)
	pad(JOY_BUTTON_START)
	await tick(49)
	check(f.hold==0. and game.yard.units.has(mast),"Held RT after a pause must not dismantle")
	motion(JOY_AXIS_TRIGGER_RIGHT,0.)
	motion(JOY_AXIS_TRIGGER_RIGHT,.96)
	await tick(18)
	capture("dismantle")
	await tick(33)
	motion(JOY_AXIS_TRIGGER_RIGHT,0.)
	check(not game.yard.units.has(mast) and not f.operating(),"Fresh full hold returns the relay")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	base=game.field.site("Glass Flats")
	await eye(0.,10.,Vector3.ZERO)
	await book_focus()
	if not failed:rebound_menus()
	if not failed:await reach()
	if not failed:await placement()
	if not failed:await relay()
	print("Construction and menu input. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
