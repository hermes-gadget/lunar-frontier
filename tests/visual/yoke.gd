extends "res://tests/visual/mirrors.gd"
## Drive both hands through the actual cockpit controls. The optional
## campaign profile resumes on the surface. The default is a sandbox.

func toggle_suit(enable:bool) -> void:
	pad(JOY_BUTTON_START)
	await tick(4)
	for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await tick(5)
	check(root_app.settings.visible,"Open preferences from cockpit")
	for i in 2:pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_DPAD_RIGHT if enable else JOY_BUTTON_DPAD_LEFT)
	await tick(6)
	check(root_app.options.data.view_hands==enable,"Choose suit visibility")
	pad(JOY_BUTTON_X)
	await tick(7)
	pad(JOY_BUTTON_START)
	await tick(18)
	check(not paused and game.free_look and game.show_hands==enable,"Resume at the wheel")
	check(game.pilot.driving and game.seat.visible==enable,"Apply to cockpit rig")


func controls() -> void:
	var seat=game.seat
	mouse(0.,(game.pilot.pitch+.84)/root_app.controls.mouse_gain)
	brake(true)
	await tick(16)
	check(absf(game.pilot.pitch+.84)<.04,"Look down at both grips")
	check(seat._brake==1. and seat._reverse==0.,"Left thumb engages the brake")
	capture("harness")
	key(KEY_A,true)
	await tick(49)
	check(seat._steer<-.97 and seat.yoke.transform!=seat._rest,"Full lock to port")
	capture("port")
	key(KEY_A,false)
	axis(JOY_AXIS_LEFT_X,1.)
	await tick(67)
	check(seat._steer>.97,"Full lock to starboard on a gamepad")
	capture("starboard")
	axis(JOY_AXIS_LEFT_X,0.)
	brake(false)
	axis(JOY_AXIS_TRIGGER_LEFT,.82)
	await tick(28)
	check(seat._brake==0. and seat._reverse==1.,"Reverse selection follows the transmission")
	capture("backing")
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	brake(true)
	await tick(164)
	brake(false)
	await toggle_suit(false)
	if failed:return
	check(seat.yoke.transform.is_equal_approx(seat._rest),"Neutral yoke with suit hidden")
	capture("released")
	await toggle_suit(true)
	if failed:return
	check(seat.visible and not game.hands.visible,"Return to seated pose")
	capture("held")
	pad(JOY_BUTTON_X)
	await tick(42)
	check(not game.pilot.driving and not seat.visible and game.hands.visible,"Return to EVA")
	capture("step_down")


func _run() -> void:
	await camera_test()
	if not failed:await controls()
	print("Driver in motion. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
