extends "res://tests/visual/fission_route.gd"
## A field installation from earned equipment. The landing platform lies
## outside the inhabited district and shares the existing basalt outpost.
var power_id:=0
var switchgear:=0


func island() -> void:
	var y=game.yard
	if game.pilot.driving:
		tap(KEY_E)
		await tick(57)
	check(not game.pilot.driving,"Leave the truck on the saddle")
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(4)
	if failed:return
	print("Landing site ",game.actor.position,"  ",y.parked,"  ",game.camp.cabin,"  ",y.truck)
	await head_to(-1176.,-478.)
	if failed:return
	var prior:int=game.frames
	var site:Vector3=game.field.ground(Vector2(-1169.,-490.))
	print("Range ",site.distance_to(y.parked),"  ",y.from_rover("fission",site))
	power_id=await build("fission",site.x,site.z,"f40_plan")
	if failed:return
	check(y.truck.is_empty() and rover.load_kg==0.,"Retire all four kit parts, update the chassis")
	check(game.frames==prior-18,"Spend exactly 18 mobile frames")
	var u:Dictionary=y.units[power_id]
	check(u.parts==y.Catalog.CARDS.fission.parts,"F40 owns the complete kit")
	check(u.bus==y.units[basalt_drill].bus,"Automatic connection back to the outpost")
	print("Plant ",u.position,"  ",u.bus,"    ",game.frames," frames")
	await tick(242)
	capture("erect")
	await tick(583)
	await focus(power_id,4.)
	capture("island_plant")
	check(u.deploy<=0. and u.powered,"Autonomous installation")
	check(game.orders.backup==0.,"No credit for isolated island")
	if not failed:await save_session()


func link_f40() -> void:
	var y=game.yard
	if not switchgear:
		await head_to(-1176.,-476.)
		if failed:return
		switchgear=await build("pylon",-1178.,-471.,"t12_site")
		if failed:return
		await tick(343)
		check(y.units[switchgear].bus==y.units[power_id].bus,"Tied to the outpost")
		if not failed:await save_session()
	if y.units[home].bus==y.units[power_id].bus:return
	if not await inspect_near(switchgear):return
	if not await on_row("trunk:"+str(near_tower),false):return
	capture("transmission")
	pad(JOY_BUTTON_A)
	await tick(45)
	var g:Dictionary=y.grid.bus_for(power_id)
	check(g.id==y.units[home].bus,"Kilometre link to Hearth")
	print("Trunk ",switchgear," to ",near_tower,"  ",g.id,"  ",g.firm," firm   line ",g.trunk," m   loss ",g.loss,"  state ",game.provisions.status(),"  ",game.terminal.message)
	capture("transfer_power")
	if failed:return
	await dismiss()
	await save_session()


func recover_lab() -> void:
	var y=game.yard
	if not game.can_reach(power_id) or not game.can_reach(lab):
		var mast_id:=await build("mast",-1170.,-471.,"ridge_relay")
		if failed:return
		await tick(287)
		check(game.can_reach(power_id) and game.can_reach(lab),"Repeat commands over the T12 trunk")
		print("Relay ",mast_id,"  contacts ",game.network.reachable.size())
		if not failed:await save_session()
	if failed:return
	if not y.units[lab].enabled and await open_remote(lab):
		if not await on_row("switch"):return
		await dismiss()
	if failed:return
	for i in 5:
		if game.orders.backup>=60.:break
		await skip(60)
		if failed:return
		var net:Dictionary=y.grid.bus_for(home)
		print("Test ",game.orders.backup,"   ",game.provisions.status(),"  generation ",net.generation," firm ",net.firm,"   heat ",y.units[power_id].heat,"   ",net.shed)
		current()
	check(game.orders.backup==60.,"A minute of generation on the working crew grid")
	if failed:return
	await save_session()
	if not await open_remote(power_id):return
	await tick(15)
	capture("power_lander")
	await dismiss()
	await focus(power_id,3.6)
	capture("online")
	await head_to(-1178.,-476.)
	if failed:return
	await face(y.units[power_id].position+Vector3.UP*3.45)
	await tick(128)
	capture("radiators")


func seal_grid() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await tunnel()
	if not game or failed:return
	var y=game.yard
	var region:Vector3=game.field.site("Switchback Pass")
	basalt_drill=y.closest("digger",region,65.)
	check(basalt_drill>0 and rover.position.distance_to(region)<33.,"Reach the working basalt mine")
	if failed:return
	power_id=y.closest("fission",region,65.)
	switchgear=y.closest("pylon",region,65.)
	if not power_id:await island()
	if not failed:await link_f40()
	if not failed:await recover_lab()


func _run() -> void:
	await seal_grid()
	print("F40 under load. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
