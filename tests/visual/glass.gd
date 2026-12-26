extends "res://tests/visual/return_spur.gd"
## Head east with fresh build frames. Drive the road marked by the map
## to open a new silica mine across the rim.

func east_gate() -> void:
	if not game.pilot.driving:
		if game.frames<8:await reach_quarry(8)
		if not failed:await return_to_truck()
	if failed:return
	if rover.position.x<18.:
		if not game.pilot.chase:await _chase()
		if not await drive(ridge_route().slice(0,8),"glass_reverse",70,true):return
		await save_session()
	if rover.position.x<30.:
		var road:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),Vector2(24.,-17.),
			Vector2(27.,-23.),Vector2(34.,-28.),Vector2(46.,-31.)])
		if not await drive(road,"rim_bend",45):return
		await save_session()
	print("East ",rover.position,"  heading ",-rover.basis.z," at ",game.yard.time)


func flats() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await shipment()
	if not game or failed:return
	if rover.position.x<100.:await east_gate()
	if failed:return
	var road:=await pick_trail("Glass Flats")
	if failed or "--plan" in OS.get_cmdline_user_args():return
	if not await drive(road,"glass",580):return
	check(game.chart.surveyed.has("Glass Flats"),"Survey the silica deposits")
	print("Arrival ",rover.position," heading ",-rover.basis.z," at ",game.yard.time," charge ",game.pilot.charge)
	if not failed:await save_session()


func _run() -> void:
	await flats()
	print("The far rim. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
