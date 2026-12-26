extends "res://tests/visual/sam_watch.gd"
## Reserve enough capacity for the vacuum furnace by taking the grow
## lights off duty after harvest. Reconnect Kestrel at the occupied wing.


func crew_inverter() -> void:
	var y=game.yard
	if not await open_remote(wing):return
	if not game.pilot.service.station:
		if not await on_row("rover:1"):return
		check(game.pilot.service.station==wing,"Power from C02")
		await tick(23)
	if game.provisions.lamps:
		if not await on_row("crew"):return
		if not await on_row("lamps"):return
		check(not game.provisions.lamps and game.provisions.aboard==2,"Keep both crew on a dark nursery")
		capture("after_harvest")
		await dismiss()
	await dismiss()
	print("Emergency supply ",game.pilot.service.flow,"   ",y.grid.bus_for(home).balance," balance")
	await align_yard()
	if failed:return
	await save_session()


func assemble_reactor() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await start_shadow()
	if not game or failed:return
	var y=game.yard
	if not y.jobs.has(shop) or y.jobs[shop].completed:return
	if game.provisions.harvests==0:await grow_first_crop()
	if failed:return
	await crew_inverter()
	if failed:return
	for i in 12:
		if y.jobs[shop].completed or failed:break
		var a:float=y.time
		var net:Dictionary=y.grid.bus_for(shop)
		if net.solar<game.shift.solar_target(net):
			await dawn()
			if failed:return
		else:
			await shipment_pass(i)
			if failed or y.jobs[shop].completed:break
			if y.time<a+45.:
				await hold_load(lab)
				if failed:return
				await skip(180)
			await align_yard()
		if not failed:await save_session()
	check(y.jobs[shop].completed,"Finish the F40 kit")
	if not failed:
		current()
		await save_session()


func _run() -> void:
	await assemble_reactor()
	print("Commissioning kit. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
