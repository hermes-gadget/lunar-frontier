extends "res://tests/visual/glass.gd"
## The bottom of the flats lies in terrain shadow. Use Kestrel's traction
## reserve to start the rig and charge a permanent bank during extraction.
var glass_mine:=0
var glass_bank:=0


func set_up_flats() -> void:
	var y=game.yard
	if game.pilot.driving:
		tap(KEY_E)
		await tick(49)
	check(not game.pilot.driving,"Walk out onto the flats")
	print("Dismount ",game.actor.position," truck ",rover.position,"   ",game.pilot.charge," kWh")
	if failed:return
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(3)
	var seam:Vector3=game.field.site("Glass Flats")
	glass_mine=y.closest("digger",seam,45.)
	glass_bank=y.closest("battery",seam,45.)
	await head_to(1296.,-1426.)
	if failed:return
	if not glass_mine:
		glass_mine=await build("digger",1291.,-1430.,"basin")
		if failed:return
		var hints:Array=game.fabricator.site_hints
		if not hints.is_empty():
			var marker:Dictionary=game.overlay.nearest_site(hints,game.actor.position)
			check(marker.position==seam,"Guide to the local silica seam")
		await tick(245)
		await save_session()
	if not glass_bank:
		glass_bank=await build("battery",1290.,-1423.,"storage")
		if failed:return
		await tick(262)
	var site:Dictionary=y.units[glass_mine]
	check(site.mineral=="silica" and site.bus==y.units[glass_bank].bus,"Tap silica with local reserve")
	print("Flats ",site.mineral,"  ",site.powered," ",site.position,"  ",y.grid.panel_at(site.position,0.,y.time))
	if failed or not await inspect_near(glass_mine):return
	if game.pilot.service.station!=glass_mine:
		if not await on_row("rover:1"):return
		await tick(38)
	capture("mobile_grid")
	print("Start ",game.terminal.message,"  ",site.duty," flow ",game.pilot.service.flow," kW")
	check(site.powered and game.pilot.service.station==glass_mine,"Connect mobile power")
	if failed:return
	await dismiss()
	await face(rover.position+Vector3.UP*1.8)
	await tick(30)
	capture("on_lead")
	await save_session()


func reserve_sand() -> void:
	var y=game.yard
	var site:Dictionary=y.units[glass_mine]
	var amount:int=y.truck.get("silica",0)
	var ahead=10 if not amount else 13-amount
	for i in 7:
		if site.stock.get("silica",0)>=ahead:break
		await skip(300 if ahead>=9 else 60)
		if failed:return
		print("Advance ",site.stock,"  ",site.duty,"   ",game.pilot.charge," kWh   ",y.units[glass_bank].energy," bank")
	check(site.stock.get("silica",0)>=ahead,"Power the second cut")
	if failed:return
	await save_session()
	if not await inspect_near(glass_mine):return
	await truck_mode()
	if not await on_row("take:silica"):return
	await tick(16)
	check(y.truck.get("silica",0)>=amount+ahead,"Load sand onto truck")
	print("Cargo ",y.truck,"   ",rover.load_kg," kg  ",game.terminal.message)
	capture("full_deck" if amount else "sand")
	await dismiss()
	if not failed:await save_session()


func prospect_glass() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await flats()
	if not game or failed:return
	check(game.chart.surveyed.has("Glass Flats"),"Reach the eastern rim")
	if game.yard.truck.get("silica",0)<13:await set_up_flats()
	for i in 2:
		if failed or game.yard.truck.get("silica",0)>=13:break
		await reserve_sand()
	if failed:return
	check(rover.load_kg==1092.,"Use all but eight kg of payload")
	print("Rover ",rover.position," face ",-rover.basis.z," power ",game.pilot.charge," kWh")
	await face(rover.position+Vector3.UP*1.6)
	await tick(31)
	capture("crystalline")
	if not failed:await save_session()


func _run() -> void:
	await prospect_glass()
	print("Silica basin. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
