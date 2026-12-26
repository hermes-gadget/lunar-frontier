extends "res://tests/visual/mirrors.gd"
## A glyph can change at any time while Kestrel is under power. Keyboard
## throttle, trigger axes, left-stick steering and rear-camera keys coexist.


func mixed() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:return
	rover=game.pilot.rover
	game.actor.warp(rover.art.entry.global_position-rover.basis.x*1.12+Vector3.UP*.15)
	await tick(90)
	await board()
	if failed:return
	var pilot=game.pilot
	var inputs=game.inputs
	axis(JOY_AXIS_TRIGGER_RIGHT,.31)
	await tick(5)
	var gentle:float=pilot.throttle
	check(gentle>.07 and gentle<.31,"Apply a light trigger despite keyboard prompts")
	mouse(25.,-3.)
	await tick(3)
	check(not inputs.pad and is_equal_approx(pilot.throttle,gentle),"Keep throttle while looking")
	axis(JOY_AXIS_LEFT_Y,-.95)
	axis(JOY_AXIS_LEFT_X,.52)
	await tick(5)
	mouse(6.,6.)
	await tick(3)
	check(pilot.steering>.20 and is_equal_approx(pilot.throttle,gentle),"Steering remains independent of forward stick")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	await tick(4)
	check(pilot.throttle==0.,"No thrust from a stick held forward")
	key(KEY_W,true)
	await tick(4)
	check(pilot.throttle==1.,"Give keyboard traction")
	axis(JOY_AXIS_LEFT_X,.83)
	await tick(4)
	check(inputs.pad and pilot.throttle==1.,"Held W survives pad input")
	key(KEY_W,false)
	await tick(5)
	check(pilot.throttle==0.,"Release W independently")
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_LEFT_Y,0.)
	axis(JOY_AXIS_TRIGGER_LEFT,.7)
	await tick(4)
	check(pilot.throttle<-.5,"Reverse")
	inputs.pad_connection(0,false)
	await tick(4)
	check(pilot.throttle==0. and not inputs.pad,"Remove the disconnected controller demand")
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,.63)
	await tick(4)
	check(pilot.throttle>.5,"Fresh controller demand")
	root_app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await tick(6)
	check(paused and inputs.drive_demand()==0.,"Recover focus with no stale trigger")
	tap(KEY_ESCAPE)
	await tick(6)
	check(not paused and pilot.throttle==0.,"Return without driving away")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	brake(true)
	await tick(132)
	brake(false)


func _run() -> void:
	await mixed()
	print("Input handover. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
