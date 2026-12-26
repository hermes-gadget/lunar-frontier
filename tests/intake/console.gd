extends "res://tests/visual/finish_line.gd"
## Production UI via synthetic gamepad and key events. Only the stocked
## demonstration depot and starting position are supplied by this fixture.
const Feed:=preload("res://scripts/sim/feed.gd")
var depot_id:=0
var panel
var store:Dictionary


func _row(id:String) -> bool:
	for i in panel.rows.size():
		if panel.rows[panel.selected].id==id:return true
		pad(JOY_BUTTON_DPAD_DOWN)
	fail("Missing row "+id)
	return false


func _resume() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Private profile required for save checks")
		return
	tap(KEY_F5)
	await tick(8)
	if root_app.archive.read("quick").is_empty():
		fail("Save policy "+root_app.archive.error)
		return
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	if not game:
		fail("Restore depot")
		return
	store=game.yard.units[depot_id]
	check(store.get("intake",{})=={"reserve":19,"ice":18},"Save custom values on the depot")
	check(store.stock=={"ore":24,"ice":20,"water":3},"No stock lost to lower limits")
	var budget:=Feed.intake(game.yard,depot_id)
	check(budget.free==6 and budget.left.ice==0,"Rebuild available space")


func _inspect() -> void:
	base=game.field.site("Departure Terrace")
	depot_id=place("depot",0.,0.)
	if failed:return
	store=game.yard.units[depot_id]
	store.stock={"ore":24,"ice":20,"water":3}
	await eye(.3,-4.3,Vector3(0.,1.46,-1.5))
	panel=game.terminal
	panel.open(depot_id)
	await tick(4)
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(panel.tab==panel.TAB_CONNECTIONS,"Left bumper reaches Links")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not _row("intake"):return
	await tick(3)
	capture("station")
	pad(JOY_BUTTON_A)
	await tick(3)
	check(panel.intake_open and panel.selected==0,"Open limits focused on reserve")
	check(panel.rows.size()==8 and panel.rows[0].id=="limit:reserve","All five raw targets and both presets")
	capture("limits")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(store.get("intake",{}).get("reserve")==19,"D-pad reserves another slot")
	if not _row("limit:ice"):return
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_LEFT)
	check(store.get("intake",{}).get("ice")==18 and store.stock.ice==20,"Coarse six-slot adjustment preserves existing cargo")
	await tick(3)
	capture("adjusted")
	pad(JOY_BUTTON_X)
	check(not store.intake.has("ice") and store.intake.reserve==19,"Reset just one row")
	pad(JOY_BUTTON_DPAD_LEFT)
	if not _row("preset:fill"):return
	pad(JOY_BUTTON_A)
	check(panel.confirm=="preset:fill" and not store.intake.has("fill"),"First press does not remove reserve")
	await tick(3)
	capture("confirm")
	pad(JOY_BUTTON_A)
	var budget:=Feed.intake(game.yard,depot_id)
	check(budget.free==25 and budget.limits.targets.ore==72,"Fill all slots")
	if not _row("preset:auto"):return
	pad(JOY_BUTTON_A)
	check(not store.has("intake") and Feed.intake(game.yard,depot_id).free==7,"Restore defaults")
	pad(JOY_BUTTON_B)
	check(panel.visible and not panel.intake_open and panel.rows[panel.selected].id=="intake","Return to same station action")
	tap(KEY_ENTER)
	tap(KEY_D)
	check(panel.intake_open and store.get("intake",{}).get("reserve")==19,"Keyboard opens and edits the same reserve")
	if not _row("limit:ice"):return
	tap(KEY_ENTER)
	tap(KEY_A)
	check(store.get("intake",{}).get("ice")==18,"Keyboard coarse step")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(not panel.intake_open and panel.tab==panel.TAB_STOCK,"Cargo shortcut closes limits")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(not panel.visible,"Dismiss station")
	if not captures and not failed:await _resume()


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	await _inspect()
	print("Intake console. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
