extends "res://tests/visual/halcyon.gd"
## A separate copy of the real launch save. Force one interruption by
## opening the existing power breaker just before ignition. Also exercise
## a user-initiated quick save and load during an orbital transmission.


func interruption() -> void:
	await tick(21*60)
	var yard=game.yard
	capture("go")
	var power=yard.adjacent(apron_id,yard.leads)
	check(power.size()>0 and game.flight and not game.flight.ignited,"Ready until the last second")
	if failed:return
	for wire in power:yard.toggle(wire)
	await tick(40)
	capture("held")
	check(not game.flight and not game.orders.underway and not game.orders.postflight,"Power cut holds at T minus one")
	check(game.orders.history.size()==4 and game.orders.signed(),"Keep every item after losing power")
	check(game.visor.visible and not root.disable_3d,"Return to G01")
	check(apron_rig.tanker.visible and apron_rig.hull.collision_layer==1,"Hull and collision restored")
	check(not yard.units[apron_id].conditioning and game.orders.checkout()==0.,"Counter reset")
	check(apron_rig.parts.LaunchCargoGauge.visible and apron_rig.parts.LaunchFuelGauge.visible,"Gauges restored")
	check(not apron_rig.sequence,"Release camera and equipment")
	check(is_equal_approx(apron_rig.lights.TowerLight.light_energy,4.41),"Restore work light")
	for wire in power:yard.toggle(wire)
	await tick(21)
	check(yard.units[apron_id].powered,"Breaker restored")


func resume_capture() -> void:
	await tick(60*53)
	check(root.disable_3d and game.flight!=null and game.flight.ignited,"Orbital takeover")
	if failed:return
	var time:float=game.flight.before.seconds
	tap(KEY_F5)
	await tick(14)
	capture("saved")
	var quick:Dictionary=root_app.archive.read("quick")
	check(quick.has("state"),"Readable pre-launch state")
	if failed:return
	check(quick.state.seconds==time and not quick.state.orders.underway,"Save points to safe side of launch")
	tap(KEY_F9)
	await tick(18)
	capture("warning")
	tap(KEY_F9)
	await wait_game()
	game=root_app.world
	if not game or failed:return
	await tick(55)
	capture("loaded")
	check(not game.flight and not root.disable_3d and game.visor.visible,"No orbital viewport on load")
	check(game.orders.signed() and game.orders.qualified() and not game.orders.postflight,"Ready to launch again")
	check(game.orders.history.size()==4,"No phantom delivery")
	check(game.camp.rigs[apron_id].tanker.visible and not game.camp.rigs[apron_id].sequence,"Recover ship")
	check(game.camp.cabin==dome_id and game.camp.zone=="gallery","Recover seat")


func _run() -> void:
	await start_sequence()
	if not failed:
		if "--orbital" in OS.get_cmdline_user_args():await resume_capture()
		else:await interruption()
	print("Flight hold and recovery. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
