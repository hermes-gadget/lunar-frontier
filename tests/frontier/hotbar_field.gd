extends "res://tests/frontier/field_dial.gd"
## Real visor, projection and field dial. Keep the original quick_build
## checks separate so the single-bar controls get their own regression run.
const FULL:=["deck","airlock","ramp","lamp","digger","press","depot","assembler","bore","lab"]

func _set_bars()->void:
	var bars=w.pilot.bars
	bars.slots[0]={1:"hearth",5:"stairs",0:"shaft"}
	for i in FULL.size():bars.slots[1][(i+1)%10]=FULL[i]
	bars.slots[2]={1:"battery",2:"solar",3:"pylon",8:"fuel_cell"}
	bars.rename("Habitat transfer",1)
	bars.rename("Power backbone",2)
	if "--wide" in OS.get_cmdline_user_args():bars.rename("WWWWWWWWWWWWWWWW",3)

func _hud(name:String)->void:
	await wait(6)
	await capture(name)
	if not images:return
	var ui=w.visor
	var bar:=Rect2()
	for item in ui._windows:
		if absf(item.end.y-ui.span.y+25.)<.1 and absf(item.get_center().x-ui.center.x)<.1:
			bar=item
	if not verify(bar.has_area(),name+" active bar on visor"):return
	verify(Rect2(Vector2.ZERO,ui.span).encloses(bar),name+" slot bounds")
	for item in ui._windows:
		if item!=bar:verify(not item.intersects(bar),name+" separate from "+str(item))

func _wheel(name:String)->void:
	await wait(5)
	await capture(name)
	if not images:return
	var d=w.wheel
	var occupied:=[Rect2(d.center-Vector2.ONE*370.,Vector2.ONE*740.)]
	for id in d.dial.areas:
		var rect:Rect2=d.dial.areas[id]
		verify(Rect2(Vector2.ZERO,d.span).encloses(rect),name+" fit "+id)
		for previous in occupied:verify(not previous.intersects(rect),name+" separate control "+id)
		occupied.append(rect)

func _analog(axis:JoyAxis,value:float)->void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	event(e)
	await wait(2)

func _turn()->bool:
	var bars=w.pilot.bars
	await _hud("20-walk")
	await tap(KEY_BRACKETRIGHT)
	if not verify(bars.active==1 and not w.work.tool,"Turn a bar without equipping"):return false
	await _hud("21-full")
	await tap(KEY_0)
	if not verify(w.work.kind=="lab" and w.work.tool=="place","Numeric slot on the new bar"):return false
	await _hud("22-projection")
	await tap(KEY_R)
	var yaw:int=w.work.yaw
	await tap(KEY_PAGEDOWN)
	if not verify(bars.active==2 and w.work.kind=="lab" and w.work.yaw==yaw,"Turn a bar without changing the drawing in hand"):return false
	await tap(KEY_ESCAPE)
	return verify(not w.work.tool,"Put away projection")

func _pad_dial()->bool:
	var bars=w.pilot.bars
	var d=w.wheel
	press_button(JOY_BUTTON_DPAD_LEFT,true)
	await wait(4)
	if not verify(d.visible and d.quick and d.options[0]=="battery","Hold D-left on the working bar"):return false
	await _analog(JOY_AXIS_TRIGGER_LEFT,.95)
	await _analog(JOY_AXIS_TRIGGER_LEFT,.86)
	if not verify(bars.active==1 and d.options[0]=="deck","One turn per held trigger"):return false
	await _analog(JOY_AXIS_TRIGGER_LEFT,.19)
	await _analog(JOY_AXIS_TRIGGER_LEFT,.9)
	await _analog(JOY_AXIS_TRIGGER_LEFT,.0)
	if not verify(bars.active==0 and d.options[0]=="hearth","Re-arm on release"):return false
	await _analog(JOY_AXIS_TRIGGER_RIGHT,.99)
	await _analog(JOY_AXIS_TRIGGER_RIGHT,.84)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(bars.active==1 and d.index==1,"RT and D-pad select independently"):return false
	await _wheel("23-pad")
	press_button(JOY_BUTTON_DPAD_LEFT,false)
	await wait(3)
	await _analog(JOY_AXIS_TRIGGER_RIGHT,.91)
	await _analog(JOY_AXIS_TRIGGER_RIGHT,.0)
	if not verify(not d.visible and w.work.kind=="airlock" and w.works.sites.is_empty(),"Holding RT across close cannot place a design"):return false
	await pad(JOY_BUTTON_B)
	press_button(JOY_BUTTON_LEFT_SHOULDER,true)
	await pad(JOY_BUTTON_Y)
	if not verify(d.index==1 and d.quick,"Return to the chosen shortcut"):return false
	await pad(JOY_BUTTON_LEFT_STICK)
	press_button(JOY_BUTTON_LEFT_SHOULDER,false)
	await wait(3)
	if not verify(not d.visible and w.book.visible and w.book.page=="hotbar" and w.book.current().details.slot==2,"Go from dial to same slot in the editor"):return false
	await capture("24-manager")
	await pad(JOY_BUTTON_B)
	return verify(w.free_look and not w.book.visible,"Field focus after pad editor")

func _cursor(p:Vector2,click:=true)->void:
	var screen:Vector2=root.get_final_transform()*(p*w.wheel.units)
	var motion:=InputEventMouseMotion.new()
	motion.position=screen
	motion.global_position=screen
	motion.relative=Vector2.ONE
	motion.screen_relative=motion.relative
	event(motion)
	await wait(3)
	if not click:return
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=screen
		e.global_position=screen
		e.pressed=pressed
		event(e)
		await wait(2)

func _button(id:String)->bool:
	var rect:Rect2=w.wheel.dial.areas.get(id,Rect2())
	if not verify(rect.has_area(),"Dial includes "+id):return false
	await _cursor(rect.get_center())
	return true

func _mouse_dial()->bool:
	var bars=w.pilot.bars
	var d=w.wheel
	await click_mouse(MOUSE_BUTTON_MIDDLE)
	if not verify(d.visible and d.quick and d.dial.mouse and not w.free_look,"Middle click frees the cursor"):return false
	await click_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	if not verify(bars.active==2 and d.index==1,"Pointing mode scrolls the bar"):return false
	await _wheel("25-point")
	if images:
		if not await _button("bar/1"):return false
		if not verify(bars.active==1,"Click a named bar"):return false
		await _cursor(d.center+Vector2.DOWN*238.,false)
		if not verify(d.index==5,"Hover a sector by absolute cursor position"):return false
		if not await _button("edit"):return false
		if not verify(w.book.visible and w.book.page=="hotbar" and w.book.current().details.slot==6,"Edit exactly the hovered sector"):return false
		await tap(KEY_ESCAPE)
		await click_mouse(MOUSE_BUTTON_MIDDLE)
		await _cursor(d.center+Vector2.UP*238.,false)
		await _cursor(d.center+Vector2.DOWN*238.,false)
		if not await _button("clear"):return false
		if not verify(w.pilot.hotbar.size()==10 and d.visible,"Crossing slots to reach Clear does not erase a shortcut"):return false
		await _cursor(d.center+Vector2.UP.rotated(TAU*.2)*246.,false)
		await _wheel("27-clear")
		await _cursor(d.center+Vector2.UP.rotated(TAU*.2)*246.)
		if not verify(not w.pilot.hotbar.has(3) and w.pilot.hotbar.size()==9 and d.visible,"Pointer clears the chosen slot only"):return false
		if not await _button("assign"):return false
		await _cursor(d.center+Vector2.DOWN*246.)
		if not verify(w.book.visible and w.book.context.get("assign_slot")==6,"Replacement targets the clicked design"):return false
		await tap(KEY_ESCAPE)
		await click_mouse(MOUSE_BUTTON_MIDDLE)
		if not await _button("bar/3"):return false
		await _wheel("26-unassigned")
		await _cursor(d.center+Vector2.UP.rotated(TAU*.9)*244.)
		if not verify(w.book.visible and w.book.context.get("assign_slot")==0 and not d.visible,"Point to an empty sector to assign slot zero"):return false
		var kind:String=w.book.current().id
		await tap(KEY_ENTER)
		if not verify(w.work.kind==kind and w.pilot.hotbar=={0:kind} and w.free_look,"Picker equips and returns the pointer"):return false
		await click_mouse(MOUSE_BUTTON_MIDDLE)
		if not await _button("bar/0"):return false
		await _cursor(d.center+Vector2.UP.rotated(TAU*.4)*244.)
		if not verify(w.work.kind=="stairs" and not d.visible and w.free_look,"Mouse changes active drawing without placing it"):return false
		await tap(KEY_ESCAPE)
		await click_mouse(MOUSE_BUTTON_MIDDLE)
	await click_mouse(MOUSE_BUTTON_RIGHT)
	if not verify(not d.visible and w.free_look,"Close with right click"):return false
	await click_mouse(MOUSE_BUTTON_MIDDLE)
	await click_mouse(MOUSE_BUTTON_MIDDLE)
	return verify(not d.visible and w.free_look,"Toggle middle click without accepting")

func _custom_bindings()->bool:
	var bars=w.pilot.bars
	var input=w.controls
	input.rebind("inventory",-MOUSE_BUTTON_MIDDLE,false)
	input.rebind("light",KEY_H,false)
	input.rebind("map",KEY_BRACKETRIGHT,false)
	input.rebind("north",KEY_1,false)
	await tap(KEY_1)
	if not verify(not w.work.tool,"Custom movement key takes precedence over a shortcut"):return false
	var was:bool=w.pilot.lamp
	await tap(KEY_H)
	if not verify(w.pilot.lamp!=was and not w.book.visible,"Remapped H still operates the lamp"):return false
	var active:int=bars.active
	await tap(KEY_BRACKETRIGHT)
	if not verify(w.map.visible and bars.active==active,"Map rebind overrides bar change"):return false
	await tap(KEY_ESCAPE)
	await click_mouse(MOUSE_BUTTON_MIDDLE)
	if not verify(not w.wheel.visible and w.book.visible and w.book.page=="inventory","Middle button respects inventory assignment"):return false
	await tap(KEY_ESCAPE)
	await tap(KEY_PAGEDOWN)
	if not verify(bars.active==posmod(active+1,bars.names.size()),"Alternate field bar control"):return false
	key(KEY_Q,true)
	await tap(KEY_F)
	await tap(KEY_H)
	key(KEY_Q,false)
	if not verify(w.book.visible and w.book.page=="hotbar" and w.pilot.lamp!=was,"Editor remains available inside dial"):return false
	await tap(KEY_ESCAPE)
	input.reset()
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():
		for ui in [w.visor,w.book,w.wheel]:ui.interface_scale=1.25
	await wait(45)
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	_set_bars()
	if not await _turn() or not await _pad_dial() or not await _mouse_dial() or not await _custom_bindings():
		await close_leg(false,false)
		return
	verify(w.works.sites.is_empty() and w.pilot.cargo==cargo,"No installation or inventory changes")
	finish()
