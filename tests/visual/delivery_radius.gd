extends "res://tests/visual/ice_road.gd"
## Replay the independent operator's 12.11 m depot layout. The opening,
## construction, walking, scanning, transfer and payment all use inputs.
## Stage the finished second order so the check isolates the last 12 m.
const Goods:=preload("res://scripts/sim/production.gd")


func round_trip() -> void:
	await land_and_unload()
	if failed:return
	home=await place(KEY_1,"hearth",17.,-8.)
	if failed:return
	await tick(125)
	await head_to(8.,-21.)
	await head_to(22.,-21.)
	await aim_ground(25.,-14.)
	await tool(KEY_5)
	var emit=game.fabricator
	var near:Dictionary=game.orders.dock_preview(emit.plan)
	print("Inside ",near,"  ",emit.note)
	check(not near.is_empty() and near.direct and emit.valid,"Offer direct collection")
	capture("direct")
	await aim_ground(27.5,-14.)
	var outside:Dictionary=game.orders.dock_preview(emit.plan)
	print("Outside ",outside,"  ",emit.note)
	check(not outside.is_empty() and not outside.direct and emit.valid,"Carry the last few metres")
	capture("carry")
	if failed:return
	click()
	await tick(170)
	depot=emit.last_built
	check(depot!=home and game.yard.units[depot].kind=="depot","Commit the more distant plan")
	await head_to(21.5,-14.)
	var stock:Dictionary=game.yard.units[depot].stock
	game.yard.phase=2
	var target:Dictionary=game.orders.stage().goods
	Goods.add(stock,target)
	stock.wire=4
	await tick(8)
	if failed or not await open_remote(home):return
	if not await on_row("deliver"):return
	check(game.orders.delivered.is_empty(),"No remote receipt outside radius")
	check("12 m" in game.terminal.message,"Identify the missing direct link")
	capture("limit")
	var masses:=[]
	for i in 5:
		if not await open_remote(depot):return
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		await tick(5)
		check(not game.terminal.truck,"Default pack")
		if not await on_row("manifest",false):return
		if not i:capture("collect")
		if i%2==0:pad(JOY_BUTTON_A)
		else:tap(KEY_ENTER)
		await tick(2)
		var snapshot:Dictionary=game.yard.pack.duplicate()
		if i==0:
			# A double tap must not withdraw an unrelated item on row 1.
			pad(JOY_BUTTON_A)
			await tick(2)
			check(game.yard.pack==snapshot and stock.wire==4,"Double action does not tap the next row")
		await tick(5)
		var kg:=Goods.mass(game.yard.pack)
		masses.append(kg)
		if not i:capture("first_load")
		check(kg>0. and kg<=135. and game.yard.truck.is_empty(),"One local pack load at a time")
		if not await open_remote(home):return
		if not await on_row("deliver",false):return
		if not i:capture("partial")
		pad(JOY_BUTTON_A)
		await tick(6)
		check(game.yard.pack.is_empty(),"Clear the pack")
		if failed:return
	print("Pack loads ",masses,"  delivered ",game.orders.delivered)
	check(game.orders.delivered==target and stock=={"wire":4},"Exact delivery, preserving unrelated parts")
	if not await open_remote(home):return
	capture("complete")


func _run() -> void:
	await round_trip()
	print("Depot collection from the field. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
