extends "res://tests/visual/recorder.gd"
## Deploy one actual survey spare at the recording site. No local solar array,
## tie to the crawler, landing bus, precharged bank or table of test inputs.


func station() -> void:
	var y=game.yard
	check(y.archives.ready("hopper") and y.field_spares()==1,"One recovered Snipe spare")
	if failed:return
	var frames:int=game.frames
	await head_to(-591.,-599.)
	if failed:return
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(6)
	var source:=await build("helios",-593,-602,"generator",12)
	if not source:return
	await tick(215)
	check(y.units[source].powered and is_equal_approx(y.units[source].flow,.35),"Supply 350 W")
	check(y.field_spares()==0,"Assign spare")
	await focus(source,1.)
	capture("nameplate")
	if not await inspect_near(source):return
	capture("service")
	await dismiss()
	await head_to(-590.,-603.)
	if failed:return
	var relay:=await build("mast",-594,-607)
	if not relay:return
	await head_to(-592.,-604.)
	if failed:return
	var store_id:=await build("depot",-600,-609,"siding")
	if not store_id:return
	await tick(235)
	var grid:Dictionary=y.grid.bus_for(source)
	print("Output ",grid.isotope," kW  burden ",grid.request," kW   shed ",grid.shed,"   ",y.units[store_id].position)
	check(grid.isotope>.34 and grid.request>.319 and grid.shed.is_empty(),"Power the adjacent outpost")
	check(y.units[relay].powered and y.units[store_id].powered,"Relay and depot stay up")
	check(game.frames==frames-3,"Use three construction frames")
	if failed:return
	await face(y.units[relay].position+Vector3.UP*1.1)
	capture("island")
	await save_session()


func _run() -> void:
	if "--resume" in OS.get_cmdline_user_args():await start_ice()
	else:await reach_ice()
	if not failed and not game.yard.archives.ready("hopper"):
		await approach()
		if not failed:await return_sample()
	if not failed:await station()
	print("Survey power. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
