extends "res://tests/visual/flight.gd"
## Exercise only visible menu actions and ordinary input events.
func pad(button: JoyButton) -> void:
	for pressed in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index=button
		e.pressed=pressed
		e.device=0
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func wait_game() -> void:
	await tick(3)
	var timeout := Time.get_ticks_msec()+60000
	while root_app.loading and Time.get_ticks_msec()<timeout: await tick(3)
	game = root_app.world
	await tick(8)


func expect(ok: bool, reason: String) -> void:
	if not ok: fail(reason)


func _run() -> void:
	await boot()
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Run panels with a separate lf-replay- profile.")
		quit(1)
		return
	var front = root_app.menu
	var options = root_app.options
	var prefs = root_app.settings
	if front.latest!="":
		fail("Use an empty profile")
		quit(1)
		return
	capture("home")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await tick(4)
	expect(prefs.visible,"Open settings")
	capture("display")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_X)
	await tick(4)
	expect(prefs.modal=="video","Display confirmation")
	capture("verify")
	pad(JOY_BUTTON_B)
	await tick(3)
	expect(options.data.window==0 and prefs.modal.is_empty(),"Restore window")
	capture("reverted")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	expect(prefs.message.is_empty(),"Previous section messages clear")
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(4)
	capture("quality")
	for i in 13: pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(4)
	capture("quality_more")
	expect(options.data.preset==4 or not options.native,"Custom graphics")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(2)
	capture("sound")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(3)
	capture("controls")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(3)
	capture("access")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 7: pad(JOY_BUTTON_DPAD_DOWN)
	await tick(3)
	capture("bindings")
	pad(JOY_BUTTON_A)
	await tick(3)
	capture("bind")
	pad(JOY_BUTTON_Y)
	expect(root_app.controls.buttons.use==JOY_BUTTON_Y,"Swap controller bindings")
	pad(JOY_BUTTON_B)
	await tick(3)
	capture("discard")
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_A)
	await tick(3)
	expect(not prefs.visible and front.visible,"Discard closes settings")
	expect(root_app.controls.buttons.use==JOY_BUTTON_X,"Cancel restores bindings")
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await tick(4)
	capture("sandbox")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await wait_game()
	if not game:
		fail("Start sandbox")
		await root_app.shutdown(1)
		return
	expect(game.creative and game.unlimited,"Sandbox switch")
	pad(JOY_BUTTON_START)
	await tick(4)
	var t0: float = game.elapsed
	await tick(120)
	expect(game.elapsed==t0,"Paused time")
	capture("pause")
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await tick(3)
	capture("manual")
	pad(JOY_BUTTON_A)
	await tick(3)
	expect(not paused and FileAccess.file_exists(root_app.archive.path_for("slot1")),"Manual save")
	key(KEY_W,true)
	await tick(204)
	key(KEY_W,false)
	await tick(40)
	var position0: Vector3 = game.actor.position
	tap(KEY_F5)
	await tick(4)
	key(KEY_W,true)
	await tick(102)
	key(KEY_W,false)
	await tick(20)
	expect(game.actor.position.distance_to(position0)>1.6,"Walk after quicksave")
	tap(KEY_ESCAPE)
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await tick(4)
	capture("load")
	tap(KEY_ENTER)
	await tick(4)
	capture("restore")
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	await wait_game()
	expect(game.actor.position.distance_to(position0)<.05,"Restore position")
	expect(game.unlimited and game.pilot.unlocked,"Restore sandbox")
	print("Panels, simulated controller, save and restore. Errors ",failed)
	await root_app.shutdown(int(failed>0))
