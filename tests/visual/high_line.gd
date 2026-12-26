extends "res://tests/visual/propellant.gd"
## Load the last frames over the live freight line, then take the southeast
## track toward Departure Terrace. Stop for a trunk pylon en route.


func east_supply() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await flight_fuel()
	if failed or not game:return
	print("Departure ",game.actor.position,"   ",game.yard.frames," frames and ",rover.load_kg," kg  charge ",game.pilot.charge)
	if not game.pilot.driving:
		if game.camp.cabin:
			await through_gate()
			if failed:return
			await head_to(-4.,-27.)
		if failed:return
		if game.frames<46:await reach_quarry(46)
		if failed:return
		await return_to_truck()
	if failed:return
	if rover.position.x<30.:await east_gate()
	if failed:return
	var road:=await pick_trail("Departure Terrace")
	if failed:return
	print("Outbound ",road.size()," nodes    ",rover.position,"   ",-rover.basis.z)
	if not failed:await save_session()
	if "--plan" in OS.get_cmdline_user_args():return
	var approach:=PackedVector2Array()
	for v in road:
		approach.append(v)
		if v.length()>=745.:break
	if not await drive(approach,"transmission",335):return
	print("Pylon stop ",rover.position,"   ",-rover.basis.z,"  ",game.pilot.charge,"  ",rover.load_kg)
	if not failed:await save_session()


func _run() -> void:
	await east_supply()
	print("East service road. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
