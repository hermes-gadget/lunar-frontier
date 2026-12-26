extends "res://tests/visual/workshop.gd"
## Sandbox on the Terrace. Install the P06 by hand, then connect a
## pre-charged bank, daylight panel and water supply as the test fixture.
func observe_load() -> void:
	var y=game.yard
	var id:=await build("electrolyser",1370.,850.,"proposal")
	if not id:return
	var u:Dictionary=y.units[id]
	var bank:int=y.construct("battery",Vector3(1380.,0.,850.),0.)
	check(bank>0,y.last_error)
	var extra_bank:int=y.construct("battery",Vector3(1380.,0.,841.),0.)
	check(extra_bank>0,y.last_error)
	var sunlight:int=y.construct("solar",Vector3(1357.,0.,849.),y.Power.face_sun(y.time))
	check(sunlight>0,y.last_error)
	if failed:return
	await tick(390)
	for extra in [bank,extra_bank,sunlight]:
		if y.units[extra].bus!=u.bus:check(y.wire(extra,id)>0,y.last_error)
	await head_to(1370.,844.3)
	if failed or not await inspect_near(id):return
	if not await on_row("surplus",false):return
	check(not u.surplus,"Full rate by default")
	capture("full_rate")
	pad(JOY_BUTTON_A)
	await tick(5)
	check(u.surplus,"Select surplus only with controller")
	if y.units[sunlight].sun_kw<2.:
		print("Panel initially ",y.units[sunlight].light_note)
		for i in range(0,2160,20):
			var panel:Dictionary=y.units[sunlight]
			if y.grid.panel_at(panel.position,panel.yaw,i,sunlight).kw<2.:continue
			y.time=i
			y.grid.refresh_panels(y.time,true)
			break
	y.units[extra_bank].energy=y.Power.charge_limit(y.units[extra_bank])
	y.toggle(extra_bank)
	var reserve:Dictionary=y.units[bank]
	reserve.energy=y.Power.charge_limit(reserve)
	u.stock.water=3
	await tick(128)
	var bus:Dictionary=y.grid.bus_for(id)
	print("P06 ",u.id," ",u.duty," ",100.*u.stack_rate,"% at ",u.flow," kW. Solar ",bus.solar," storage ",bus.storage_flow)
	check(u.in_process and u.phase>0. and u.stack_rate>.1 and u.stack_rate<1.,"Variable reaction")
	check(absf(bus.solar+u.flow)<.01 and is_zero_approx(bus.storage_flow),"Use daylight only")
	capture("partial")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(7)
	if not await on_row("surplus",false):return
	check(game.terminal.tab==game.terminal.TAB_GRID,"Power tab")
	capture("share")
	var prior:float=u.phase
	y.toggle(sunlight)
	await tick(75)
	check(is_equal_approx(prior,u.phase) and u.batch=={"water":1},"Pause loaded batch after cut")
	check(u.duty=="surplus" and is_equal_approx(u.flow,-y.Line.MIN_IDLE),"Only controls draw power")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(6)
	if not await on_row("surplus",false):return
	capture("hold")
	if not await on_row("surplus"):return
	await tick(38)
	check(not u.surplus and not u.powered and is_equal_approx(u.phase,prior),"One 4.2 kW bank cannot supply an 8 kW stack")
	capture("insufficient")
	y.toggle(extra_bank)
	await tick(126)
	check(not u.surplus and u.phase>prior and is_equal_approx(u.flow,-8.),"Resume on bank with keyboard")
	print("After operator override ",u.duty," ",u.flow," kW. Phase ",u.phase)
	capture("override")
	await dismiss()


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	game.actor.warp(game.field.ground(Vector2(1366.,833.))+Vector3.UP*.08)
	await tick(90)
	await observe_load()
	print("P06 reaction control. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
