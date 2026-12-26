extends "res://tests/visual/cryogenics.gd"
## Use the ordinary workshop and carry one 122 kg replenishment home.


func request_resupply() -> void:
	var y=game.yard
	var p=game.provisions
	print("Pantry ",p.stock,"  watch ",p.status(),"  lamps ",p.lamps,"  meals ",p.seconds_left("meals"))
	if y.jobs.has(shop):return
	if not await job_console():return
	if not await on_row("provisions",false):return
	capture("watch_supplies")
	pad(JOY_BUTTON_A)
	await tick(5)
	check(game.workshop.requested==y.WATCH_PACK,"Two water pallets, oxygen and a nutrient kit")
	check(game.workshop.plan.raw.is_empty(),"Supplies from the existing line")
	print("Draw ",game.workshop.plan.raw,"   ",game.workshop.plan.cycles()," operations   ",game.workshop.plan.duration()," s")
	capture("resupply")
	if failed:return
	if not await on_row("start"):return
	await tick(4)
	check(y.jobs.has(shop) and y.jobs[shop].goal==y.WATCH_PACK,"Pay for supplies")
	current()
	await dismiss()
	await dismiss()
	if not failed:await save_session()


func collect_pack() -> void:
	var y=game.yard
	if not await open_remote(shop):return
	tap(KEY_X)
	await tick(7)
	if not await on_row("watch_pack",false):return
	capture("full_pack")
	pad(JOY_BUTTON_A)
	await tick(6)
	check(y.pack==y.WATCH_PACK and y.Line.mass(y.pack)==122.,"Take the complete set")
	await dismiss()
	if not failed:await save_session()


func provide() -> void:
	var y=game.yard
	var p=game.provisions
	if y.pack.is_empty():
		var job:Dictionary=y.jobs[shop]
		for i in 6:
			if failed or job.completed:break
			await shipment_pass(i)
		if failed:return
		check(job.completed,"Complete a full watch supply order")
		if failed:return
		print("Goods ready ",job.turns,"   ",job.transfers," moves   ",y.units[shop].stock)
		await handover()
		if failed:return
		await collect_pack()
		if failed:return
	if game.camp.cabin==0:await into_hearth()
	if failed:return
	var last:Dictionary=p.stock.duplicate()
	tap(KEY_TAB)
	await tick(5)
	if not await on_row("crew"):return
	if not await on_row("stores"):return
	if not await on_row("unload",false):return
	capture("supplies")
	pad(JOY_BUTTON_A)
	await tick(9)
	check(y.pack.is_empty(),"Stow the full set")
	check(p.stock.water==last.water+2 and p.stock.oxygen==last.oxygen+1 and p.stock.nutrient==last.nutrient+1,"Life support credited")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(6)
	if not p.lamps:await on_row("lamps")
	await tick(27)
	check(p.lamps and p.growing,"Start the second tray")
	capture("second_tray")
	await dismiss()
	await dismiss()
	print("Lamps ",p.lamp_kw(),"  ",p.stock," status ",p.status(),"  ",p.garden,"   ",p.nursery())
	if not failed:await save_session()


func supply_watch() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await extend_row()
	if failed or not game:return
	var y=game.yard
	if y.pack.is_empty():
		await request_resupply()
		if failed:return
		if game.actor.position.x>50.:
			for to:Vector2 in [Vector2(49.,-32.),Vector2(39.,-32.),Vector2(31.,-26.),Vector2(14.,-26.),Vector2(-2.,-26.),Vector2(-2.,-31.)]:
				await head_to(to.x,to.y)
				if failed:return
		await save_session()
	if not failed:await provide()


func _run() -> void:
	await supply_watch()
	print("Crew resupply. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
