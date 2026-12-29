class_name FlightPanel
extends "res://scripts/ui/drawing.gd"
## Shared pointer and digital navigation. Rows are rebuilt from visible content
## after resize, so keyboard and controller focus follow the same controls.
const Inputs := preload("res://scripts/input/bindings.gd")
const Audio := preload("res://scripts/audio/mix.gd")
var inputs: Inputs
var audio: Audio
var pointer := Vector2(-10000,-10000)
var areas: Array[Dictionary] = []
var selected := 0
var hovered := ""
var page_time := 0.
var clock := 0.
var message := ""
var message_t := 0.
var _held := Vector2i.ZERO
var _repeat_at := 0.
var _last_mouse := Vector2(-100,-100)
# A list with contextual actions can preview on a deliberate hover. Moving
# across other rows on the way to a button must leave its target intact.
var preview_delay:=0.
var _pointed:=-1
var _preview_at:=-1.
var _rail:=Rect2()
var _thumb:=Rect2()
var _grab:=-1.
var _range:=0
var _row_anchor:=0
var _wheel_remainder:=0.
var _pressed_id:=""
var _pressed_row:=-1
var _pressed_until:=0.


func attach(controls: Inputs, mixer: Audio) -> void:
	inputs = controls
	audio = mixer
	if not inputs.navigation_reset.is_connected(reset_navigation):
		inputs.navigation_reset.connect(reset_navigation)
	if not visibility_changed.is_connected(reset_navigation):
		visibility_changed.connect(reset_navigation)
	process_mode = Node.PROCESS_MODE_ALWAYS


func reset_navigation() -> void:
	# Releases in a child page or pause screen never reach the old page.
	_held = Vector2i.ZERO
	_clear_pointer()
	_grab=-1.
	_wheel_remainder=0.
	_pressed_id=""


func _clear_pointer() -> void:
	hovered=""
	_pointed=-1
	_preview_at=-1.
	# Retain the last physical position. Some backends send another motion
	# sample on a device switch, even with the mouse completely stationary.


func preview_on_hover(_id:String)->bool:
	return true


func pressed(id:String,row:=-1)->bool:
	return id==_pressed_id and clock<_pressed_until and (row<0 or _pressed_row==row)


func close_shortcut(event: InputEvent, op: String, reserved: Array = []) -> bool:
	# A rebound field shortcut must not swallow the fixed menu controls.
	if not inputs.pressed(event,op): return false
	if event is InputEventJoypadButton:
		if op=="wheel" and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			return true
		return event.button_index not in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,
			JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,
			JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]
	if event is InputEventMouseButton:
		return event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]
	if event is InputEventKey:
		var key: Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		if op=="wheel" and key in [KEY_Q,KEY_E,KEY_TAB,KEY_PAGEUP,KEY_PAGEDOWN]:
			return true
		return key not in reserved and key not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,
			KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN,KEY_Q,KEY_E,KEY_TAB,KEY_ESCAPE,
			KEY_BACKSPACE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_X]
	return false


func _process(dt: float) -> void:
	if not visible: return
	update_nav(dt)


func update_nav(dt: float) -> void:
	clock += dt
	page_time += dt
	if _preview_at>=0. and clock>=_preview_at:
		_preview_at=-1.
		var item:=hit(pointer)
		if item.get("id","")==hovered and item.get("i",-1)==_pointed:
			choose(_pointed)
	if message_t>0.:
		message_t -= dt
		if message_t<=0.: message = ""
	if _held!=Vector2i.ZERO and clock>_repeat_at:
		_repeat_at = clock+.119
		move_focus(_held)
	queue_redraw()


func clear_page(at := 0) -> void:
	page_time = 0.
	selected = at
	reset_navigation()
	areas.clear()
	queue_redraw()


func tip(s: String, seconds := 3.8) -> void:
	message = s
	message_t = seconds


func effect(key := "select") -> void:
	if audio: audio.one(key,"Interface",(-3. if key=="select" else 0.))


func choose(i: int) -> void:
	if i<0 or i==selected: return
	selected = i
	effect()
	queue_redraw()


func move_focus(_direction: Vector2i) -> void:
	pass


func change_tab(_direction: int) -> void:
	pass


func accept(_id: String = "", _point := Vector2.ZERO) -> void:
	pass


func secondary() -> void:
	pass


func back() -> void:
	pass


func intercept(_event: InputEvent) -> bool:
	return false


func hit(point: Vector2) -> Dictionary:
	for n in range(areas.size()-1,-1,-1):
		if areas[n].rect.has_point(point): return areas[n]
	return {}


func area(rect: Rect2, id: String, index := -1) -> void:
	areas.append({"rect":rect,"id":id,"i":index})


func _controller_axis(axis: JoyAxis, value: float) -> void:
	if axis!=JOY_AXIS_LEFT_X and axis!=JOY_AXIS_LEFT_Y: return
	var direction := _held
	var amt := signi(roundi(value)) if absf(value)>.55 else 0
	if axis==JOY_AXIS_LEFT_X:
		direction.x = amt
		if amt!=0: direction.y=0
	else:
		direction.y = amt
		if amt!=0: direction.x=0
	if direction==_held: return
	_held=direction
	if direction!=Vector2i.ZERO:
		_repeat_at = clock+.385
		move_focus(direction)


func scroll_list(step:int) -> void:
	# A wheel never wraps from the first item to the last. Subclasses
	# with a viewport pan their list and keep the same row under the mouse.
	move_focus(Vector2i.DOWN*signi(step))


func pan_to(_first:int,_anchor:int) -> void:
	pass


func page_button(direction:int) -> void:
	scroll_list(direction)


func rail_width(minimum:=24.) -> float:
	# Reserve space for the hit box before laying out the list. Canvas units
	# shrink a second time below the minimum logical window size.
	var pixels:=maxf(.45,units*get_viewport().get_final_transform().y.length())
	return maxf(minimum,ceilf(25./pixels))

func scrollbar(box:Rect2,top:int,capacity:int,total:int) -> void:
	# All dimensions are in this canvas's units, including pointer hits.
	if total<=capacity or capacity<=0 or box.size.y<=box.size.x*2:
		_grab=-1.
		_range=0
		_rail=Rect2()
		_thumb=Rect2()
		return
	var extent:=box.size.x
	var centre:=box.get_center().x
	_rail=box.grow_individual(0,-extent,0,-extent)
	_range=maxi(0,total-capacity)
	var h:=minf(_rail.size.y,maxf(maxf(36.,extent),_rail.size.y*capacity/total))
	var y:=_rail.position.y+(_rail.size.y-h)*top/maxi(_range,1)
	_thumb=Rect2(box.position.x,y,extent,h)
	if _grab<0.:_row_anchor=selected-top
	draw_rect(Rect2(centre-3.,_rail.position.y,6.,_rail.size.y),NAVY)
	area(_rail,"scroll-track")
	area(_thumb,"scroll-thumb")
	var active:=hovered=="scroll-thumb" or _grab>=0.
	draw_rect(Rect2(centre-7.,y,14.,h),PAPER if active else COPPER)
	for i in 2:
		var slot:=Rect2(box.position+Vector2.DOWN*(box.size.y-extent)*i,Vector2.ONE*extent)
		var id:="scroll-prev" if i==0 else "scroll-next"
		area(slot,id)
		draw_rect(slot,Color("285063") if hovered==id else NAVY)
		chevron(slot.get_center(),Vector2.UP if i==0 else Vector2.DOWN,8.,PAPER,2.5)


func _drag_list(at:Vector2) -> void:
	var t:=(at.y-_rail.position.y-_grab)/maxf(1.,_rail.size.y-_thumb.size.y)
	pan_to(roundi(clampf(t,0.,1.)*_range),_row_anchor)


func _pointer_action(item:Dictionary) -> void:
	match item.id:
		"scroll-prev":scroll_list(-1)
		"scroll-next":scroll_list(1)
		"scroll-thumb":_grab=pointer.y-_thumb.position.y
		"scroll-track":
			_grab=_thumb.size.y*.5
			_drag_list(pointer)
		_:
			_pressed_id=item.id
			_pressed_row=item.i
			_pressed_until=clock+.14
			if item.i>=0:choose(item.i)
			accept(item.id,pointer)


func feed(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree(): return
	if _grab>=0.:
		if event is InputEventMouseMotion:
			pointer=event.position/units
			_drag_list(pointer)
			return
		if event is InputEventMouseButton:
			if not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:_grab=-1.
			return
	if intercept(event): return
	if event is InputEventMouseMotion:
		if _last_mouse.distance_to(event.position)<.6: return
		_last_mouse = event.position
		pointer = event.position/units
		var item := hit(pointer)
		hovered = item.get("id","")
		_pointed=item.get("i",-1)
		_preview_at=-1.
		if _pointed>=0 and _pointed!=selected and preview_on_hover(hovered):
			_held=Vector2i.ZERO
			if preview_delay>0.:_preview_at=clock+preview_delay
			else:choose(_pointed)
		return
	if event is InputEventMouseButton:
		if not event.pressed: return
		_held=Vector2i.ZERO
		_preview_at=-1.
		pointer=event.position/units
		_last_mouse=event.position
		if event.button_index==MOUSE_BUTTON_RIGHT: back()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var direction:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if _wheel_remainder*direction<0.:_wheel_remainder=0.
			_wheel_remainder+=direction*(event.factor if event.factor>0. else 1.)
			var step:=int(_wheel_remainder)
			if step:
				_wheel_remainder-=step
				scroll_list(step)
				_clear_pointer()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var item := hit(pointer)
			if not item.is_empty():_pointer_action(item)
		return
	if event is InputEventJoypadMotion:
		if absf(event.axis_value)>.55 and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:_clear_pointer()
		_controller_axis(event.axis,event.axis_value)
		return
	if not event.is_pressed(): return
	_clear_pointer()
	if event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: move_focus(Vector2i.UP)
			JOY_BUTTON_DPAD_DOWN: move_focus(Vector2i.DOWN)
			JOY_BUTTON_DPAD_LEFT: move_focus(Vector2i.LEFT)
			JOY_BUTTON_DPAD_RIGHT: move_focus(Vector2i.RIGHT)
			JOY_BUTTON_LEFT_SHOULDER: change_tab(-1)
			JOY_BUTTON_RIGHT_SHOULDER: change_tab(1)
			JOY_BUTTON_A: accept()
			JOY_BUTTON_B: back()
			JOY_BUTTON_X: secondary()
	elif event is InputEventKey:
		var k: Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
		match k:
			KEY_UP,KEY_W: move_focus(Vector2i.UP)
			KEY_DOWN,KEY_S: move_focus(Vector2i.DOWN)
			KEY_LEFT,KEY_A: move_focus(Vector2i.LEFT)
			KEY_RIGHT,KEY_D: move_focus(Vector2i.RIGHT)
			KEY_PAGEUP,KEY_Q: change_tab(-1)
			KEY_PAGEDOWN,KEY_E: change_tab(1)
			KEY_TAB: change_tab(-1 if event.shift_pressed else 1)
			KEY_ESCAPE,KEY_BACKSPACE:
				if not event.echo: back()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if not event.echo: accept()
			KEY_X:
				if not event.echo: secondary()


func action_button(rect: Rect2, label: String, id: String, primary := false,
		index := -1, enabled := true) -> void:
	if enabled: area(rect,id,index)
	var hot := enabled and (id==hovered or (index>=0 and index==selected))
	var colour := INK if primary else PAPER
	if not enabled: colour=FAINT
	if primary and enabled:
		draw_rect(rect,PAPER if hot else COPPER)
	elif hot:
		draw_rect(rect,Color("27404f"))
		draw_rect(rect,COPPER,false,1.8)
	else:
		draw_rect(rect,Color(INK,.68))
		draw_rect(rect,BORDER if enabled else Color(BORDER,.42),false,1.25)
	copy(rect.get_center(),label,22,colour,strong,.5)


func hint_key(p: Vector2, pad_key: String, keyboard: String, label: String) -> float:
	var button := pad_key if inputs.pad else keyboard
	var width := keycap(p,button,18,SUB,Color(INK,.73))
	copy(p+Vector2(width+13,0),label,20,TEXT)
	return width+measure(label,20)+42.


func draw_note() -> void:
	if message.is_empty(): return
	var w := minf(measure(message,22,strong)+48.,span.x-100.)
	var box := Rect2(center.x-w*.5,span.y-178,w,54)
	draw_rect(box,DARK)
	line(box.position,box.position+Vector2.DOWN*54,COPPER,4.)
	copy(box.get_center(),message,22,PAPER,strong,.5)


func tab_bar(box: Rect2, tabs: Array, active: int) -> void:
	var w := box.size.x/tabs.size()
	line(box.position+Vector2(0,box.size.y),box.end,BORDER,1.)
	for i in tabs.size():
		var tab := Rect2(box.position+Vector2(i*w,0),Vector2(w,box.size.y))
		var id := "tab:%d" % i
		area(tab,id)
		if i==active or hovered==id:
			draw_rect(tab,Color("182c39"))
			line(tab.position+Vector2(0,tab.size.y),tab.end,COPPER if i==active else FAINT,3.)
		copy(tab.get_center(),tabs[i],22,PAPER if active==i else SUB,strong,.5)


func title_bar(label: String, kicker: String, origin: Vector2, width: float) -> void:
	badge(origin+Vector2(27,22),26.)
	copy(origin+Vector2(75,22),label.to_upper(),38,PAPER,DISPLAY)
	copy(origin+Vector2(width,23),kicker,20,SUB,SMALL,1.)
	line(origin+Vector2(0,69),origin+Vector2(width,69),BORDER,1.6)
