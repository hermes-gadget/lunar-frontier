extends "res://tests/visual/ice_road.gd"
## Resume at the receiving depot just after the second cold consignment.
## Use the field desk and on-foot controls. Avoid changing the lighting,
## rebuilding the terrain or granting any vehicle, fuel or power reserve.
const PowerMeter:=preload("res://scripts/sim/grid.gd")


func exposure(label:String) -> void:
	var light=game.valley.lighting
	var y=game.yard
	var block:Dictionary=y.units[home]
	var sun:Vector3=light.direction
	var visible:bool=game.field.sun_visible(block.position+Vector3.UP*2.,sun)
	var bus:Dictionary=y.grid.bus_for(home)
	print("Room ",PowerMeter.cycle(y.time),"  lamp sun ",visible,"  array ",bus.solar,"  kW   ",bus.charge,"  kWh   ",bus.request," kW")
	check(sun.distance_to(PowerMeter.sun(y.time+y._accum))<.0001,"Production and visual clocks match")
	if label=="ridge":check(not visible,"Roof in terrain shadow")
	await face(block.position+Vector3.UP*2.)
	capture(label)


func wait_until(phase:float) -> void:
	var y=game.yard
	var day:float=y.time+y._accum
	var target:float=day+PowerMeter.CYCLE*fposmod(phase-PowerMeter.cycle(day),1.)
	check(target-day<=550.,"The return save is near the chosen sun angle")
	if failed:return
	tap(KEY_TAB)
	await tick(6)
	tap(KEY_Q)
	await tick(4)
	for i in 10:
		if not await on_row("time:600"):return
		while game.shift.remaining>0. and y.time+y._accum<target:await tick(2)
		if game.shift.remaining>0.:
			pad(JOY_BUTTON_B)
			await tick(3)
		print("Wait ",y.time,"  ",game.shift.reason)
		if y.time+y._accum>=target:break
		await tick(4)
	check(absf(y.time+y._accum-target)<1.2,"Stop at target")
	tap(KEY_TAB)
	await tick(6)


func _run() -> void:
	if "--resume" not in OS.get_cmdline_user_args() or "lf-replay-" not in OS.get_user_data_dir():
		fail("Use an isolated copy of a return campaign")
		quit(1)
		return
	await start_ice()
	if not failed:
		await exposure("return")
		await wait_until(.73)
	if not failed:
		await exposure("ridge")
		await head_to(-4.4,-42.)
		if failed:
			await root_app.shutdown(1)
			return
		await face(game.field.ground(Vector2(2.5,-26.))+Vector3.UP*1.62)
		key(KEY_SHIFT,true)
		key(KEY_W,true)
		await tick(52)
		tap(KEY_SPACE)
		await tick(156)
		key(KEY_W,false)
		key(KEY_SHIFT,false)
		await tick(58)
		print("Beyond the workshop feed ",game.actor.position)
		check(game.actor.position.z>-31.,"Clear the infeed with a running jump")
		if not failed:await head_to(12.,-23.)
		if game.lamp.visible:tap(KEY_F)
		await tick(8)
		check(not game.lamp.visible,"Read the terrain without the suit light")
		await exposure("approach")
		if not game.lamp.visible:tap(KEY_F)
		await tick(8)
		await exposure("lamp")
		check(game.lamp.visible,"Working suit light")
	print("Sunset at Hearth. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
