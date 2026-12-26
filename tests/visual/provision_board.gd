extends "res://tests/visual/first_watch.gd"
## Continue the first real campaign from a seated Inez. Read the live
## inventory, test both access paths, then restore without a second grant.
func check_watch() -> void:
	if "--resume" in OS.get_cmdline_user_args():await return_to_site()
	else:await receive_guest()
	if failed:return
	check(game.yard.phase==3 and game.camp.cabin==wing and game.crew.team.size()==1,"A staffed C02")
	if failed:return
	var member=game.crew.team[0]
	var s=game.provisions
	await face(member.actor.position+Vector3.UP*1.08)
	await tick(8)
	check(game.colleague==member,"Pick seated engineer")
	capture("side_view")
	if failed:return
	pad(JOY_BUTTON_X)
	await tick(5)
	check(game.panel==game.household,"Open watch with controller")
	if failed:return
	capture("inez_watch")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(9)
	check(game.household.tab==game.household.STORES,"Select life support stores")
	check(s.stock.water==6 and s.stock.oxygen==3,"Recognise the signed order")
	capture("pantry")
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(3)
	check(game.household.quantity()=="25","Choose a quantity")
	pad(JOY_BUTTON_A)
	await tick(5)
	check(s.stock.water==6 and game.household.message!="","No free transfers")
	pad(JOY_BUTTON_B)
	await tick(6)
	check(game.panel==null and game.free_look,"Return to room")
	if failed:return
	tap(KEY_TAB)
	await tick(6)
	if not await on_row("crew"):return
	check(game.panel==game.household,"Watch reachable at field desk")
	await dismiss()
	check(game.panel==game.desk,"Restore field desk parent")
	await dismiss()
	await face(game.yard.units[wing].position+Vector3(3.1,2.1,3.5))
	tap(KEY_E)
	await tick(4)
	check(game.panel==game.terminal,"Room console still reachable")
	if not await on_row("crew"):return
	check(game.panel==game.household,"Watch reachable at local controls")
	await dismiss()
	check(game.panel==game.terminal,"Restore local parent")
	await dismiss()
	var used_before:float=s.used.water
	await save_session()
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(11)
	s=game.provisions
	check(s.stock.water==6 and s.used.water>=used_before and s.used.water-used_before<1.2,"Restore fractional reserve")
	print("Crew provisions ",s.stock," elapsed ",s.used," delivered ",game.orders.history.size()," draw ",game.yard.units[wing].draw)
	await save_session()


func _run() -> void:
	await check_watch()
	print("Crew board. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
