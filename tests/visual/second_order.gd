extends "res://tests/visual/quarters_order.gd"
## Follow real cargo from the loaded depot to a crewed and pressurised home.
const Freight:=preload("res://scripts/sim/production.gd")


func finish_row() -> void:
	if failed:return
	if game.camp.cabin!=home:await step_inside()
	if not failed:await serve()
	if failed:return
	check(game.yard.jobs[shop].completed and game.oxygen>.95,"Work finished with suit recharged")
	if failed:return
	print("Transport ",rover.position,"  nose ",-rover.basis.z,"  charge ",game.pilot.charge)
	if not await job_console():return
	capture("finished_job")
	if not await on_row("release"):return
	await dismiss()
	await dismiss()
	check(not game.yard.jobs.has(shop),"Conveyor row released")
	var cue:String=game.orders.guidance(game.actor.position).title
	check(cue=="Collect from D01 %02d"%shop,"Show the store after closing a job. Saw "+cue)
	capture("collect_stores")
	if failed:return
	if not await open_remote(shop):return
	await truck_mode()
	if not await on_row("manifest",false):return
	capture("load_order")
	if not await on_row("manifest"):return
	print("Manifest ",game.yard.truck," mass ",rover.load_kg)
	check(game.yard.truck==game.orders.stage().goods and rover.load_kg==Freight.mass(game.yard.truck),"Only requested amounts loaded")
	capture("load_done")
	await dismiss()
	for u:Dictionary in game.yard.units.values():
		if u.kind=="solar" and u.id!=cold_panel:await align(u.id)
	current()


func load_check() -> void:
	await walk_to(Vector3(17.,.45,-23.))
	await head_to(-3.,-26.)
	if failed:return
	var entry:Vector3=rover.art.entry.global_position
	await walk_to(entry-rover.basis.x*1.4)
	tap(KEY_TAB)
	await tick(3)
	tap(KEY_E)
	tap(KEY_E)
	await tick(3)
	tap(KEY_RIGHT)
	await tick(4)
	tap(KEY_X)
	await tick(4)
	if not await on_row("carry:ice"):return
	check(game.yard.pack=={"ice":1},"Pack just one ice pallet")
	capture("load_ice")
	if not await on_row("load:ice"):return
	check(game.yard.pack.is_empty() and game.yard.truck.ice==2,"Return the ice to the truck")
	await dismiss()
	await dismiss()
	await board()
	if failed:return
	check(game.orders.ready_to_travel(),"Load supplies before driving")
	await save_session()


func loaded() -> void:
	if not ("--resume" in OS.get_cmdline_user_args()):
		await occupied()
		if not failed:await finish_row()
		if not failed:await load_check()
		return
	await return_to_site()
	if failed:return
	if game.pilot.driving and game.yard.truck.has("toolkit"):return
	if game.yard.truck.has("toolkit") and rover.position.distance_to(game.yard.units[home].position)<=12.:return
	if not game.yard.jobs.has(shop):
		if shop and game.yard.phase==2 and game.yard.truck.has("toolkit"):
			await load_check()
			return
		if not shop:await unload_site()
		if not failed and foundry.is_empty():await assemble_line()
		if not failed:await start_job()
	if failed:return
	if game.yard.time<2000.:await wait_for_sun()
	if not failed and game.frames<8 and game.actor.position.x>31.:await expand_power()
	if not failed and game.frames>=14 and not wing:await new_solar()
	if not failed and not wing:await new_wing()
	if not failed:await finish_row()
	if not failed:await load_check()


func final_leg() -> void:
	check(game.visor.guidance.title=="Deliver at Hearth","Give parking instructions after loading")
	var lane:=PackedVector2Array([Vector2(-11.,-25.),Vector2(-3.,-26.),Vector2(10.,-25.),
		Vector2(17.,-24.),Vector2(21.,-22.),Vector2(23.,-19.),Vector2(23.5,-15.),Vector2(23.5,-9.)])
	if not await drive(lane,"tailgate",45):return
	tap(KEY_E)
	await tick(43)
	var d:float=rover.position.distance_to(game.yard.units[home].position)
	print("Delivery lane ",game.actor.position,"  Kestrel ",rover.position," range ",d)
	check(d<=12. and not game.pilot.driving,"Park east of Hearth")
	if failed:return
	await focus(home)
	capture("docked")
	await save_session()


func present_cargo() -> void:
	await head_to(25.6,-16.)
	await head_to(23.5,-22.)
	if failed:return
	await head_to(17.,-23.)
	await walk_to(Vector3(17.,.9,-8.))
	check(game.camp.cabin==home,"Walk through the airlock")
	if failed:return
	await face(game.yard.units[home].position+Vector3(2.5,2.18,2.14))
	tap(KEY_E)
	await tick(6)
	capture("cargo_at_home")
	if not await on_row("deliver"):return
	await tick(65)
	print("Welcome ",game.yard.phase,"  passengers ",game.orders.residents," ",game.orders.delivered," ",game.orders.requirements())
	capture("crew_order")
	check(game.yard.phase==3 and game.orders.residents==1 and game.orders.history.size()==2,"Inez joins")
	check(game.yard.truck.is_empty() and rover.load_kg==0.,"Tare after delivery")
	await save_session()


func _run() -> void:
	await loaded()
	if not failed and game.pilot.driving:await final_leg()
	if not failed and not "--at-door" in OS.get_cmdline_user_args():await present_cargo()
	print("Crew supplies. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
