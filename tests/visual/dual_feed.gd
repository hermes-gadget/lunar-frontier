extends "res://tests/visual/ice_service.gd"
## Rearrange the live quarry feed so returned ice can reach the
## workshop by the same conveyor. All stock and roads remain active.
var transfer:=0
var quarry_belt:=0
var ice_belt:=0
var input_belt:=0


func unhook_ore() -> void:
	await align_yard()
	if failed:return
	await hold_load(drill)
	if failed:return
	if not await open_remote(shop):return
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(4)
	if not await on_row("toggle:"+str(feed),false):return
	pad(JOY_BUTTON_X)
	await tick(4)
	capture("undo")
	pad(JOY_BUTTON_X)
	await tick(4)
	check(not game.yard.lines.has(feed),"Unhook ore feed")
	print("Old feed ",feed," removed ",game.terminal.message)
	await dismiss()


func take_quarry_stock() -> void:
	if failed:return
	for p in [Vector2(-37.,-8.),Vector2(-52.,-28.),Vector2(-62.,-46.),Vector2(-64.,-51.)]:
		if not failed:await head_to(p.x,p.y)
	if failed:return
	if not await inspect_near(press):return
	if not await on_row("take:frame"):return
	check(game.frames>=16,"Take prefabricated shells from full press")
	print("Collected ",game.frames," frames")
	await dismiss()
	await save_session()


func connect_merge() -> void:
	if game.frames<12:await take_quarry_stock()
	if failed:return
	await head_to(-62.,-46.)
	if not failed:await head_to(-37.,-32.)
	if not failed:await head_to(-23.,-31.)
	if failed:return
	if not transfer:
		transfer=await build("junction",-21.,-40.,"merge",2)
		if not transfer:return
		var u:Dictionary=game.yard.units[transfer]
		print("Turnout ",u.position,"  ",rad_to_deg(u.yaw))
		check(absf(rad_to_deg(u.yaw)+30.)<.1,"Third intake faces exchange")
		if failed:return
	await tick(200)
	quarry_belt=await link(drill,transfer,"quarry_to_turnout")
	if failed:return
	ice_belt=await link(exchange,transfer,"ice_to_turnout")
	if failed:return
	input_belt=await link(transfer,shop,"shared_feed")
	if failed:return
	var y=game.yard
	check(y.lines[ice_belt].inlet=="C" and y.lines[quarry_belt].inlet=="A","Freight through the side gate")
	check(y.units[transfer].merge and y.units[transfer].powered,"Working powered merger")
	current()
	await tick(890)
	print("Feed ",y.lines[input_belt].delivered," in stock ",y.units[shop].stock)
	await focus(transfer)
	capture("merge_live")
	await save_session()


func shared_intake() -> void:
	await receive_ice()
	if not game or failed:return
	var y=game.yard
	transfer=y.closest("junction",Vector3(-21.,1.,-40.),4.)
	if transfer:
		for rail:Dictionary in y.lines.values():
			if rail.a==drill:quarry_belt=rail.id
			if rail.a==exchange:ice_belt=rail.id
			if rail.a==transfer:input_belt=rail.id
		if input_belt:return
	if feed and y.lines.has(feed):await unhook_ore()
	if not failed:await connect_merge()


func _run() -> void:
	await shared_intake()
	print("Terminal to workshop on a live merge. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
