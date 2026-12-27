extends "res://tests/frontier/underpass.gd"
## Frost Basin, 3,987 s. Use a private quick.lfc copy of Manual 06.
## No construction or warping. --east walks to the lower end of 041.
## --under interrupts the northbound walk for a save beneath the tube.
const START:=Vector3(3927.891,-93.876,-3141.975)

func _report(label:String)->void:
	var a=w.actor
	print("SPAN ",label,"   ",a.position,"   ",a.shape.shape.height," m   eye ",
			snappedf(w.camera.position.y-a.position.y,.001)," m   stuck ",a.line_blocked)

func _east()->bool:
	var a=w.actor
	await motion(JOY_AXIS_LEFT_X,1.)
	await wait(246)
	await motion(JOY_AXIS_LEFT_X,0.)
	await wait(22)
	_report("east approach")
	await capture("01-east")
	await motion(JOY_AXIS_LEFT_Y,-1.)
	await wait(175)
	_report("sill")
	await capture("02-too-low")
	var at:Vector3=a.position
	await motion(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(100)
	_report("trigger up")
	verify(at.distance_to(a.position)<.15 and a.is_on_floor(),"Solid low span on a real slope")
	verify(a.crouched and a.tucked and a.line_blocked>0.,"Explain why a full crouch cannot pass")
	await capture("03-blocked")
	await motion(JOY_AXIS_LEFT_Y,1.)
	await wait(60)
	await motion(JOY_AXIS_LEFT_Y,0.)
	# The belt immediately behind this elbow also blocks a straight
	# retreat. Follow the pipe back west into the wider aisle.
	await motion(JOY_AXIS_LEFT_X,-1.)
	await wait(96)
	await motion(JOY_AXIS_LEFT_X,0.)
	await wait(34)
	_report("back clear")
	await capture("04-back-out")
	return verify(a.position.x<at.x-1. and not a.crouched and not a.tucked and a.line_blocked<=0.,"Back out and stand without a stale warning")

func _interrupt()->bool:
	await motion(JOY_AXIS_LEFT_Y,0.)
	await wait(15)
	await motion(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(48)
	_report("under")
	await capture("03-under")
	if not verify(w.actor.tucked and w.actor.crouched and w.actor.is_on_floor(),"Stay folded after release"):return false
	var saved:Dictionary=w.snapshot().duplicate(true)
	verify(w.Manifest.valid(saved),"Store the pose")
	saved.actor.crouched=false
	verify(not w.Manifest.valid(saved),"Cannot be tucked while standing")
	saved.actor.crouched=true
	saved.actor.tucked=1
	verify(not w.Manifest.valid(saved),"Reject a malformed tuck")
	saved.actor.erase("tucked")
	verify(w.Manifest.valid(saved),"Accept a pre-tuck archive")
	await tap(KEY_ESCAPE)
	var stop:Vector3=w.actor.position
	var then:float=w.elapsed
	await wait(35)
	verify(paused and w.elapsed==then and w.actor.position==stop and w.actor.tucked,"Pause freezes both feet")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_A)
	await wait(16)
	verify(w.actor.tucked and w.actor.position.distance_to(stop)<.05,"No jumping through the tube")
	if not await reload():return false
	await wait(40)
	_report("reloaded")
	if not verify(w.actor.tucked and w.actor.crouched and w.camera.position.y-w.actor.position.y<.86,"Restore helmet and pack beneath the line"):return false
	await capture("04-restored")
	if not await _mast():return false
	await motion(JOY_AXIS_LEFT_Y,-1.)
	await wait(70)
	await motion(JOY_AXIS_LEFT_Y,0.)
	await wait(40)
	_report("north")
	return verify(not w.actor.crouched and not w.actor.tucked and w.actor.position.z< -3147.,"Straighten only beyond the crossing")

func _mast()->bool:
	key(KEY_Q,true)
	await wait(3)
	await tap(KEY_6)
	key(KEY_Q,false)
	await wait(10)
	if not verify(w.work.mast==44 and w.silhouette.visible and not w.hands.visible,"Use the powered mast to inspect the same suit"):return false
	key(KEY_D,true)
	await wait(170)
	key(KEY_D,false)
	key(KEY_W,true)
	await wait(8)
	key(KEY_W,false)
	key(KEY_CTRL,true)
	await wait(64)
	key(KEY_CTRL,false)
	await wait(8)
	verify(w.actor.tucked and w.silhouette.view==w.Suit.View.SURVEY,"Survey cannot stand the pilot into a pipe")
	await capture("05-mast")
	await tap(KEY_V)
	await wait(8)
	return verify(not w.work.mast and w.actor.tucked and w.hands.visible and w.silhouette.view!=w.Suit.View.SURVEY,"Return to one first-person suit")

func crossing()->bool:
	await wait(24)
	var a=w.actor
	if not verify(w.world_seed==798855 and a.position.distance_to(START)<.35 and 41 in w.net.links,"Frost Basin 041"):return false
	var line:PackedVector3Array=w.net.links[41].path
	var stock:Dictionary=w.pilot.cargo.duplicate()
	_report("start")
	await motion(JOY_AXIS_TRIGGER_LEFT,1.)
	if "--east" in OS.get_cmdline_user_args():return await _east()
	await capture("01-south")
	await motion(JOY_AXIS_LEFT_Y,-1.)
	var bent:=0
	var warned:=false
	for i in 429:
		await wait()
		if a.line_blocked>0.:warned=true
		if not a.tucked:continue
		bent+=1
		if bent==1:_report("lower")
		if bent==14:
			_report("passing")
			if "--under" in OS.get_cmdline_user_args():return await _interrupt()
			await capture("02-tucked")
	_report("430 ticks")
	await motion(JOY_AXIS_LEFT_Y,0.)
	await motion(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(40)
	await capture("03-north")
	verify(bent>14 and not warned,"A brief knee tuck clears the 1.197 m lip without a warning")
	verify(not a.tucked and not a.crouched and a.is_on_floor(),"Boots planted on the far side")
	verify(w.net.links[41].path==line and w.pilot.cargo==stock,"Same pipe and backpack")
	return verify(a.position.z<START.z-7.,"Unassisted northbound crossing")
