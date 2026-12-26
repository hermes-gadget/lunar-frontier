extends "res://tests/visual/ilmenite.gd"
## Take the loaded truck back on the shipping lane. Use the chart for the
## long section. Stay on the south apron for the final bend behind Hearth.


func leave_spur() -> void:
	if not game.pilot.driving:await board()
	if failed:return
	var from:Vector3=rover.position
	var turn:=PackedVector2Array([Vector2(from.x,from.z),Vector2(-1852,1734),Vector2(-1856,1737),
		Vector2(-1861,1737),Vector2(-1866,1734),Vector2(-1868,1729),Vector2(-1867,1723),
		Vector2(-1863,1715),Vector2(-1856,1706)])
	if not await drive(turn,"bend",60):return
	await save_session()


func across() -> void:
	var path:=await pick_trail("Landing Bench")
	if failed:return
	var finish:=ridge_route()
	while path.size()>2 and path[-1].length()<87.:path.remove_at(path.size()-1)
	# Stay on the surveyed line past the clasts west of Landing Bench.
	path.append(Vector2(-68.57,35.))
	path.append(Vector2(-26.,33.))
	for i in range(13,-1,-1):path.append(finish[i])
	print("Back to Harbor ",path.slice(-18))
	if not await drive(path,"return_spur",775):return
	print("Yard ",rover.position,"  ",rover.load_kg," kg  ",game.pilot.charge," kWh   ",game.yard.time)
	check(game.yard.units[shop].position.distance_to(rover.position)<12.,"Tailgate within reach")
	if not failed:await save_session()


func leave_freight(item:String) -> void:
	var y=game.yard
	if game.pilot.driving:
		tap(KEY_E)
		await tick(42)
	check(not game.pilot.driving,"Dismount after hauling "+item)
	if failed:return
	print("Exit position ",game.actor.position," cargo ",y.truck," work ",y.jobs.get(shop,{}).get("status","idle"))
	if game.actor.position.z< -36.:
		await head_to(-3.,-38.)
	else:
		if game.actor.position.z> -26.:await head_to(-4.,-27.)
		if not failed:await head_to(-6.,-28.)
	if failed:return
	if not await inspect_near(shop):return
	await truck_mode()
	if not await on_row("put:"+item,false):return
	var free:int=y.Line.room(y.units[shop],item)
	print("Space ",free," / ",y.Line.capacity(y.units[shop]),"  ",game.terminal.rows[game.terminal.selected])
	capture("free_space")
	if free<y.truck[item] and y.units[shop].level<3:
		if not await on_row("boost"):return
		await tick(127)
		check(y.units[shop].level==3,"Expand storage to 216 for arriving ore")
	if not await on_row("put:"+item):return
	if "--double" in OS.get_cmdline_user_args():
		tap(KEY_ENTER)
		await tick(4)
		check(y.truck.is_empty(),"Repeated deposit must not collect an unrelated pallet")
	await tick(35)
	print("Deposit ",game.terminal.message,"  ",y.truck,"  ",y.jobs.get(shop,{}).get("raw",{}))
	capture("receive_"+item)
	if not failed:await dismiss()
	check(not y.truck.has(item) and rover.load_kg==0.,"Deposit all of the "+item)
	if not failed:await save_session()


func shipment() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await prospect()
	if not game or failed:return
	if rover.position.length()>300.:
		check(rover.load_kg==1008.,"Depart at mass")
		if rover.position.z>1723.:await leave_spur()
		if not failed:await across()
	if not failed:await leave_freight("ilmenite")


func _run() -> void:
	await shipment()
	print("Spur to Harbor. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
