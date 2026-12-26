extends "res://tests/visual/flight_tools.gd"
## Take a 76 kg kit on EVA. Extend the same powered row one tool beyond
## electrolysis. Review the tanker order after real installation withdrawals.


func reach_harbor() -> void:
	if game.camp.cabin==lab:
		await walk_to(Vector3(17.,1.,1.))
		check(game.camp.cabin==wing,"Through the rear collar")
	if failed:return
	await through_gate()
	if not failed:await head_to(-3.,-26.)
	if not failed:await head_to(-2.,-31.)
	if failed:return
	if not await open_remote(shop):return
	tap(KEY_X)
	await tick(5)
	if not await on_row("pickkit:cold",false):return
	capture("field_kit")
	pad(JOY_BUTTON_A)
	await tick(4)
	check(game.yard.pack==game.yard.Catalog.CARDS.cold.parts,"Collect the cryoplant kit")
	if not await on_row("take:frame"):return
	await tick(8)
	print("Pack ",game.yard.pack,"  kit ",game.frames,"  ",game.terminal.message)
	capture("p09")
	await dismiss()
	if not failed:await save_session()


func build_cold() -> void:
	var y=game.yard
	var point:=Vector3(60.,0.,-40.)
	var last:int=y.closest("cold",point,18.)
	if not last:
		for at:Vector2 in [Vector2(-1.,-26.),Vector2(14.,-26.),Vector2(31.,-26.),Vector2(50.,-30.),Vector2(55.5,-35.)]:
			await head_to(at.x,at.y)
			if failed:return
		last=await build("cold",60.,-40.,"cryoplant")
		if not last:return
		check(y.pack.is_empty(),"Withdraw the kit once")
		await save_session()
	if failed:return
	if not await link(oxygen_plant,last,"last_segment"):return
	await tick(197)
	await focus(last,2.)
	capture("cooler")
	check(y.units[last].powered and y.units[last].bus==y.units[shop].bus,"Six tools on the main bus")
	current()
	if failed:return
	if not await job_console():return
	if not await on_row("stage"):return
	var plan=game.workshop.plan
	print("Tanker bill ",plan.raw,"   ",plan.cycles()," operations    ",plan.duration()," s   ",game.workshop.projected," storage")
	capture("all_tools")
	check(game.workshop.review and game.workshop.layout_info.edges.size()==6,"See all six tools")
	for i in 3:
		if game.panel:await dismiss()
	check(game.free_look and not root_app.menu.visible,"Close the bill")
	if not failed:await save_session()


func extend_row() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await cold_parts()
	if failed or not game:return
	if game.yard.pack.is_empty() and not game.yard.closest("cold",Vector3.ZERO,99.):await reach_harbor()
	if not failed:await build_cold()


func _run() -> void:
	await extend_row()
	print("Six-tool row. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
