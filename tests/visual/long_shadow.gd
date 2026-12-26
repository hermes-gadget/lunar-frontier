extends "res://tests/visual/reactor.gd"
## Survey the active F40 outpost. Reopen the frame line and start optics
## at the original depot using the data link over the live trunk.


func sunbench() -> void:
	var y=game.yard
	if not power_id:power_id=y.closest("fission",game.actor.position)
	var local:=int(y.closest("mast",game.actor.position,90.,true))
	check(local!=0,"Relay at the power outpost")
	if failed:return
	await face(y.units[power_id].position+Vector3.UP*3.)
	if not await open_remote(local):return
	if not await on_row("mast"):return
	await tick(37)
	check(game.fabricator.aerial==local,"Mast camera at Switchback")
	var gear=game.fabricator
	mouse(.28/root_app.controls.mouse_gain,-.50/root_app.controls.mouse_gain)
	await tick(9)
	key(KEY_W,true)
	await tick(46)
	key(KEY_W,false)
	await tick(28)
	capture("solar_terrace")
	print("Mast ",gear.pivot,"  camera ",game.camera.position,"   tilt ",gear._tilt)
	tap(KEY_ESCAPE)
	await tick(13)
	check(not game.fabricator.operating(),"Leave the survey desk")
	if failed:return
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(3)


func restart_quarry() -> void:
	var y=game.yard
	for id:int in [press,miner,drill]:
		if y.units[id].enabled:continue
		if not await open_remote(id):return
		if not await on_row("switch"):return
		await tick(24)
		print("From the ridge switch ",id,"  ",y.units[id].enabled,"  ",y.units[id].duty,"   ",game.terminal.message)
		check(y.units[id].enabled,"Restart from the ridge")
		await dismiss()
		if failed:return
	await save_session()


func optics_order() -> void:
	var y=game.yard
	if y.jobs.has(shop):return
	if not await job_console():return
	if not await on_row("stage"):return
	var plan=game.workshop.plan
	print("Optics ",plan.raw,"  workshop cycles ",plan.cycles()-game.workshop.Line.count(plan.raw),"   peak ",game.workshop.projected,"   ",game.workshop.label)
	check(plan.raw.get("ilmenite",0)>0 and plan.raw.get("silica",0)>0 and not plan.missing,"Two real remote resources")
	capture("optics")
	if not await on_row("start"):return
	await tick(65)
	check(y.jobs.has(shop) and y.jobs[shop].goal==game.orders.stage().goods,"Commission Long Shadow")
	if failed:return
	current()
	await dismiss()
	await dismiss()
	await tick(12)
	print("Guidance ",game.orders.guidance(game.actor.position),"   frames ",game.frames)
	await save_session()


func call_home() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await seal_grid()
	if not game or failed:return
	await sunbench()
	if not failed:await restart_quarry()
	if not failed:await optics_order()


func _run() -> void:
	await call_home()
	print("Long Shadow from the relay. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
