extends "res://tests/frontier/field_run.gd"
## A real pilot in Frost Basin could bury Hearth with LT + D-pad and then
## got a generic warning about missing support. Use the controller path.

func precision(amount:float)->void:
	var event_axis:=InputEventJoypadMotion.new()
	event_axis.axis=JOY_AXIS_TRIGGER_LEFT
	event_axis.axis_value=amount
	event(event_axis)
	await wait(8)

func exercise():
	await cold()
	if not await fresh(0,2):
		finish()
		return
	w=shell.world
	await wait(30)
	await look(PI*.5,-.24)
	await pad(JOY_BUTTON_Y)
	if w.book.current().get("id")=="oxy_station":await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await wait(18)
	var kit=w.work
	if not verify(kit.kind=="hearth" and kit._active.size()==1,"Start Hearth in Frost Basin"):
		finish()
		return
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(12)
	verify(kit.locked,"Lock the projection")
	var start:Vector3=kit.fixed
	var angle:int=kit.yaw
	await precision(1.)
	for i in 6:await pad(JOY_BUTTON_DPAD_LEFT)
	await wait(15)
	print("LOW   ",kit.problem,"   ",kit.footer())
	verify(kit._fine and kit._offset==-1.5 and kit.yaw==angle,"Left lowers without turning")
	verify(kit.problem.begins_with("Buried") and "LT + D-Right" in kit.problem,"Give the vertical correction")
	await capture("10-buried")
	await precision(0.)
	await wait(10)
	verify(kit.fixed==start and kit.problem.begins_with("Buried"),"Buried warning remains at fixed site")
	await capture("11-released")
	await precision(1.)
	for i in 6:await pad(JOY_BUTTON_DPAD_RIGHT)
	await wait(10)
	verify(kit._offset==0. and kit.fixed==start and not kit.problem.begins_with("Buried"),"Return to original height")
	await capture("12-recovered")
	await precision(0.)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(kit.yaw==posmod(angle+1,4),"Rotation restored")
	key(KEY_CTRL,true)
	for i in 6:await tap(KEY_Z)
	await wait(10)
	verify(kit._offset==-1.5 and "Raise" in kit.problem and "D-Right" not in kit.problem,"Keyboard correction")
	await capture("13-keyboard")
	key(KEY_CTRL,false)
	verify(w.works.sites.is_empty(),"No accidental construction")
	finish()
