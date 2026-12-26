extends "res://tests/visual/road_shift.gd"
## The first revenue service uses traces and hardware paid for on the
## preceding two journeys. No generated survey, market or free stock.


func take_road_parts() -> void:
	var y=game.yard
	var task:Dictionary=y.jobs.get(shop,{})
	if task.is_empty():return
	check(task.completed and y.units[shop].stock.get("hauler",0)==1,"Both road kits delivered to the factory")
	if failed or not await job_console():return
	if not await on_row("release"):return
	await dismiss()
	await dismiss()
	check(not y.jobs.has(shop),"Release the four connected machines")
	await align_yard()


func plant_exchange() -> void:
	await take_road_parts()
	if failed:return
	await through_gate()
	for p:Vector2 in [Vector2(13.,-26.),Vector2(4.,-25.),Vector2(4.,-15.5),Vector2(-8.,-15.5),Vector2(-9.,-5.),Vector2(-20.,-5.)]:
		if not failed:await head_to(p.x,p.y)
	if failed:return
	exchange=await build("dispatch",-17.,-14.,"exchange",-2)
	if not exchange:return
	var bay:Dictionary=game.yard.units[exchange]
	print("Road bay ",exchange,"  ",bay.position,"  yaw ",rad_to_deg(bay.yaw)," kit ",game.frames)
	check(absf(rad_to_deg(bay.yaw)-30.)<.1,"Align loading lane with the surveyed road")
	await tick(240)
	await focus(exchange,2.3)
	check(bay.powered,"Berth live")
	capture("terminal")
	await save_session()


func sign_tern() -> void:
	var y=game.yard
	if not await open_remote(exchange):return
	if not await on_row("dispatch"):return
	var view=game.dispatch
	if not await on_row("plan:"+str(cold_depot)):return
	print("Drive ",view.survey.get("message")," actual fit ",view.survey.get("distance"))
	check(view.survey.ok,"Road certified from actual history")
	capture("certificate")
	if failed or not await on_row("manifest"):return
	if not await on_row("choose:1"):return
	if not await on_row("select:ice"):return
	if not await on_row("rate",false):return
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(4)
	capture("waybill")
	if not await on_row("sign"):return
	check(view.serial>0 and view.tab==view.SERVICE,"Sign with the completed kit. "+view.message)
	if failed:return
	var t:Dictionary=y.fleet.lines[view.serial]
	check(t.minimum==3 and t.rate==0 and t.sending==["","ice"],"Minimum return of three pallets")
	check(not y.units[shop].stock.has("hauler") and not y.units[shop].stock.has("railstock"),"Exchange and drive kit consumed")
	await tick(130)
	print("Commissioned ",t.id,"  ",t.status,"  ",t.limits,"  miner depot ",y.units[cold_depot].stock)
	capture("departure")
	if not await on_row("map"):return
	await tick(19)
	capture("supply_road")
	await dismiss()
	await tick(85)
	capture("on_road")
	current()
	await save_session()


func launch_freight() -> void:
	await ready_for_tern()
	if failed or not game:return
	if not exchange:await plant_exchange()
	if not failed and game.yard.fleet.lines.is_empty():await sign_tern()


func _run() -> void:
	await launch_freight()
	print("Commission the first paid mission. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
