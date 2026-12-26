extends "res://tests/visual/finish_line.gd"
## Single-array recovery from the controller's Power page. The sandbox
## fixture supplies one batch. The operator must still discover and turn
## the panel via normal input while the grid is shedding the press.


func select_row(key:String) -> bool:
	var ui=game.panel
	if not ui:
		fail("No open panel for "+key)
		return false
	for i in ui.rows.size():
		if ui.rows[ui.selected].id==key:return true
		pad(JOY_BUTTON_DPAD_DOWN)
		await tick(1)
	fail("Could not find "+key)
	return false


func exercise() -> void:
	var yard=game.yard
	var bearing:=Angle.face_sun(yard.time+5.)+PI*.5
	base=game.field.site("Departure Terrace")
	var collector:=place("solar",-16.,12.,bearing)
	var press:=place("press",-18.,0.)
	if failed:return
	check(yard.wire(collector,press)>0,"One local circuit")
	yard.units[press].stock={"ore":2}
	game.actor.warp(game.field.ground(Vector2(base.x-17.,base.z+6.))+Vector3.UP*.09)
	await tick(280)
	var bus:Dictionary=yard.grid.bus_for(press)
	check(bus.shed.has(press) and not yard.units[press].powered,"Low incidence sheds a working press")
	var estimate:Dictionary=yard.alignment(bus)
	check(estimate.id==collector and estimate.count==1,"Identify useful panel")
	var initial:float=bus.solar
	pad(JOY_BUTTON_BACK)
	await tick(4)
	check(game.panel==game.desk,"View opens the field desk")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(4)
	check(game.desk.tab==game.desk.SUPPLY,"Reach Power")
	if not await select_row("power:"+str(collector)):return
	var row:Dictionary=game.desk.rows[game.desk.selected]
	check("Face the Sun" in row.label and "Estimated gain" in row.note,"Preview the useful turn")
	check(row.value=="%+.2f kW"%yard.units[collector].flow,"Preserve live output")
	capture("shortfall")
	pad(JOY_BUTTON_A)
	await tick(4)
	check(game.panel==game.terminal and game.terminal.unit_id==collector,"Open the correct installation")
	if not await select_row("align"):return
	check("kW net" in game.terminal.rows[game.terminal.selected].value,"Show net change")
	check(is_equal_approx(yard.units[collector].yaw,bearing),"Inspection leaves the physical bearing alone")
	capture("target")
	pad(JOY_BUTTON_A)
	await tick(4)
	check(yard.units[collector].deploy>0. and not yard.units[press].powered,"The array must unfold before feeding the press")
	await tick(115)
	check(yard.units[press].powered and yard.units[press].in_process,"Recover through the console")
	var measured:float=yard.grid.bus_for(press).solar-initial
	check(absf(measured-estimate.gain)<.12,"Estimate matches the realignment")
	print("Measured %.2f kW gain after controller action, expected %.2f kW"%[measured,estimate.gain])
	pad(JOY_BUTTON_B)
	await tick(4)
	check(not game.panel,"Back returns to the field")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if game:await exercise()
	else:fail("No expedition")
	print("Operator power recovery. Checks ",checks," Errors ",failed)
	await root_app.shutdown(int(failed>0))
