extends "res://tests/visual/second_manifest.gd"
## Back away from the depot on the north side of the machine row.
## Plot through the Freight tab directly to the receiving ramp.


func northern_gate() -> void:
	if not game.pilot.driving:await board()
	if failed:return
	if rover.position.z> -53.:
		var away:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),Vector2(8.,-51.),Vector2(17.,-62.)])
		if not await drive(away,"north_gate",65,true):return
	var path:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),Vector2(14.,-58.),Vector2(14.,-54.),
		Vector2(17.,-50.),Vector2(21.,-49.),Vector2(28.,-50.),Vector2(41.,-55.),Vector2(63.,-55.),Vector2(90.,-50.)])
	if not await drive(path,"circle",85):return
	print("Clear gate ",rover.position,"   ",-rover.basis.z,"  ",game.pilot.charge)
	await save_session()


func bring_cold() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await another_shipment()
	if not game or failed:return
	var y=game.yard
	apron_id=y.closest("launch",Vector3.ZERO)
	east_end=y.closest("pylon",EAST_CONTACT,30.)
	var u:Dictionary=y.units[apron_id]
	var bench:Vector3=y.Catalog.receiving("launch",u.position,u.yaw)
	if rover.position.x<60.:await northern_gate()
	if failed or "--gate" in OS.get_cmdline_user_args():return
	if rover.position.distance_to(bench)>12.:
		var road:=await pick_trail("Departure apron  ·  %02d"%apron_id,4)
		if failed or "--plan" in OS.get_cmdline_user_args():return
		print("Terminal approach ",road.slice(-4),"   Goal ",bench)
		if not await drive(road,"cold_up",620):return
		print("Dock ",rover.position,"   range ",rover.position.distance_to(bench),"   heading ",-rover.basis.z,"   time ",y.time,"   ",game.pilot.charge)
		check(rover.position.distance_to(bench)<=12.,"Kestrel close enough to transfer all 48 loads")
		if failed:return
		await save_session()
	if "--dock" in OS.get_cmdline_user_args():return
	if game.pilot.driving:
		tap(KEY_E)
		await tick(49)
	print("Approach ramp ",game.actor.position,"  ",rover.position," ",game.visor.offer)
	await inspect_apron(true)


func _run() -> void:
	await bring_cold()
	print("Cold transfer. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
