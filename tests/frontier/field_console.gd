extends "res://tests/frontier/interface.gd"
## Fixture only. A full working press with a queued order, a mixed bag and
## optional image captures. Exercise the real field-panel input path.
var press:=0

func _axis(axis:JoyAxis,value:float)->void:
	var motion:=InputEventJoypadMotion.new()
	motion.axis=axis
	motion.axis_value=value
	event(motion)
	await wait(2)

func _step(axis:JoyAxis,value:=1.)->void:
	await _axis(axis,value)
	await _axis(axis,0.)

func _select(id:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Could not reach "+id)

func _shift_click(key:String)->void:
	if not await move_to(key):return
	for state in [true,false]:
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.position=root.get_final_transform()*(w.book.pointer*w.book.units)
		mouse.global_position=mouse.position
		mouse.pressed=state
		mouse.shift_pressed=true
		event(mouse)
		await wait(2)

func _loop()->void:
	var b=w.book
	var seen:={}
	for i in b.rows.size():
		seen[b.current().id]=true
		await pad(JOY_BUTTON_DPAD_DOWN)
	verify(seen.size()==b.rows.size(),"Each item is reachable in one direction")

func _pack()->void:
	w.pilot.cargo={"wire":5,"plate":4,"liner":1,"cartridge":1,"crystal":1,"inclusion":1,
		"regulator":1,"ore":3,"silica":2,"cell":3,"basalt":1,"tiles":2,"filter":1}
	var initial:Dictionary=w.pilot.cargo.duplicate()
	var b=w.book
	b.open("desk")
	await wait(5)
	await capture("10-desk")
	if not await click("row/inventory"):return
	verify(b.page=="inventory" and b.tab==0,"Open the pack from the desk with a single click")
	verify(not b.view.map.visible,"Hide relief map on a child page")
	await _loop()
	if not await _select("stack/wire"):return
	await capture("11-pack")
	await tap(KEY_Z)
	var previous:=INF
	for row in b.rows:
		var k:String=row.id.trim_prefix("stack/")
		var mass:float=w.net.items[k].kg*initial[k]
		verify(mass<=previous,"Descending stack mass")
		previous=mass
	verify(b.current().id=="stack/wire","Mass sort follows selection")
	await _step(JOY_AXIS_RIGHT_Y)
	verify(b.context.get("sort")==2 and b.rows[0].id=="stack/wire","Count sort with right stick")
	if not await click("sort"):return
	verify(b.context.get("sort")==0 and b.current().id=="stack/wire","Click returns to name order")
	await tap(KEY_D)
	verify(b.current().id!="stack/wire","Move across the row with D")
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(b.current().id=="stack/wire","Step back with the controller")
	await pad(JOY_BUTTON_LEFT_STICK)
	verify(b.page=="catalog" and b.rows.size()>2,"Jump to recipes using the chosen item")
	for row in b.rows:
		verify("wire" in w.net.recipes[row.id].inputs,"Ingredient view contains consumers only")
	await capture("12-uses")
	await pad(JOY_BUTTON_B)
	verify(b.page=="inventory" and b.current().id=="stack/wire","Return to the same item")
	await tap(KEY_F)
	verify(b.rows.size()==3 and b.context.get("family")==1,"Filter hand samples")
	await _step(JOY_AXIS_RIGHT_X)
	verify(b.context.get("family")==2,"Filter parts with the right stick")
	if not await click("family/0"):return
	verify(b.rows.size()==initial.size(),"Restore all families")
	if not await click("row/stack/ore"):return
	if not await click("row/stack/ore",true):return
	verify(w.pilot.cargo==initial,"Double-click never drops a stack")
	if not await move_to("row/stack/plate"):return
	verify(b.current().id=="stack/ore","Crossing another tile preserves the transaction")
	await tap(KEY_1)
	await tap(KEY_8)
	verify(b.quantity()==18 and b.amount_edit,"Type a multi-digit quantity")
	await tap(KEY_ESCAPE)
	verify(b.quantity()==1 and b.page=="inventory","Cancel the edit without closing the pack")
	await tap(KEY_2)
	await tap(KEY_ENTER)
	verify(b.quantity()==2 and not b.amount_edit and w.pilot.cargo==initial,"Accept an amount without spending it")
	await _step(JOY_AXIS_TRIGGER_RIGHT)
	verify(b.quantity()==3,"Trigger tap adds one parcel")
	await _axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	await wait(39)
	await _axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	verify(b.quantity()>=14,"Held trigger accelerates")
	var last:int=b.quantity()
	await wait(41)
	verify(b.quantity()==last,"Release stops repeats")
	await pad(JOY_BUTTON_RIGHT_STICK)
	verify(b.quantity()==99999,"All parcels on controller")
	await _step(JOY_AXIS_TRIGGER_LEFT)
	verify(b.quantity()==2,"All minus one follows the selected three-unit ore stack")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not await click("prev"):return
	verify(b.quantity()==2,"Pointer subtracts from the real count")
	for state in [true,false]:
		var all_key:=InputEventKey.new()
		all_key.physical_keycode=KEY_A
		all_key.keycode=KEY_A
		all_key.ctrl_pressed=true
		all_key.pressed=state
		event(all_key)
		await wait()
	verify(b.quantity()==99999,"Ctrl A selects all")
	await tap(KEY_MINUS)
	verify(b.quantity()==2,"Minus uses the selected stack on the keyboard")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not await click("ten_less"):return
	verify(b.quantity()==1,"A coarse step stops at one")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not await click("all"):return
	verify(b.quantity()==1,"Reset to one by mouse")
	if not await click("row/stack/plate"):return
	var point:=find_box("row/stack/plate").get_center()
	w.pilot.cargo.erase("plate")
	b.rebuild()
	var old:Dictionary=w.pilot.cargo.duplicate()
	b._pointer_action(b.hit(point))
	verify(w.pilot.cargo==old and b.message.contains("changed"),"A removed stack cannot activate its neighbour")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1 and b.current().id=="cell","Inspect suit equipment with shoulder"):return
	await capture("13-suit")
	if not await click("tab/2"):return
	if not verify(b.tab==2 and not b.rows.is_empty(),"Nearby stock tab can be clicked"):return
	await capture("14-local")
	b.close()

func _commission()->bool:
	var origin:=Vector3(76.,0.,14.)
	var p:Vector3=w.works.snap("deck",origin+Vector3.UP*w.geo.floor_at(origin+Vector3.UP*4.),0,false,0).pos
	w.actor.position=p+Vector3.BACK*13.
	w.pilot.cargo=w.works.cards.press.cost.duplicate()
	press=w.next_id
	if not verify(w.works.place([{"kind":"press","pos":p,"yaw":0,"color":0}])=="","Build press"):return false
	w.actor.position=p+Vector3.BACK*6.
	await wait(16)
	if not verify(w.net.enqueue_list(press,{"seal":17,"ceramic":2,"foil":11},8)=="","Queue parts"):return false
	var m:Dictionary=w.net.machines[press]
	m.stock={"mesh":20,"wire":11,"ore":2,"plate":3,"alloy":12}
	w.pilot.cargo={"wire":5,"plate":5,"fibre":7}
	return true

func _transfer()->void:
	var b=w.book
	var m:Dictionary=w.net.machines[press]
	b.open("transfer",{"id":press})
	await _loop()
	if not await _select("make_room"):return
	await capture("19-release")
	if not await _select("stack/mesh"):return
	await capture("20-take")
	verify(b.current().room.free==3,"Identify stock beyond all orders")
	await _shift_click("row/stack/mesh")
	verify(m.stock.mesh==17 and w.pilot.cargo.get("mesh")==3,"Shift-click takes only spare units")
	await pad(JOY_BUTTON_LEFT_STICK)
	verify(m.stock.mesh==17,"Quick transfer cannot touch reserved units")
	if not await _select("stack/plate"):return
	var spare:int=b.current().room.free
	await pad(JOY_BUTTON_LEFT_STICK)
	verify(spare>0 and w.pilot.cargo.plate==5+spare,"Move spare stock by controller")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _loop()
	if not await _select("supply_next"):return
	await capture("21-next")
	if not await _select("stack/fibre"):return
	await tap(KEY_RIGHT)
	verify(b.quantity()==2,"Legacy amount arrows")
	await capture("22-store")
	await pad(JOY_BUTTON_LEFT_STICK)
	verify(m.stock.get("fibre",0)==3+spare,"Bound a quick move by real machine space")
	verify(b.quantity()==2,"A shortcut preserves the chosen amount")
	b.close()

func _orders()->void:
	var b=w.book
	b.open("configure",{"id":press})
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await type_query("Pressure seals")
	if not await _select("seal"):return
	await tap(KEY_1)
	await tap(KEY_2)
	await tap(KEY_ENTER)
	verify(b.quantity()==12,"Type an order size")
	await capture("30-batch")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(b.tab==3 and b.rows.size()==3,"Queue remains intact")
	await capture("31-queue")
	b.close()
	b.open("catalog")
	await type_query("transfer")
	await capture("32-long-inlet")
	b.close()

func _drive()->void:
	var b=w.book
	var motor:Dictionary=w.net.machines[press]
	b.open("station",{"id":press})
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _select("pace"):return
	for speed in [90,75,50,25]:
		await tap(KEY_ENTER)
		verify(motor.pace==speed,"Slow to %d"%speed)
	await capture("33-minimum")
	await tap(KEY_ENTER)
	verify(motor.pace==25,"Holding Slower cannot bounce off the limit")
	await tap(KEY_X)
	verify(motor.pace==50,"Keyboard faster works at minimum")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_X)
	verify(motor.pace==50,"Pad faster works at minimum")
	await tap(KEY_ENTER)
	if not await click("aux"):return
	verify(motor.pace==50,"Click faster at minimum")
	b.close()

func _locked_catalogue()->void:
	var b=w.book
	await tap(KEY_B)
	await wait(9)
	await pad(JOY_BUTTON_Y)
	verify(b.lettering.active,"Open the pad keyboard above the catalogue")
	await capture("40-search-pad")
	await pad(JOY_BUTTON_B)
	if not verify(not b.lettering.active,"Cancel a text edit in place"):return
	await type_query("fission")
	if not verify(b.current().get("id","")=="fission","Find a locked design"):return
	var old:Dictionary=w.pilot.hotbar.duplicate()
	await tap(KEY_2)
	verify(w.pilot.hotbar==old and b.message=="That design is locked","Number key respects progression")
	if not await click("slot/2"):return
	verify(w.pilot.hotbar==old and b.message=="That design is locked","Pointer assignment respects progression")
	await capture("41-locked")
	await tap(KEY_ESCAPE)
	if not await click("row/hearth"):return
	if not await click("slot/2"):return
	verify(w.pilot.hotbar.get(2)=="hearth","Assign an unlocked item with one click")
	await capture("42-assigned")
	b.close()

func exercise():
	await cold()
	seed(48211)
	var landing:=OS.get_cmdline_user_args().has("--campaign")
	if not await fresh(0 if landing else 1):finish();return
	w=shell.world
	if landing:
		await _locked_catalogue()
		finish()
		return
	await _pack()
	if not failures and await _commission():
		await _transfer()
		if not failures:await _orders()
		if not failures:await _drive()
	finish()
