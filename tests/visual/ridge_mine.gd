extends "res://tests/visual/basalt.gd"
## Open the basalt seam on an independent circuit. Inspect the local
## power balance, then make an ordinary truck transfer of several pallets.
var basalt_drill:=0
var basalt_bank:=0
var basalt_wing:=0


func settle_ridge() -> void:
	if game.pilot.driving:
		tap(KEY_E)
		await tick(40)
	check(not game.pilot.driving,"Exit onto the plateau")
	print("Boots ",game.actor.position,"  the rig ",rover.position,"  cockpit ",rover.art.entry.global_position," charge ",game.pilot.charge)
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(4)
	if failed:return
	await head_to(-1177.,-478.)
	if failed:return
	await save_session()
	if not basalt_drill:basalt_drill=await build("digger",-1181.,-485.,"basalt_rig")
	if not basalt_drill or failed:return
	if not basalt_bank:basalt_bank=await build("battery",-1184.,-478.,"basalt_bank")
	if failed:return
	await tick(246)
	print("New mineral ",game.yard.units[basalt_drill].mineral)
	check(game.yard.units[basalt_drill].mineral=="basalt","At the third operating seam")
	await focus(basalt_drill)
	capture("ridge_drill")
	await save_session()


func ridge_power() -> void:
	if not basalt_wing:
		basalt_wing=await build("solar",-1186.,-470.,"independent")
		if failed:return
		await head_to(-1181.,-474.)
		if failed:return
		await tick(246)
		if not await inspect_near(basalt_wing):return
		if not await on_row("align"):return
		await dismiss()
		await save_session()
	await head_to(-1177.,-480.)
	if failed:return
	var y=game.yard
	var u:Dictionary=y.units[basalt_drill]
	var bank:Dictionary=y.units[basalt_bank]
	var cell:Dictionary=y.units[basalt_wing]
	print("Local power ",cell.sun_kw," kW and ",bank.energy," stored  condition ",cell.duty,"  drill ",u.duty)
	check(cell.bus==u.bus and bank.bus==u.bus,"Locally wired solar island")
	if u.stock.is_empty() and not u.powered:
		if not await inspect_near(basalt_drill):return
		if not await on_row("rover:1"):return
		await dismiss()
	if failed:return
	await focus(basalt_drill)
	capture("extraction")
	for i in 3:
		if u.stock.get("basalt",0)>=3:break
		await skip(60)
		if failed:return
	print("Dry loads ",u.stock,"  power ",u.duty)
	if not await inspect_near(basalt_drill):return
	await truck_mode()
	if not await on_row("take:basalt"):return
	await tick(23)
	check(y.truck.get("basalt",0)>=3,"Extract enough for insulation and a future ceramics order")
	print("Load ",y.truck,"   weight ",rover.load_kg)
	capture("basalt_taken")
	await dismiss()
	await save_session()


func reach_switchback() -> void:
	await start_pass()
	if not game or failed:return
	var y=game.yard
	var p:=game.field.site("Switchback Pass") as Vector3
	basalt_drill=y.closest("digger",p,41.)
	basalt_bank=y.closest("battery",p,41.)
	basalt_wing=y.closest("solar",p,41.)
	if not basalt_drill or not basalt_bank:await settle_ridge()
	if not failed and not y.truck.has("basalt"):await ridge_power()


func _run() -> void:
	await reach_switchback()
	print("Independent Switchback mine. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
