extends "res://tests/visual/workshop.gd"
## Work orders are submitted with both keyboard and controller commands.
## Wait with the shift clock and relaunch with an active scheduled run.
func job_console() -> bool:
	if game.panel:await dismiss()
	tap(KEY_TAB)
	await tick(5)
	if not await on_row("work:"+str(shop)):return false
	check(game.panel==game.workshop and game.workshop.depot==shop,"Select the workshop")
	return not failed


func current() -> void:
	var bus:Dictionary=game.yard.grid.bus_for(shop)
	print("Grid at %.2f  %.2f requested  %.2f generation  %.2f store  shed "%[game.yard.time,bus.request,bus.generation,bus.charge],bus.shed)
	var task:Dictionary=game.yard.jobs.get(shop,{})
	if not task.is_empty():
		print("Order %d / %d   %s   %s needed   %d trips   "%[task.turns,task.total,task.status,task.raw,task.transfers],game.yard.units[shop].stock)


func start_job() -> void:
	current()
	if not await job_console():return
	var ui=game.workshop
	check(ui.layout_info.nodes.size()==5,"All tools linked to one depot")
	capture("order_console")
	if not await on_row("products"):return
	await on_row("make:ceramic")
	if failed:return
	tap(KEY_RIGHT)
	await tick(4)
	pad(JOY_BUTTON_X)
	await tick(4)
	check(ui.repeat and ui.quantity_index==1,"Auto replenish for two batches")
	capture("replenishment")
	pad(JOY_BUTTON_B)
	await tick(3)
	for i in 3:
		pad(JOY_BUTTON_LEFT_SHOULDER)
		await tick(4)
	check(ui.tab==0,"Gamepad return to workshop")
	if not await on_row("stage"):return
	check(ui.review and ui.plan.raw=={"ore":7},"Count remaining raw inputs")
	capture("cargo_bill")
	pad(JOY_BUTTON_A)
	await tick(26)
	check(game.yard.jobs.has(shop),"Live work order created")
	if not game.yard.jobs.has(shop):return
	var task:Dictionary=game.yard.jobs[shop]
	check(task.missing.is_empty() and task.raw=={"ore":7},"Supply accounted")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(8)
	capture("machine_row")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(8)
	capture("shortage")
	await dismiss()
	await dismiss()
	if not await open_remote(drill):return
	if not await on_row("switch"):return
	check(game.yard.units[drill].enabled,"Start upstream quarry")
	await dismiss()
	if not await job_console():return
	await on_row("advance")
	await tick(126)
	capture("shift")
	if game.shift.remaining>0.:await on_row("stop")
	current()
	await dismiss()
	await dismiss()
	var cycles:int=task.turns
	await save_session()
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(65)
	check(game.yard.jobs.has(shop) and game.yard.jobs[shop].turns>=cycles,"Saved work order")
	current()
	await save_session()


func need_row() -> void:
	await return_to_site()
	if not failed and not shop:await unload_site()
	if not failed and foundry.is_empty():await assemble_line()


func _run() -> void:
	await need_row()
	if not failed:await start_job()
	print("Workshop in service. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
