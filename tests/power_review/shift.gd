extends "res://tests/visual/first_order.gd"
## Controller-first forecast interaction. The campaign option reads an
## existing colony in a disposable profile. The default fixture earns the
## handover from the lander and opens its own two-panel grid.

func _await_result() -> bool:
	var review=game.desk.review
	var deadline:=Time.get_ticks_msec()+95000
	while review.network and not review.result and Time.get_ticks_msec()<deadline:
		await tick(3)
		if review.ratio>=1.:break
	await tick(3)
	if review.result==null:
		fail("Did not return a power forecast")
		return false
	check(review.result.done and review.result.cases.size()>=5,"Full-cycle alternatives")
	check(review.result.cases[0].trace.size()==72,"Two samples per minute")
	return true


func cycle() -> void:
	pad(JOY_BUTTON_BACK)
	await tick(5)
	for i in 2:
		pad(JOY_BUTTON_LEFT_SHOULDER)
		await tick(3)
	var desk=game.desk
	check(game.panel==desk and desk.tab==desk.SUPPLY,"Grid on controller")
	if failed:return
	capture("controls")
	check(desk.rows[desk.selected].id=="study","Full cycle in the visible menu")
	pad(JOY_BUTTON_A)
	await tick(4)
	check(desk.review.network!=0,"Begin a worker")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(game.panel==desk and desk.review.network==0,"Back during calculation")
	pad(JOY_BUTTON_A)
	await tick(3)
	if not await _await_result():return
	var study=desk.review.result
	print("Forecast starting ",study.started,"  at grid ",study.network,"  solar ",study.sun_kwh," kWh  dark ",study.dark_seconds)
	for r in study.cases:print(r.key," first loss ",r.first," ",r.cut," total ",r.total," starting ",r.energy," ending ",r.end)
	capture("current")
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(5)
	check(desk.rows[desk.selected].id=="trial:plant","Highlight peak factory load")
	capture("production")
	pad(JOY_BUTTON_A)
	await tick(5)
	check(desk.chart_storage,"Controller switches to stored energy")
	capture("storage")
	if not await on_row("trial:battery",false):return
	capture("bank")
	tap(KEY_D)
	await tick(6)
	check(not desk.chart_storage,"Keyboard switches to supply")
	if not await on_row("trial:press",false):return
	capture("extra")
	if study.cases.back().key=="launch":
		if not await on_row("trial:launch",false):return
		await tick(4)
		check(desk.first>0 and desk.first+desk.PAGE>desk.selected,"Apron demand after scrolling")
		capture("launch")
	pad(JOY_BUTTON_X)
	await tick(3)
	check(desk.review.network and desk.review.result!=study,"Refresh takes a new snapshot")
	tap(KEY_Q)
	await tick(4)
	check(desk.tab==desk.STORES and not desk.review.network,"Changing page retires the worker")
	tap(KEY_TAB)
	await tick(3)
	check(not game.panel,"Close desk from another page")


func _run() -> void:
	if "--resume" in OS.get_cmdline_user_args():
		await boot()
		if "lf-replay-" not in OS.get_user_data_dir() or root_app.menu.latest.is_empty():
			fail("Use a disposable test profile with one powered district")
			quit(1)
			return
		tap(KEY_ENTER)
		await wait_game()
		await tick(61)
	else:
		await setup_colony()
	if game and not failed:await cycle()
	print("Shift study. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
