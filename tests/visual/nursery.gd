extends "res://tests/visual/air_order.gd"
## The third receipt travels as a sealed vehicle manifest. Back out along
## the service lane and carry the accepted order into the inhabited wing.


func manifest_three() -> void:
	if not await job_console():return
	if game.yard.jobs.has(shop):
		capture("order_made")
		if not await on_row("release"):return
	await dismiss()
	await dismiss()
	if not await open_remote(shop):return
	await truck_mode()
	if not await on_row("manifest"):return
	print("Third order aboard ",game.yard.truck,"  ",rover.load_kg," kg   drive ",-rover.basis.z)
	check(game.orders.ready_to_travel(),"Everything aboard for the crew wing")
	capture("third_manifest")
	await dismiss()
	await save_session()


func back_to_wing() -> void:
	var y=game.yard
	if not game.pilot.driving:
		if game.camp.cabin==home:
			await walk_to(Vector3(17.,.45,-23.))
			await head_to(-2.,-25.)
		if failed:return
		await board()
	if failed:return
	if not game.pilot.chase:await _chase()
	var lane:=PackedVector2Array([Vector2(-10.,-25.),Vector2(-4.,-25.5),Vector2(5.,-26.),
		Vector2(15.,-26.),Vector2(21.,-23.),Vector2(23.5,-18.),Vector2(24.,-7.),Vector2(24.5,1.)])
	if not await drive(lane,"nursery_drive",66,true):return
	tap(KEY_E)
	await tick(48)
	var range_to_wing:float=y.units[wing].position.distance_to(rover.position)
	print("Distance to C02 ",range_to_wing," pilot ",game.actor.position," truck ",rover.position)
	check(not game.pilot.driving and range_to_wing<12.,"Park at C02")
	if not failed:await save_session()


func admit_bio() -> void:
	var y=game.yard
	if not game.camp.cabin:
		await head_to(24.,-9.)
		if not failed:await head_to(23.5,-21.)
		if not failed:await head_to(17.,-23.)
		if failed:return
		await walk_to(Vector3(17.,.9,-8.))
	if game.camp.cabin==home:await walk_to(Vector3(17.,.9,1.))
	check(game.camp.cabin==wing,"Crew wing is pressurised and accessible")
	if failed:return
	await save_session()
	if not await open_remote(wing):return
	if not await on_row("deliver"):return
	await tick(63)
	print("New crew ",y.phase,"  residents ",game.orders.residents,"  ",game.orders.delivered,"   ",game.orders.requirements(),"  ",game.terminal.message)
	capture("sam_report")
	check(y.phase==4 and game.orders.residents==2 and game.orders.history.size()==3,"Sam boards after completed receipt")
	check(y.truck.is_empty() and rover.load_kg==0.,"No residual load in the truck")
	await save_session()


func deliver_nursery() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await turn_three()
	if failed or not game or game.yard.phase>3:return
	if not game.orders.ready_to_travel():await manifest_three()
	if failed:return
	if rover.position.distance_to(game.yard.units[wing].position)>12.:await back_to_wing()
	if not failed:await admit_bio()


func _run() -> void:
	await deliver_nursery()
	print("Arrival of the second specialist. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
