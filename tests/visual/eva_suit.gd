extends "res://tests/visual/first_light.gd"
## Real opening, pitch limits, ramp descent, a bound, saved off-ground
## pose and survey reader. No input edits to the engineer or camera.

func tilt(degrees:float) -> void:
	mouse(0.,(game.actor.pitch-deg_to_rad(degrees))/root_app.controls.mouse_gain)
	await tick(6)


func floor_contact(label:String) -> void:
	var suit=game.lower
	check(suit.visible and suit.probes>=4,label+" contact probes")
	check(suit.get_parent()==game.actor and suit.rig!=null,"Mounted first-person clothing")
	check(game.actor.is_on_floor(),label+" underfoot")
	print(label," pitch ",rad_to_deg(game.actor.pitch)," height ",game.actor.position.y," deck ",game.actor.floor_is_deck)
	capture(label)


func hide_suit() -> void:
	pad(JOY_BUTTON_START)
	await tick(4)
	for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await tick(5)
	check(root_app.settings.visible,"Pause and open preferences")
	for i in 2:pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(5)
	pad(JOY_BUTTON_X)
	await tick(7)
	pad(JOY_BUTTON_START)
	await tick(10)
	check(not paused and game.free_look and not game.show_hands,"Applied suit preference")
	check(not game.hands.visible and not game.lower.visible and game.lower.probes==0,"Hide the full suit")
	capture("clear")


func _run() -> void:
	await boot()
	if root_app.menu.latest!="":
		fail("Use an empty profile")
		quit(1)
		return
	tap(KEY_ENTER)
	await tick(5)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	await wait_game()
	if not game:
		quit(1)
		return
	await tick(61)
	check(not game.lower.visible and game.lower.probes==0,"No sampling on the horizon")
	tap(KEY_E)
	await tick(198)
	await tilt(-86.)
	floor_contact("hatch")
	key(KEY_W,true)
	await tick(126)
	floor_contact("threshold")
	await tick(66)
	floor_contact("ramp")
	await tick(135)
	floor_contact("surface")
	await tick(31)
	key(KEY_W,false)
	await tick(35)
	check(game.arrival.visited,"Left the landing vehicle")
	floor_contact("rest")
	tap(KEY_G)
	await tick(34)
	check(game.hands.visible and game.hands.activity==&"Survey","Wrist reader works looking down")
	floor_contact("scan")
	await tick(89)
	var ground:float=game.actor.position.y
	tap(KEY_SPACE)
	await tick(49)
	check(game.actor.position.y>ground+.42 and not game.actor.is_on_floor(),"Lunar jump")
	check(game.lower.visible and game.lower.probes==0,"No ground projection in flight")
	capture("flight")
	var reference:Vector3=game.actor.velocity
	var prior:=game.get_instance_id()
	tap(KEY_F5)
	await tick(13)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	check(game.get_instance_id()!=prior and game.actor.velocity.y<reference.y,"Restore the current ballistic arc")
	check(game.lower.visible and game.lower.probes==0,"Restore airborne articulation")
	await tick(36)
	check(game.actor.velocity.y<0. and not game.actor.is_on_floor(),"Falling after the visor fades back in")
	capture("resume")
	await tick(110)
	floor_contact("contact")
	check(absf(ground-game.actor.position.y)<.014,"Return to the same landing height")
	await hide_suit()
	print("Traverse suit. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
