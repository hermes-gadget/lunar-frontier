extends "res://tests/visual/ice_road.gd"
## Park within the marked cargo envelope, run a dark mine from Kestrel,
## charge a remote bank and depart with actual excavated material.


func save_session() -> void:
	tap(KEY_F5)
	await tick(15)


func resume_site() -> void:
	if "--resume" in OS.get_cmdline_user_args():await start_ice()
	else:await reach_ice()


func collect_ice() -> void:
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(4)
	await head_to(-582.,-697.)
	await aim_ground(-587.,-702.)
	capture("ice_seam")
	ice_miner=await place(KEY_6,"digger",-587.,-702.,"ice_rig")
	if not ice_miner:return
	cold_bank=await place(KEY_3,"battery",-592.,-696.,"second_bank")
	if not cold_bank:return
	await tick(219)
	var u:Dictionary=game.yard.units[ice_miner]
	check(u.mineral=="ice" and not u.powered,"Ice seam on isolated island")
	print("Dark miner ",u.position," battery ",game.yard.units[cold_bank].energy," vehicle ",rover.position)
	await head_to(-584.,-698.)
	await focus(ice_miner)
	capture("dark_rig")
	check(game.target==ice_miner,"Miner in reach")
	tap(KEY_E)
	await tick(7)
	var charge:float=game.pilot.charge
	if not await on_row("rover:1",false):return
	capture("lead_offer")
	tap(KEY_ENTER)
	await tick(31)
	check(game.services.reel and u.powered,"Parked vehicle powers an extraction rig")
	capture("linked_rig")
	tap(KEY_ESCAPE)
	await tick(4)
	await face(rover.position+Vector3.UP*.82)
	capture("tail_socket")
	await skip(60)
	if failed:return
	var work:float=game.yard.units[cold_bank].energy
	var ice:int=u.stock.get("ice",0)
	print("At pause ",work," kWh stored, ",ice," ice, ",charge-game.pilot.charge," exported")
	check(work>.001 and game.pilot.charge<charge,"Motion pack pays for store charge")
	await save_session()
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(68)
	rover=game.pilot.rover
	u=game.yard.units[ice_miner]
	check(game.services.reel and game.pilot.service.station==ice_miner,"Reconnect after save")
	check(game.yard.units[cold_bank].energy>=work and u.stock.get("ice",0)>=ice,"Keep charge and production")
	for i in 3:
		if u.stock.get("ice",0)>=10:break
		await skip(180 if i==0 else 60)
	print("After shift ",u.stock," service ",game.pilot.service.flow," reserve ",game.yard.units[cold_bank].energy)
	await focus(ice_miner)
	capture("rime")
	tap(KEY_E)
	await tick(6)
	if not game.panel==game.terminal:
		fail("Missing ice control")
		return
	tap(KEY_X)
	await tick(4)
	tap(KEY_X)
	await tick(4)
	check(game.terminal.truck,"Kestrel selected")
	capture("load_offer")
	if not await on_row("take:ice"):return
	await tick(24)
	print("Rover manifest ",game.yard.truck," mass ",rover.load_kg,"  ",game.terminal.message)
	check(game.yard.truck.get("ice",0)==10,"Load 10 fresh ice")
	check(rover.load_kg>900. and rover.load_kg<=1100.,"Update loaded vehicle physics")
	capture("load_complete")
	tap(KEY_ESCAPE)
	await tick(4)
	await head_to(-583.,-694.)
	await face(rover.position+Vector3.UP*1.64)
	capture("loaded_kestrel")
	await head_to(-582.,-697.)
	await board()
	if failed:return
	check(game.pilot.service.station==ice_miner,"Parked connection remains until driving")
	await save_session()


func _run() -> void:
	await resume_site()
	if not failed:await collect_ice()
	print("Cold feed by traction power. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
