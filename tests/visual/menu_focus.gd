extends "res://tests/visual/first_light.gd"
## Mouse, keys and controller navigation on a populated late-game save.
const Scenario:=preload("res://scripts/profiling/scenarios.gd")


func aim_at(key:String) -> Vector2:
	var view=game.panel
	for zone:Dictionary in view.areas:
		if zone.id==key:
			return root.get_final_transform()*(zone.rect.get_center()*view.units)
	fail("Missing menu action "+key)
	return Vector2.ZERO


func send(e:InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func motion(p:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	send(e)


func mouse_at(p:Vector2,held:bool,code:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.pressed=held
	e.button_index=code
	send(e)


func push(key:String,code:=MOUSE_BUTTON_LEFT) -> void:
	var p:=aim_at(key)
	if failed:return
	mouse_at(p,true,code)
	mouse_at(p,false,code)


func trigger(axis:JoyAxis,value:float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	send(e)


func lists() -> void:
	tap(KEY_TAB)
	await tick(5)
	var view=game.desk
	check(game.panel==view,"Open the desk")
	if failed:return
	capture("desk")
	if captures:push("tab:1")
	else:tap(KEY_E)
	await tick(6)
	check(view.tab==1 and view.rows.size()>18,"Reach a long list of installations")
	if failed:return
	capture("installations")
	var key:String=view.rows[0].id
	if captures:
		push(key,MOUSE_BUTTON_WHEEL_UP)
		check(view.first==0 and view.selected==0,"Wheel up at the top never wraps")
		push(key,MOUSE_BUTTON_WHEEL_DOWN)
		check(view.first==1 and view.selected==1,"One detent pans the content")
		await tick(3)
		push("next")
		check(view.first==10,"A full page at once")
		await tick(3)
		capture("scroll")
		mouse_at(aim_at("scroll-thumb"),true)
		motion(aim_at("scroll-track")+Vector2(0.,900.))
		mouse_at(Vector2.ZERO,false)
		check(view.first==view.rows.size()-9,"Drag down outside the trough")
		await tick(4)
		capture("bottom")
		push("scroll-next")
		check(view.first==view.rows.size()-9,"Last page never wraps")
	tap(KEY_END)
	await tick(2)
	check(view.selected==view.rows.size()-1,"End reaches the last entry")
	tap(KEY_HOME)
	await tick(2)
	check(view.selected==0 and view.first==0,"Home reaches the first entry")
	trigger(JOY_AXIS_TRIGGER_RIGHT,.75)
	trigger(JOY_AXIS_TRIGGER_RIGHT,.93)
	check(view.first==9,"One trigger movement gives one page")
	trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
	trigger(JOY_AXIS_TRIGGER_LEFT,.82)
	trigger(JOY_AXIS_TRIGGER_LEFT,0.)
	check(view.first==0,"Left trigger restores previous page")
	pad(JOY_BUTTON_DPAD_UP)
	await tick(4)
	check(view.selected==view.rows.size()-1,"D-pad still wraps for a quick jump")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(3)
	pad(JOY_BUTTON_X)
	await tick(5)
	var book=game.processes
	check(game.panel==book and book.tab==0,"Reach the process index")
	if failed:return
	for n in 7:
		if book.rows.size()>12:break
		tap(KEY_D)
		await tick(2)
	tap(KEY_HOME)
	await tick(3)
	capture("recipes")
	check(book.rows.size()>9,"Long recipe list")
	if failed:return
	if captures:
		motion(aim_at(book.rows[2].id))
		await tick(18)
		var recipe:String=book.rows[2].id.get_slice(":",1)
		check(book.selected==2 and book.now==recipe,"Preview the intended recipe")
		for i in range(3,9):
			motion(aim_at(book.rows[i].id))
			await tick(2)
		motion(aim_at("secondary"))
		await tick(13)
		check(book.selected==2 and book.now==recipe,"Crossing unrelated rows leaves the preview alone")
		push("secondary")
		await tick(4)
		check(game.orders.focused==recipe,"Pin the intended recipe")
		capture("pinned")
		push(book.rows[5].id)
		await tick(4)
		check(book.tab==1,"Click a different recipe without waiting for hover")
	else:
		pad(JOY_BUTTON_A)
		await tick(4)
		check(book.tab==1,"Keyboard selection still opens ingredients")


func _run() -> void:
	await boot()
	var scenario:=Scenario.new()
	await root_app._start("restore",scenario.state("factory",false))
	game=root_app.world
	await tick(10)
	if game:await lists()
	else:fail("Campaign fixture")
	print("Menu selections. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
