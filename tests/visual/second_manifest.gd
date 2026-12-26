extends "res://tests/visual/east_shelf.gd"
## Return to Harbor and load the liquid cargo. Walk back along the cable
## run, with enough room to turn before entering the terminal again.


func descend_shelf() -> void:
	for v in [Vector2(1532.,874.),Vector2(1507.,870.),Vector2(1482.,863.),Vector2(1457.,856.),
			Vector2(1432.,849.),Vector2(1407.,842.),Vector2(1384.,836.),Vector2(1373.,828.),Vector2(1364.,829.)]:
		await head_to(v.x,v.y)
		if failed:return
	await board()
	if failed:return
	var out:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),
		Vector2(1372.,833.),Vector2(1377.,830.),Vector2(1379.,824.),Vector2(1377.,817.),
		Vector2(1371.,812.),Vector2(1363.,811.),Vector2(1354.,810.),Vector2(1343.,807.)])
	if not await drive(out,"clearance",65):return
	print("Westward ",rover.position,"   ",-rover.basis.z,"    ",game.pilot.charge," kWh")
	await save_session()


func another_shipment() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await east_shelf()
	if not game or failed:return
	if not game.pilot.driving and game.actor.position.x>1500.:await descend_shelf()
	if failed:return
	if rover.position.length()>28.:
		var trip:=await pick_trail("Harbor depot  ·  %02d"%shop,4)
		if failed or "--plan" in OS.get_cmdline_user_args():return
		if not await drive(trip,"empty_back",600):return
		print("Receiving ",rover.position,"   ",-rover.basis.z,"   ",game.pilot.charge," kWh")
		check(rover.position.distance_to(game.yard.units[shop].position)<12.,"Return to the workshop")
		if failed:return
		await save_session()
	if "--dock" in OS.get_cmdline_user_args():return
	if game.pilot.driving:
		tap(KEY_E)
		await tick(55)
	if game.actor.position.z< -36.:await head_to(-3.,-38.)
	else:await head_to(-5.,-27.)
	if failed:return
	if not await inspect_near(shop):return
	await truck_mode()
	if not await on_row("manifest:cold",false):return
	capture("fuel_delivery")
	pad(JOY_BUTTON_A)
	await tick(21)
	print("Fuel ",game.terminal.message,"  ",game.yard.truck,"  ",rover.load_kg)
	check(rover.load_kg==864. and game.orders.flight_load(true).is_empty(),"Both fluids at rated loads")
	if failed:return
	capture("cold_weight")
	await dismiss()
	await face(rover.position+Vector3.UP*2.)
	capture("containers")
	await save_session()


func _run() -> void:
	await another_shipment()
	print("Second manifest. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
