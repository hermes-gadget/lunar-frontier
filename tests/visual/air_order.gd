extends "res://tests/visual/ridge_return.gd"
## Give the air order priority over the finished frame line. Reconnect
## the field lab once the new array angle can keep it running.


func turn_three() -> void:
	await ride_east()
	if not game or failed:return
	var y=game.yard
	if game.camp.cabin!=home:
		await into_hearth()
		if failed:return
		await save_session()
	for id:int in [press,miner]:
		await hold_load(id)
		if failed:return
	if not y.jobs.has(shop) or y.jobs[shop].completed:return
	for i in 8:
		var start:float=y.time
		if y.grid.bus_for(shop).solar<=.1:
			await dawn()
		else:
			await shipment_pass(i)
		if failed or y.jobs[shop].completed:break
		if y.time-start<6. or not y.jobs[shop].raw.is_empty():break
	print("Ready ",y.jobs[shop].status," powered ",game.provisions.status()," room ",game.camp.cabin," time ",y.time," cargo ",y.units[shop].stock)
	await save_session()


func _run() -> void:
	await turn_three()
	print("Circulation and nursery. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
