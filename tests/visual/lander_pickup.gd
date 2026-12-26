extends "res://tests/visual/night_power.gd"
## From crew quarters to the workshop. Turn the built-up shelf stock
## into the truss, two radiators and distribution gear for a remote F40.


func approach_depot() -> void:
	if not game.pilot.driving:
		if game.camp.cabin:
			await through_gate()
			if not failed:await head_to(23.5,-21.)
			if not failed:await head_to(23.5,-8.)
			if failed:return
		await board()
		if failed:return
	if not game.pilot.chase:await _chase()
	var lane:=PackedVector2Array([Vector2(24.5,1.),Vector2(24.,-7.),Vector2(23.5,-18.),
		Vector2(21.,-23.),Vector2(15.,-26.),Vector2(5.,-26.),Vector2(-4.,-25.5),Vector2(-10.,-25.)])
	if not await drive(lane,"gear_drive",55):return
	tap(KEY_E)
	await tick(51)
	print("Bay ",game.actor.position,"   exit ",rover.art.entry.global_position,"   parked ",game.yard.parked)
	check(not game.pilot.driving and game.yard.in_reach(game.yard.units[shop].position),"Stand by Kestrel at D01")
	await save_session()


func crate_kit() -> void:
	var y=game.yard
	if y.jobs.has(shop):
		if not await job_console():return
		if not await on_row("release"):return
		await dismiss()
		await dismiss()
	if not await open_remote(shop):return
	await truck_mode()
	if not await on_row("pickkit:fission",false):return
	capture("crate_ready")
	pad(JOY_BUTTON_A)
	await tick(22)
	print("Kit ",y.truck,"  mass ",rover.load_kg,"   ",game.terminal.message)
	check(y.truck==y.Catalog.CARDS.fission.parts,"Load one complete installation kit")
	check(rover.load_kg==95.,"Vehicle physics follow the transfer")
	capture("crate_loaded")
	await dismiss()
	if failed:return
	if y.units[shop].stock.get("frame",0)>0:
		var previous:int=game.frames
		if game.actor.position.distance_to(y.units[shop].position)>10.:
			await head_to(-5.,-23.)
			if not failed:await head_to(-5.,-28.)
			if failed:return
		if not await open_remote(shop):return
		tap(KEY_X)
		await tick(5)
		if not await on_row("take:frame"):return
		check(game.frames>previous,"Take depot frame stock")
		print("Picked up frames ",game.frames,"   ",game.terminal.message)
		await dismiss()
	await save_session()


func field_shipment() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await assemble_reactor()
	if not game or failed:return
	var y=game.yard
	if y.truck.has("truss"):return
	if not y.in_reach(y.units[shop].position):await approach_depot()
	if not failed:await crate_kit()


func _run() -> void:
	await field_shipment()
	print("Full field delivery kit. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
