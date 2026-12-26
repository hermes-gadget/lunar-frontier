extends "res://tests/visual/range_hardware.gd"
## Load the entire manifest of the first run. Free the depot of every dry
## part before using the row again for agriculture or propellants.
const TRAYS:=3


func stow_hardware() -> void:
	var y=game.yard
	if not await inspect_near(shop):return
	await truck_mode()
	var keys:=["pickkit:launch","pickkit:gallery","manifest"] if "--individual" in OS.get_cmdline_user_args() else ["manifest"]
	for key:String in keys:
		if not await on_row(key,false):return
		capture("pick_"+key.get_slice(":",1) if key!="manifest" else "dry_manifest")
		pad(JOY_BUTTON_A)
		await tick(28)
		print("Load  ",key,"   ",game.terminal.message,"   ",rover.load_kg," kg")
		if failed:return
	check(rover.load_kg==1018. and game.orders.flight_load(false).is_empty(),"Dry hardware and both site kits")
	check(y.Line.mass(game.orders.flight_load(true))==864.,"One cold run left")
	capture("rail_loaded")
	await dismiss()
	await face(rover.position+Vector3.UP*2.)
	capture("rated_mass")
	if not failed:await save_session()


func trays() -> void:
	var y=game.yard
	var pack:Dictionary={}
	for i in TRAYS:y.Line.add(pack,y.WATCH_PACK)
	if not y.jobs.has(shop):
		if not await job_console():return
		if not await on_row("provisions"):return
		for i in TRAYS-1:
			tap(KEY_RIGHT)
			await tick(4)
		var order=game.workshop
		check(order._goods==pack and order.plan.raw.is_empty(),"Three full sets from remaining stock")
		print("Production ",order._goods,"  ",order.plan.cycles()," operations  ",order.plan.raw)
		capture("three_sets")
		if failed or not await on_row("start"):return
		check(y.jobs.has(shop) and y.jobs[shop].goal==pack,"Allocate three sets")
		if failed:return
		await dismiss()
		await dismiss()
	for i in 8:
		if y.jobs[shop].completed:break
		await shipment_pass(i)
		if failed:return
	check(y.jobs[shop].completed,"Supplies ready")
	if failed:return
	await handover()


func harvest() -> void:
	var p=game.provisions
	var y=game.yard
	for i in TRAYS:
		if y.pack.is_empty() and p.stock.get("nutrient",0)>=1 and not y.Line.has_all(y.units[shop].stock,y.WATCH_PACK):break
		if y.pack.is_empty():
			if game.camp.cabin:await through_gate()
			if failed:return
			if game.actor.position.x>5.:await head_to(-4.,-27.)
			if failed:return
			await collect_pack()
		if failed:return
		if not game.camp.cabin:await into_hearth()
		if failed:return
		tap(KEY_TAB)
		await tick(5)
		if not await on_row("crew"):return
		if not await on_row("stores"):return
		if not await on_row("unload"):return
		await tick(7)
		print("Supplies ",p.stock,"  ",p.nursery(),"   ",p.status())
		check(y.pack.is_empty(),"Receipt at Hearth")
		await dismiss()
		await dismiss()
		if failed:return
		await save_session()
		if not y.Line.has_all(y.units[shop].stock,y.WATCH_PACK):break
	if not p.stock.meals:await skip(180)
	print("After harvest ",p.stock," ",p.nursery(),"  ",p.status(),"  steady ",game.orders.steady)
	check(p.stock.meals>0 and p.supplied,"End reserve protocol")
	if not failed:await save_session()


func first_load() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await range_hardware()
	if not game or failed:return
	var y=game.yard
	if y.truck.is_empty():await stow_hardware()
	if failed or "--freight" in OS.get_cmdline_user_args():return
	if not y.Line.has_all(y.units[shop].stock,y.WATCH_PACK) and y.pack.is_empty():await trays()
	if failed or "--supplies" in OS.get_cmdline_user_args():return
	await harvest()


func _run() -> void:
	await first_load()
	print("First consignment. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
