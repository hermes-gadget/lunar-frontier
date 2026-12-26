extends "res://tests/visual/silica.gd"
## Turn clear of the temporary inverter cable and haul the extra production
## stock back west. Use the east approach for a direct run to the depot.

func leave_flats() -> void:
	if not game.pilot.driving:await board()
	if failed:return
	if rover.position.z> -1424.:return
	var turn:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),
		Vector2(1297.,-1435.),Vector2(1297.,-1440.),Vector2(1300.,-1445.),
		Vector2(1306.,-1446.),Vector2(1312.,-1442.),Vector2(1316.,-1435.),
		Vector2(1316.,-1426.),Vector2(1314.,-1419.)])
	if not await drive(turn,"leave_silica",65):return
	check(not game.pilot.service.station,"Retract the supply cable")
	if not failed:await save_session()


func west_rim() -> void:
	var trip:=await pick_trail("Harbor depot  ·  %02d"%shop,4)
	if failed:return
	print("Arrival sector ",trip.slice(-6))
	check(trip[-1].distance_to(Vector2(-6.,-33.))<=11.,"Plot to within unloading distance")
	if not await drive(trip,"return_glass",670):return
	print("Home ",rover.position," mass ",rover.load_kg," battery ",game.pilot.charge," t ",game.yard.time)
	check(rover.position.distance_to(game.yard.units[shop].position)<12.,"Reach the dock")
	if not failed:await save_session()


func glass_delivery() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await prospect_glass()
	if failed or not game:return
	if rover.load_kg==0. and rover.position.length()<100.:return
	check(rover.load_kg==1092.,"Return west with a full load")
	if rover.position.distance_to(game.field.site("Glass Flats"))<32.:await leave_flats()
	# A quicksave made after parking can be 40 m from the map origin.
	# Plot a return only when the cargo is outside Harbor's receiving range.
	if not failed and rover.position.distance_to(game.yard.units[shop].position)>game.yard.DOCK_RADIUS:
		await west_rim()
	if not failed:await leave_freight("silica")
	if not failed:current()


func _run() -> void:
	await glass_delivery()
	print("Silica delivery. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
