extends "res://tests/visual/bring_cold.gd"
## Clear the rover from L01. Take the last short leg to G01, walk
## through the pressure lock and condition the tanks on the live grid.


func leave_platform() -> void:
	await step_at(-3.17,-9.15,.9)
	if failed:return
	await step_at(-3.17,-10.82,.9)
	if failed:return
	await step_at(-8.75,-10.82,.045)
	if failed:return
	await head_to(1361.,837.2)
	if failed:return
	await head_to(1367.,836.)
	if failed:return
	await head_to(1366.,830.)
	if failed:return
	await board()


func clear_truck() -> void:
	if not game.pilot.driving:await leave_platform()
	if failed:return
	var at:Vector3=rover.position
	var course:=PackedVector2Array([Vector2(at.x,at.z),Vector2(1366.,834.5),Vector2(1373.,834.),
		Vector2(1379.,831.),Vector2(1387.,826.),Vector2(1396.,824.),Vector2(1407.,825.),
		# Cross the shelf between the two outcrops. The direct line to
		# the airlock can leave the chassis balanced on the southern lip.
		Vector2(1430.,832.),Vector2(1462.,840.),Vector2(1494.,847.),Vector2(1516.,850.),
		Vector2(1529.,852.),Vector2(1541.,853.5),Vector2(1551.,858.5),Vector2(1570.,864.),Vector2(1583.,868.)])
	if not await drive(course,"retreat",123):return
	print("Clear of pad ",rover.position,"   ",-rover.basis.z,"   ",game.pilot.charge," kWh  ",game.orders.block_reason())
	check(RangePlan.exclusion(game.yard,apron_id).is_empty(),"Kestrel clear")
	if not failed:await save_session()


func door_at(z:float,floor_level:float) -> void:
	var p:Vector3=dome.to_global(Vector3(0.,floor_level,z))
	await walk_to(p)
	var local:Vector3=dome.to_local(game.actor.position)
	print("G01 deck ",local,"   ",game.camp.zone,"   ",game.visor.offer)
	check(game.actor.position.distance_to(p)<.7,"Enter flight deck %.1f"%z)


func gallery_door() -> void:
	if game.pilot.driving:
		tap(KEY_E)
		await tick(50)
	print("Walk to lock ",game.actor.position,"   ",rover.position,"   ",game.visor.offer)
	await head_to(1589.,868.)
	if failed:return
	await head_to(1589.,874.)
	if failed:return
	var line:Vector3=dome.to_global(Vector3(0.,0.,-13.))
	await head_to(line.x,line.z)
	if failed:return
	await face(dome.socket("OuterEntry")+Vector3.UP)
	capture("shelter")
	await door_at(-7.27,0.)
	if failed:return
	await door_at(-2.14,.64)
	if failed:return
	check(game.camp.zone=="airlock","Inside the last lock")
	await tick(194)
	await door_at(.19,.64)
	if failed:return
	await face(dome.socket("ScopeEye"))
	capture("go_inside")
	await door_at(2.72,.64)
	if failed:return
	await face(apron_rig.socket("TankerAim"))
	check(game.scope_ready and game.camp.cabin==dome_id,"Survey last load")
	capture("control")
	button(MOUSE_BUTTON_LEFT,true)
	await tick(26)
	capture("two_tanks")
	button(MOUSE_BUTTON_LEFT,false)
	await tick(32)
	if not failed:await save_session()


func grid_check() -> void:
	var y=game.yard
	var u:Dictionary=y.units[apron_id]
	var bus:Dictionary=y.grid.bus_for(apron_id)
	print("Flight grid ",u.flow," kW ",bus.request," demand   ",bus.solar," solar  ",bus.firm," firm  ",bus.charge," kWh   ",bus.shed,"   ",game.orders.block_reason())
	if not u.get("conditioning",false):
		tap(KEY_E)
		await tick(5)
		check(game.panel==game.terminal and game.terminal.unit_id==dome_id,"Inspect the telescope console")
		if failed:return
		if not await on_row("condition",false):return
		capture("checks")
		pad(JOY_BUTTON_A)
		await tick(99)
		check(u.get("conditioning",false),"19.6 kW requested")
		bus=y.grid.bus_for(apron_id)
		print("Chill  ",u.flow,"  ",bus.request,"    ",bus.shed,"  ",game.orders.block_reason())
		capture("power_up")
		if failed:return
		await dismiss()
		await save_session()
	for i in 50:
		if game.orders.qualified():break
		await tick(60)
		if i%10==0:print("Progress ",u.flow," kW   ",bus.request,"  ",bus.charge,"  ",bus.shed,"  ",game.orders.checkout(),"  ",game.orders.block_reason())
	print("Final ",game.orders.requirements(),"   hold ",game.orders.block_reason())
	tap(KEY_TAB)
	await tick(6)
	capture("flight_log")
	await dismiss()
	tap(KEY_E)
	await tick(9)
	if not await on_row("depart",false):return
	capture("ready")
	await dismiss()
	await save_session()
	check(game.orders.qualified(),"Departure authorised")


func seat() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await bring_cold()
	if not game or failed:return
	var y=game.yard
	apron_id=y.closest("launch",Vector3.ZERO)
	apron_rig=game.camp.rigs[apron_id]
	dome_id=y.closest("gallery",Vector3.ZERO)
	dome=game.camp.rigs[dome_id]
	check(game.orders.signed() and apron_rig.tanker.built.Transfer,"All cargo still aboard")
	print("Load at ",game.actor.position,"  ",game.camp.zone,"  ",game.orders.block_reason(),"  ",game.orders.guidance(game.actor.position))
	if failed:return
	if rover.position.distance_to(apron_rig.position)<150.:await clear_truck()
	if failed or "--outside" in OS.get_cmdline_user_args():return
	if game.camp.cabin!=dome_id:await gallery_door()
	if failed or "--before" in OS.get_cmdline_user_args():return
	await grid_check()


func _run() -> void:
	await seat()
	print("Window seat. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
