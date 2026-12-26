extends "res://tests/visual/noor.gd"
## Compare process substitutions in a paid order without withdrawing stock.


func preview_methods() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await arrive_noor()
	if failed or not game:return
	check(game.yard.phase==5 and game.orders.residents==3,"Inspect the flight order")
	if failed:return
	if not await job_console():return
	if not await on_row("stage"):return
	var ui=game.workshop
	var before:Dictionary=ui.plan.raw.duplicate()
	var ledger:Dictionary=game.yard.units[shop].stock.duplicate()
	print("Original ",before,"   ",ui.plan.energy_kwh(),"  recipes ",ui._branches)
	check(ui.review and not ui._branches.is_empty(),"Mars supply alternatives")
	capture("flight_bill")
	if not await on_row("methods",false):return
	pad(JOY_BUTTON_A)
	await tick(5)
	check(ui._comparing and ui.review,"Open the recipe selector")
	capture("compare_order")
	for i in ui._branches.size():
		if ui._part=="titanium":break
		pad(JOY_BUTTON_DPAD_RIGHT)
		await tick(3)
	if not await on_row("apply:dry_ti",false):return
	await tick(5)
	capture("reduction")
	pad(JOY_BUTTON_A)
	await tick(9)
	print("Substitute ",ui.choices,"   ",ui.plan.raw,"  ",ui.plan.energy_kwh())
	check(ui.choices.get("titanium")=="dry_ti","Select hydrogen-free production")
	pad(JOY_BUTTON_X)
	await tick(6)
	check(ui.choices.is_empty() and ui.plan.raw==before,"Reset the supply plan")
	if not await on_row("apply:dry_ti"):return
	pad(JOY_BUTTON_B)
	await tick(5)
	check(ui.review and not ui._comparing and ui.choices.titanium=="dry_ti","Back to review, keeping the change")
	check(game.yard.units[shop].stock==ledger and not game.yard.jobs.has(shop),"Withdraw nothing")
	for i in 3:
		if game.panel:await dismiss()
	check(game.free_look and not root_app.menu.visible,"Return to the watch")


func _run() -> void:
	await preview_methods()
	print("Workshop methods. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
