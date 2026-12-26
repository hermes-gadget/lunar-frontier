extends "res://tests/visual/long_shadow.gd"
## From the commissioned ridge to Far Spur. Ask for a line on the map,
## then steer and brake along the same suggested markers through the region.


func pick_trail(label:String,layer:=0) -> PackedVector2Array:
	var empty:=PackedVector2Array()
	var chart=game.chart
	var prior:float=chart.kilometres
	if chart.waypoint!=label:
		tap(KEY_M)
		await tick(6)
		if game.panel!=game.atlas:
			fail("Open Kestrel map")
			return empty
		var atlas=game.atlas
		for i in 5:
			if atlas.tab==layer:break
			pad(JOY_BUTTON_RIGHT_SHOULDER)
			await tick(3)
		for i in atlas._list.size():
			if atlas._list[atlas.selected].label==label:break
			pad(JOY_BUTTON_DPAD_DOWN)
			await tick(2)
		pad(JOY_BUTTON_A)
		await tick(6)
	var t:=steps
	while chart.guide.pending() and steps-t<1400:await tick(2)
	print("Chart ",chart.waypoint,"  ",chart.guide.state,"   ",chart.guide.examined,"   ",chart.drive_note())
	check(game.free_look and chart.waypoint==label and chart.guided,"Plot "+label)
	check(chart.kilometres<prior+.003,"Plotting cannot survey freight")
	if failed:return empty
	var route:PackedVector2Array=chart.guide.nodes.duplicate()
	print("Direction ",route)
	tap(KEY_M)
	await tick(7)
	capture("trail")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(6)
	capture("grades")
	pad(JOY_BUTTON_B)
	await tick(5)
	check(game.free_look,"Leave the survey")
	if failed:return empty
	await tick(16)
	capture("markers")
	await save_session()
	return route


func bound_south() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await call_home()
	if not game or failed:return
	if not game.pilot.driving:
		await leave_ridge()
		if failed:return
	var route:=await pick_trail("Far Spur")
	if failed:return
	if "--plan" in OS.get_cmdline_user_args():return
	if not await drive(route,"spur",955):return
	check(game.chart.surveyed.has("Far Spur"),"Survey ilmenite")
	check(not game.chart.guided,"Arrive at the mine")
	print("Arrival ",rover.position,"  ",game.pilot.charge," kWh   ",game.frames," frames")
	if not failed:await save_session()


func _run() -> void:
	await bound_south()
	print("Passing the basin. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
