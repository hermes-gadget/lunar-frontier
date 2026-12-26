extends "res://tests/visual/haul.gd"
## Continue the same expedition. Use the two construction menus, power leads,
## cargo controls and a depot to process the ice actually hauled up the slope.
var shop:=0
var foundry:=[]
var drill:=0
var feed:=0
var devices:=[]
var wing:=0


func select_build(kind:String,study:="") -> void:
	tap(KEY_B)
	await tick(4)
	var book=game.build_book
	check(game.panel==book and book.visible,"Open catalogue for "+kind)
	for i in 5:
		if kind in book.page:break
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		await tick(3)
	if kind not in book.page:
		fail("Missing "+kind)
		return
	for i in book.page.size():
		if book.page[book.selected]==kind:break
		pad(JOY_BUTTON_DPAD_DOWN)
		await tick(1)
	check(book.page[book.selected]==kind,"Select "+kind)
	if study:capture(study)
	pad(JOY_BUTTON_A)
	await tick(4)
	check(game.free_look and game.fabricator.mode==kind,"Equip "+kind)


func build(kind:String,x:float,z:float,study:="",angle:=0) -> int:
	await aim_ground(x,z)
	print("Aim ",x," ",z," at ",game.field.height(x,z)," eye ",game.camera.position," ray ",-game.camera.basis.z)
	await select_build(kind)
	if failed:return 0
	for i in absi(angle):
		tap(KEY_R if angle>0 else KEY_Z)
		await tick(2)
	var site=game.fabricator
	print("Plan ",kind," ",site.plan.get("position")," / ",site.note," / ",site.detail)
	if study:capture(study)
	if not site.valid:
		fail("Blocked "+kind+" "+site.note)
		tap(KEY_ESCAPE)
		return 0
	click()
	await tick(6)
	var id:int=site.last_built
	check(not site.operating() and game.yard.units.has(id) and game.yard.units[id].kind==kind,"Confirmed "+kind)
	return id


func link(a:int,b:int,label:String,mode:="rail") -> int:
	await focus(a)
	await select_build(mode)
	if failed:return 0
	var site=game.fabricator
	if not site.valid or site.target!=a:
		fail("Pick source %d for %s at %s, got %d / %s"%[a,label,game.actor.position,site.target,site.note])
		return 0
	click()
	await tick(4)
	check(site.selected==a,"Send "+label)
	await focus(b)
	print("Link ",a," / ",b," pick ",site.target,"  ",site.note,"   ",site.detail)
	capture(label)
	if not site.valid or site.target!=b:
		fail("Pick destination %d for %s at %s, got %d / %s"%[b,label,game.actor.position,site.target,site.note])
		return 0
	click()
	await tick(5)
	check(not site.operating(),"Exit "+label)
	return site.last_built


func inspect_near(id:int) -> bool:
	await focus(id)
	if game.target!=id:
		fail("Could not reach %d from %s, picked %d"%[id,game.actor.position,game.target])
		return false
	tap(KEY_E)
	await tick(5)
	check(game.panel==game.terminal and game.terminal.unit_id==id,"Inspect "+str(id))
	return game.panel==game.terminal


func truck_mode() -> void:
	tap(KEY_X)
	await tick(4)
	tap(KEY_X)
	await tick(4)
	check(game.terminal.truck,"Connect hold")


func dismiss() -> void:
	tap(KEY_ESCAPE)
	await tick(5)


func quarry_loop() -> void:
	var point:Vector3=game.actor.position
	print("Quarry walk from ",point)
	await head_to(-32.,-41.)
	await head_to(-62.,-46.)
	await head_to(-64.,-51.)
	if not await inspect_near(press):return
	if not await on_row("take:frame"):return
	print("Kit ",game.frames," at quarry")
	await dismiss()


func return_to_site() -> void:
	if "--resume" in OS.get_cmdline_user_args():await start_ice()
	else:await bring_home()
	if not game or failed:return
	shop=game.yard.closest("depot",Vector3(-6.,0.,-33.),4.)
	drill=game.yard.closest("digger",Vector3(-49.,0.,-54.),4.)
	wing=game.yard.closest("crew_wing",Vector3.ZERO)
	foundry.clear()
	if shop:
		for kind:String in ["press","purifier","smelter","assembler"]:
			var id:int=game.yard.closest(kind,Vector3(18.,0.,-40.),35.)
			if id:foundry.append(id)
		if drill:
			var inbound=game.yard.adjacent(drill,game.yard.lines)
			feed=inbound.front() if inbound.size() else 0
	print("Workshop ",shop," tools ",foundry," drill ",drill," feed ",feed)


func unload_site() -> void:
	await align(array_a)
	await align(array_b)
	if failed:return
	shop=await build("depot",-6.,-33.,"depot_plan")
	if not shop:return
	await tick(165)
	if not await inspect_near(shop):return
	await truck_mode()
	if not await on_row("put:ice"):return
	check(game.yard.units[shop].stock.get("ice")==10 and game.yard.truck.is_empty(),"Unload expedition cargo")
	capture("fresh_supply")
	await dismiss()
	print("Ready ",game.yard.units[shop].stock," rover ",rover.position)
	await quarry_loop()
	if failed:return
	drill=await build("digger",-49.,-54.,"feed_drill")
	if not drill:return
	await head_to(-48.,-46.)
	if not await link(drill,shop,"feed_preview"):return
	feed=game.fabricator.last_built
	await open_remote(drill)
	if not await on_row("switch"):return
	await dismiss()
	print("Stopped mine ",game.yard.units[drill].stock,"  stored ",game.yard.units[shop].stock)
	await head_to(-31.,-40.)
	await head_to(-9.,-29.)
	await focus(shop)
	await save_session()


func assemble_line() -> void:
	await head_to(-2.,-28.)
	await head_to(-1.5,-41.)
	var a:=shop
	var x:=10.
	for k:String in ["press","purifier","smelter","assembler"]:

		await head_to(x-1.,-45.5)
		if failed:return
		var b:=await build(k,x,-40.,"base_"+k)
		if not b:return
		foundry.append(b)
		if not await link(a,b,"rail_"+k):return
		x+=9.
		a=b
	await tick(147)
	print("Workshop ",foundry," bus ",game.yard.units[shop].bus," load ",game.yard.grid.bus_for(shop).request,
		" solar ",game.yard.grid.bus_for(shop).generation,"  remaining frames ",game.frames)
	for id:int in foundry:
		check(game.yard.units[id].bus==game.yard.units[shop].bus,"Power workshop")
	await face(game.yard.units[foundry[1]].position+Vector3.UP*2.01)
	capture("workshop_row")
	await save_session()


func _run() -> void:
	await return_to_site()
	if not failed and not shop:await unload_site()
	if not failed and foundry.is_empty():await assemble_line()
	print("Workshop setup. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
