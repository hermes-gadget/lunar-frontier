extends "res://tests/visual/pantry_run.gd"
## Revisit a working mine. Leave by the gap between the quarters and the
## eastern bank. Turn outside the service road before taking a new bearing.


func leave_quarters() -> void:
	if not game.pilot.driving:
		await through_gate()
		if failed:return
		for p:Vector2 in [Vector2(24.,-22.),Vector2(24.,-8.),Vector2(24.,9.)]:
			await head_to(p.x,p.y)
			if failed:return
		await board()
		if failed:return
	if not game.pilot.chase:await _chase()
	var at:=Vector2(rover.position.x,rover.position.z)
	print("Exit ",at,"  heading ",-rover.basis.z,"  kWh ",game.pilot.charge)
	if at.y<24.:
		var ramp:=PackedVector2Array([at,Vector2(2.,41.)])
		rear_button(true,true)
		var clear:=await drive(ramp,"delivery_lane",60,true)
		rear_button(false,true)
		if not clear:return
		await save_session()
	var left:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),Vector2(5.,34.),
		Vector2(2.,27.),Vector2(-5.,24.),Vector2(-12.,27.),Vector2(-26.,42.)])
	if not await drive(left,"south_arc",80):return
	await save_session()


func second_crossing() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await supply_watch()
	if not game or failed:return
	if rover.position.x> -16.:
		await leave_quarters()
		if failed:return
	var line:=await pick_trail("Far Spur")
	if failed:return
	print("Final course ",line.slice(-6),"   kWh ",game.pilot.charge)
	if "--plan" in OS.get_cmdline_user_args():return
	if not await drive(line,"spur",935):return
	print("Parked at Far Spur ",rover.position,"  ",game.pilot.charge," kWh  ",game.provisions.stock)
	check(game.chart.surveyed.has("Far Spur"),"Return to outbound mine")
	if not failed:await save_session()


func _run() -> void:
	await second_crossing()
	print("A second crossing. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
