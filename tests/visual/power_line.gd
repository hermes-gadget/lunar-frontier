extends "res://tests/visual/second_drive.gd"
## Work with relative distances at both ends of a production transmission
## trunk. Open the circuit, check the automatic pickup and reclose it.


func at_cut() -> void:
	await mount()
	if not game or failed:return
	if game.pilot.driving:return
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(2)
	await head_to(-585.,-697.)
	if failed:return
	if not game.yard.truck.get("ice",0):
		if not await inspect_near(ice_miner):return
		await truck_mode()
		if not await on_row("take:ice"):return
		check(game.yard.truck.get("ice",0)==10,"Load ice first for drive order")
		await dismiss()
	if not far_tower:
		far_tower=await build("pylon",-591.,-691.,"lift_tower")
		if not far_tower:return
		await tick(313)
	await head_to(-587.,-693.)
	if failed:return
	if not await inspect_near(far_tower):return
	capture("open_circuit")
	if not await on_row("trunk:"+str(near_tower)):return
	await tick(30)
	var y=game.yard
	var supply:int=y.units[home].bus
	check(supply==y.units[ice_miner].bus and y.grid.bus_for(far_tower).trunk>800.,"Join to bench")
	current()
	capture("link_t12")
	if not await on_row("switch"):return
	check(y.units[ice_miner].bus!=supply,"Isolate before service")
	if not await on_row("switch"):return
	check(y.units[ice_miner].bus==supply,"Reclose isolator")
	await dismiss()
	# Leave the full face of Harbor clear for the receiving arm.
	await head_to(-584.,-699.)
	if not cold_depot:
		cold_depot=await build("depot",-578.,-702.,"loading_stop")
		if not cold_depot:return
	await tick(213)
	await head_to(-583.,-699.)
	if failed:return
	var belt:=await link(ice_miner,cold_depot,"ice_belt")
	check(belt>0 and y.units[cold_depot].bus==supply,"Freight depot operational")
	if failed:return
	await tick(657)
	print("Far depot ",cold_depot," holds ",y.units[cold_depot].stock," loaded ",y.truck," on ",y.grid.bus_for(home).trunk)
	await focus(cold_depot)
	capture("distant_harbor")
	current()
	print("Suit ",game.actor.position,"  door ",rover.art.entry.global_position,"  front ",-rover.basis.z)
	await save_session()


func _run() -> void:
	await at_cut()
	print("Cold Cut transmission. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
