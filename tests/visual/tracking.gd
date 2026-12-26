extends "res://tests/visual/return_glass.gd"
## Finish the actual Long Shadow order. The same conveyor row that handled the
## first water delivery now returns optics, valves and cryogenic hardware.


func finish_optics() -> void:
	var y=game.yard
	if not y.jobs.has(shop):return
	var job:Dictionary=y.jobs[shop]
	print("At Harbor ",rover.position," nose ",-rover.basis.z,"  ",game.actor.position,"  duty ",job.status,"  ",game.oxygen)
	if not await job_console():return
	capture("line")
	await dismiss()
	await dismiss()
	for i in 15:
		if job.completed or failed:break
		await skip(300)
		current()
		if not job.raw.is_empty():
			print("Missing ",job.raw,"  truck ",y.truck)
		print("Crew ",game.provisions.status()," air ",game.oxygen,"  shift ",game.shift.reason)
		if i in [0,3,8]:await save_session()
	check(job.completed and y.Line.has_all(y.units[shop].stock,game.orders.stage().goods),"Optics order complete")
	if failed:return
	print("Order ready ",job.turns," operations, ",job.transfers," transfers at ",y.time)
	await save_session()
	if not await job_console():return
	capture("optics_ready")
	if not await on_row("release"):return
	await dismiss()
	await dismiss()
	check(not y.jobs.has(shop),"Release the production row")
	if not failed:await save_session()


func load_optics() -> void:
	if not await open_remote(shop):return
	await truck_mode()
	if not await on_row("manifest",false):return
	capture("tracking_list")
	pad(JOY_BUTTON_A)
	await tick(14)
	print("Tracking order ",game.yard.truck," ",rover.load_kg," at ",rover.position," face ",-rover.basis.z)
	check(game.orders.ready_to_travel() and rover.load_kg==365.,"Collect just the finished order")
	capture("tracking")
	await dismiss()
	if not failed:await save_session()


func tracking_parts() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await glass_delivery()
	if not game or failed or game.orders.ready_to_travel() or game.yard.phase>4:return
	await tick(18)
	check(game.visor._contract_text==game.orders.field_status(),"Refresh the visor after loading the crew watch")
	if game.orders.backup>=60. and game.yard.printed.get("silica",0)>0 and game.yard.printed.get("ilmenite",0)>0:
		check(game.visor._contract_text.begins_with("Workshop cargo"),"The completed power trial has yielded to the manifest")
	capture("field_receipt")
	if game.yard.jobs.has(shop):await finish_optics()
	if not failed:await load_optics()


func _run() -> void:
	await tracking_parts()
	print("Long Shadow workshop. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
