extends "res://tests/visual/dual_feed.gd"
## Extend the same line with electrolysis, give it thermal storage, and
## let the material plan tell us which seam to survey next.
var night_store:=0


func across_ice_line() -> void:
	await head_to(-29.,-29.5)
	if failed:return
	await face(game.field.ground(Vector2(-10.,-29.))+Vector3.UP*1.6)
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await tick(49)
	tap(KEY_SPACE)
	await tick(69)
	print("Stride ",game.actor.position)
	capture("cross_ice")
	await tick(58)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await tick(64)
	print("Landing ",game.actor.position)
	check(game.actor.position.x>-18. and game.actor.is_on_floor(),"Clear the shared belt")


func fit_splitter() -> void:
	var y=game.yard
	await across_ice_line()
	for p in [Vector2(-14.,-29.5),Vector2(-2.,-28.),Vector2(10.,-28.)]:
		if not failed:await head_to(p.x,p.y)
	if failed:return
	night_store=await build("thermal",12.,-33.,"store")
	if not night_store or failed:return
	await tick(290)
	if not await inspect_near(night_store):return
	capture("last_in_line")
	if not await on_row("protect"):return
	await tick(47)
	check(y.units[night_store].protected,"Prioritise the thermal store ahead of shade")
	capture("protect")
	await dismiss()
	await head_to(18.,-25.)
	if not failed:await head_to(30.,-25.)
	if not failed:await head_to(43.,-30.)
	if not failed:await head_to(44.,-34.)
	if failed:return
	oxygen_plant=await build("electrolyser",51.,-40.,"electrolysis")
	if not oxygen_plant or failed:return
	if not await link(foundry[-1],oxygen_plant,"last_link"):return
	await tick(260)
	current()
	forecast()
	print("Thermal energy ",y.units[night_store].energy,"  flow ",y.units[night_store].flow,"  ice ",y.units[shop].stock.get("ice"),"  kit ",game.frames)
	check(y.units[night_store].bus==y.units[oxygen_plant].bus and y.units[shop].bus==y.units[night_store].bus,"Connect storage and electrolysis")
	check(y.units[night_store].energy>0.,"Real surplus to thermal store")
	await focus(oxygen_plant,2.4)
	capture("plant")
	await save_session()


func open_third_order() -> void:
	var y=game.yard
	if not await job_console():return
	if not await on_row("stage"):return
	var plan=game.workshop.plan
	print("The Long Road requires ",plan.raw," and ",plan.batches)
	check(plan.raw.get("basalt",0)>0 and not plan.raw.has("ice"),"Quarry and Tern cover local materials")
	capture("basalt_need")
	if not await on_row("start"):return
	await tick(20)
	check(y.jobs[shop].nodes.size()==6,"Electrolyser accepted by depot")
	current()
	capture("air_loop")
	await dismiss()
	await dismiss()
	await save_session()


func need_fibre() -> void:
	await shared_intake()
	if not game or failed:return
	night_store=game.yard.closest("thermal",Vector3.ZERO)
	if not oxygen_plant:await fit_splitter()
	if not failed and not game.yard.jobs.has(shop):await open_third_order()


func _run() -> void:
	await need_fibre()
	print("Electrolyser and atmospheric circulation order. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
