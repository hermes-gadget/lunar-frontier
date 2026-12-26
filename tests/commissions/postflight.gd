extends "res://tests/visual/roadboard.gd"
## Main scene regression. A controlled departure fixture supplies the unlocked
## campaign state and two receiver islands. Use the real desk and clock from
## this point. This test is independent of the fresh campaign playthrough.
var head_a := 0
var head_b := 0


func _find_row(key: String) -> int:
	for i in game.panel.rows.size():
		if game.panel.rows[i].id == key:
			return i
	return -1


func _gates() -> void:
	tap(KEY_TAB)
	await tick(4)
	check(game.panel == game.desk, "Open field desk")
	if failed:
		return
	check(_find_row("commissions") < 0, "No commissions in sandbox")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(game.panel == null, "B leaves the field desk")


func _station_pair() -> void:
	var y = game.yard
	base = Vector3.ZERO
	head_a = place("receiver", -578., -702.)
	head_b = place("receiver", 1370., 850.)
	var bank_a := place("battery", -585., -702.)
	var bank_b := place("battery", 1362., 850.)
	if failed:
		return
	check(y.wire(head_a, bank_a) > 0 and y.wire(head_b, bank_b) > 0, "Two optical islands")
	y.tick(93.0)
	check(y.assign_beam(head_a), "Prioritise the cold trap")
	y.sandbox = false
	y.unlimited = false
	y.phase = 5
	game.creative = false
	game.unlimited = false
	for i in 5:
		game.orders.history.append({"phase":i + 1, "time":y.time, "goods":game.orders.STAGES[i].goods.duplicate()})
	pad(JOY_BUTTON_BACK)
	await tick(4)
	check(game.panel == game.desk and _find_row("commissions") < 0, "No premature unlock")
	tap(KEY_ESCAPE)
	await tick(4)
	game.orders.postflight = true
	tap(KEY_TAB)
	await tick(4)
	check(game.panel == game.desk and _find_row("commissions") >= 0, "Departure unlock")
	capture("desk")


func _live_trial() -> void:
	if not await select_row("commissions"):
		return
	var screen = game.projects
	var y = game.yard
	var records = y.commissions
	check(game.panel == screen and screen.visible and screen.tab == 0, "Enter Return Freight")
	capture("inez")
	pad(JOY_BUTTON_A)
	await tick(4)
	check(records.active("inez"), "Start through controller")
	tap(KEY_ENTER)
	await tick(4)
	check(not records.active("inez"), "Pause through keyboard")
	tap(KEY_E)
	await tick(4)
	check(screen.tab == 1 and _find_row("bank:0") >= 0, "Night Garden explains missing store")
	capture("sam")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(4)
	check(screen.tab == 2 and screen.live.ready, "Twin Apertures has two live feeds")
	if failed:
		return
	capture("noor")
	pad(JOY_BUTTON_A)
	await tick(2)
	if not await select_row("advance"):
		return
	check(game.shift.remaining > 0.0, "Advance only through the shift clock")
	pad(JOY_BUTTON_B)
	await tick(3)
	check(game.panel == screen and game.shift.remaining == 0.0, "Back cancels wait and keeps the panel")
	var witness: float = records.progress("noor")
	check(witness > 0.0 and witness < 1.0, "Partial proof saved")
	if not await select_row("advance"):
		return
	await tick(64)
	check(records.done("noor") and not records.enabled("noor"), "Earn upgrade during the pass")
	check(game.shift.remaining == 0.0 and records.count() == 1, "Trial interrupts fast time")
	capture("complete")
	if failed:
		return
	var before: float = y.units[head_a].flow + y.units[head_b].flow
	if not await select_row("bonus:noor"):
		return
	var after: float = y.units[head_a].flow + y.units[head_b].flow
	check(records.enabled("noor") and after > before + 2.0 and after <= 28.00001, "Real-time gain")
	capture("shared")
	tap(KEY_ESCAPE)
	await tick(4)
	check(game.panel == game.desk and game.desk.rows[_find_row("commissions")].value == "1 / 3",
		"Return to updated desk")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(game.panel == null and game.free_look, "Continue free operations")
	print("Earned Twin Apertures through the field desk. %.2f to %.2f kW" % [before, after])


func _reload() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Use an isolated lf-replay- profile")
		return
	tap(KEY_F5)
	await tick(10)
	if root_app.archive.read("quick").is_empty():
		fail("Save postflight commission " + root_app.archive.error)
		return
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	if not game:
		fail("Reload expedition")
		return
	check(game.orders.postflight and game.yard.commissions.enabled("noor"), "Award survived save and load")
	pad(JOY_BUTTON_BACK)
	await tick(4)
	if not await select_row("commissions"):
		return
	tap(KEY_Q)
	await tick(4)
	check(game.panel == game.projects and game.panel.tab == 2, "Re-enter from a restored desk")
	capture("restored")
	tap(KEY_ENTER)
	await tick(4)
	check(not game.yard.commissions.enabled("noor") and game.yard.commissions.done("noor"),
		"Disabling retrofit preserves award")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	await _gates()
	if not failed:
		await _station_pair()
	if not failed:
		await _live_trial()
	if not failed:
		await _reload()
	print("Commission main-scene checks ", checks, "  Errors ", failed)
	await root_app.shutdown(int(failed>0))
